import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';

/// Local detail blocks; the page itself retains the application's background.
class OtcommerceProductSurface extends StatelessWidget {
  const OtcommerceProductSurface({
    super.key,
    required this.enabled,
    required this.child,
    this.padding = 16,
  });
  final bool enabled;
  final double padding;
  final Widget child;
  @override
  Widget build(BuildContext context) => !enabled
      ? child
      : Container(
          width: double.infinity,
          padding: EdgeInsets.all(padding),
          decoration: CargoDesign(context).box(radius: 15),
          child: child,
        );
}
