import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';

Color procurementPageBackground(CargoDesign design) =>
    design.palette?.background ??
    (design.dark ? const Color(0xFF1A1917) : design.background);

String procurementAmount(
  BuildContext context,
  double? value, {
  String symbol = '¥',
  int decimals = 2,
}) {
  if (value == null) return '—';
  final format = NumberFormat.decimalPatternDigits(
    locale: AppCopy.languageOf(context),
    decimalDigits: decimals,
  );
  return '$symbol${format.format(value)}';
}

String procurementPositions(BuildContext context, int count) => tr(
  context,
  zh: '$count 项',
  en: count == 1 ? '1 item' : '$count items',
  be: Intl.plural(
    count,
    locale: 'be',
    one: '$count пазіцыя',
    few: '$count пазіцыі',
    other: '$count пазіцый',
  ),
  ru: Intl.plural(
    count,
    locale: 'ru',
    one: '$count позиция',
    few: '$count позиции',
    other: '$count позиций',
  ),
);

String procurementDate(
  BuildContext context,
  DateTime date, {
  bool withTime = false,
}) {
  final locale = AppCopy.languageOf(context);
  final local = date.toLocal();
  final day = DateFormat.MMMMd(locale).format(local);
  return withTime ? '$day · ${DateFormat.Hm(locale).format(local)}' : day;
}

class ProcurementHeader extends StatelessWidget {
  const ProcurementHeader(this.title, {super.key, this.fallback = '/'});

  final String title;
  final String fallback;

  @override
  Widget build(BuildContext context) => CargoProfileHeader(
    title: title,
    onBack: () {
      final router = GoRouter.maybeOf(context);
      if (router == null) {
        Navigator.of(context).maybePop();
      } else if (router.canPop()) {
        router.pop();
      } else {
        router.go(fallback);
      }
    },
  );
}

ButtonStyle procurementOutline(
  BuildContext context, {
  double height = 52,
  double radius = 12,
  double size = 15,
}) {
  final design = CargoDesign(context);
  return design
      .outline(height: height, radius: radius)
      .copyWith(
        textStyle: WidgetStatePropertyAll(
          design.text(size, FontWeight.w800, lineHeight: size == 13 ? 18 : 20),
        ),
      );
}

ButtonStyle procurementFilled(BuildContext context, {bool danger = false}) {
  final design = CargoDesign(context);
  return design
      .filled(height: 52)
      .copyWith(
        textStyle: WidgetStatePropertyAll(
          design.text(15, FontWeight.w800, lineHeight: 20),
        ),
        backgroundColor: danger
            ? WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? design.muted
                    : cargoProfileDangerFill(context),
              )
            : null,
        foregroundColor: danger
            ? WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? design.secondary
                    : cargoProfileDanger(context),
              )
            : null,
      );
}

class ProcurementActions extends StatelessWidget {
  const ProcurementActions({
    super.key,
    required this.cancelLabel,
    required this.confirmLabel,
    this.cancelKey,
    this.confirmKey,
    this.onCancel,
    this.onConfirm,
    this.danger = false,
  });

  final String cancelLabel;
  final String confirmLabel;
  final Key? cancelKey;
  final Key? confirmKey;
  final VoidCallback? onCancel;
  final VoidCallback? onConfirm;
  final bool danger;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => Row(
      spacing: 8,
      children: [
        SizedBox(
          width: math.min(124, (bounds.maxWidth - 8) * .4),
          child: OutlinedButton(
            key: cancelKey,
            style: procurementOutline(context),
            onPressed: onCancel,
            child: Text(cancelLabel, textAlign: TextAlign.center),
          ),
        ),
        Expanded(
          child: FilledButton(
            key: confirmKey,
            style: procurementFilled(context, danger: danger),
            onPressed: onConfirm,
            child: Text(confirmLabel, textAlign: TextAlign.center),
          ),
        ),
      ],
    ),
  );
}

Future<bool> confirmProcurementAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String? cancelLabel,
  Key? dialogKey,
  bool danger = false,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x66171611),
      builder: (dialogContext) {
        final design = CargoDesign(dialogContext);
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          child: Dialog(
            key: dialogKey,
            backgroundColor: design.surface,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 20,
            ),
            constraints: const BoxConstraints(maxWidth: 392),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  Text(
                    title,
                    style: design.text(25, FontWeight.w800, lineHeight: 31),
                  ),
                  Text(
                    message,
                    style: design.text(
                      14,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 20,
                    ),
                  ),
                  ProcurementActions(
                    cancelLabel:
                        cancelLabel ?? tr(dialogContext, ru: 'Назад', zh: '返回'),
                    confirmLabel: confirmLabel,
                    danger: danger,
                    onCancel: () => Navigator.of(dialogContext).pop(false),
                    onConfirm: () => Navigator.of(dialogContext).pop(true),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ) ??
    false;

class ProcurementMetrics extends StatelessWidget {
  const ProcurementMetrics(this.metrics, {super.key});
  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      children: [
        for (final (index, metric) in metrics.indexed) ...[
          if (index > 0)
            Transform.translate(
              offset: const Offset(0, -2),
              child: SizedBox(
                height: 25,
                width: 1,
                child: ColoredBox(color: design.border),
              ),
            ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
              child: Column(
                spacing: 3,
                children: [
                  Text(
                    metric.$1,
                    textAlign: TextAlign.center,
                    style: design.text(
                      11,
                      FontWeight.w700,
                      color: design.secondary,
                      lineHeight: 15,
                    ),
                  ),
                  Text(
                    metric.$2,
                    textAlign: TextAlign.center,
                    style: design.text(14, FontWeight.w800, lineHeight: 18),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class ProcurementBalance extends StatelessWidget {
  const ProcurementBalance({
    super.key,
    required this.title,
    required this.amount,
    required this.rows,
    this.note,
  });

  final String title;
  final String amount;
  final List<(String, String)> rows;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final inset =
        design.palette?.inset ??
        (design.dark ? const Color(0xFF2D2A25) : design.inset);
    return CargoProfileCard(
      radius: 16,
      hasEdgeCutouts: true,
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ColoredBox(
                    color: inset,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          title,
                          style: design.text(
                            16,
                            FontWeight.w800,
                            lineHeight: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  constraints: const BoxConstraints(minHeight: 72),
                  width: 119,
                  color: design.accent,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Text(
                    amount,
                    textAlign: TextAlign.center,
                    style: design.text(
                      21,
                      FontWeight.w800,
                      color: design.onAccent,
                      lineHeight: 26,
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
        for (final (index, row) in rows.indexed) ...[
          if (index > 0) const CargoProfileDivider(),
          CargoProfileDatum(row.$1, row.$2),
        ],
        if (note != null)
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(16),
            ),
            child: ColoredBox(
              color: inset,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Text(
                  note!,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class ProcurementTicket extends StatelessWidget {
  const ProcurementTicket({
    super.key,
    required this.title,
    this.subtitle,
    this.status,
    this.leading,
    this.trailing,
    this.footer,
    this.onOpen,
    this.metrics = const [],
  });

  final String title;
  final String? subtitle;
  final Widget? status;
  final Widget? leading;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onOpen;
  final List<(String, String)> metrics;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return CargoProfileCard(
      radius: leading == null ? 16 : 15,
      hasEdgeCutouts: metrics.isNotEmpty,
      children: [
        InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(15),
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: leading == null ? 10 : 11,
                ),
                child: LayoutBuilder(
                  builder: (context, bounds) => Row(
                    spacing: leading == null ? 8 : 10,
                    children: [
                      if (leading != null) leading!,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: leading == null ? 2 : 4,
                          children: [
                            Text(
                              title,
                              style: design.text(
                                leading == null ? 18 : 15,
                                FontWeight.w800,
                                lineHeight: leading == null ? 23 : 20,
                              ),
                            ),
                            if (subtitle?.isNotEmpty == true)
                              Text(
                                subtitle!,
                                style: design.text(
                                  12,
                                  FontWeight.w700,
                                  color: design.secondary,
                                  lineHeight: leading == null ? 16 : 17,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (status != null)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: bounds.maxWidth * .40,
                          ),
                          child: status!,
                        ),
                      if (trailing != null) trailing!,
                    ],
                  ),
                ),
              ),
              if (metrics.isNotEmpty) ...[
                CargoPerforation(
                  background: procurementPageBackground(design),
                  height: 10,
                  lineInset: 12,
                  strokeWidth: 1,
                ),
                ProcurementMetrics(metrics),
              ],
              if (footer != null) footer!,
            ],
          ),
        ),
      ],
    );
  }
}

String procurementRubles(BuildContext context, double value) =>
    '${procurementAmount(context, value, symbol: '', decimals: 0)} ₽';

class ProcurementField extends StatelessWidget {
  const ProcurementField({
    super.key,
    this.controller,
    this.initialValue,
    this.onChanged,
    required this.label,
    this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
    this.validator,
    this.suffix,
    this.readOnly = false,
  });

  final TextEditingController? controller;
  final String? initialValue;
  final ValueChanged<String>? onChanged;
  final String label;
  final String? hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? Function(String?)? validator;
  final Widget? suffix;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(label, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            initialValue: initialValue,
            onChanged: onChanged,
            readOnly: readOnly,
            minLines: 1,
            maxLines: maxLines,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            validator: validator,
            style: design.text(15, FontWeight.w700, lineHeight: 20),
            decoration: appInputDecoration(
              context,
              hintText: hint,
              suffixIcon: suffix,
              hintStyle: design.text(
                15,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 20,
              ),
              radius: 11,
              fillColor: design.surface,
              borderColor: design.border,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
