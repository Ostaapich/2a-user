import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../partner_program/presentation/partner_program_ui.dart';
import '../../referral/presentation/referral_panels.dart';

String invoiceBonusNumber(BuildContext context, double value) =>
    NumberFormat('0.00', AppCopy.languageOf(context)).format(value);

String invoiceBonusKg(BuildContext context, double value) {
  final number = NumberFormat(
    '0.00',
    AppCopy.languageOf(context),
  ).format(value);
  return tr(
    context,
    ru: '$number кг',
    be: '$number кг',
    en: '$number kg',
    zh: '$number 公斤',
  );
}

String _bonusUsd(BuildContext context, double value) =>
    '\$${NumberFormat('0.00', AppCopy.languageOf(context)).format(value)}';

class InvoiceBonusPanel extends StatelessWidget {
  const InvoiceBonusPanel({
    super.key,
    required this.controller,
    required this.balance,
    required this.limit,
    required this.entered,
    required this.applied,
    required this.discount,
    required this.busy,
    required this.onChanged,
    required this.onApply,
  });

  final TextEditingController controller;
  final double balance;
  final double limit;
  final double entered;
  final double applied;
  final double? discount;
  final bool busy;
  final VoidCallback onChanged;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = tr(context, ru: 'Сколько списать, кг', zh: '抵扣金额（公斤）');
    final invalid = entered > limit;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: BorderSide(color: color),
    );
    return _BonusCard(
      children: [
        if (applied > 0) ...[
          PartnerDatum(
            tr(context, ru: 'Списано', zh: '已抵扣'),
            invoiceBonusKg(context, applied),
          ),
          if (discount != null) ...[
            Divider(height: 1, color: design.border),
            PartnerDatum(
              tr(context, ru: 'Скидка', zh: '折扣'),
              _bonusUsd(context, discount!),
            ),
          ],
          Divider(height: 1, color: design.border),
          PartnerDatum(
            tr(context, ru: 'Остаток бонусов', zh: '剩余奖励'),
            invoiceBonusKg(context, balance),
          ),
        ] else ...[
          PartnerDatum(
            tr(context, ru: 'Баланс', zh: '余额'),
            invoiceBonusKg(context, balance),
          ),
          Divider(height: 1, color: design.border),
          PartnerDatum(
            tr(context, ru: 'Можно списать по счёту', zh: '本账单可抵扣'),
            invoiceBonusKg(context, limit),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text(
                label,
                style: design.referralText(13, FontWeight.w700, lineHeight: 17),
              ),
              Semantics(
                label: label,
                child: TextField(
                  controller: controller,
                  readOnly: busy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    TextInputFormatter.withFunction(
                      (previous, next) =>
                          RegExp(r'^\d*[.,]?\d{0,2}$').hasMatch(next.text)
                          ? next
                          : previous,
                    ),
                  ],
                  onChanged: (_) => onChanged(),
                  style: design.referralText(
                    15,
                    FontWeight.w700,
                    lineHeight: 20,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: design.surface,
                    hintText: tr(context, ru: '0,00', zh: '0.00'),
                    hintStyle: design.referralText(
                      15,
                      FontWeight.w600,
                      color: design.referralSecondary,
                      lineHeight: 20,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 14,
                    ),
                    border: border(design.border),
                    enabledBorder: border(
                      invalid ? design.statusInk('returned') : design.border,
                    ),
                    focusedBorder: border(
                      invalid ? design.statusInk('returned') : design.accent,
                    ),
                  ),
                ),
              ),
              if (invalid)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    tr(
                      context,
                      ru: 'По этому счёту можно списать не больше ${invoiceBonusKg(context, limit)}.',
                      en: 'You can write off no more than ${invoiceBonusKg(context, limit)} for this invoice.',
                      be: 'Па гэтым рахунку можна спісаць не больш за ${invoiceBonusKg(context, limit)}.',
                      zh: '本账单最多可抵扣 ${invoiceBonusKg(context, limit)}。',
                    ),
                    style: design.referralText(
                      13,
                      FontWeight.w600,
                      color: design.statusInk('returned'),
                      lineHeight: 17,
                    ),
                  ),
                ),
            ],
          ),
          if (!invalid && entered > 0 && discount != null)
            ReferralNotice(
              success: true,
              title: tr(
                context,
                ru: 'Предварительная скидка ${_bonusUsd(context, discount!)}',
                en: 'Preliminary adjustment ${_bonusUsd(context, discount!)}',
                be: 'Папярэдняя зніжка ${_bonusUsd(context, discount!)}',
                zh: '预计折扣 ${_bonusUsd(context, discount!)}',
              ),
            ),
          ReferralAction(
            primary: true,
            busy: busy,
            onPressed: invalid || entered <= 0 || busy ? null : onApply,
            label: busy
                ? tr(context, ru: 'Применяем…', zh: '正在抵扣…')
                : tr(context, ru: 'Применить бонусы', zh: '使用奖励抵扣'),
          ),
        ],
      ],
    );
  }
}

class InvoiceBonusPayable extends StatelessWidget {
  const InvoiceBonusPayable({super.key, required this.amount});
  final String amount;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: design.box(radius: 15),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 4,
          children: [
            Text(
              tr(context, ru: 'К оплате', zh: '应付金额'),
              style: design.referralText(
                13,
                FontWeight.w700,
                color: design.referralSecondary,
                lineHeight: 18,
              ),
            ),
            Text(
              amount,
              style: design.referralText(29, FontWeight.w800, lineHeight: 35),
            ),
          ],
        ),
      ),
    );
  }
}

class InvoiceBonusUnknownPanel extends StatelessWidget {
  const InvoiceBonusUnknownPanel({super.key, required this.amount});
  final double amount;

  @override
  Widget build(BuildContext context) => _BonusCard(
    spacing: 10,
    children: [
      PartnerDatum(
        tr(context, ru: 'Указано для списания', zh: '申请抵扣'),
        invoiceBonusKg(context, amount),
      ),
      ReferralNotice(
        warning: true,
        statusCheck: true,
        title: tr(
          context,
          ru: 'Статус списания пока неизвестен',
          zh: '抵扣状态暂未确认',
        ),
        description: tr(
          context,
          ru: 'Проверим, применились ли бонусы к счёту.',
          zh: '请查询奖励是否已抵扣此账单。',
        ),
      ),
    ],
  );
}

class _BonusCard extends StatelessWidget {
  const _BonusCard({required this.children, this.spacing = 6});
  final List<Widget> children;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: design.box(radius: 15),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: spacing,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 26),
              child: Row(
                spacing: 8,
                children: [
                  CargoIcon(
                    'referralAmountGift',
                    width: 19,
                    height: 19,
                    color: design.ink,
                  ),
                  Expanded(
                    child: Text(
                      tr(context, ru: 'Бонусные килограммы', zh: '奖励公斤数'),
                      style: design.referralText(
                        16,
                        FontWeight.w800,
                        lineHeight: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}
