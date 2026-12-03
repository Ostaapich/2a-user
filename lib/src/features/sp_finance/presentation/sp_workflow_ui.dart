import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';

class SpWorkflowSegments<T> extends StatelessWidget {
  const SpWorkflowSegments({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.wrapOption,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final Widget Function(T, VoidCallback, Widget)? wrapOption;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: design.corners(12, 22.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          spacing: 4,
          children: [
            for (final (value, title) in options)
              Expanded(child: _option(context, design, value, title)),
          ],
        ),
      ),
    );
  }

  Widget _option(
    BuildContext context,
    CargoDesign design,
    T value,
    String title,
  ) {
    void select() => onSelected(value);
    final option = Semantics(
      selected: value == selected,
      button: true,
      child: Material(
        color: value == selected ? design.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: design.corners(9, value == selected ? 18.5 : 9),
          side: value == selected
              ? BorderSide(color: design.border)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: select,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 37),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
              child: Center(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: design.text(
                    14,
                    FontWeight.w800,
                    lineHeight: 18,
                    color: value == selected ? design.ink : design.secondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return wrapOption?.call(value, select, option) ?? option;
  }
}

class SpWorkflowRow extends StatelessWidget {
  const SpWorkflowRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.leading,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.showChevron = true,
  });

  final String title;
  final String? subtitle;
  final String? icon;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool showChevron;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: selected ? design.inset : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: subtitle == null ? 51 : 56),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: subtitle == null ? 9 : 8,
            ),
            child: Row(
              spacing: 9,
              children: [
                if (leading != null)
                  leading!
                else if (icon != null)
                  Container(
                    width: 33,
                    height: 33,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: design.inset,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: CargoIcon(
                      icon!,
                      width: 20,
                      height: 20,
                      color: design.ink,
                    ),
                  ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: design.text(15, FontWeight.w800, lineHeight: 19),
                      ),
                      if (subtitle case final description?)
                        Text(
                          description,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            lineHeight: 17,
                            color: design.secondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
                if (onTap != null && showChevron)
                  CargoIcon(
                    'sp22Next',
                    width: 15,
                    height: 15,
                    color: design.ink,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SpWorkflowButton extends StatelessWidget {
  const SpWorkflowButton(
    this.title, {
    super.key,
    this.icon,
    this.outline = false,
    this.height = 52,
    this.onPressed,
  });

  final String title;
  final String? icon;
  final bool outline;
  final double height;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final child = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 8,
      children: [
        if (icon != null)
          CargoIcon(
            icon!,
            width: 18,
            height: 18,
            color: outline ? design.ink : design.onAccent,
          ),
        Flexible(child: Text(title, textAlign: TextAlign.center)),
      ],
    );
    return outline
        ? OutlinedButton(
            style: procurementOutline(context, height: height),
            onPressed: onPressed,
            child: child,
          )
        : FilledButton(
            style: procurementFilled(context).copyWith(
              minimumSize: WidgetStatePropertyAll(Size(0, height)),
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? design.muted
                    : design.accent,
              ),
            ),
            onPressed: onPressed,
            child: child,
          );
  }
}
