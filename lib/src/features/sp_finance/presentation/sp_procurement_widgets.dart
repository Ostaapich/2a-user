import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/sp_v2_models.dart';
import 'sp_finance_ui.dart';
import 'sp_status_text.dart';

class SpSegmentButton extends StatelessWidget {
  const SpSegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? design.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: selected ? BorderSide(color: design.border) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 35),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: design.text(
                    13,
                    selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected ? design.ink : design.secondary,
                    lineHeight: 17,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SpSettingRow extends StatelessWidget {
  const SpSettingRow({
    super.key,
    required this.title,
    this.value,
    this.icon,
    required this.onTap,
  });

  final String title;
  final String? value;
  final String? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: value != null ? 58 : 54),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            spacing: 10,
            children: [
              if (icon != null) CargoProfileIcon(icon!),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: design.text(15, FontWeight.w800, lineHeight: 19),
                    ),
                    if (value != null)
                      Text(
                        value!,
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
              if (onTap != null)
                CargoIcon(
                  'profileNext',
                  width: 17,
                  height: 17,
                  color: design.ink,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<(T,)?> showSpChoice<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  required T selected,
  String? keyPrefix,
}) => showSpFinanceModalSheet<(T,)>(
  context: context,
  builder: (context) {
    final design = CargoDesign(context);
    return CargoProfileSheet(
      title: title,
      child: CargoProfileCard(
        children: [
          for (final (index, option) in options.indexed) ...[
            if (index > 0) const CargoProfileDivider(),
            Semantics(
              selected: option.$1 == selected,
              button: true,
              child: Material(
                color: option.$1 == selected ? design.inset : design.surface,
                child: InkWell(
                  key: keyPrefix == null
                      ? null
                      : ValueKey('$keyPrefix${option.$1}'),
                  onTap: () => Navigator.of(context).pop((option.$1,)),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 42),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        spacing: 8,
                        children: [
                          Expanded(
                            child: Text(
                              option.$2,
                              style: design.text(
                                14,
                                FontWeight.w700,
                                lineHeight: 19,
                              ),
                            ),
                          ),
                          Container(
                            width: 20,
                            height: 20,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: option.$1 == selected
                                  ? design.accent
                                  : design.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: option.$1 == selected
                                    ? design.accent
                                    : design.border,
                              ),
                            ),
                            child: option.$1 == selected
                                ? CargoIcon(
                                    'procurementCheck',
                                    width: 15,
                                    color: design.onAccent,
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  },
);

Color spPurchaseStatusColor(CargoDesign design, String status) =>
    design.statusInk(switch (status) {
      'open' || 'purchased' => 'new',
      'purchasing' ||
      'sorting' ||
      'calculating' ||
      'collecting_payments' => 'in_assembly',
      'in_transit' || 'shipping_to_customers' => 'shipped',
      'arrived_msk' || 'completed' => 'delivered',
      'cancelled' => 'returned',
      _ => status,
    });

class SpPurchaseTicket extends StatelessWidget {
  const SpPurchaseTicket({
    super.key,
    required this.purchase,
    this.title,
    this.onTap,
    this.footer,
    this.extraMetadata = const [],
    this.subtitle,
    this.metrics,
  });

  final SpV2Purchase purchase;
  final Widget? title;
  final VoidCallback? onTap;
  final Widget? footer;
  final List<String> extraMetadata;
  final String? subtitle;
  final List<(String, String)>? metrics;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    String rubles(double value, {bool signed = false}) =>
        '${signed && value > 0 ? '+' : ''}${procurementAmount(context, value, symbol: '', decimals: 0)} ₽';
    final stats = purchase.stats;
    final directory = purchase.directory;
    final metadata = [
      tr(
        context,
        zh: '${stats.customersCount} 位参与者',
        en: stats.customersCount == 1
            ? '1 participant'
            : '${stats.customersCount} participants',
        be: Intl.plural(
          stats.customersCount,
          locale: 'be',
          one: '${stats.customersCount} удзельнік',
          few: '${stats.customersCount} удзельнікі',
          other: '${stats.customersCount} удзельнікаў',
        ),
        ru: Intl.plural(
          stats.customersCount,
          locale: 'ru',
          one: '${stats.customersCount} участник',
          few: '${stats.customersCount} участника',
          other: '${stats.customersCount} участников',
        ),
      ),
      procurementPositions(context, stats.itemsCount),
      purchase.currency == 'RUB' ? label('Рубли', '卢布') : label('Юани', '人民币'),
      ...extraMetadata,
    ];
    final profit = directory.available
        ? directory.profitRub
        : stats.totalProfitRub;
    final cost = directory.available
        ? directory.costRub
        : stats.totalDueRub - profit;
    return CargoProfileCard(
      radius: 16,
      hasEdgeCutouts: true,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 2,
                          children: [
                            title ??
                                Text(
                                  purchase.title,
                                  style: design.text(
                                    18,
                                    FontWeight.w800,
                                    lineHeight: 23,
                                  ),
                                ),
                            Text(
                              subtitle ?? metadata.join(' · '),
                              style: design.text(
                                12,
                                FontWeight.w700,
                                color: design.secondary,
                                lineHeight: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * .44,
                        ),
                        child: Text(
                          AppCopy.languageOf(context) == 'ru'
                              ? purchase.statusLabel
                              : spStatusText(
                                  context,
                                  purchase.status,
                                  fallback: purchase.statusLabel,
                                ),
                          textAlign: TextAlign.end,
                          style: design.text(
                            13,
                            FontWeight.w700,
                            color: spPurchaseStatusColor(
                              design,
                              purchase.status,
                            ),
                            lineHeight: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CargoPerforation(
                background: procurementPageBackground(design),
                height: 10,
                lineInset: 12,
                strokeWidth: 1,
              ),
              ProcurementMetrics(
                metrics ??
                    [
                      (label('Себестоимость', '成本'), rubles(cost)),
                      (label('Клиентам', '向客户收取'), rubles(stats.totalDueRub)),
                      (label('Прибыль', '利润'), rubles(profit, signed: true)),
                    ],
              ),
            ],
          ),
        ),
        if (footer != null) ...[const CargoProfileDivider(), footer!],
      ],
    );
  }
}

class SpProcurementField extends StatelessWidget {
  const SpProcurementField({
    super.key,
    required this.controller,
    required this.title,
    this.hint,
    this.suffixText,
    this.maxLines = 1,
    this.keyboardType,
    this.onChanged,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String title;
  final String? hint;
  final String? suffixText;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(title, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        Semantics(
          label: title,
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            enabled: enabled,
            minLines: 1,
            maxLines: maxLines,
            keyboardType: keyboardType,
            style: design.text(15, FontWeight.w700, lineHeight: 20),
            decoration: SpFinanceUi.inputDecoration(
              context,
              hintText: hint,
            ).copyWith(suffixText: suffixText),
          ),
        ),
      ],
    );
  }
}
