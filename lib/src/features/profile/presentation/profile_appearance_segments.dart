import 'package:flutter/material.dart';

import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/cargo_design.dart';

class ProfileAppearanceSegments<T> extends StatelessWidget {
  const ProfileAppearanceSegments({
    super.key,
    required this.label,
    required this.segments,
    required this.selected,
    required this.onSelected,
    this.segmentKey,
  });

  final String label;
  final List<(T, String)> segments;
  final T selected;
  final ValueChanged<T>? onSelected;
  final Key Function(T)? segmentKey;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final radius = BorderRadius.circular(bubble ? 24 : 10);
    final selectedColor = bubble ? design.accent : design.accentInk;
    final selectedInk = bubble ? design.onAccent : design.surface;

    return Semantics(
      container: true,
      label: label,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bubble ? design.muted : design.inset,
          border: Border.all(color: design.border),
          borderRadius: radius,
        ),
        child: Padding(
          padding: bubble ? EdgeInsets.zero : const EdgeInsets.all(2),
          child: Row(
            children: [
              for (final (value, label) in segments)
                Expanded(
                  child: Semantics(
                    key: segmentKey?.call(value),
                    button: true,
                    enabled: onSelected != null,
                    selected: value == selected,
                    inMutuallyExclusiveGroup: true,
                    child: Material(
                      color: !bubble && value == selected
                          ? selectedColor
                          : Colors.transparent,
                      borderRadius: radius,
                      child: InkWell(
                        borderRadius: radius,
                        onTap: onSelected == null
                            ? null
                            : () => onSelected!(value),
                        child: Padding(
                          padding: bubble
                              ? const EdgeInsets.all(2)
                              : EdgeInsets.zero,
                          child: Ink(
                            decoration: bubble && value == selected
                                ? BoxDecoration(
                                    color: selectedColor,
                                    borderRadius: radius,
                                  )
                                : null,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: bubble ? 40 : 44,
                              ),
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 7,
                                  ),
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: design.text(
                                      13.5,
                                      FontWeight.w800,
                                      color: value == selected
                                          ? selectedInk
                                          : design.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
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
