import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';

extension PartnerProgramDesign on CargoDesign {
  Color get partnerBackground =>
      palette?.background ?? (dark ? const Color(0xFF1A1917) : background);
  Color get partnerInset =>
      palette?.inset ?? (dark ? const Color(0xFF2D2A25) : inset);
  Color get partnerMuted => dark ? const Color(0xFF332F29) : muted;
  Color get partnerSecondary =>
      palette?.secondary ?? (dark ? const Color(0xFFCFC7BB) : secondary);

  TextStyle partnerText(
    double size,
    FontWeight weight, {
    Color? color,
    double? lineHeight,
  }) => text(
    size,
    weight,
    color: color,
    lineHeight: lineHeight,
  ).copyWith(letterSpacing: 0);
}

enum PartnerTone {
  neutral,
  warning,
  success,
  danger,
  info;

  Color foreground(CargoDesign design) => switch (this) {
    neutral => design.ink,
    warning =>
      design.dark
          ? const Color(0xFFFFD794)
          : design.statusInk('return_requested'),
    success =>
      design.dark ? const Color(0xFFA4E5BB) : design.statusInk('delivered'),
    danger =>
      design.dark ? const Color(0xFFFFB2AC) : design.statusInk('returned'),
    info => design.dark ? const Color(0xFFA9D7FF) : design.statusInk('new'),
  };

  Color background(CargoDesign design) => switch (this) {
    neutral => design.partnerInset,
    warning => design.dark ? const Color(0xFF412A14) : const Color(0xFFFFF0D1),
    success => design.dark ? const Color(0xFF1A382B) : const Color(0xFFDEF1E5),
    danger => design.dark ? const Color(0xFF432425) : const Color(0xFFFBE6E3),
    info => design.dark ? const Color(0xFF1D334D) : const Color(0xFFE1EFFB),
  };
}

class PartnerNotice extends StatelessWidget {
  const PartnerNotice({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.tone = PartnerTone.neutral,
  });

  final String icon;
  final String title;
  final String? description;
  final PartnerTone tone;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = tone.foreground(design);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.background(design),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            PartnerGlyphBox(
              icon: icon,
              color: ink,
              fill: design.surface,
              dimension: 31,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: design.partnerText(
                      15,
                      FontWeight.w800,
                      color: ink,
                      lineHeight: 19,
                    ),
                  ),
                  if (description case final summary?)
                    Text(
                      summary,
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
          ],
        ),
      ),
    );
  }
}

class PartnerGlyphBox extends StatelessWidget {
  const PartnerGlyphBox({
    super.key,
    required this.icon,
    required this.color,
    required this.fill,
    required this.dimension,
  });
  final String icon;
  final Color color;
  final Color fill;
  final double dimension;

  @override
  Widget build(BuildContext context) => Container(
    width: dimension,
    height: dimension,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(9),
    ),
    child: CargoIcon(icon, width: 20, height: 20, color: color),
  );
}

class PartnerDatum extends StatelessWidget {
  const PartnerDatum(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 33),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            spacing: 9,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: design.partnerText(
                    13,
                    FontWeight.w600,
                    color: design.partnerSecondary,
                    lineHeight: 17,
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * .65,
                ),
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: design.partnerText(
                    14,
                    FontWeight.w800,
                    lineHeight: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PartnerAction extends StatelessWidget {
  const PartnerAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final foreground = primary ? design.onAccent : design.ink;
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        if (icon case final asset?)
          CargoIcon(asset, width: 18, height: 18, color: foreground),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    );
    final textStyle = WidgetStatePropertyAll(
      design.partnerText(
        15,
        FontWeight.w800,
        color: foreground,
        lineHeight: 20,
      ),
    );
    return primary
        ? FilledButton(
            onPressed: onPressed,
            style: design.filled(height: 52).copyWith(textStyle: textStyle),
            child: child,
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: design
                .outline(radius: 12, height: 52)
                .copyWith(textStyle: textStyle),
            child: child,
          );
  }
}
