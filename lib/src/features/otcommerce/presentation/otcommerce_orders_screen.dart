import 'otcommerce_order_error.dart';
import '../domain/otcommerce_pricing.dart';
import '../../../core/utils/file_download_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/utils/locale_text.dart';
import '../../payments/presentation/payment_receipt_picker.dart';
import '../data/otcommerce_orders_api.dart';
import '../data/otcommerce_store_api.dart';
import 'otcommerce_cached_image.dart';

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
  Widget build(BuildContext context, WidgetRef ref) => _OrdersBody(
    key: ValueKey((ref.watch(otcommerceCartScopeProvider), orderId)),
    orderId: orderId,
  );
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

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.appSurface(Colors.white),
      borderRadius: BorderRadius.circular(16),
    ),
    child: child,
  );
  Widget _retry(Object error, VoidCallback retry) => _card(
    Column(
      children: [
        Text(otcommerceOrderError(context, error)),
        TextButton(
          onPressed: retry,
          child: Text(tr(context, ru: 'Повторить', zh: '重试')),
        ),
      ],
    ),
  );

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
          16,
          16,
          24 + AppLayout.bottomScrollPadding(context),
        ),
        children: [
          Row(
            children: [
              Material(
                color: context.appSurface(Colors.white),
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    tooltip: tr(context, ru: 'Назад', zh: '返回'),
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () {
                      if (context.canPop()) {
                        context.pop();
                      } else {
                        context.go('/shop');
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _order?['number']?.toString() ??
                      tr(context, ru: 'Заказы', zh: '订单'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (scope == null)
            Text(tr(context, ru: 'Выберите код клиента', zh: '请选择客户代码')),
          if (_error != null) _retry(_error!, () => _load(reset: true)),
          if (widget.orderId == null) ...[
            for (final order in _orders)
              _card(
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(order['number'].toString()),
                  subtitle: Text(
                    '${_status(context, order['status'])}\n${order['clientCode']?['code'] ?? ''}',
                  ),
                  trailing: Text(
                    _amount(order['totalRub'], '₽'),
                    style: TextStyle(
                      color: context.brandInk,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onTap: () => context.push('/shop/orders/${order['id']}'),
                ),
              ),
            if (!_loading && _orders.isEmpty && _error == null && scope != null)
              _card(
                Text(
                  tr(
                    context,
                    ru: 'Здесь появятся оформленные заказы.',
                    zh: '提交后的订单将显示在这里。',
                  ),
                ),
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
    return [
      _card(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _status(context, paid ? 'paid' : order['status']),
              style: TextStyle(
                color: context.brandInk,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${order['clientCode']?['code'] ?? ''} · ${order['createdAt']?.toString().split('T').first ?? ''}',
            ),
            const SizedBox(height: 12),
            Text(
              _amount(order['totalRub'], '₽'),
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            Text(
              tr(
                context,
                ru: 'С комиссией · ${_amount(order['totalCny'], '¥')}',
                zh: '含服务费 · ${_amount(order['totalCny'], '¥')}',
              ),
            ),
            Text(
              tr(
                context,
                ru: 'Комиссия: ${_amount(order['commissionRub'], '₽')}',
                zh: '服务费：${_amount(order['commissionRub'], '₽')}',
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr(context, ru: 'Доставка оплачивается отдельно.', zh: '运费另付。'),
            ),
          ],
        ),
      ),
      for (final raw in order['items'] as List? ?? [])
        _item(otcommerceMap(raw)),
      if (!cancelled)
        _card(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                tr(context, ru: 'Оплата', zh: '付款'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              if (paid)
                Text(tr(context, ru: 'Оплата подтверждена', zh: '付款已确认'))
              else if (review)
                Text(
                  tr(
                    context,
                    ru: 'Чек отправлен. Менеджер проверит оплату.',
                    zh: '凭证已发送，等待经理审核。',
                  ),
                )
              else if (_payment == null)
                FilledButton(
                  onPressed: _paying ? null : () => _pay(),
                  child: Text(
                    tr(
                      context,
                      ru: _paying ? 'Подготовка оплаты…' : 'Оплатить',
                      zh: _paying ? '准备付款…' : '付款',
                    ),
                  ),
                )
              else ...[
                Text(
                  _amount(_payment!['amountRub'], '₽'),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SelectableText(
                  _payment!['purpose']?.toString() ??
                      order['invoicePurpose']?.toString() ??
                      '',
                ),
                if ((_payment!['qrPayload']?.toString() ?? '').isNotEmpty)
                  Center(
                    child: QrImageView(
                      data: _payment!['qrPayload'].toString(),
                      size: 230,
                      backgroundColor: context.appSurface(Colors.white),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () => Clipboard.setData(
                    ClipboardData(text: _payment!['purpose']?.toString() ?? ''),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(
                    tr(context, ru: 'Скопировать назначение', zh: '复制付款用途'),
                  ),
                ),
                if (receipt?['status'] == 'rejected')
                  Text(
                    tr(
                      context,
                      ru: 'Чек отклонён. Проверьте оплату и отправьте новый чек.',
                      zh: '凭证已被驳回，请核对付款后重新上传。',
                    ),
                  ),
                FilledButton.icon(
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
              if (receipt?['fileUrl'] is String)
                TextButton.icon(
                  key: _receiptShare,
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
              if (_paymentError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(otcommerceOrderError(context, _paymentError!)),
                ),
            ],
          ),
        ),
    ];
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
