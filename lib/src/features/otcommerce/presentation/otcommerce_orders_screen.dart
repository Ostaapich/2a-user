import 'dart:async';

import 'otcommerce_order_error.dart';
import '../domain/otcommerce_pricing.dart';
import '../../../core/utils/file_download_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import '../../post/presentation/post_design.dart';
import '../../post/presentation/post_mode_labels.dart';
import '../../post/presentation/post_widgets.dart';
import '../domain/otcommerce_product.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/domain/notification_item.dart';
import '../data/otcommerce_orders_api.dart';
import '../data/otcommerce_store_api.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_post_order.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_store_widgets.dart';

part 'otcommerce_order_history.dart';

String _amount(dynamic value, String currency) {
  final amount = value == null
      ? null
      : otcommerceScaledAmount(value.toString(), 2);
  return amount == null
      ? '— $currency'
      : otcommerceRubles(amount).replaceAll('₽', currency);
}

String _postDate(
  BuildContext context,
  Object? createdAt, {
  bool compact = false,
}) {
  final date = DateTime.tryParse(createdAt?.toString() ?? '')?.toLocal();
  if (date == null) return '—';
  return switch (Localizations.localeOf(context).languageCode) {
    'zh' => DateFormat.yMMMMd('zh').format(date),
    'ru' => DateFormat(
      compact ? 'd MMM yyyy' : 'd MMMM yyyy',
      'ru',
    ).format(date),
    _ => MaterialLocalizations.of(context).formatCompactDate(date),
  };
}

String _status(BuildContext context, dynamic status) => switch (status) {
  'order_review' => tr(context, ru: 'На проверке', zh: '待审核'),
  'awaiting_payment' => tr(context, ru: 'Ожидает оплаты', zh: '待付款'),
  'payment_review' => tr(context, ru: 'Оплата на проверке', zh: '付款审核中'),
  'paid' => tr(context, ru: 'Оплачено', zh: '已付款'),
  'cancelled' => tr(context, ru: 'Отменён', zh: '已取消'),
  _ => tr(context, ru: 'Заявка принята', zh: '申请已受理'),
};

String? _fulfillmentStatus(BuildContext context, Object? status) =>
    switch (status) {
      'awaiting_purchase' => tr(context, ru: 'Ожидает выкупа', zh: '等待采购'),
      'purchased' => tr(context, ru: 'Выкуплен', zh: '已采购'),
      'in_transit' => tr(context, ru: 'В пути', zh: '运输中'),
      'in_warehouse' => tr(context, ru: 'На складе', zh: '已到仓'),
      'completed' => tr(context, ru: 'Выполнен', zh: '已完成'),
      _ => null,
    };

class OtcommerceOrdersScreen extends ConsumerWidget {
  const OtcommerceOrdersScreen({
    super.key,
    this.orderId,
    this.postDelivery = false,
  });
  final bool postDelivery;
  final int? orderId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(otcommerceCartScopeProvider);
    final identity = ref.watch(otcommerceIdentityProvider);
    if (postDelivery && PostDesign(context).desktop) {
      return _OrdersBody(
        key: ValueKey((scope, identity, orderId)),
        postDelivery: true,
        selectedId: orderId,
      );
    }
    final detail = _OrdersBody(
      key: ValueKey((
        orderId == null ? scope : (identity, orderId),
        postDelivery,
      )),
      orderId: orderId,
      postDelivery: postDelivery,
    );
    if (postDelivery ||
        !WidePageHeaderScope.isVisible(context) ||
        orderId == null) {
      return detail;
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1060),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: _OrdersBody(
                key: ValueKey((scope, 'list', postDelivery)),
                preview: true,
                postDelivery: postDelivery,
              ),
            ),
            Expanded(flex: 4, child: detail),
          ],
        ),
      ),
    );
  }
}

class _OrdersBody extends ConsumerStatefulWidget {
  const _OrdersBody({
    super.key,
    this.orderId,
    required this.postDelivery,
    this.selectedId,
    this.preview = false,
  });
  final int? selectedId;
  final bool preview;
  final bool postDelivery;
  final int? orderId;
  @override
  ConsumerState<_OrdersBody> createState() => _OrdersState();
}

class _OrdersState extends ConsumerState<_OrdersBody> {
  final _scroll = ScrollController();
  _HistoryScope _historyScope(({String identity, int codeId}) scope) =>
      (identity: scope.identity, codeId: scope.codeId, post: _postDirection);

  Map<String, dynamic>? _order, _payment;
  Object? _error, _paymentError;
  bool _loading = false, _paying = false;
  bool _refreshAfterLoad = false;
  late bool _postDirection = widget.postDelivery;
  int _directionVersion = 0;

  void _selectDirection(bool post) {
    if (_postDirection == post) return;
    setState(() {
      _directionVersion++;
      _postDirection = post;
    });
    // Wait until build has subscribed to the new direction's history.
    final version = _directionVersion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || version != _directionVersion) return;
      _load(reset: true);
      if (_scroll.hasClients) _scroll.jumpTo(0);
    });
  }

  bool _downloading = false;
  final _receiptShare = GlobalKey();

  bool _pageCheckScheduled = false;

  bool get _nearHistoryEnd =>
      widget.orderId == null &&
      _scroll.hasClients &&
      _scroll.position.extentAfter < 400;

  void _checkNextPage() {
    if (_pageCheckScheduled || !_nearHistoryEnd) return;
    // A response can advance nextPage before the new rows have been laid out.
    // Recheck the remaining distance once per frame using the updated list.
    _pageCheckScheduled = true;
    final version = _directionVersion;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pageCheckScheduled = false;
      if (!mounted || version != _directionVersion || !_nearHistoryEnd) return;
      unawaited(_load());
    });
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_checkNextPage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // A new history route refreshes the list. A side pane can reuse it.
      final sidePane = widget.preview || widget.selectedId != null;
      _load(reset: widget.orderId == null && !sidePane, initial: true);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false, bool initial = false}) async {
    final id = widget.orderId;
    if (id == null) {
      final scope = ref.read(otcommerceCartScopeProvider);
      if (scope == null) return;
      await ref
          .read(_historyProvider(_historyScope(scope)).notifier)
          .load(reset: reset, initial: initial);
      return;
    }
    if (_loading) {
      if (reset) _refreshAfterLoad = true;
      return;
    }
    final identity = ref.read(otcommerceIdentityProvider);
    if (identity == null) return;
    bool isCurrent() =>
        mounted && identity == ref.read(otcommerceIdentityProvider);
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(otcommerceOrdersApiProvider);
      final order = await api.detail(id);
      if (!isCurrent()) return;
      _syncHistory(order);
      setState(() {
        _order = order;
        _payment = order['payment'] is Map
            ? otcommerceMap(order['payment'])
            : null;
      });
    } catch (error) {
      if (!isCurrent()) return;
      setState(() => _error = error);
    } finally {
      if (isCurrent()) {
        setState(() => _loading = false);
        if (_refreshAfterLoad) {
          _refreshAfterLoad = false;
          unawaited(_load(reset: true));
        }
      }
    }
  }

  void _syncHistory(Map<String, dynamic> order) {
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null || order['clientCode']?['id'] != scope.codeId) return;
    final provider = _historyProvider((
      identity: scope.identity,
      codeId: scope.codeId,
      post: order['serviceDirection'] == 'post',
    ));
    if (ref.read(provider.exists)) {
      ref.read(provider.notifier).updateTicket(order);
    }
  }

  Future<void> _pay({bool upload = false}) async {
    if (_paying || _order?['status'] != 'awaiting_payment') return;
    final owner = ref.read(otcommerceIdentityProvider);
    if (owner == null) return;
    bool isCurrent() =>
        mounted && owner == ref.read(otcommerceIdentityProvider);
    final id = widget.orderId!;
    setState(() {
      _paying = true;
      _paymentError = null;
    });
    try {
      final api = ref.read(otcommerceOrdersApiProvider);
      if (upload) {
        final file = await pickPaymentReceipt(context);
        if (!isCurrent()) return;
        if (file == null) return;
        final payment = await api.receipt(id, file);
        if (!isCurrent()) return;
        setState(() {
          _payment = payment;
          _order!['status'] = 'payment_review';
        });
        _syncHistory(_order!);
      } else {
        final payment = await api.payment(id);
        if (!isCurrent()) return;
        setState(() => _payment = payment);
      }
    } catch (error) {
      if (!isCurrent()) return;
      setState(() => _paymentError = error);
    } finally {
      if (isCurrent()) {
        setState(() => _paying = false);
      }
    }
  }

  Future<void> _downloadReceipt() async {
    if (_downloading || _payment?['receipt']?['fileUrl'] is! String) return;
    final scope = ref.read(otcommerceCartScopeProvider);
    setState(() {
      _downloading = true;
      _paymentError = null;
    });
    try {
      final file = await ref
          .read(otcommerceOrdersApiProvider)
          .receiptFile(
            widget.orderId!,
            _payment!['receipt']['fileUrl'] as String,
          );
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
      await downloadFile(
        bytes: file.bytes,
        fileName: '${_order!['number']}_receipt.${file.extension}',
        shareButtonKey: _receiptShare,
      );
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
    } catch (error) {
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
      setState(() => _paymentError = error);
    } finally {
      if (mounted && scope == ref.read(otcommerceCartScopeProvider)) {
        setState(() => _downloading = false);
      }
    }
  }

  Widget _card(Widget child, {Color? color}) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: CargoDesign(context).box(color: color, radius: 15),
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(otcommerceCartScopeProvider);
    if (widget.orderId case final id?) {
      ref.listen(
        notificationsControllerProvider.select(
          (state) => state.asData?.value
              .where(
                (item) =>
                    item.type == NotificationType.storeOrder &&
                    item.route == '/shop/orders/$id',
              )
              .firstOrNull
              ?.id,
        ),
        (previous, next) {
          if (next != null && next != previous) _load(reset: true);
        },
      );
    }
    final d = PostDesign(context);
    final wide = widget.postDelivery && d.wide;
    final wideCargo =
        !widget.postDelivery && WidePageHeaderScope.isVisible(context);
    final detail = widget.orderId != null || widget.selectedId != null;
    final history = widget.orderId == null && scope != null
        ? ref.watch(_historyProvider(_historyScope(scope)))
        : null;
    final orders = history?.orders ?? const <_HistoryOrder>[];
    final error = history?.error ?? _error;
    // The first request starts after layout. Do not flash the empty state first.
    final awaitingList =
        history != null &&
        error == null &&
        (history.loading || history.nextPage == 1);
    final awaitingDetail =
        widget.orderId != null &&
        _order == null &&
        _error == null &&
        ref.watch(otcommerceIdentityProvider) != null;
    void back() {
      if (context.canPop()) {
        context.pop();
      } else if (wide && detail) {
        context.go('/shop/orders?delivery=post');
      } else {
        context.go(widget.postDelivery ? '/post?tab=shop' : '/shop');
      }
    }

    final title = tr(context, ru: 'Мои заказы', zh: '我的订单');
    final cargoName = cargoModeName(context);
    final mode = _postDirection ? postModeName : cargoName;
    final subtitle = tr(
      context,
      ru: 'Заказы в режиме $mode',
      zh: '$mode 模式下的订单',
    );
    final directions = PostStoreTabs<bool>(
      options: {true: postModeName, false: cargoName},
      selected: _postDirection,
      onSelect: _selectDirection,
      keyFor: (post) => ValueKey(post ? 'orders-post' : 'orders-cargo'),
    );
    final header = <Widget>[
      if (!wide && (!wideCargo || detail)) ...[
        if (widget.postDelivery && widget.orderId == null) ...[
          PostStoreHeading(title: title, subtitle: subtitle, onBack: back),
          const SizedBox(height: 17),
          directions,
          const SizedBox(height: 6),
        ] else if (widget.postDelivery) ...[
          PostStoreHeading(
            title: tr(
              context,
              ru: 'Заказ ${_order?['number'] ?? ''}'.trim(),
              zh: '订单 ${_order?['number'] ?? ''}'.trim(),
            ),
            subtitle: _order == null
                ? ''
                : _postDate(context, _order?['createdAt']),
            onBack: back,
          ),
          const SizedBox(height: 3),
        ] else
          StorePageHeading(
            title: widget.orderId == null
                ? tr(context, ru: 'Мои заказы', zh: '我的订单')
                : tr(
                    context,
                    ru: 'Заказ ${_order?['number'] ?? ''}'.trim(),
                    zh: '订单 ${_order?['number'] ?? ''}'.trim(),
                  ),
            back: wideCargo ? null : StoreBackButton(onPressed: back),
          ),
        const SizedBox(height: 14),
      ],
      if (scope == null && widget.orderId == null)
        OtcommerceStoreNotice(
          title: tr(context, ru: 'Выберите код клиента', zh: '请选择客户代码'),
          message: tr(
            context,
            ru: 'Заказы привязаны к коду клиента.',
            zh: '订单与客户代码关联。',
          ),
          icon: Icons.badge_outlined,
          actionLabel: tr(context, ru: 'Выбрать код', zh: '选择代码'),
          onRetry: () => showBlurredModalBottomSheet<void>(
            context: context,
            useRootNavigator: true,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const ClientSwitcherSheet(),
          ),
        ),
      if (error != null)
        OtcommerceStoreNotice(
          title: widget.orderId == null
              ? tr(context, ru: 'Не удалось загрузить заказы', zh: '订单列表加载失败')
              : tr(context, ru: 'Не удалось загрузить заказ', zh: '订单加载失败'),
          message: otcommerceOrderError(context, error),
          tone: OtcommerceNoticeTone.error,
          onRetry: () => _load(reset: true),
        ),
    ];
    final footer = <Widget>[
      if (widget.orderId == null) ...[
        if (awaitingList)
          AppSkeleton(count: orders.isEmpty ? 3 : 1, post: widget.postDelivery)
        else if (orders.isEmpty && error == null && scope != null)
          OtcommerceStoreNotice(
            icon: Icons.shopping_bag_outlined,
            title: tr(context, ru: 'Пока нет заказов', zh: '暂无订单'),
            message: tr(
              context,
              ru: 'Здесь появятся оформленные заказы.',
              zh: '提交后的订单将显示在这里。',
            ),
            actionLabel: tr(context, ru: 'Перейти в магазин', zh: '前往商城'),
            onRetry: widget.postDelivery ? back : () => context.go('/shop'),
          ),
      ] else if (awaitingDetail) ...[
        AppSkeleton(kind: SkeletonKind.detail, post: widget.postDelivery),
        const SizedBox(height: 14),
        AppSkeleton(count: 2, post: widget.postDelivery),
      ] else if (_order != null)
        ..._detail(),
    ];
    final pane = AppRefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: wide
            ? EdgeInsets.zero
            : EdgeInsets.fromLTRB(
                16,
                0,
                16,
                24 + AppLayout.bottomScrollPadding(context),
              ),
        itemCount: header.length + orders.length + footer.length,
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          final row = index - header.length;
          if (row >= orders.length) return footer[row - orders.length];
          final entry = orders[row];
          return widget.postDelivery ? entry.postTicket : entry.cargoTicket;
        },
      ),
    );
    if (!wide || widget.preview) return pane;
    Widget content = pane;
    final selected =
        widget.selectedId ??
        int.tryParse(orders.firstOrNull?.data['id']?.toString() ?? '');
    if (d.desktop && (selected != null || awaitingList)) {
      content = LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 20,
          children: [
            SizedBox(width: (box.maxWidth * .36).clamp(320, 396), child: pane),
            Expanded(
              child: selected == null
                  ? const Align(
                      alignment: Alignment.topCenter,
                      child: AppSkeleton(kind: SkeletonKind.detail, post: true),
                    )
                  : _OrdersBody(
                      key: ValueKey((_directionVersion, selected)),
                      orderId: selected,
                      postDelivery: true,
                      preview: true,
                    ),
            ),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostStoreWideHeading(
          detail ? tr(context, ru: 'Детали заказа', zh: '订单详情') : title,
          subtitle: detail ? null : subtitle,
          onBack: back,
          backLabel: detail
              ? tr(context, ru: 'К списку заказов', zh: '返回订单列表')
              : null,
          actions: detail ? null : directions,
        ),
        const SizedBox(height: 18),
        Expanded(child: content),
      ],
    );
  }

  List<Widget> _detail() {
    final order = _order!;
    final inReview = order['status'] == 'order_review';
    final payable = order['status'] == 'awaiting_payment';
    final paid = order['status'] == 'paid' || _payment?['status'] == 'success';
    final cancelled = order['status'] == 'cancelled';
    final receipt = _payment?['receipt'];
    final review =
        order['status'] == 'payment_review' ||
        receipt?['status'] == 'pending_review';
    final design = CargoDesign(context);
    final clientCode = order['clientCode']?['code']?.toString() ?? '—';
    final paymentView =
        !inReview && (_payment != null || paid || review || cancelled);
    final fulfillment = order['fulfillment'] is Map
        ? otcommerceMap(order['fulfillment'])
        : const <String, dynamic>{};
    final itemProgress = {
      for (final item in (fulfillment['items'] as List? ?? []).whereType<Map>())
        item['itemId']: item,
    };
    final purpose =
        _payment?['purpose']?.toString() ??
        order['invoicePurpose']?.toString() ??
        '';
    final qr = _payment?['qrPayload']?.toString() ?? '';
    final waitingForReceipt = payable && _payment != null && !paid && !review;
    final labelAmount = tr(context, ru: 'Сумма заказа', zh: '订单金额');
    final labelCode = tr(context, ru: 'Код клиента', zh: '客户代码');
    if (widget.postDelivery &&
        inReview &&
        (PostDesign(context).wide || order['serviceDirection'] == 'post')) {
      final d = PostDesign(context);
      final post = order['serviceDirection'] == 'post';
      final address = order['postWarehouse'] is Map
          ? (order['postWarehouse'] as Map)['address']?.toString()
          : null;
      final number = order['number'] ?? '—';
      final extra = _card(
        Column(
          children: [
            _fact(
              tr(context, ru: 'Сумма с комиссией', zh: '含服务费金额'),
              _amount(order['totalCny'], '¥'),
            ),
            _fact(
              tr(context, ru: 'Комиссия', zh: '服务费'),
              _amount(order['commissionRub'], '₽'),
            ),
            _fact(labelCode, clientCode),
            if (_fulfillmentStatus(context, fulfillment['status'])
                case final status?)
              _fact(tr(context, ru: 'Статус выкупа', zh: '采购状态'), status),
            Text(
              tr(context, ru: 'Доставка оплачивается отдельно.', zh: '运费另付。'),
              style: d.text(13, FontWeight.w500, color: d.secondary),
            ),
          ],
        ),
      );
      final badge = PostOrderBadge(
        _status(context, order['status']),
        review: true,
        detail: true,
      );
      final rows = (order['items'] as List? ?? []).whereType<Map>();
      Widget postItem(Map item) => PostOrderItem(
        title: (item['title'] ?? item['originalTitle'] ?? '').toString(),
        image: item['imageUrl']?.toString(),
        provider: item['provider'] == null
            ? null
            : OtcommerceMarketplace.values
                      .where((m) => m.code == item['provider'])
                      .firstOrNull
                      ?.label ??
                  item['provider'].toString(),
        details: [
          for (final o in (item['options'] as List? ?? []).whereType<Map>())
            '${o['name']}: ${o['value']}',
          '${item['quantity']} ${tr(context, ru: 'шт.', zh: '件')}',
        ].join(d.wide ? ' · ' : ' / '),
        amount: _amount(item['totalRub'], '₽'),
      );
      final items = <Widget>[
        for (final item in rows)
          Builder(
            builder: (_) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: d.wide ? 16 : 12,
              children: [
                postItem(item),
                ..._itemActivity(item, itemProgress[item['id']] ?? const {}),
              ],
            ),
          ),
      ];
      if (!d.wide) {
        final secondary = d.text(
          13,
          FontWeight.w700,
          color: d.secondary,
          height: 18 / 13,
        );
        return [
          Container(
            constraints: const BoxConstraints(minHeight: 96),
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 16),
            decoration: d.card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                badge,
                Text(
                  tr(
                    context,
                    ru: 'Проверяем наличие и цену у продавца.',
                    zh: '正在向商家确认库存和价格。',
                  ),
                  style: secondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          PostStoreDelivery(
            address:
                address ??
                tr(
                  context,
                  ru: 'После выкупа товар поступит на отдельный склад 2A Post в Китае.',
                  zh: '采购后商品将送至中国的 2A Post 独立仓库。',
                ),
          ),
          const SizedBox(height: 16),
          Text(
            tr(context, ru: 'Товары', zh: '商品'),
            style: d.text(19, FontWeight.w800, height: 23 / 19),
          ),
          const SizedBox(height: 11),
          for (var i = 0; i < items.length; i++) ...[
            if (i != 0) const SizedBox(height: 12),
            items[i],
          ],
          const SizedBox(height: 16),
          Container(
            constraints: const BoxConstraints(minHeight: 82),
            padding: const EdgeInsets.fromLTRB(13, 14, 13, 11),
            decoration: d.card(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                Text(
                  tr(context, ru: 'Предварительно', zh: '预估总价'),
                  style: secondary,
                ),
                Text(
                  _amount(order['totalRub'], '₽'),
                  style: d.text(22, FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            tr(
              context,
              ru: 'Доставка в Россию оплачивается при оформлении отправки.',
              zh: '发往俄罗斯的运费在创建运单时另付。',
            ),
            style: d.text(
              12,
              FontWeight.w700,
              color: d.secondary,
              height: 16 / 12,
            ),
          ),
          const SizedBox(height: 43),
          PostFormButton(
            tr(context, ru: 'Все заказы', zh: '全部订单'),
            outlined: true,
            onPressed: () => context.go('/shop/orders?delivery=post'),
          ),
          const SizedBox(height: 16),
          extra,
        ];
      }
      return [
        DecoratedBox(
          decoration: d.card(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 18, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(context, ru: 'Заказ $number', zh: '订单 $number'),
                  style: d.text(23, FontWeight.w800, height: 27 / 23),
                ),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerLeft, child: badge),
                const SizedBox(height: 12),
                Text(
                  tr(
                    context,
                    ru: 'Проверяем наличие и цену у продавца. Оплата откроется после проверки.',
                    zh: '正在向商家确认库存和价格，通过后即可付款。',
                  ),
                  style: d.text(
                    14,
                    FontWeight.w500,
                    color: d.secondary,
                    height: 20 / 14,
                  ),
                ),
                const SizedBox(height: 16),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: items,
                ),
                if (post) ...[
                  const SizedBox(height: 15),
                  PostStoreDelivery(address: address),
                ],
                const SizedBox(height: 25),
                PostOrderEstimate(_amount(order['totalRub'], '₽')),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        extra,
      ];
    }
    return [
      if (paymentView) ...[
        _card(
          _fact(
            labelAmount,
            _amount(_payment?['amountRub'] ?? order['totalRub'], '₽'),
          ),
        ),
        _card(_fact(labelCode, clientCode)),
        if (payable)
          _card(
            _fact(
              tr(context, ru: 'Статус', zh: '状态'),
              _status(context, order['status']),
            ),
          ),
      ] else ...[
        _orderTicket(
          context,
          order,
          postDelivery: widget.postDelivery,
          paid: paid,
        ),
        if (order['serviceDirection'] == 'post')
          _card(
            _fact(
              tr(context, ru: 'Склад 2A POST', zh: '2A POST 仓库'),
              (order['postWarehouse'] is Map
                          ? (order['postWarehouse'] as Map)['address']
                          : null)
                      ?.toString() ??
                  '—',
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 5, bottom: 12),
          child: Text(labelAmount, style: design.text(16, FontWeight.w800)),
        ),
        _card(
          Column(
            children: [
              _fact(
                tr(context, ru: 'Сумма с комиссией', zh: '含服务费金额'),
                _amount(order['totalCny'], '¥'),
              ),
              Divider(height: 14, color: design.border),
              _fact(
                tr(context, ru: 'Комиссия', zh: '服务费'),
                _amount(order['commissionRub'], '₽'),
              ),
              Divider(height: 14, color: design.border),
              _fact(labelCode, clientCode),
            ],
          ),
          color: design.inset,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Text(
            tr(context, ru: 'Доставка оплачивается отдельно.', zh: '运费另付。'),
            style: design.text(13, FontWeight.w600, color: design.secondary),
          ),
        ),
      ],
      if (inReview)
        OtcommerceStoreNotice(
          icon: Icons.schedule_rounded,
          title: tr(context, ru: 'Ваш заказ на проверке', zh: '您的订单正在审核'),
          message: tr(
            context,
            ru: 'После проверки заказа вы сможете его оплатить.',
            zh: '审核通过后即可支付订单。',
          ),
        )
      else if (cancelled)
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.error,
          title: tr(context, ru: 'Заказ отменён', zh: '订单已取消'),
          message: tr(
            context,
            ru: 'Посмотреть товары можно ниже.',
            zh: '可在下方查看商品。',
          ),
        )
      else if (paid)
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.success,
          icon: Icons.check_rounded,
          title: tr(context, ru: 'Оплата подтверждена', zh: '付款已确认'),
          message: tr(context, ru: 'Заказ оплачен.', zh: '订单已付款。'),
        )
      else if (review)
        OtcommerceStoreNotice(
          icon: Icons.schedule_rounded,
          title: tr(context, ru: 'Оплата на проверке', zh: '付款审核中'),
          message: tr(
            context,
            ru: 'Чек отправлен. Менеджер проверит оплату.',
            zh: '凭证已发送，等待经理审核。',
          ),
        )
      else if (payable && _payment == null)
        FilledButton.icon(
          style: design.filled(),
          onPressed: _paying ? null : () => _pay(),
          icon: const Icon(Icons.credit_card_outlined, size: 18),
          label: Text(
            tr(
              context,
              ru: _paying ? 'Подготовка оплаты…' : 'Оплатить',
              zh: _paying ? '准备付款…' : '付款',
            ),
          ),
        ),
      if (waitingForReceipt) ...[
        if (receipt?['status'] == 'rejected')
          OtcommerceStoreNotice(
            tone: OtcommerceNoticeTone.error,
            title: tr(context, ru: 'Чек отклонён', zh: '凭证已被驳回'),
            message: tr(
              context,
              ru: 'Проверьте данные и прикрепите другой чек.',
              zh: '请核对付款后重新上传。',
            ),
          ),
        if (qr.isNotEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: QrImageView(
                  data: qr,
                  size: 184,
                  backgroundColor: Colors.white,
                  semanticsLabel: tr(
                    context,
                    ru: 'QR-код для оплаты',
                    zh: '付款二维码',
                  ),
                ),
              ),
            ),
          ),
        if (purpose.isNotEmpty)
          _card(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Icon(Icons.description_outlined, size: 20, color: design.ink),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        tr(context, ru: 'Назначение платежа', zh: '付款用途'),
                        style: design.text(14, FontWeight.w800),
                      ),
                      SelectableText(
                        purpose,
                        style: design.text(13, FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        FilledButton.icon(
          style: design.filled(),
          onPressed: _paying ? null : () => _pay(upload: true),
          icon: const Icon(Icons.attach_file_rounded),
          label: Text(
            tr(
              context,
              ru: _paying ? 'Отправка…' : 'Прикрепить чек',
              zh: _paying ? '发送中…' : '上传付款凭证',
            ),
          ),
        ),
      ],
      if (!inReview && !cancelled && receipt?['fileUrl'] is String)
        OutlinedButton.icon(
          key: _receiptShare,
          style: design.outline(),
          onPressed: _downloading ? null : _downloadReceipt,
          icon: const Icon(Icons.download_rounded),
          label: Text(
            tr(
              context,
              ru: _downloading ? 'Загрузка…' : 'Скачать чек',
              zh: _downloading ? '下载中…' : '下载付款凭证',
            ),
          ),
        ),
      if (!inReview && _paymentError != null) ...[
        const SizedBox(height: 10),
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.error,
          title: waitingForReceipt
              ? tr(context, ru: 'Чек не отправлен', zh: '凭证发送失败')
              : tr(context, ru: 'Реквизиты недоступны', zh: '付款信息暂不可用'),
          message: otcommerceOrderError(context, _paymentError!),
        ),
      ],
      if (_fulfillmentStatus(context, fulfillment['status']) case final status?)
        _card(_fact(tr(context, ru: 'Статус выкупа', zh: '采购状态'), status)),
      for (final raw in (order['items'] as List? ?? []).whereType<Map>())
        Builder(
          builder: (_) => Padding(
            padding: const EdgeInsets.only(top: 8),
            child: _item(raw, itemProgress[raw['id']] ?? const {}),
          ),
        ),
    ];
  }

  Widget _fact(String label, String value) {
    final design = CargoDesign(context);
    return Row(
      spacing: 8,
      children: [
        Expanded(child: Text(label, style: design.text(13, FontWeight.w700))),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: design.text(14, FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget _item(Map item, Map progress) => _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item['imageUrl'] != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 70,
                  height: 80,
                  child: OtcommerceCachedImage(
                    url: item['imageUrl'].toString(),
                    cacheWidth: (70 * MediaQuery.devicePixelRatioOf(context))
                        .ceil()
                        .clamp(1, 320),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            if (item['imageUrl'] != null) const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['title']?.toString() ??
                        item['originalTitle']?.toString() ??
                        '',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item['provider']} · ${item['quantity']} ${tr(context, ru: 'шт.', zh: '件')}',
                  ),
                  for (final raw in item['options'] as List? ?? [])
                    Text(
                      '${raw['name']}: ${raw['value']}',
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontSize: 12,
                      ),
                    ),
                  Text(
                    _amount(item['totalRub'], '₽'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ],
        ),
        ..._itemActivity(item, progress),
      ],
    ),
  );

  List<Widget> _itemActivity(Map item, Map progress) => [
    if (progress['tracks'] case final List tracks when tracks.isNotEmpty) ...[
      const SizedBox(height: 10),
      Text(
        tr(context, ru: 'Трек-номера', zh: '运单号'),
        style: CargoDesign(context).text(13, FontWeight.w800),
      ),
      for (final track in tracks.whereType<String>()) SelectableText(track),
    ],
    for (final request in (progress['returns'] as List? ?? []).whereType<Map>())
      if (_returnStatus(request['status']) case final status?)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: _fact(
            '${request['quantity']} ${tr(context, ru: 'шт.', zh: '件')}',
            status,
          ),
        ),
    if (Uri.tryParse(item['externalUrl']?.toString() ?? '') case final Uri uri
        when ['http', 'https'].contains(uri.scheme))
      TextButton.icon(
        onPressed: () => launchUrl(uri, mode: LaunchMode.externalApplication),
        icon: const Icon(Icons.open_in_new_rounded, size: 16),
        label: Text(tr(context, ru: 'Открыть на площадке', zh: '在平台上查看')),
      ),
  ];

  String? _returnStatus(Object? status) => switch (status) {
    'requested' => tr(context, ru: 'Запрошен возврат', zh: '已申请退货'),
    'in_progress' => tr(context, ru: 'Возврат в работе', zh: '退货处理中'),
    'completed' => tr(context, ru: 'Возврат завершён', zh: '退货已完成'),
    'cancelled' => tr(context, ru: 'Возврат отменён', zh: '退货已取消'),
    _ => null,
  };
}
