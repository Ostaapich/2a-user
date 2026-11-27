import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../training/presentation/training_target.dart';
import '../data/client_partner_program_provider.dart';
import 'partner_program_ui.dart';

part 'partner_program_payouts.dart';

String _decimal(
  BuildContext context,
  double value, {
  required int minDigits,
  required int maxDigits,
}) {
  final format = NumberFormat.decimalPattern(isZh(context) ? 'zh' : 'ru')
    ..minimumFractionDigits = minDigits
    ..maximumFractionDigits = maxDigits;
  return format.format(value);
}

String _usd(BuildContext context, double value, {int precision = 2}) =>
    '\$${_decimal(context, value, minDigits: 2, maxDigits: precision)}';

String _kg(BuildContext context, double value) {
  final weight = _decimal(
    context,
    value,
    minDigits: value == 0 ? 0 : 1,
    maxDigits: 3,
  );
  return '$weight ${tr(context, ru: 'кг', zh: '公斤')}';
}

class PartnerProgramSummary extends StatelessWidget {
  const PartnerProgramSummary({
    super.key,
    required this.payableUsd,
    required this.inviteUrl,
    required this.inviteKey,
    required this.balanceKey,
    this.showUnavailableInvite = false,
    required this.onCopy,
    required this.onShare,
    required this.onContact,
  });

  final double payableUsd;
  final String? inviteUrl;
  final Key inviteKey;
  final Key balanceKey;
  final bool showUnavailableInvite;
  final ValueChanged<String> onCopy;
  final void Function(String url, Rect? origin) onShare;
  final VoidCallback onContact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final url = inviteUrl;
    return Material(
      color: design.surface,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            key: balanceKey,
            padding: const EdgeInsets.fromLTRB(13, 12, 13, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  tr(context, ru: 'Доступно к выплате', zh: '可提现金额'),
                  style: design.partnerText(
                    13,
                    FontWeight.w700,
                    color: design.partnerSecondary,
                    lineHeight: 18,
                  ),
                ),
                Text(
                  _usd(context, payableUsd),
                  style: design.partnerText(
                    32,
                    FontWeight.w800,
                    lineHeight: 37,
                  ),
                ),
              ],
            ),
          ),
          CargoPerforation(
            background: design.partnerBackground,
            height: 10,
            lineInset: 12,
            strokeWidth: 1,
          ),
          KeyedSubtree(
            key: inviteKey,
            child: url == null
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
                    child: TrainingTarget(
                      id: 'partner.invite',
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: onContact,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: _ProgramMessage(
                              icon: 'partnerProgramLink',
                              title: showUnavailableInvite
                                  ? tr(
                                      context,
                                      ru: 'Ссылка приглашения недоступна',
                                      zh: '邀请链接不可用',
                                    )
                                  : tr(
                                      context,
                                      ru: 'Ссылка пока не сформирована',
                                      zh: '邀请链接尚未生成',
                                    ),
                              description: showUnavailableInvite
                                  ? tr(
                                      context,
                                      ru: 'Напишите менеджеру, чтобы получить ссылку.',
                                      zh: '请联系经理获取邀请链接。',
                                    )
                                  : tr(
                                      context,
                                      ru: 'Для подключения напишите менеджеру.',
                                      zh: '请联系经理开通。',
                                    ),
                              gap: 8,
                              textGap: 1,
                              trailing: CargoIcon(
                                'partnerProgramNext',
                                width: 16,
                                height: 16,
                                color: design.partnerSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : _InviteLink(url: url, onCopy: onCopy, onShare: onShare),
          ),
        ],
      ),
    );
  }
}

class _InviteLink extends StatelessWidget {
  const _InviteLink({
    required this.url,
    required this.onCopy,
    required this.onShare,
  });

  final String url;
  final ValueChanged<String> onCopy;
  final void Function(String url, Rect? origin) onShare;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = url.replaceFirst(
      RegExp(r'^https?://', caseSensitive: false),
      '',
    );
    final style = design
        .outline(radius: 12, height: 48)
        .copyWith(
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          ),
          textStyle: WidgetStatePropertyAll(
            design.partnerText(14, FontWeight.w800, lineHeight: 18),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, ru: 'Ссылка приглашения', zh: '邀请链接'),
            style: design.partnerText(
              13,
              FontWeight.w700,
              color: design.partnerSecondary,
              lineHeight: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: design.partnerText(14, FontWeight.w800, lineHeight: 19),
          ),
          const SizedBox(height: 6),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: TrainingTarget(
                  id: 'partner.invite',
                  child: OutlinedButton(
                    style: style,
                    onPressed: () => onCopy(url),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 7,
                      children: [
                        CargoIcon(
                          'partnerProgramCopy',
                          width: 18,
                          height: 18,
                          color: design.ink,
                        ),
                        Flexible(
                          child: Text(
                            tr(context, ru: 'Скопировать', zh: '复制'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Builder(
                  builder: (context) => OutlinedButton(
                    style: style,
                    onPressed: () {
                      final box = context.findRenderObject();
                      final origin = box is RenderBox && box.hasSize
                          ? box.localToGlobal(Offset.zero) & box.size
                          : null;
                      onShare(url, origin);
                    },
                    child: Text(
                      tr(context, ru: 'Поделиться', zh: '分享'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PartnerProgramResults extends StatelessWidget {
  const PartnerProgramResults({super.key, required this.data});

  final ClientPartnerProgramData? data;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final rate = data?.rateUsdPerKg;
    final prefix = data?.prefix?.trim();
    final metrics = [
      (tr(context, ru: 'Клиенты', zh: '客户'), '${data?.registeredCount ?? 0}'),
      (
        tr(context, ru: 'К отправке', zh: '待发货'),
        _kg(context, data?.awaitingWeightKg ?? 0),
      ),
      (
        tr(context, ru: 'Оплачено', zh: '已付款重量'),
        _kg(context, data?.paidWeightKg ?? 0),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 13,
      children: [
        _SectionTitle(tr(context, ru: 'Результаты программы', zh: '计划数据')),
        DecoratedBox(
          decoration: design.box(color: design.partnerMuted, radius: 13),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              spacing: 10,
              children: [
                for (final (index, metric) in metrics.indexed) ...[
                  if (index != 0)
                    Container(width: 1, height: 30, color: design.border),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 1,
                      children: [
                        Text(
                          metric.$1,
                          style: design.partnerText(
                            12,
                            FontWeight.w700,
                            color: design.partnerSecondary,
                            lineHeight: 17,
                          ),
                        ),
                        Text(
                          metric.$2,
                          style: design.partnerText(
                            17,
                            FontWeight.w800,
                            lineHeight: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        _ProgramRows(
          rows: [
            (
              tr(context, ru: 'Партнёрский префикс', zh: '合作伙伴前缀'),
              prefix == null || prefix.isEmpty
                  ? tr(context, ru: 'Не назначен', zh: '未分配')
                  : prefix,
            ),
            (
              tr(context, ru: 'Ставка', zh: '费率'),
              rate == null
                  ? tr(context, ru: 'Уточните у менеджера', zh: '请向经理确认')
                  : '${_usd(context, rate, precision: 4)} / ${tr(context, ru: 'кг', zh: '公斤')}',
            ),
            (
              tr(context, ru: 'Выплачено', zh: '已支付'),
              _usd(context, data?.paidUsd ?? 0),
            ),
          ],
        ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);
  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: CargoDesign(
      context,
    ).partnerText(17, FontWeight.w800, lineHeight: 22),
  );
}

class _ProgramRows extends StatelessWidget {
  const _ProgramRows({required this.rows});
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: design.box(color: design.partnerInset, radius: 12),
      child: Column(
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index != 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 11,
                endIndent: 11,
                color: design.border,
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: design.partnerText(
                          13,
                          FontWeight.w600,
                          color: design.partnerSecondary,
                          lineHeight: 18,
                        ),
                      ),
                    ),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * .64,
                      ),
                      child: Text(
                        row.$2,
                        textAlign: TextAlign.end,
                        style: design.partnerText(
                          14,
                          FontWeight.w700,
                          lineHeight: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProgramMessage extends StatelessWidget {
  const _ProgramMessage({
    required this.icon,
    required this.title,
    required this.description,
    this.gap = 9,
    this.textGap = 3,
    this.trailing,
  });

  final String icon;
  final String title;
  final String description;
  final double gap;
  final double textGap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      crossAxisAlignment: trailing == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      spacing: gap,
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: design.partnerInset,
            borderRadius: BorderRadius.circular(8),
          ),
          child: CargoIcon(icon, width: 20, height: 20, color: design.ink),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: textGap,
            children: [
              Text(
                title,
                style: design.partnerText(15, FontWeight.w800, lineHeight: 20),
              ),
              Text(
                description,
                style: design.partnerText(
                  13,
                  FontWeight.w600,
                  color: design.partnerSecondary,
                  lineHeight: 18,
                ),
              ),
            ],
          ),
        ),
        if (trailing case final icon?) icon,
      ],
    );
  }
}
