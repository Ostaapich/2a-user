import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import 'cargo_payment_sheet.dart';
import 'invoice_gift_visuals.dart';
import '../../invoices/presentation/cargo_invoice_design.dart';
import '../../post/presentation/post_design.dart';
import '../../post/presentation/post_widgets.dart';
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
  'wechat' => tr(
    context,
    ru: action ? 'Оплатить в юанях · WeChat' : 'Юани · WeChat',
    zh: action ? '用人民币 · 微信支付' : '人民币 · 微信支付',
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
    this.postDelivery = false,
  });
  final String invoiceId;
  final String? invoiceNumber;
  final String? amountUsd;
  final bool postDelivery;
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
    final amount = options?.totalUsd == null
        ? widget.amountUsd
        : cargoInvoiceUsdAmount(options!.totalUsd!);
    final methods = [
      for (final code in [
        'bank_qr',
        'alipay',
        'wechat',
        'usdt_trc20',
        'manager',
      ])
        ...?options?.methods.where((method) => method.code == code),
    ];
    final post = widget.postDelivery ? PostDesign(context) : null;
    final rows = [
      for (final method in methods)
        PaymentMethodRow(
          method: method,
          postDelivery: widget.postDelivery,
          selected: _selectedMethod == method.code,
          onTap: method.available && !_selecting && _drafts.enabled
              ? () {
                  _drafts.select(widget.invoiceId, method.code);
                  setState(() => _selectedMethod = method.code);
                }
              : null,
        ),
    ];
    final VoidCallback? submit = canPay
        ? () => _select(_selectedMethod!)
        : null;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: post == null ? 12 : 15,
      children: [
        if (post == null && widget.invoiceNumber != null)
          Container(
            decoration: design.box(color: design.inset, radius: 15),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            constraints: const BoxConstraints(minHeight: 47),
            child: Row(
              spacing: 7,
              children: [
                CargoIcon('invoiceReceipt', width: 17, color: design.secondary),
                Expanded(
                  child: Text(
                    widget.invoiceNumber!,
                    style: design.text(15, FontWeight.w800, lineHeight: 20),
                  ),
                ),
                if (amount != null)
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
        if (options?.paymentGift case final gift?
            when gift.hasResult || gift.applied)
          InvoiceGiftNotice(gift: gift),
        if (!sameOwner)
          Text(
            tr(
              context,
              ru: 'Выбранный клиент изменился. Откройте оплату заново.',
              zh: '当前客户已更改，请重新打开付款。',
            ),
            style:
                post?.text(14, FontWeight.w600) ??
                design.text(14, FontWeight.w600),
          )
        else if (_loading)
          AppSkeleton(kind: SkeletonKind.row, post: post != null)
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
            style:
                post?.text(14, FontWeight.w600) ??
                design.text(14, FontWeight.w600),
          ),
          if (options.activeMethod != null)
            Text(
              invoicePaymentMethodLabel(
                context,
                options.activeMethod!,
                action: false,
              ),
              style:
                  post?.text(15, FontWeight.w800) ??
                  design.text(15, FontWeight.w800),
            ),
        ] else if (options != null) ...[
          if (post != null)
            Column(spacing: post.wide ? 9 : 8, children: rows)
          else
            Container(
              decoration: design.box(color: design.inset, radius: 14),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 8,
                        endIndent: 8,
                        color: design.border,
                      ),
                    rows[i],
                  ],
                ],
              ),
            ),
          if (post?.wide != true)
            Text(
              tr(
                context,
                ru: 'Способ оплаты можно изменить до отправки чека.',
                zh: '提交凭证前可更改付款方式。',
              ),
              style:
                  post?.text(
                    13,
                    FontWeight.w700,
                    color: post.secondary,
                    height: 15 / 13,
                  ) ??
                  design.text(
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
            style:
                post?.text(14, FontWeight.w700, color: post.warning) ??
                design.text(14, FontWeight.w700),
          ),
          OutlinedButton(
            style: post == null ? design.outline() : null,
            onPressed: _selecting ? null : _load,
            child: Text(tr(context, ru: 'Обновить', zh: '刷新')),
          ),
        ],
      ],
    );
    if (post != null) {
      return _PostPaymentPage(
        number: widget.invoiceNumber,
        amount: amount,
        method: sameOwner && options?.canChange == true
            ? _selectedMethod
            : null,
        submit: submit,
        child: content,
      );
    }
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
        onPressed: submit,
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
      child: content,
    );
  }
}

class _PostPaymentPage extends StatelessWidget {
  const _PostPaymentPage({
    required this.number,
    required this.amount,
    required this.method,
    required this.submit,
    required this.child,
  });

  final String? number, amount, method;
  final VoidCallback? submit;
  final Widget child;

  Widget _wide(BuildContext context, PostDesign d) {
    final heading = d.text(18, FontWeight.w800, height: 21 / 18);
    final methods = PostCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 29),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(context, ru: 'Способы оплаты', zh: '付款方式'),
            style: heading,
          ),
          const SizedBox(height: 15),
          child,
        ],
      ),
    );
    final summary = PostCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 19),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(context, ru: 'К оплате', zh: '应付金额'),
            style: heading,
          ),
          if (amount != null) ...[
            const SizedBox(height: 11),
            Text(amount!, style: d.text(34, FontWeight.w800, height: 40 / 34)),
          ],
          if (method != null) ...[
            const SizedBox(height: 8),
            Text(
              method == 'bank_qr'
                  ? tr(context, ru: 'Банковский QR', zh: '银行二维码')
                  : invoicePaymentMethodLabel(context, method!, action: false),
              style: d.text(
                14,
                FontWeight.w500,
                height: 17 / 14,
                color: d.secondary,
              ),
            ),
          ],
          const SizedBox(height: 25),
          PostWideButton(
            method == 'manager'
                ? tr(context, ru: 'Оплатить', zh: '支付')
                : tr(context, ru: 'Показать QR-код', zh: '显示二维码'),
            key: const ValueKey('invoice.payment.submit'),
            onPressed: submit,
          ),
        ],
      ),
    );
    return PostPage(
      tab: PostTab.shipments,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PostWideTitle(
              tr(context, ru: 'Способ оплаты', zh: '付款方式'),
              onBack: () => Navigator.of(context).maybePop(),
              subtitle: number == null
                  ? null
                  : tr(
                      context,
                      ru: 'Счёт № $number',
                      en: 'Invoice № $number',
                      be: 'Рахунак № $number',
                      zh: '账单号 $number',
                    ),
            ),
            const SizedBox(height: 14),
            if (d.desktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 20,
                children: [
                  Expanded(flex: 693, child: methods),
                  Expanded(flex: 443, child: summary),
                ],
              )
            else ...[
              methods,
              const SizedBox(height: 16),
              summary,
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    if (d.wide) return _wide(context, d);
    final bottom = (39.0 - MediaQuery.paddingOf(context).bottom).clamp(
      8.0,
      39.0,
    );
    return PostPage(
      tab: PostTab.shipments,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PostSectionTitle(
                    tr(context, ru: 'Способ оплаты', zh: '付款方式'),
                    onBack: () => Navigator.of(context).maybePop(),
                    subtitle: number == null
                        ? null
                        : tr(
                            context,
                            ru: 'Счёт № $number',
                            en: 'Invoice № $number',
                            be: 'Рахунак № $number',
                            zh: '账单号 $number',
                          ),
                  ),
                  if (amount != null) ...[
                    const SizedBox(height: 17),
                    Container(
                      decoration: d.card(color: d.inset, shadow: false),
                      padding: const EdgeInsets.fromLTRB(13, 10, 13, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          Text(
                            tr(context, ru: 'Сумма счёта', zh: '账单金额'),
                            style: d.text(
                              13,
                              FontWeight.w700,
                              color: d.secondary,
                              height: 15 / 13,
                            ),
                          ),
                          Text(
                            amount!,
                            style: d.text(29, FontWeight.w800, height: 35 / 29),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  child,
                ],
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, bottom),
            child: FilledButton(
              key: const ValueKey('invoice.payment.submit'),
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
                ),
              ),
              onPressed: submit,
              child: Text(tr(context, ru: 'Оплатить', zh: '支付')),
            ),
          ),
        ],
      ),
    );
  }
}

class PaymentMethodRow extends StatelessWidget {
  const PaymentMethodRow({
    super.key,
    required this.method,
    required this.selected,
    required this.postDelivery,
    required this.onTap,
  });
  final InvoicePaymentMethodOption method;
  final bool selected, postDelivery;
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
        method.available
            ? tr(context, ru: 'В юанях', zh: '人民币')
            : tr(context, ru: 'Юани · Alipay', zh: '人民币 · 支付宝'),
        tr(context, ru: 'Alipay', zh: '支付宝'),
        'invoiceWallet',
      ),
      'wechat' => (
        method.available
            ? tr(context, ru: 'В юанях', zh: '人民币')
            : tr(context, ru: 'Юани · WeChat', zh: '人民币 · 微信支付'),
        tr(context, ru: 'WeChat', zh: '微信支付'),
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
      child: postDelivery
          ? _postRow(context, title, hint)
          : Material(
              color: selected ? design.muted : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 58),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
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

  Widget _postRow(BuildContext context, String title, String hint) {
    final d = PostDesign(context);
    final borderColor = selected ? d.accent : d.border;
    final radius = BorderRadius.circular(d.wide ? d.controlRadius : d.radius);
    return Material(
      color: selected ? d.inset : d.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: d.wide
              ? const EdgeInsets.fromLTRB(11, 12, 14, 17)
              : const EdgeInsets.fromLTRB(12, 10, 13, 12),
          child: Row(
            spacing: d.wide ? 10 : 12,
            children: [
              if (d.wide)
                Container(
                  width: 30,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: d.inset,
                    borderRadius: BorderRadius.circular(d.bubble ? 12 : 6),
                  ),
                  child: PostIcon('card', size: 18, color: d.accent),
                )
              else
                PostIcon(
                  'card',
                  size: 22,
                  color: selected ? d.accent : d.secondary,
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: d.wide ? 4 : 6,
                  children: [
                    Text(
                      title,
                      style: d.text(
                        14,
                        d.wide ? FontWeight.w800 : FontWeight.w700,
                        color: method.available ? d.ink : d.secondary,
                        height: 17 / 14,
                      ),
                    ),
                    Text(
                      hint,
                      style: d.text(
                        12,
                        d.wide ? FontWeight.w500 : FontWeight.w700,
                        color: d.secondary,
                        height: d.wide ? 15 / 12 : 14 / 12,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 16,
                height: 16,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor),
                ),
                child: selected
                    ? DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: d.accent,
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
