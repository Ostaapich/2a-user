import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_layout.dart';

class AppBottomNavSurface extends StatelessWidget {
  final Widget child;

  const AppBottomNavSurface({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final scale = AppLayout.compactScale(context);
    final radius = 24 * scale;
    return Container(
      height: 68 * scale,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.14),
            blurRadius: 28,
            spreadRadius: -10,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white).withValues(alpha: 0.97),
              borderRadius: BorderRadius.circular(radius),
              border: Border.all(color: Colors.white.withValues(alpha: 0.80)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white.withValues(alpha: 0.99),
                  context
                      .appInset(const Color(0xFFF8FAFC))
                      .withValues(alpha: 0.96),
                ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class AppBottomNavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String visibleLabel;
  final bool isSelected;
  final double size;
  final VoidCallback onTap;
  final bool fitLabel;

  const AppBottomNavButton({
    super.key,
    required this.icon,
    required this.label,
    required this.visibleLabel,
    required this.isSelected,
    required this.size,
    required this.onTap,
    this.fitLabel = false,
  });

  @override
  Widget build(BuildContext context) {
    final height = size < 44 ? 44.0 : size;
    final labelHeight = (MediaQuery.textScalerOf(context).scale(9.5) * 1.05)
        .clamp(10.0, 14.0);
    final iconExtent = (height - labelHeight - 3).clamp(24.0, height);
    final visibleText = Text(
      visibleLabel,
      maxLines: 1,
      overflow: fitLabel ? TextOverflow.visible : TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 9.5,
        height: 1.05,
        fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
        color: context.brandInk,
      ),
    );
    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(17),
          child: InkWell(
            borderRadius: BorderRadius.circular(17),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: height,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    width: iconExtent,
                    height: iconExtent,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: isSelected ? context.brandGradient : null,
                      color: isSelected
                          ? null
                          : Colors.white.withValues(alpha: 0.34),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.22)
                            : Colors.black.withValues(alpha: 0.035),
                      ),
                      boxShadow: isSelected
                          ? [
                              BoxShadow(
                                color: context.brandPrimary.withValues(
                                  alpha: 0.18,
                                ),
                                blurRadius: 12,
                                spreadRadius: -5,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(scale: animation, child: child),
                      ),
                      child: Icon(
                        icon,
                        key: ValueKey('${icon.codePoint}-$isSelected'),
                        size: 21,
                        color: isSelected ? Colors.white : context.brandPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  ExcludeSemantics(
                    child: SizedBox(
                      width: size,
                      height: labelHeight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: visibleText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
