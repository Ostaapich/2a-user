import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';

const cargoPaymentScrim = Color(0x5C14110F);
const cargoPaymentRadius = BorderRadius.vertical(top: Radius.circular(29));

class CargoPaymentSheet extends StatelessWidget {
  const CargoPaymentSheet({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
    this.subtitle,
    this.summary,
    this.footer,
    this.handle,
    this.keyboardAware = false,
    this.compact = false,
    this.bodyPreviewHeight,
    this.bodyController,
  });

  final String title;
  final Widget child;
  final Widget? trailing;
  final String? subtitle;
  final Widget? summary;
  final Widget? footer;
  final Widget? handle;
  final bool keyboardAware;
  final bool compact;
  final double? bodyPreviewHeight;
  final ScrollController? bodyController;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final keyboard = keyboardAware
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return LayoutBuilder(
      builder: (context, constraints) {
        final summaryInBody =
            keyboard > 0 || (compact && constraints.maxHeight < 390);
        return AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(bottom: keyboard),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              borderRadius: cargoPaymentRadius,
            ).copyWith(color: design.surface),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .902,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, math.max(22, bottom)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    handle ?? CargoSheetHandle(bottom: compact ? 14 : 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: compact ? 29 : (trailing == null ? 31 : 40),
                      ),
                      child: Row(
                        spacing: 6,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: design
                                  .text(
                                    compact || trailing != null ? 24 : 25,
                                    FontWeight.w800,
                                    lineHeight: compact ? 29 : 31,
                                  )
                                  .copyWith(letterSpacing: compact ? 0 : null),
                            ),
                          ),
                          if (trailing != null)
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    MediaQuery.sizeOf(context).width * .42,
                              ),
                              child: trailing!,
                            ),
                        ],
                      ),
                    ),
                    if (subtitle case final text?)
                      Text(
                        text,
                        style: design.text(
                          14,
                          FontWeight.w700,
                          color: design.secondary,
                          lineHeight: 19,
                        ),
                      ),
                    SizedBox(height: compact ? 13 : 12),
                    if (summary != null && !summaryInBody) ...[
                      summary!,
                      const SizedBox(height: 12),
                    ],
                    Flexible(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: bodyPreviewHeight ?? double.infinity,
                        ),
                        child: SingleChildScrollView(
                          controller: bodyController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: [
                              if (summary != null && summaryInBody) summary!,
                              child,
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (footer != null) ...[
                      SizedBox(height: compact ? 13 : 12),
                      footer!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class CargoPaymentRadio extends StatelessWidget {
  const CargoPaymentRadio({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: 20,
      height: 20,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? design.accent : design.surface,
        border: Border.all(color: selected ? design.accent : design.border),
      ),
      child: selected
          ? DecoratedBox(
              decoration: BoxDecoration(
                color: design.onAccent,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 7),
            )
          : null,
    );
  }
}
