import 'package:flutter/material.dart';

import '../../../../core/ui/cargo_design.dart';
import '../../data/purchase_blank_model.dart';

class BlankStatusBadge extends StatelessWidget {
  const BlankStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final PurchaseBlankStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final code = switch (status) {
      PurchaseBlankStatus.newBlank => 'new',
      PurchaseBlankStatus.submitted => 'shipped',
      PurchaseBlankStatus.inProgress => 'in_assembly',
      PurchaseBlankStatus.completed => 'delivered',
      PurchaseBlankStatus.cancelled => 'returned',
    };
    return Text(
      status.localizedLabel(context),
      style: design.text(
        compact ? 13 : 14,
        FontWeight.w700,
        color: design.statusInk(code),
        lineHeight: compact ? 17 : 19,
      ),
    );
  }
}
