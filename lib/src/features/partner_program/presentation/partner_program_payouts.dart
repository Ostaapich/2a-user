part of 'partner_program_sections.dart';

class PartnerProgramHistory extends StatelessWidget {
  const PartnerProgramHistory({super.key, required this.payouts});

  final List<ClientPartnerPayout> payouts;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 13,
      children: [
        _SectionTitle(tr(context, ru: 'Начисления и выплаты', zh: '佣金与付款')),
        if (payouts.isEmpty)
          DecoratedBox(
            decoration: design.box(radius: 14),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: _ProgramMessage(
                icon: 'partnerProgramWallet',
                title: tr(context, ru: 'Выплат пока нет', zh: '暂无付款记录'),
                description: tr(
                  context,
                  ru: 'История появится после первого расчётного периода.',
                  zh: '首个结算周期结束后，此处将显示记录。',
                ),
              ),
            ),
          )
        else if (payouts.length == 1)
          Material(
            color: design.partnerInset,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: design.border),
            ),
            child: _PayoutRow(payout: payouts.single, compact: true),
          )
        else
          Material(
            color: design.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: BorderSide(color: design.border),
            ),
            child: Column(
              children: [
                for (final (index, payout) in payouts.indexed) ...[
                  if (index > 0)
                    Divider(color: design.border, height: 1, thickness: 1),
                  _PayoutRow(payout: payout),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _PayoutRow extends StatelessWidget {
  const _PayoutRow({required this.payout, this.compact = false});
  final ClientPartnerPayout payout;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final status = _PayoutStatus.of(payout.status);
    return InkWell(
      onTap: () => showBlurredModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useRootNavigator: true,
        backgroundColor: design.surface,
        barrierColor: const Color(0x54171611),
        backdropBlurSigma: 3,
        mobileBorderRadius: const BorderRadius.vertical(
          top: Radius.circular(29),
        ),
        builder: (_) => _PayoutSheet(payout: payout),
      ),
      child: compact
          ? _PayoutLine(payout: payout, status: status)
          : ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: Row(
                  spacing: 10,
                  children: [
                    PartnerGlyphBox(
                      icon: status.icon,
                      color: status.tone.foreground(design),
                      fill: status.tone.background(design),
                      dimension: 32,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            _payoutPeriod(context, payout),
                            style: design.partnerText(
                              15,
                              FontWeight.w800,
                              lineHeight: 19,
                            ),
                          ),
                          Text(
                            status.label(context),
                            style: design.partnerText(
                              12,
                              FontWeight.w700,
                              color: status.tone.foreground(design),
                              lineHeight: 17,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .28,
                      ),
                      child: Text(
                        _usd(context, _payoutAmount(payout)),
                        textAlign: TextAlign.end,
                        style: design.partnerText(
                          16,
                          FontWeight.w800,
                          lineHeight: 21,
                        ),
                      ),
                    ),
                    CargoIcon(
                      'partnerProgramNext',
                      width: 16,
                      height: 16,
                      color: design.ink,
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _PayoutLine extends StatelessWidget {
  const _PayoutLine({required this.payout, required this.status});

  final ClientPartnerPayout payout;
  final _PayoutStatus status;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final amount = _usd(context, _payoutAmount(payout));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                _payoutPeriod(context, payout),
                style: design.partnerText(
                  13,
                  FontWeight.w600,
                  lineHeight: 18,
                  color: design.partnerSecondary,
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .62),
              child: Text(
                '$amount · ${status.label(context).toLowerCase()}',
                textAlign: TextAlign.end,
                style: design.partnerText(14, FontWeight.w700, lineHeight: 19),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayoutSheet extends StatelessWidget {
  const _PayoutSheet({required this.payout});
  final ClientPartnerPayout payout;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final status = _PayoutStatus.of(payout.status);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        10,
        16,
        math.max(22, MediaQuery.paddingOf(context).bottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 13,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              SizedBox(
                height: 9,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    margin: const EdgeInsets.only(top: 1),
                    width: 42,
                    height: 5,
                    decoration: BoxDecoration(
                      color: design.border,
                      borderRadius: BorderRadius.circular(2.5),
                    ),
                  ),
                ),
              ),
              Text(
                tr(context, ru: 'Выплата за период', zh: '期间结算'),
                style: design.partnerText(24, FontWeight.w800, lineHeight: 29),
              ),
            ],
          ),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _PayoutTicket(payout: payout),
                  PartnerNotice(
                    icon: status.icon,
                    title: status.label(context),
                    description: status.description(context),
                    tone: status.tone,
                  ),
                ],
              ),
            ),
          ),
          PartnerAction(
            label: tr(context, ru: 'Понятно', zh: '我明白了'),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _PayoutTicket extends StatelessWidget {
  const _PayoutTicket({required this.payout});
  final ClientPartnerPayout payout;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final dates = DateFormat('dd.MM.yyyy');
    return Material(
      color: design.surface,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(1, 1, 1, 0),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
              child: ColoredBox(
                color: design.partnerInset,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            Text(
                              tr(context, ru: 'Сумма', zh: '金额'),
                              style: design.partnerText(
                                13,
                                FontWeight.w600,
                                color: design.partnerSecondary,
                                lineHeight: 17,
                              ),
                            ),
                            Text(
                              _usd(context, _payoutAmount(payout)),
                              style: design.partnerText(
                                32,
                                FontWeight.w800,
                                lineHeight: 37,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PartnerGlyphBox(
                        icon: 'partnerProgramWallet',
                        color: design.ink,
                        fill: design.surface,
                        dimension: 34,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          CargoPerforation(
            background: design.partnerBackground,
            height: 10,
            lineInset: 12,
            strokeWidth: 1,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Text(
                  _payoutPeriod(context, payout),
                  style: design.partnerText(
                    17,
                    FontWeight.w800,
                    lineHeight: 22,
                  ),
                ),
                Text(
                  '${dates.format(payout.periodFrom.toUtc())} — ${dates.format(_lastPayoutDay(payout))}',
                  style: design.partnerText(
                    13,
                    FontWeight.w600,
                    color: design.partnerSecondary,
                    lineHeight: 18,
                  ),
                ),
                if (payout.status == 'paid' && payout.paidAt != null) ...[
                  Divider(height: 1, color: design.border),
                  PartnerDatum(
                    tr(context, ru: 'Дата выплаты', zh: '付款日期'),
                    dates.format(payout.paidAt!.toLocal()),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _PayoutStatus {
  pending('partnerProgramTimer', PartnerTone.warning),
  paid('partnerProgramCheck', PartnerTone.success),
  cancelled('partnerProgramMinus', PartnerTone.danger),
  unknown('partnerProgramInfo', PartnerTone.info);

  const _PayoutStatus(this.icon, this.tone);
  final String icon;
  final PartnerTone tone;

  static _PayoutStatus of(String status) => switch (status) {
    'draft' => pending,
    'paid' => paid,
    'voided' => cancelled,
    _ => unknown,
  };

  String label(BuildContext context) => switch (this) {
    pending => tr(context, ru: 'Ожидает выплаты', zh: '待支付'),
    paid => tr(context, ru: 'Выплачено', zh: '已支付'),
    cancelled => tr(context, ru: 'Отменено', zh: '已取消'),
    unknown => tr(context, ru: 'Статус уточняется', zh: '状态待确认'),
  };

  String? description(BuildContext context) => switch (this) {
    pending => tr(
      context,
      ru: 'Сумма включена в доступную выплату.',
      zh: '该金额已计入可提现金额。',
    ),
    unknown => tr(
      context,
      ru: 'Обновите страницу, чтобы проверить статус ещё раз.',
      zh: '刷新页面以重新查看状态。',
    ),
    _ => null,
  };
}

double _payoutAmount(ClientPartnerPayout payout) => payout.status == 'paid'
    ? payout.paidAmountUsd ?? payout.payableAmountUsd
    : payout.payableAmountUsd;

// Settlement end is an exclusive UTC boundary in the API.
DateTime _lastPayoutDay(ClientPartnerPayout payout) =>
    payout.periodTo.toUtc().subtract(const Duration(microseconds: 1));

String _payoutPeriod(BuildContext context, ClientPartnerPayout payout) {
  final start = payout.periodFrom.toUtc();
  final end = _lastPayoutDay(payout);
  final lastOfMonth = DateTime.utc(start.year, start.month + 1, 0);
  final sameMonth = start.year == end.year && start.month == end.month;
  final material = MaterialLocalizations.of(context);
  if (sameMonth && start.day == 1 && end.day == lastOfMonth.day) {
    final label = material
        .formatMonthYear(start)
        .replaceFirst(RegExp(r'\sг\.$'), '');
    return label.isEmpty ? label : label[0].toUpperCase() + label.substring(1);
  }
  if (sameMonth && isZh(context)) {
    return start.day == end.day
        ? '${start.month}月${start.day}日'
        : '${start.month}月${start.day}–${end.day}日';
  }
  if (sameMonth && DateFormat.localeExists('ru')) {
    final last = DateFormat('d MMMM', 'ru').format(end);
    return start.day == end.day ? last : '${start.day}–$last';
  }
  final formatted = DateFormat('dd.MM.yyyy');
  return '${formatted.format(start)} — ${formatted.format(end)}';
}
