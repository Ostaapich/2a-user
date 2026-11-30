import 'otcommerce_order_error.dart';
import '../domain/otcommerce_pricing.dart';
import '../../../core/utils/file_download_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
import '../data/otcommerce_orders_api.dart';
import '../data/otcommerce_store_api.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_store_widgets.dart';

String _amount(dynamic value, String currency) {
  final amount = value == null
      ? null
      : otcommerceScaledAmount(value.toString(), 2);
  return amount == null
      ? '— $currency'
      : otcommerceRubles(amount).replaceAll('₽', currency);
}

String _status(BuildContext context, dynamic status) => switch (status) {
  'awaiting_payment' => tr(context, ru: 'Ожидает оплаты', zh: '待付款'),
  'payment_review' => tr(context, ru: 'Оплата на проверке', zh: '付款审核中'),
  'paid' => tr(context, ru: 'Оплачено', zh: '已付款'),
  'cancelled' => tr(context, ru: 'Отменён', zh: '已取消'),
  _ => tr(context, ru: 'Заявка принята', zh: '申请已受理'),
};

class OtcommerceOrdersScreen extends ConsumerWidget {
  const OtcommerceOrdersScreen({super.key, this.orderId});
  final int? orderId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(otcommerceCartScopeProvider);
    if (!WidePageHeaderScope.isVisible(context) || orderId == null) {
      return _OrdersBody(key: ValueKey((scope, orderId)), orderId: orderId);
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1060),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: _OrdersBody(key: ValueKey((scope, 'list'))),
            ),
            Expanded(
              flex: 4,
              child: _OrdersBody(
                key: ValueKey((scope, orderId)),
                orderId: orderId,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrdersBody extends ConsumerStatefulWidget {
  const _OrdersBody({super.key, this.orderId});
  final int? orderId;
  @override
  ConsumerState<_OrdersBody> createState() => _OrdersState();
}

class _OrdersState extends ConsumerState<_OrdersBody> {
  final _scroll = ScrollController();
  final List<Map<String, dynamic>> _orders = [];
  Map<String, dynamic>? _order, _payment;
  Object? _error, _paymentError;
  bool _loading = false, _hasMore = true, _paying = false;
  int _page = 1;
  bool _downloading = false;
  final _receiptShare = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.hasClients &&
          _scroll.position.extentAfter < 400 &&
          widget.orderId == null &&
          _error == null) {
        _load();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || !reset && !_hasMore) return;
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final api = ref.read(otcommerceOrdersApiProvider);
      if (widget.orderId != null) {
        final order = await api.detail(widget.orderId!);
        if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
        setState(() {
          _order = order;
          _payment = order['payment'] is Map
              ? otcommerceMap(order['payment'])
              : null;
        });
      } else {
        final page = reset ? 1 : _page;
        final data = await api.list(scope.codeId, page: page);
        if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
        setState(() {
          if (reset) _orders.clear();
          final ids = _orders.map((o) => o['id']).toSet();
          _orders.addAll(
            (data['items'] as List)
                .map(otcommerceMap)
                .where((o) => ids.add(o['id'])),
          );
          _hasMore = data['hasMore'] == true;
          _page = page + 1;
        });
      }
    } catch (error) {
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
      setState(() => _error = error);
    } finally {
      if (mounted && scope == ref.read(otcommerceCartScopeProvider)) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _pay({bool upload = false}) async {
    if (_paying || _order == null) return;
    final scope = ref.read(otcommerceCartScopeProvider);
    final id = widget.orderId!;
    setState(() {
      _paying = true;
      _paymentError = null;
    });
    try {
      final api = ref.read(otcommerceOrdersApiProvider);
      if (upload) {
        final file = await pickPaymentReceipt(context);
        if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
        if (file == null) return;
        final payment = await api.receipt(id, file);
        if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
        setState(() {
          _payment = payment;
          _order!['status'] = 'payment_review';
        });
      } else {
        final payment = await api.payment(id);
        if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
        setState(() => _payment = payment);
      }
    } catch (error) {
      if (!mounted || scope != ref.read(otcommerceCartScopeProvider)) return;
      setState(() => _paymentError = error);
    } finally {
      if (mounted && scope == ref.read(otcommerceCartScopeProvider)) {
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

  Widget _orderTicket(
    Map<String, dynamic> order, {
    bool paid = false,
    VoidCallback? onTap,
  }) {
    final design = CargoDesign(context);
    final status = paid ? 'paid' : order['status'];
    final color = design.statusInk(switch (status) {
      'awaiting_payment' => 'return_requested',
      'payment_review' => 'shipped',
      'paid' => 'delivered',
      'cancelled' => 'returned',
      _ => 'pending',
    });
    final date = DateTime.tryParse(
      order['createdAt']?.toString() ?? '',
    )?.toLocal();
    final formattedDate = date == null
        ? '—'
        : MaterialLocalizations.of(context).formatCompactDate(date);
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: StoreTicket(
        onTap: onTap,
        top: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  order['number']?.toString() ?? '—',
                  style: design.text(18, FontWeight.w900),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '• ${_status(context, status)}',
                  textAlign: TextAlign.end,
                  style: design.text(12, FontWeight.w800, color: color),
                ),
              ),
            ],
          ),
        ),
        bottom: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  formattedDate,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: Text(
                  _amount(order['totalRub'], '₽'),
                  style: design.text(23, FontWeight.w900),
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(otcommerceCartScopeProvider);
    return AppRefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          24 + AppLayout.bottomScrollPadding(context),
        ),
        children: [
          StorePageHeading(
            title: widget.orderId == null
                ? tr(context, ru: 'Мои заказы', zh: '我的订单')
                : tr(
                    context,
                    ru: 'Заказ ${_order?['number'] ?? ''}'.trim(),
                    zh: '订单 ${_order?['number'] ?? ''}'.trim(),
                  ),
            back: StoreBackButton(
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/shop');
                }
              },
            ),
          ),
          const SizedBox(height: 14),
          if (scope == null)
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
          if (_error != null)
            OtcommerceStoreNotice(
              title: widget.orderId == null
                  ? tr(
                      context,
                      ru: 'Не удалось загрузить заказы',
                      zh: '订单列表加载失败',
                    )
                  : tr(context, ru: 'Не удалось загрузить заказ', zh: '订单加载失败'),
              message: otcommerceOrderError(context, _error!),
              tone: OtcommerceNoticeTone.error,
              onRetry: () => _load(reset: true),
            ),
          if (widget.orderId == null) ...[
            for (final order in _orders)
              _orderTicket(
                order,
                onTap: () =>
                    context.canPop() &&
                        GoRouterState.of(
                          context,
                        ).uri.path.startsWith('/shop/orders/')
                    ? context.pushReplacement('/shop/orders/${order['id']}')
                    : context.push('/shop/orders/${order['id']}'),
              ),
            if (!_loading && _orders.isEmpty && _error == null && scope != null)
              OtcommerceStoreNotice(
                icon: Icons.shopping_bag_outlined,
                title: tr(context, ru: 'Пока нет заказов', zh: '暂无订单'),
                message: tr(
                  context,
                  ru: 'Здесь появятся оформленные заказы.',
                  zh: '提交后的订单将显示在这里。',
                ),
                actionLabel: tr(context, ru: 'Перейти в магазин', zh: '前往商城'),
                onRetry: () => context.go('/shop'),
              ),
          ] else if (_order != null)
            ..._detail(),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  List<Widget> _detail() {
    final order = _order!;
    final paid = order['status'] == 'paid' || _payment?['status'] == 'success';
    final cancelled = order['status'] == 'cancelled';
    final receipt = _payment?['receipt'];
    final review =
        order['status'] == 'payment_review' ||
        receipt?['status'] == 'pending_review';
    final design = CargoDesign(context);
    final clientCode = order['clientCode']?['code']?.toString() ?? '—';
    final paymentView = _payment != null || paid || review || cancelled;
    final purpose =
        _payment?['purpose']?.toString() ??
        order['invoicePurpose']?.toString() ??
        '';
    final qr = _payment?['qrPayload']?.toString() ?? '';
    final waitingForReceipt =
        _payment != null && !paid && !review && !cancelled;
    final labelAmount = tr(context, ru: 'Сумма заказа', zh: '订单金额');
    final labelCode = tr(context, ru: 'Код клиента', zh: '客户代码');
    return [
      if (paymentView) ...[
        _card(
          _fact(
            labelAmount,
            _amount(_payment?['amountRub'] ?? order['totalRub'], '₽'),
          ),
        ),
        _card(_fact(labelCode, clientCode)),
      ] else ...[
        _orderTicket(order, paid: paid),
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
      if (cancelled)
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
      else if (_payment == null)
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
      if (!cancelled && receipt?['fileUrl'] is String)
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
      if (_paymentError != null) ...[
        const SizedBox(height: 10),
        OtcommerceStoreNotice(
          tone: OtcommerceNoticeTone.error,
          title: waitingForReceipt
              ? tr(context, ru: 'Чек не отправлен', zh: '凭证发送失败')
              : tr(context, ru: 'Реквизиты недоступны', zh: '付款信息暂不可用'),
          message: otcommerceOrderError(context, _paymentError!),
        ),
      ],
      for (final raw in order['items'] as List? ?? []) ...[
        const SizedBox(height: 8),
        _item(otcommerceMap(raw)),
      ],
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

  Widget _item(Map<String, dynamic> item) => _card(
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
        if (Uri.tryParse(item['externalUrl']?.toString() ?? '')
            case final Uri uri when ['http', 'https'].contains(uri.scheme))
          TextButton.icon(
            onPressed: () =>
                launchUrl(uri, mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new_rounded, size: 16),
            label: Text(tr(context, ru: 'Открыть на площадке', zh: '在平台上查看')),
          ),
      ],
    ),
  );
}
