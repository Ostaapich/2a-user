import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/ui/cargo_design.dart';
import '../../../../core/utils/locale_text.dart';

String cargoTrackCount(BuildContext context, int count) => tr(
  context,
  ru: Intl.plural(
    count,
    one: '$count трек',
    few: '$count трека',
    other: '$count треков',
    locale: 'ru',
  ),
  en: Intl.plural(
    count,
    locale: 'en',
    one: '$count parcel',
    other: '$count parcels',
  ),
  be: Intl.plural(
    count,
    locale: 'be',
    one: '$count трэк',
    few: '$count трэкі',
    other: '$count трэкаў',
  ),
  zh: '$count 个运单',
);

class CargoAssemblyHeader extends StatelessWidget {
  const CargoAssemblyHeader({
    super.key,
    required this.step,
    required this.label,
    this.count,
  });

  final int step;
  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 41),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'Создать сборку', zh: '创建集运单'),
                  style: design.text(25, FontWeight.w800, lineHeight: 30),
                ),
              ),
              if (count case final value?)
                Text(
                  cargoTrackCount(context, value),
                  style: design.text(
                    13,
                    FontWeight.w700,
                    color: design.secondary,
                    lineHeight: 17,
                  ),
                ),
            ],
          ),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 39),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: design.text(16, FontWeight.w700, lineHeight: 21),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: design.muted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6.5,
                  ),
                  child: Text(
                    tr(
                      context,
                      ru: '$step из 5',
                      en: '$step out of 5',
                      be: '$step з 5',
                      zh: '$step / 5',
                    ),
                    style: design.text(
                      12,
                      FontWeight.w800,
                      color: design.secondary,
                      lineHeight: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 1, child: ColoredBox(color: design.border)),
      ],
    );
  }
}

class CargoAssemblyActions extends StatelessWidget {
  const CargoAssemblyActions({
    super.key,
    required this.back,
    required this.next,
    this.backWidth = 86,
  });

  final Widget back, next;
  final double backWidth;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      SizedBox(width: backWidth, child: back),
      Expanded(child: next),
    ],
  );
}

ButtonStyle cargoAssemblyPrimary(CargoDesign design) =>
    design.filled().copyWith(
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
      textStyle: WidgetStatePropertyAll(
        design.text(14, FontWeight.w800, lineHeight: 18),
      ),
    );

class CargoModalNotice extends StatelessWidget {
  const CargoModalNotice({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.warning = false,
  });

  final IconData icon;
  final String title, message;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final accent = warning ? design.statusInk('return_requested') : design.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: warning && !design.dark ? const Color(0xFFFFF0D1) : design.inset,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 11),
        child: Row(
          spacing: 10,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: warning && !design.dark
                    ? const Color(0xFFFFE6AD)
                    : design.muted,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, color: accent, size: 18),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: design.text(
                      15,
                      FontWeight.w800,
                      lineHeight: 20,
                      color: accent,
                    ),
                  ),
                  Text(
                    message,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      lineHeight: 17,
                      color: warning ? accent : design.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
