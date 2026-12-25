import 'dart:async';

import 'otcommerce_order_error.dart';
import '../domain/otcommerce_pricing.dart';
import '../domain/otcommerce_order_payment.dart';
import '../../../core/utils/file_download_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/media/authenticated_media.dart';
import '../../../core/network/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/utils/gallery_image_save_helper.dart';
import '../../payments/data/invoice_payment_options.dart';
import '../../payments/presentation/invoice_payment_method_sheet.dart';
import '../../payments/presentation/payment_qr_artwork.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import '../../post/presentation/cargo_post_entry.dart';
import '../../post/presentation/post_mode_labels.dart';
import '../../profile/presentation/profile_appearance_segments.dart';
import '../domain/otcommerce_product.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/domain/notification_item.dart';
import '../data/otcommerce_orders_api.dart';
import '../data/otcommerce_store_api.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_store_widgets.dart';

part 'otcommerce_order_history.dart';
part 'otcommerce_order_payment.dart';

String _amount(dynamic value, String currency) {
  final amount = value == null
      ? null
      : otcommerceScaledAmount(value.toString(), 2);
  return amount == null
      ? '— $currency'
      : otcommerceRubles(amount).replaceAll('₽', currency);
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
    final detail = _OrdersBody(
      key: ValueKey((
        orderId == null ? scope : (identity, orderId),
        postDelivery,
      )),
      orderId: orderId,
      postDelivery: postDelivery,
    );
    if (!WidePageHeaderScope.isVisible(context) || orderId == null) {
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
    this.preview = false,
  });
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

  Map<String, dynamic>? _order;
  OtcommerceOrderPayment? _payment;
  PaymentReceiptSelection? _pendingReceipt;
  Object? _error, _paymentError, _downloadError;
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
      _load(reset: widget.orderId == null && !widget.preview, initial: true);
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
    if (_loading || _paying) {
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
      _applyOrder(order);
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

  void _applyOrder(
    Map<String, dynamic> order, {
    OtcommerceOrderPayment? verified,
  }) {
    if (order['id'] != widget.orderId) {
      throw const FormatException('Unexpected order');
    }
    final payment =
        verified ??
        (order['payment'] == null
            ? null
            : OtcommerceOrderPayment.fromJson(
                otcommerceMap(order['payment']),
                totalRub: order['totalRub'],
              ));
    _syncHistory(order);
    setState(() {
      if (order['status'] != 'awaiting_payment' ||
          payment == null ||
          payment.paid ||
          payment.receipt?['status'] == 'pending_review' ||
          payment.id != _payment?.id ||
          payment.method != _payment?.method) {
        _pendingReceipt = null;
      }
      _order = order;
      _payment = payment;
      _paymentError = null;
      _downloadError = null;
      _error = null;
    });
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

  Future<void> _pay({
    String? method,
    bool upload = false,
    bool retry = false,
  }) async {
    final previous = _payment;
    if (_paying ||
        _loading ||
        _error != null ||
        _order?['status'] != 'awaiting_payment' ||
        previous?.paid == true ||
        previous?.receipt?['status'] == 'pending_review' ||
        (!upload &&
            previous != null &&
            (method == null || method == previous.method)) ||
        (upload && previous == null) ||
        (!upload && _pendingReceipt != null)) {
      return;
    }
    final owner = ref.read(otcommerceIdentityProvider);
    if (owner == null) return;
    bool isCurrent() =>
        mounted && owner == ref.read(otcommerceIdentityProvider);
    final id = widget.orderId!;
    setState(() {
      _paying = true;
      _paymentError = null;
    });
    final api = ref.read(otcommerceOrdersApiProvider);
    try {
      final Map<String, dynamic> data;
      if (upload) {
        final file = retry
            ? _pendingReceipt
            : await pickPaymentReceipt(context);
        if (!isCurrent()) return;
        if (file == null) return;
        _pendingReceipt = file;
        data = await api.receipt(id, file, paymentId: previous!.id);
      } else {
        data = await api.payment(
          id,
          method: method,
          currentPaymentId: previous?.id,
        );
      }
      if (!isCurrent()) return;
      final payment = OtcommerceOrderPayment.fromJson(
        data,
        totalRub: _order!['totalRub'],
        expectedPaymentId: upload ? previous!.id : null,
        requestedMethod: upload ? previous!.method : method,
      );
      if (upload &&
          !payment.paid &&
          payment.receipt?['status'] != 'pending_review') {
        throw const FormatException('Unconfirmed receipt');
      }
      _applyOrder({
        ..._order!,
        'payment': data,
        if (payment.paid)
          'status': 'paid'
        else if (payment.receipt?['status'] == 'pending_review')
          'status': 'payment_review',
      }, verified: payment);
    } catch (error) {
      if (!isCurrent()) return;
      // A timeout can hide a committed switch or upload. Read the order before
      // offering another action. Never show the old QR during this check.
      try {
        final latest = await api.detail(id);
        if (!isCurrent()) return;
        _applyOrder(latest);
        if (latest['status'] == 'awaiting_payment' &&
            _payment?.paid != true &&
            _payment?.receipt?['status'] != 'pending_review' &&
            (upload || _payment == null || _payment?.method != method)) {
          setState(() => _paymentError = error);
        }
      } catch (lookupError) {
        if (isCurrent()) setState(() => _error = lookupError);
      }
    } finally {
      if (isCurrent()) {
        setState(() => _paying = false);
        if (_refreshAfterLoad) {
          _refreshAfterLoad = false;
          unawaited(_load(reset: true));
        }
      }
    }
  }

  Future<void> _downloadReceipt() async {
    if (_downloading || _payment?.receipt?['fileUrl'] is! String) return;
    final scope = ref.read(otcommerceCartScopeProvider);
    setState(() {
      _downloading = true;
      _downloadError = null;
    });
    try {
      final file = await ref
          .read(otcommerceOrdersApiProvider)
          .receiptFile(
            widget.orderId!,
            _payment!.receipt!['fileUrl'] as String,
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
      setState(() => _downloadError = error);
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
    final wide = WidePageHeaderScope.isVisible(context);
    final detail = widget.orderId != null;
    final showDirections = !detail && ref.watch(cargoPostVisibleProvider);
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
      } else {
        context.go(widget.postDelivery ? '/shop?delivery=post' : '/shop');
      }
    }

    final header = <Widget>[
      if (!wide || detail) ...[
        StorePageHeading(
          title: !detail
              ? tr(context, ru: 'Мои заказы', zh: '我的订单')
              : tr(
                  context,
                  ru: 'Заказ ${_order?['number'] ?? ''}'.trim(),
                  en: 'Order ${_order?['number'] ?? ''}'.trim(),
                  be: 'Заказ ${_order?['number'] ?? ''}'.trim(),
                  zh: '订单 ${_order?['number'] ?? ''}'.trim(),
                ),
          back: wide ? null : StoreBackButton(onPressed: back),
        ),
        const SizedBox(height: 14),
      ],
      if (showDirections) ...[
        ProfileAppearanceSegments<bool>(
          label: tr(context, ru: 'Направление заказа', zh: '订单配送方式'),
          segments: [(false, cargoModeName(context)), (true, postModeName)],
          selected: _postDirection,
          onSelected: _selectDirection,
          segmentKey: (post) => ValueKey(post ? 'orders-post' : 'orders-cargo'),
        ),
        const SizedBox(height: 12),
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
          AppSkeleton(count: orders.isEmpty ? 3 : 1)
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
            onRetry: () =>
                context.go(_postDirection ? '/shop?delivery=post' : '/shop'),
          ),
      ] else if (awaitingDetail) ...[
        const AppSkeleton(kind: SkeletonKind.detail),
        const SizedBox(height: 14),
        const AppSkeleton(count: 2),
      ] else if (_order != null)
        ..._detail(),
    ];
    return AppRefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.builder(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          storeNavigationInset(context) + 12,
        ),
        itemCount: header.length + orders.length + footer.length,
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          final row = index - header.length;
          if (row >= orders.length) return footer[row - orders.length];
          return orders[row].ticket;
        },
      ),
    );
  }

  List<Widget> _detail() {
    final order = _order!;
    final inReview = order['status'] == 'order_review';
    final payable = order['status'] == 'awaiting_payment';
    final paid = order['status'] == 'paid' || _payment?.paid == true;
    final cancelled = order['status'] == 'cancelled';
    final receipt = _payment?.receipt;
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
    final inPayment = payable && !paid && !review;
    final labelAmount = inReview
        ? tr(context, ru: 'Предварительная сумма заказа', zh: '预估订单金额')
        : tr(context, ru: 'Сумма заказа', zh: '订单金额');
    final labelCode = tr(context, ru: 'Код клиента', zh: '客户代码');
    final post = order['serviceDirection'] == 'post';
    return [
      if (paymentView) ...[
        _card(_fact(labelAmount, _amount(order['totalRub'], '₽'))),
        if (_payment case final payment?
            when payment.yuan && !cancelled && !inPayment)
          _card(
            _fact(
              invoicePaymentMethodLabel(context, payment.method, action: false),
              '${payment.amount} ¥',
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
        _orderTicket(context, order, paid: paid),
        if (post)
          _card(
            _fact(
              tr(context, ru: 'Склад 2A POST', zh: '2A POST 仓库'),
              _postWarehouseAddress(order),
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
            post
                ? tr(
                    context,
                    ru: 'Доставка в Россию оплачивается при оформлении отправки.',
                    zh: '发往俄罗斯的运费在创建运单时另付。',
                  )
                : tr(
                    context,
                    ru: 'Доставка оплачивается отдельно.',
                    zh: '运费另付。',
                  ),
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
      else if (inPayment && _error == null)
        ..._paymentContent(design),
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
      if (!inReview && _downloadError != null) ...[
        const SizedBox(height: 10),
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.error,
          title: tr(context, ru: 'Не удалось скачать чек', zh: '无法下载凭证'),
          message: otcommerceOrderError(context, _downloadError!),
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

  String _postWarehouseAddress(Map<String, dynamic> order) {
    final warehouse = order['postWarehouse'];
    final address = warehouse is Map
        ? warehouse['address']?.toString().trim()
        : null;
    if (address != null && address.isNotEmpty) return address;
    return tr(
      context,
      ru: 'После выкупа товар поступит на отдельный склад 2A Post в Китае.',
      zh: '采购后商品将送至中国的 2A Post 独立仓库。',
    );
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

  String _itemDescription(Map item) {
    final provider = item['provider']?.toString();
    final market = OtcommerceMarketplace.values
        .where((market) => market.code == provider)
        .firstOrNull;
    return [
      if (provider != null && provider.isNotEmpty) market?.label ?? provider,
      '${item['quantity']} ${tr(context, ru: 'шт.', zh: '件')}',
    ].join(' · ');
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
                  Text(_itemDescription(item)),
                  for (final raw
                      in (item['options'] as List? ?? []).whereType<Map>())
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
