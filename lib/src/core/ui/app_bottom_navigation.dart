import 'dart:ui';
import 'package:flutter/material.dart';
import 'app_colors.dart';
import 'app_layout.dart';
import 'cargo_design.dart';

/// Visual content of a Bubble navigation destination. Its caller owns the tap
/// target, selection semantics and any route-specific badge.
class BubbleBottomNavItem extends StatefulWidget {
  const BubbleBottomNavItem({
    super.key,
    required this.selected,
    required this.label,
    required this.icon,
    this.labelSize = 10.5,
    this.badge,
  });

  static const height = 62.0;

  final bool selected;
  final String label;
  final Widget icon;
  final double labelSize;
  final Widget? badge;

  @override
  State<BubbleBottomNavItem> createState() => _BubbleBottomNavItemState();
}

class _BubbleBottomNavItemState extends State<BubbleBottomNavItem>
    with SingleTickerProviderStateMixin {
  AnimationController? _selection;
  bool _motionEnabled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionEnabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    if (!_motionEnabled && _selection?.isAnimating == true) {
      _selection!.value = 1;
    }
  }

  @override
  void didUpdateWidget(BubbleBottomNavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    if (widget.selected && _motionEnabled) {
      final selection = _selection ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 180),
      );
      selection.forward(from: 0);
    } else if (_selection?.isAnimating == true) {
      _selection!.value = 1;
    }
  }

  @override
  void dispose() {
    _selection?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final selected = widget.selected;
    final diameter = selected ? 44.0 : 40.0;
    final selection = _selection ?? kAlwaysCompleteAnimation;
    return SizedBox(
      height: BubbleBottomNavItem.height,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: selected ? -1 : 5,
            width: diameter,
            height: diameter,
            child: Flow(
              clipBehavior: Clip.none,
              delegate: _BubbleLift(selection),
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: selected ? design.accent : design.surface,
                        shape: BoxShape.circle,
                        border: selected
                            ? null
                            : Border.all(color: design.border),
                        boxShadow: [
                          BoxShadow(
                            color: design.bubbleShadowColor,
                            blurRadius: selected ? 13 : 10,
                            offset: Offset(0, selected ? 5 : 3),
                          ),
                        ],
                      ),
                      child: SizedBox.square(
                        dimension: diameter,
                        child: Center(child: widget.icon),
                      ),
                    ),
                    if (widget.badge case final indicator?)
                      Positioned(right: -4, top: -2, child: indicator),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            top: 47,
            left: 2,
            right: 2,
            height: 14,
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.label,
                  maxLines: 1,
                  style: design.text(
                    widget.labelSize,
                    selected ? FontWeight.w800 : FontWeight.w700,
                    color: selected ? design.accentInk : design.secondary,
                    lineHeight: 13,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Move the already laid out icon and badge without rebuilding on every tick.
class _BubbleLift extends FlowDelegate {
  _BubbleLift(this.selection) : super(repaint: selection);
  final Animation<double> selection;

  @override
  void paintChildren(FlowPaintingContext context) {
    final dy = 4 * (1 - Curves.easeOutBack.transform(selection.value));
    context.paintChild(0, transform: Matrix4.translationValues(0, dy, 0));
  }

  @override
  bool shouldRepaint(_BubbleLift oldDelegate) =>
      oldDelegate.selection != selection;
}

/// Common mobile navigation layout for the Cargo shell and the store.
class CargoBottomNavFrame extends StatelessWidget {
  const CargoBottomNavFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => BubbleBottomNavBackdrop(
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          AppLayout.bottomBarBottomMarginFor(context),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class CargoBottomNavSurface extends StatelessWidget {
  const CargoBottomNavSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      constraints: const BoxConstraints(minHeight: BubbleBottomNavItem.height),
      decoration: design.bubble ? null : design.box(radius: 17),
      padding: design.bubble
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
      child: child,
    );
  }
}

class BubbleBottomNavBackdrop extends StatelessWidget {
  const BubbleBottomNavBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    if (!design.bubble) return child;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [design.background.withValues(alpha: 0), design.background],
          stops: const [0, .14],
        ),
      ),
      child: child,
    );
  }
}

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
