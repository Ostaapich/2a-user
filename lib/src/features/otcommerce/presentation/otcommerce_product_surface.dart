import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:flutter/material.dart';

/// Local detail blocks; the page itself retains the application's background.
class OtcommerceProductSurface extends StatelessWidget {
  const OtcommerceProductSurface({
    super.key,
    required this.enabled,
    required this.child,
    this.padding = 16,
    this.elevated = false,
  });
  final bool enabled, elevated;
  final double padding;
  final Widget child;
  @override
  Widget build(BuildContext context) => !enabled
      ? child
      : Container(
          key: elevated ? const ValueKey('product-purchase-surface') : null,
          width: double.infinity,
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: context.appSurface(Colors.white),
            borderRadius: BorderRadius.circular(elevated ? 22 : 16),
            border: elevated
                ? Border.all(
                    color: context.appBorder(
                      Colors.white.withValues(alpha: .8),
                    ),
                  )
                : null,
            boxShadow: elevated
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .045),
                      blurRadius: 18,
                      offset: const Offset(0, 5),
                    ),
                  ]
                : null,
          ),
          child: child,
        );
}
