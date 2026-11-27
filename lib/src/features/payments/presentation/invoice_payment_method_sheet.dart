import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import 'cargo_payment_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../data/invoice_payment_options.dart';
import '../data/invoice_payment_method_drafts.dart';

String invoicePaymentMethodLabel(
  BuildContext context,
  String method, {
  bool action = true,
}) => switch (method) {
  'bank_qr' => tr(
    context,
    ru: action ? 'Оплатить в рублях' : 'Рубли',
    zh: action ? '用卢布支付' : '卢布',
  ),
  'usdt_trc20' => tr(
    context,
    ru: action ? 'Оплатить USDT · TRC20' : 'USDT · TRC20',
    zh: action ? '用 USDT · TRC20 支付' : 'USDT · TRC20',
  ),
  'alipay' => tr(
    context,
    ru: action ? 'Оплатить в юанях · Alipay' : 'Юани · Alipay',
    zh: action ? '用人民币 · 支付宝支付' : '人民币 · 支付宝',
  ),
  'manager' => tr(
    context,
    ru: action
        ? 'Оплатить рублями картой нероссийского банка'
        : 'Карта нероссийского банка',
    zh: action ? '使用非俄罗斯银行卡以卢布支付' : '非俄罗斯银行卡',
  ),
  _ => method,
};

class InvoicePaymentMethodSheet extends ConsumerStatefulWidget {
  const InvoicePaymentMethodSheet({
    super.key,
    required this.invoiceId,
    this.invoiceNumber,
    this.amountUsd,
  });
  final String invoiceId;
  final String? invoiceNumber;
  final String? amountUsd;
  @override
  ConsumerState<InvoicePaymentMethodSheet> createState() =>
      _InvoicePaymentMethodSheetState();
}

class _InvoicePaymentMethodSheetState
    extends ConsumerState<InvoicePaymentMethodSheet> {
  InvoicePaymentOptions? _options;
  bool _loading = true;
  bool _selecting = false;
  bool _error = false;
  String? _selectedMethod;
  late final InvoicePaymentMethodDrafts _drafts;

  bool get _sameOwner =>
      identical(ref.read(invoicePaymentMethodDraftsProvider), _drafts);

  @override
  void initState() {
    super.initState();
    _drafts = ref.read(invoicePaymentMethodDraftsProvider);
    _load();
  }

  Future<void> _load() async {
    if (!_sameOwner) return;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final value = await ref
          .read(invoicePaymentOptionsServiceProvider)
          .fetch(widget.invoiceId);
      if (!mounted || !_sameOwner) return;
      final available = value.methods
          .where((method) => method.available)
          .map((method) => method.code)
          .toSet();
      final draft = _drafts.selected(widget.invoiceId);
      final selected = available.contains(draft)
          ? draft
          : available.contains(value.activeMethod)
          ? value.activeMethod
          : null;
      setState(() {
        _selectedMethod = selected;
        _options = value;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || !_sameOwner) return;
      setState(() {
        _error = true;
        _loading = false;
      });
    }
  }

  Future<void> _select(String method) async {
    if (_selecting ||
        !_sameOwner ||
        !_drafts.enabled ||
        _options?.canChange != true ||
        !_options!.methods.any(
          (value) => value.code == method && value.available,
        )) {
      return;
    }
    setState(() {
      _selecting = true;
      _error = false;
    });
    try {
      final value = await ref
          .read(invoicePaymentOptionsServiceProvider)
          .select(widget.invoiceId, method);
      if (!mounted || !_sameOwner) return;
      Navigator.of(context).pop(value);
    } catch (_) {
      if (!mounted || !_sameOwner) return;
      // Re-read the authoritative lock after e.g. a receipt submitted elsewhere.
      await _load();
      if (!mounted || !_sameOwner) return;
      setState(() {
        _selecting = false;
        _error = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = _options;
    final sameOwner = identical(
      ref.watch(invoicePaymentMethodDraftsProvider),
      _drafts,
    );
    final canPay =
        sameOwner &&
        _drafts.enabled &&
        !_loading &&
        !_selecting &&
        options?.canChange == true &&
        _selectedMethod != null;
    final design = CargoDesign(context);
    final methods = [
      for (final code in ['bank_qr', 'alipay', 'usdt_trc20', 'manager'])
        ...?options?.methods.where((method) => method.code == code),
    ];
    return CargoPaymentSheet(
      title: tr(context, ru: 'Способ оплаты', zh: '付款方式'),
      footer: FilledButton(
        key: const ValueKey('invoice.payment.submit'),
        style: design.filled().copyWith(
          textStyle: WidgetStatePropertyAll(
            design.text(14, FontWeight.w800, lineHeight: 18),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? design.inset
                : design.accent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? design.secondary
                : design.onAccent,
          ),
        ),
        onPressed: canPay ? () => _select(_selectedMethod!) : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            if (canPay)
              CargoIcon('invoiceWallet', width: 18, color: design.onAccent),
            Flexible(
              child: Text(tr(context, ru: 'Оплатить', zh: '支付')),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (widget.invoiceNumber != null)
            Container(
              decoration: design.box(color: design.inset, radius: 15),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              constraints: const BoxConstraints(minHeight: 47),
              child: Row(
                spacing: 7,
                children: [
                  CargoIcon(
                    'invoiceReceipt',
                    width: 17,
                    color: design.secondary,
                  ),
                  Expanded(
                    child: Text(
                      widget.invoiceNumber!,
                      style: design.text(15, FontWeight.w800, lineHeight: 20),
                    ),
                  ),
                  if (widget.amountUsd case final amount?)
                    Flexible(
                      child: Text(
                        amount,
                        textAlign: TextAlign.end,
                        style: design.text(20, FontWeight.w800, lineHeight: 25),
                      ),
                    ),
                ],
              ),
            ),
          if (!sameOwner)
            Text(
              tr(
                context,
                ru: 'Выбранный клиент изменился. Откройте оплату заново.',
                zh: '当前客户已更改，请重新打开付款。',
              ),
              style: design.text(14, FontWeight.w600),
            )
          else if (_loading)
            const Center(child: AppParcelLoadingIndicator())
          else if (options != null && !options.canChange) ...[
            Text(
              tr(
                context,
                ru: options.lockedReason == 'invoice_not_payable'
                    ? 'Смена способа оплаты недоступна для этого счёта.'
                    : 'Смена способа оплаты сейчас недоступна. Пока чек на проверке, дождитесь решения сотрудника.',
                zh: options.lockedReason == 'invoice_not_payable'
                    ? '此账单无法更改付款方式。'
                    : '暂时无法更改付款方式。凭证审核期间，请等待工作人员处理。',
              ),
              style: design.text(14, FontWeight.w600),
            ),
            if (options.activeMethod != null)
              Text(
                invoicePaymentMethodLabel(
                  context,
                  options.activeMethod!,
                  action: false,
                ),
                style: design.text(15, FontWeight.w800),
              ),
          ] else if (options != null) ...[
            Container(
              decoration: design.box(color: design.inset, radius: 14),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Column(
                children: [
                  for (var i = 0; i < methods.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 8,
                        endIndent: 8,
                        color: design.border,
                      ),
                    _PaymentMethodRow(
                      method: methods[i],
                      selected: _selectedMethod == methods[i].code,
                      onTap:
                          methods[i].available && !_selecting && _drafts.enabled
                          ? () {
                              _drafts.select(widget.invoiceId, methods[i].code);
                              setState(() => _selectedMethod = methods[i].code);
                            }
                          : null,
                    ),
                  ],
                ],
              ),
            ),
            Text(
              tr(
                context,
                ru: 'Способ оплаты можно изменить до отправки чека.',
                zh: '提交凭证前可更改付款方式。',
              ),
              style: design.text(
                13,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 18,
              ),
            ),
          ],
          if (_selecting && sameOwner)
            const Center(child: AppParcelLoadingIndicator()),
          if (_error && sameOwner) ...[
            Text(
              tr(
                context,
                ru: 'Не удалось подготовить оплату. Обновите данные и повторите.',
                zh: '无法准备付款，请刷新后重试。',
              ),
              style: design.text(14, FontWeight.w700),
            ),
            OutlinedButton(
              style: design.outline(),
              onPressed: _selecting ? null : _load,
              child: Text(tr(context, ru: 'Обновить', zh: '刷新')),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentMethodRow extends StatelessWidget {
  const _PaymentMethodRow({
    required this.method,
    required this.selected,
    required this.onTap,
  });
  final InvoicePaymentMethodOption method;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final (title, details, icon) = switch (method.code) {
      'bank_qr' => (
        tr(context, ru: 'В рублях', zh: '卢布'),
        tr(context, ru: 'Банковский QR', zh: '银行二维码'),
        'invoiceQr',
      ),
      'alipay' => (
        tr(context, ru: 'В юанях', zh: '人民币'),
        'Alipay',
        'invoiceWallet',
      ),
      'usdt_trc20' => (
        tr(context, ru: 'В USDT', zh: 'USDT'),
        tr(context, ru: 'Сеть TRC20', zh: 'TRC20 网络'),
        'invoiceTransfer',
      ),
      _ => (
        tr(context, ru: 'Картой нероссийского банка', zh: '非俄罗斯银行卡'),
        tr(context, ru: 'В рублях', zh: '卢布'),
        'payment',
      ),
    };
    final hint = method.available
        ? details
        : switch (method.unavailableReason) {
            'payment_requisites_missing' => tr(
              context,
              ru: 'Реквизиты не настроены',
              zh: '未设置收款信息',
            ),
            'currency_rate_unavailable' => tr(
              context,
              ru: 'Нет актуального курса',
              zh: '暂无有效汇率',
            ),
            _ => tr(context, ru: 'Временно недоступно', zh: '暂不可用'),
          };
    return Semantics(
      key: ValueKey('invoice.payment.method.${method.code}'),
      selected: selected,
      enabled: onTap != null,
      child: Material(
        color: selected ? design.muted : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 58),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                spacing: 8,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: design.surface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: CargoIcon(icon, width: 19, color: design.ink),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 1,
                      children: [
                        Text(
                          title,
                          style: design.text(
                            16,
                            FontWeight.w800,
                            color: method.available
                                ? design.ink
                                : design.secondary,
                            lineHeight: 20,
                          ),
                        ),
                        Text(
                          hint,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                  CargoPaymentRadio(selected: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
