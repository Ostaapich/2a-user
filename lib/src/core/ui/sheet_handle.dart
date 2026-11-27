import 'package:flutter/material.dart';

class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key, this.color, this.bottom = 10});

  final Color? color;
  final double bottom;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 5,
        margin: EdgeInsets.only(top: 10, bottom: bottom),
        decoration: BoxDecoration(
          color: color ?? Colors.black.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}
