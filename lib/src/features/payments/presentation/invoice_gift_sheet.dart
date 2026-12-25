import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../invoices/presentation/cargo_invoice_design.dart';
import '../data/invoice_payment_gift.dart';
import '../data/invoice_payment_options.dart';
import 'invoice_gift_visuals.dart';

class InvoiceGiftSheet extends StatefulWidget {
  const InvoiceGiftSheet({
    super.key,
    this.paymentPaused = false,
    required this.invoiceNumber,
    required this.initialGift,
    required this.initialTotalUsd,
    required this.updateGift,
    required this.reload,
  });

  final bool paymentPaused;
  final String invoiceNumber;
  final InvoicePaymentGift initialGift;
  final double initialTotalUsd;
  final Future<({InvoicePaymentGift gift, double totalUsd})> Function(
    String action, {
    double? amountCny,
  })
  updateGift;
  final Future<InvoicePaymentOptions> Function() reload;

  static const radius = BorderRadius.vertical(top: Radius.circular(34));

  @override
  State<InvoiceGiftSheet> createState() => _InvoiceGiftSheetState();
}

class _InvoiceGiftSheetState extends State<InvoiceGiftSheet>
    with SingleTickerProviderStateMixin {
  late InvoicePaymentGift _gift = widget.initialGift;
  late List<InvoiceGiftOption> _wheelOptions = widget.initialGift.options;
  late double _total = widget.initialTotalUsd;
  late final _angle = AnimationController.unbounded(vsync: this);
  double? _landingAngle;
  final _insuranceAmount = TextEditingController();
  bool _busy = false;
  bool _failed = false;
  bool _terms = false;
  bool _invalidAmount = false;

  bool get _result => _gift.hasResult;

  void _finish() {
    if (ModalRoute.isCurrentOf(context) == false) return;
    Navigator.of(context).pop(!widget.paymentPaused);
  }

  @override
  void dispose() {
    _angle.dispose();
    _insuranceAmount.dispose();
    super.dispose();
  }

  static const _turn = 2 * math.pi;
  static const _lap = Duration(milliseconds: 400);

  Future<void> _startWheel() async {
    _landingAngle = null;
    _angle.value = 0;
    // The exit speed of the two-turn launch matches the cruising speed.
    try {
      await _angle
          .animateTo(
            2 * _turn,
            duration: const Duration(milliseconds: 1100),
            curve: const Cubic(.28, 0, .6, .45),
          )
          .orCancel;
      if (mounted) _angle.repeat(min: 2 * _turn, max: 3 * _turn, period: _lap);
    } on TickerCanceled {
      // The sheet closed or the draw could not be confirmed.
    }
  }

  Future<void> _landWheel(InvoicePaymentGift gift, Future<void>? launch) async {
    if (launch == null || !gift.hasResult) return;
    final options = gift.options.isEmpty ? _wheelOptions : gift.options;
    final index = options.indexWhere((option) => option.id == gift.prize?.id);
    if (index < 0) return;
    await launch;
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;

    final turns = _angle.value / _turn;
    final sector = index / options.length;
    final target = (turns + 3.6 + sector).ceil() - sector;
    // Constant deceleration covers the remaining distance at half cruise speed.
    final brakeMs = (2 * _lap.inMilliseconds * (target - turns)).round();
    final durationMs = brakeMs + 500;
    setState(() {
      _wheelOptions = options;
      _landingAngle = target * _turn;
    });
    await _angle
        .animateTo(
          target * _turn,
          duration: Duration(milliseconds: durationMs),
          curve: Interval(0, brakeMs / durationMs, curve: Curves.decelerate),
        )
        .orCancel;
  }

  Future<void> _submit(
    String action, {
    double? amountCny,
    bool proceed = false,
  }) async {
    if (_busy || ModalRoute.isCurrentOf(context) == false) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    final launch = action == 'draw' && !MediaQuery.disableAnimationsOf(context)
        ? _startWheel()
        : null;
    try {
      final next = await widget.updateGift(action, amountCny: amountCny);
      if (!mounted) return;
      await _landWheel(next.gift, launch);
      if (!mounted) return;
      setState(() {
        _gift = next.gift;
        _total = next.totalUsd;
      });
      if (proceed) _finish();
    } catch (_) {
      if (!mounted) return;
      try {
        final confirmed = await widget.reload();
        if (!mounted) return;
        final gift = confirmed.paymentGift;
        if (gift != null) await _landWheel(gift, launch);
        if (!mounted) return;
        setState(() {
          if (gift != null) _gift = gift;
          _total = confirmed.totalUsd ?? _total;
          _failed =
              gift?.hasDrawn != true ||
              (action != 'draw' && gift?.needsInsuranceAmount == true);
        });
      } catch (_) {
        if (mounted) setState(() => _failed = true);
      }
    } finally {
      if (mounted) {
        _angle.stop();
        setState(() => _busy = false);
      }
    }
  }

  void _continue() {
    if (!_gift.needsInsuranceAmount) {
      _finish();
      return;
    }
    final raw = _insuranceAmount.text.trim().replaceAll(',', '.');
    final amount = double.tryParse(raw);
    if (amount == null ||
        !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw) ||
        amount <= 0 ||
        amount > 10000000) {
      setState(() => _invalidAmount = true);
      return;
    }
    _submit('insurance', amountCny: amount, proceed: true);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(canPop: !_busy, child: _buildSheet(context));
  }

  Widget _buildSheet(BuildContext context) {
    final design = CargoDesign(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? const Color(0xff242333) : Colors.white;
    final inset = dark ? const Color(0xff302d41) : const Color(0xfff3f6fc);
    final border = dark ? const Color(0xff484359) : const Color(0xffd5dfed);
    final accent = dark ? const Color(0xffed925e) : const Color(0xffbe4925);
    final ink = dark ? const Color(0xfff7f4fe) : const Color(0xff151f33);
    final linkStyle = TextButton.styleFrom(
      foregroundColor: dark ? const Color(0xffd0cae5) : const Color(0xff445573),
      disabledForegroundColor: ink.withValues(alpha: .58),
      textStyle: design.text(15, FontWeight.w700),
    );
    final finishLabel = widget.paymentPaused
        ? tr(context, ru: 'Вернуться к счёту', zh: '返回账单')
        : tr(context, ru: 'Перейти к оплате', zh: '前往付款');
    final saveInsurance = widget.paymentPaused && _gift.needsInsuranceAmount;
    final heading = _terms
        ? tr(context, ru: 'Условия акции', zh: '活动规则')
        : _result
        ? tr(context, ru: 'Ваш подарок', zh: '您的礼物')
        : _failed
        ? tr(context, ru: 'Подарок недоступен', zh: '暂时无法领取礼物')
        : tr(context, ru: 'Карусель подарков', zh: '礼物转盘');
    final sheetHeight = _terms
        ? 640.0
        : (_failed && !_result)
        ? 511.0
        : _result && !_gift.needsInsuranceAmount
        ? 640.0
        : 786.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = math.min(constraints.maxHeight, sheetHeight);
        final compact = constraints.maxHeight < 700;
        final gap = height < 580
            ? 6.0
            : compact
            ? 8.0
            : 12.0;
        final prizeSize = compact
            ? 25.0
            : (constraints.maxWidth / 13).clamp(25.0, 36.0);
        return SizedBox(
          height: height,
          child: Material(
            color: background,
            borderRadius: InvoiceGiftSheet.radius,
            clipBehavior: Clip.antiAlias,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 9),
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            heading,
                            style: design.text(
                              compact ? 23 : 28,
                              FontWeight.w800,
                              lineHeight: compact ? 27 : 32,
                              color: ink,
                            ),
                          ),
                        ),
                        if (!_result && !_terms)
                          IconButton(
                            tooltip: tr(context, ru: 'Закрыть', zh: '关闭'),
                            icon: const Icon(Icons.close_rounded, size: 19),
                            style: IconButton.styleFrom(
                              backgroundColor: inset,
                              minimumSize: const Size(40, 40),
                            ),
                            onPressed: _busy
                                ? null
                                : widget.paymentPaused
                                ? _finish
                                : () => Navigator.of(context).pop(),
                          ),
                      ],
                    ),
                    Expanded(
                      child: CustomScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        slivers: [
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Padding(
                              padding: EdgeInsets.symmetric(vertical: gap),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: gap,
                                children: _terms
                                    ? _termsContent(
                                        context,
                                        design,
                                        inset,
                                        border,
                                      )
                                    : _result
                                    ? _resultContent(
                                        context,
                                        design,
                                        inset,
                                        border,
                                        accent,
                                        dark,
                                        compact,
                                        prizeSize,
                                      )
                                    : _carouselContent(
                                        context,
                                        design,
                                        inset,
                                        border,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const ValueKey('invoice.gift.primary'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                          backgroundColor: accent,
                          disabledBackgroundColor: inset,
                          disabledForegroundColor: ink,
                          foregroundColor: dark
                              ? const Color(0xff232030)
                              : Colors.white,
                          textStyle: design.text(16, FontWeight.w800),
                        ),
                        onPressed: _busy
                            ? null
                            : _terms
                            ? () => setState(() => _terms = false)
                            : _result
                            ? _continue
                            : () => _submit('draw'),
                        child: Text(
                          _busy && _result
                              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                              : _busy
                              ? tr(
                                  context,
                                  ru: 'Карусель крутится…',
                                  zh: '转盘正在旋转…',
                                )
                              : _terms
                              ? tr(context, ru: 'К карусели', zh: '返回转盘')
                              : saveInsurance
                              ? tr(context, ru: 'Сохранить сумму', zh: '保存金额')
                              : _result
                              ? finishLabel
                              : _failed
                              ? tr(context, ru: 'Проверить ещё раз', zh: '再次检查')
                              : tr(context, ru: 'Крутить карусель', zh: '转动转盘'),
                        ),
                      ),
                    ),
                    if (!_terms && (!_result || saveInsurance)) ...[
                      TextButton(
                        style: linkStyle,
                        onPressed: _busy ? null : _finish,
                        child: Text(finishLabel),
                      ),
                      if (!_failed && !_result)
                        TextButton(
                          style: linkStyle,
                          onPressed: _busy
                              ? null
                              : () => setState(() => _terms = true),
                          child: Text(
                            tr(context, ru: 'Условия акции', zh: '活动规则'),
                          ),
                        ),
                    ],
                    if (!widget.paymentPaused &&
                        _result &&
                        _gift.needsInsuranceAmount)
                      TextButton(
                        style: linkStyle,
                        onPressed: _busy
                            ? null
                            : () => _submit(
                                'continue_without_insurance',
                                proceed: true,
                              ),
                        child: Text(
                          tr(
                            context,
                            ru: 'Продолжить без страховки',
                            zh: '继续付款，暂不投保',
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tile(
    Color fill,
    Color border,
    Widget child, {
    bool compact = false,
  }) => Container(
    decoration: BoxDecoration(
      color: fill,
      border: Border.all(color: border),
      borderRadius: BorderRadius.circular(22),
    ),
    padding: EdgeInsets.symmetric(horizontal: 13, vertical: compact ? 6 : 10),
    child: child,
  );

  Widget _invoice(
    CargoDesign design,
    Color fill,
    Color border, {
    bool compact = false,
  }) => _tile(
    fill,
    border,
    Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            widget.invoiceNumber,
            style: design.text(15, FontWeight.w800),
          ),
        ),
        Text(
          cargoInvoiceUsdAmount(_total),
          style: design.text(16, FontWeight.w800),
        ),
      ],
    ),
    compact: compact,
  );

  List<Widget> _carouselContent(
    BuildContext context,
    CargoDesign design,
    Color fill,
    Color border,
  ) => [
    Text(
      _failed && widget.paymentPaused
          ? tr(
              context,
              ru: 'Не удалось подтвердить результат. Проверьте ещё раз или вернитесь к счёту.',
              zh: '未能确认抽奖结果。请再次检查或返回账单。',
            )
          : _failed
          ? tr(
              context,
              ru: 'Проверьте результат или перейдите к оплате.',
              zh: '请检查抽奖结果，或继续付款。',
            )
          : widget.paymentPaused
          ? tr(
              context,
              ru: 'Сейчас можно получить подарок и оплатить счёт позже.',
              zh: '现在可以抽奖，稍后再支付账单。',
            )
          : tr(
              context,
              ru: 'Один бесплатный ход для этого счёта.',
              zh: '此账单可免费抽奖一次。',
            ),
      style: design.text(14, FontWeight.w600, color: design.secondary),
    ),
    _invoice(design, fill, border),
    if (_failed)
      _tile(
        fill,
        border,
        Column(
          children: [
            Text(
              widget.paymentPaused
                  ? tr(context, ru: 'Оплата временно недоступна', zh: '暂时无法付款')
                  : tr(context, ru: 'Счёт доступен для оплаты', zh: '账单仍可支付'),
              style: design.text(16, FontWeight.w800),
            ),
            Text(
              tr(
                context,
                ru: 'Выпавший подарок сохранится.',
                zh: '抽中的礼物会为您保留。',
              ),
              style: design.text(14, FontWeight.w500),
            ),
          ],
        ),
      )
    else ...[
      _artwork(
        minimumHeight: 210,
        child: InvoiceGiftWheel(
          options: _wheelOptions,
          angle: _angle,
          landingAngle: _landingAngle,
        ),
      ),
      Text(
        _busy
            ? tr(context, ru: 'Карусель остановится сама.', zh: '转盘会自动停止。')
            : tr(
                context,
                ru: 'После вращения покажем ваш подарок.',
                zh: '转盘停止后将显示您的礼物。',
              ),
        textAlign: TextAlign.center,
        style: design.text(13, FontWeight.w600, color: design.secondary),
      ),
    ],
  ];

  // SliverFillRemaining uses the minimum for its scroll extent. Flex gives
  // the artwork whatever is left after the actual text and controls fit.
  Widget _artwork({required double minimumHeight, required Widget child}) {
    return Expanded(
      child: SizedBox(
        height: minimumHeight,
        child: Center(child: child),
      ),
    );
  }

  List<Widget> _resultContent(
    BuildContext context,
    CargoDesign design,
    Color fill,
    Color border,
    Color accent,
    bool dark,
    bool compact,
    double prizeSize,
  ) {
    final prize = _gift.prize!;
    final coverage = invoiceGiftQuantity(context, prize);
    final note = switch (prize.kind) {
      InvoiceGiftKind.bonusKg => tr(
        context,
        ru: 'Начислим бонус после подтверждения оплаты счёта.',
        zh: '确认账单付款后发放奖励。',
      ),
      InvoiceGiftKind.discount => tr(
        context,
        ru: 'Скидка уже учтена в сумме к оплате.',
        zh: '应付金额已包含此折扣。',
      ),
      InvoiceGiftKind.insurance => tr(
        context,
        ru: 'Агент оплатит страховку после подтверждения оплаты счёта.',
        zh: '付款确认后，由代理商承担该账单的保险费。',
      ),
    };
    return [
      _artwork(
        minimumHeight: 48,
        child: AspectRatio(
          aspectRatio: 358 / 221,
          child: TweenAnimationBuilder<double>(
            tween: Tween(
              begin:
                  _landingAngle == null ||
                      MediaQuery.disableAnimationsOf(context)
                  ? 1.0
                  : .85,
              end: 1,
            ),
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutBack,
            builder: (_, scale, image) =>
                Transform.scale(scale: scale, child: image),
            child: Image.asset(
              '$giftAssetRoot${dark ? 'gift_dark.png' : 'gift_light.png'}',
              fit: BoxFit.contain,
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
      Text(
        invoiceGiftTitle(context, prize),
        textAlign: TextAlign.center,
        style: design.text(
          prizeSize,
          FontWeight.w800,
          lineHeight: prizeSize * 7 / 6,
        ),
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 12),
        child: Text(
          widget.paymentPaused
              ? '$note ${tr(context, ru: 'Оплатить счёт можно будет позже.', zh: '请稍后再支付账单。')}'
              : note,
          textAlign: TextAlign.center,
          style: design.text(
            compact ? 14 : 16,
            FontWeight.w600,
            color: design.secondary,
            lineHeight: compact ? 17 : 20,
          ),
        ),
      ),
      _invoice(design, fill, border, compact: compact),
      _tile(
        dark ? const Color(0xff30473c) : const Color(0xffe8f5ee),
        Colors.transparent,
        Row(
          spacing: 8,
          children: [
            Icon(
              Icons.check_rounded,
              size: 17,
              color: dark ? const Color(0xffc9e7d3) : const Color(0xff1c5849),
            ),
            Expanded(
              child: Text(
                tr(context, ru: 'Подарок закреплён за счётом', zh: '礼物已绑定到账单'),
                style: design.text(
                  14,
                  FontWeight.w800,
                  color: dark
                      ? const Color(0xffc9e7d3)
                      : const Color(0xff1c5849),
                ),
              ),
            ),
          ],
        ),
        compact: compact,
      ),
      if (_gift.needsInsuranceAmount)
        CargoDeclaredValueField(
          label: tr(context, ru: 'Объявленная стоимость, ¥', zh: '申报货值，¥'),
          hint: tr(context, ru: '0,00', zh: '0.00'),
          helper: tr(
            context,
            ru: 'Покрытие до $coverage ¥',
            en: 'Coating up to $coverage ¥',
            be: 'Пакрыццё да $coverage ¥',
            zh: '最高承保 $coverage 元',
          ),
          fillColor: fill,
          borderColor: border,
          focusColor: accent,
          controller: _insuranceAmount,
          enabled: !_busy,
          onChanged: (_) {
            if (_invalidAmount || _failed) {
              setState(() {
                _invalidAmount = false;
                _failed = false;
              });
            }
          },
          error: _invalidAmount
              ? tr(context, ru: 'Укажите сумму больше нуля', zh: '请输入大于零的金额')
              : _failed
              ? tr(
                  context,
                  ru: 'Сумму не удалось сохранить. Проверьте и повторите.',
                  zh: '无法保存金额，请检查后重试。',
                )
              : null,
        ),
      if (_gift.insuranceAmountCny case final amount?)
        Text(
          tr(
            context,
            ru: 'Страховая сумма ¥$amount',
            en: 'Insurance amount ¥$amount',
            be: 'Страхавая сума ¥$amount',
            zh: '保险金额 ¥$amount',
          ),
          style: design.text(14, FontWeight.w600),
        ),
    ];
  }

  List<Widget> _termsContent(
    BuildContext context,
    CargoDesign design,
    Color fill,
    Color border,
  ) {
    final rows = [
      (
        tr(context, ru: 'Участие', zh: '参与方式'),
        tr(
          context,
          ru: 'Один бесплатный ход на счёт. Подарок закрепляется после розыгрыша.',
          zh: '每张账单可免费抽奖一次，抽中的礼物会绑定到账单。',
        ),
      ),
      (
        tr(context, ru: 'Подарки', zh: '礼物'),
        _gift.options
            .map((option) => invoiceGiftTitle(context, option))
            .join(' · '),
      ),
      (
        tr(context, ru: 'Применение', zh: '生效时间'),
        tr(
          context,
          ru: 'Подарок действует после подтверждения полной оплаты. Бонусные кг можно использовать в следующих счетах.',
          zh: '确认全额付款后礼物生效。奖励公斤数可用于后续账单。',
        ),
      ),
      (
        tr(context, ru: 'Оплата', zh: '付款'),
        widget.paymentPaused
            ? tr(
                context,
                ru: 'Оплата временно недоступна. Подарок сохранится до оплаты счёта.',
                zh: '暂时无法付款。礼物会为您保留至账单支付时。',
              )
            : tr(
                context,
                ru: 'Можно сразу перейти к выбору способа оплаты.',
                zh: '也可以直接选择付款方式。',
              ),
      ),
    ];
    return [
      for (final (title, description) in rows)
        _tile(
          fill,
          border,
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(title, style: design.text(16, FontWeight.w800)),
              Text(
                description,
                style: design.text(
                  14,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              ),
            ],
          ),
        ),
    ];
  }
}
