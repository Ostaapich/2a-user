import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';

class SpFinanceHeaderActionButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;
  final String? tooltip;
  final Key? buttonKey;

  const SpFinanceHeaderActionButton({
    super.key,
    required this.onTap,
    required this.child,
    this.tooltip,
    this.buttonKey,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final button = Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: design.corners(12, 22),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        child: SizedBox.square(dimension: 44, child: Center(child: child)),
      ),
    );

    final message = tooltip;
    return message == null ? button : Tooltip(message: message, child: button);
  }
}

Future<T?> showSpFinanceModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
  bool enableDrag = true,
  bool waitForExit = false,
}) async {
  Future<T?>? transition;
  final result = await showBlurredModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x54171611),
    backdropBlurSigma: 4,
    mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    builder: (sheet) {
      if (waitForExit) transition ??= ModalRoute.of<T>(sheet)?.completed;
      return builder(sheet);
    },
  );
  if (transition != null) await transition;
  return result;
}

Future<bool?> showSpFinanceConfirmationSheet({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Отмена',
  IconData icon = Icons.help_outline_rounded,
  bool destructive = false,
}) {
  return confirmProcurementAction(
    context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    cancelLabel: cancelLabel,
    danger: destructive,
    dialogKey: const ValueKey('sp-finance-modal-surface'),
  );
}

class SpFinanceModalSurface extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? footer;
  final EdgeInsetsGeometry contentPadding;
  final double maxHeightFactor;
  final bool keyboardAware;
  final bool showCloseButton;

  const SpFinanceModalSurface({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.subtitle,
    this.footer,
    this.contentPadding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
    this.maxHeightFactor = 0.9,
    this.keyboardAware = false,
    this.showCloseButton = true,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final useSideSheet = AppLayout.useSideNavigation(context);
    final mediaSize = MediaQuery.sizeOf(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final keyboardInset = keyboardAware
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.only(bottom: keyboardInset),
      child: Container(
        height: useSideSheet ? mediaSize.height : null,
        constraints: BoxConstraints(
          maxHeight: useSideSheet
              ? mediaSize.height
              : mediaSize.height * maxHeightFactor,
        ),
        decoration: BoxDecoration(
          color: design.surface,
          borderRadius: useSideSheet
              ? BorderRadius.zero
              : const BorderRadius.vertical(top: Radius.circular(29)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: useSideSheet ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!useSideSheet)
              const CargoSheetHandle(bottom: 14)
            else
              const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: design.text(24, FontWeight.w800, lineHeight: 29),
                    ),
                  ),
                  if (showCloseButton)
                    IconButton(
                      tooltip: tr(context, ru: 'Закрыть', zh: '关闭'),
                      constraints: const BoxConstraints.tightFor(
                        width: 36,
                        height: 36,
                      ),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                      color: design.secondary,
                    ),
                ],
              ),
            ),
            if (subtitle case final description?
                when description.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
                child: Text(
                  description,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
              ),
            const SizedBox(height: 13),
            Flexible(
              child: Padding(padding: contentPadding, child: body),
            ),
            if (footer != null)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  13,
                  16,
                  math.max(22, safeBottom),
                ),
                child: footer!,
              )
            else
              SizedBox(height: math.max(12, safeBottom)),
          ],
        ),
      ),
    );
  }
}

class SpFinanceUi {
  const SpFinanceUi._();

  static const textColor = Color(0xFF292822);
  static const mutedTextColor = Color(0xFF555348);

  static BoxDecoration cardDecoration(BuildContext context, {Color? color}) =>
      CargoDesign(context).box(color: color, radius: 15, raised: true);

  static BoxDecoration softDecoration(BuildContext context) {
    final design = CargoDesign(context);
    return design.box(color: design.inset, radius: 11);
  }

  static TextStyle sectionTitleStyle(BuildContext context) =>
      CargoDesign(context).text(19, FontWeight.w800, lineHeight: 24);

  static TextStyle bodyStyle(BuildContext context) =>
      CargoDesign(context).text(14, FontWeight.w600, lineHeight: 19);

  static TextStyle labelStyle(BuildContext context) {
    final design = CargoDesign(context);
    return design.text(
      13,
      FontWeight.w700,
      color: design.secondary,
      lineHeight: 17,
    );
  }

  static InputDecoration inputDecoration(
    BuildContext context, {
    String? labelText,
    String? hintText,
    String? suffixText,
    IconData? prefixIcon,
  }) {
    final design = CargoDesign(context);
    return appInputDecoration(
      context,
      labelText: labelText,
      hintText: hintText,
      suffixText: suffixText,
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, color: design.ink),
      labelStyle: labelStyle(context),
      hintStyle: design.text(
        14,
        FontWeight.w600,
        color: design.secondary,
        lineHeight: 19,
      ),
      fillColor: design.inputSurface,
      borderColor: design.inputBorder,
      focusedBorderColor: design.accent,
      radius: 11,
      focusedWidth: 1.2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
    );
  }

  static Color? parseHexColor(String? hexString) {
    if (hexString == null || hexString.isEmpty) return null;
    final buffer = StringBuffer();
    if (hexString.length == 6 || hexString.length == 7) buffer.write('ff');
    buffer.write(hexString.replaceFirst('#', ''));
    final value = int.tryParse(buffer.toString(), radix: 16);
    return value == null ? null : Color(value);
  }
}

class SpPageHeader extends StatelessWidget {
  final String title;
  final String fallbackRoute;
  final Widget? trailing;

  const SpPageHeader({
    super.key,
    required this.title,
    this.fallbackRoute = '/',
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        spacing: 8,
        children: [
          SpFinanceHeaderActionButton(
            tooltip: tr(context, ru: 'Назад', zh: '返回'),
            onTap: () {
              final router = GoRouter.maybeOf(context);
              if (router == null) {
                Navigator.of(context).maybePop();
              } else if (router.canPop()) {
                router.pop();
              } else {
                router.go(fallbackRoute);
              }
            },
            child: CargoIcon(
              'sp22Back',
              width: 18,
              height: 18,
              color: design.ink,
            ),
          ),
          Expanded(
            child: Text(
              title,
              style: design.text(22, FontWeight.w800, lineHeight: 27),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class SpHeroChip extends StatelessWidget {
  final IconData? icon;
  final String label;

  const SpHeroChip({super.key, this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.20)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 15),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'Gilroy',
              fontSize: 12.5,
              height: 1,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class SpInfoNotice extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final Widget? trailing;

  const SpInfoNotice({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.info_outline_rounded,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: design.box(color: design.inset, radius: 13),
      child: Row(
        spacing: 10,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: design.muted,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: design.ink, size: 20),
          ),
          Expanded(
            child: Column(
              spacing: 3,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: design.text(16, FontWeight.w700, lineHeight: 21),
                ),
                Text(
                  message,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class SpCurrencySelector extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const SpCurrencySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          spacing: 4,
          children: [
            for (final (currency, label) in [
              ('CNY', tr(context, ru: 'Юани ¥', zh: '人民币 ¥')),
              ('RUB', tr(context, ru: 'Рубли ₽', zh: '卢布 ₽')),
            ])
              Expanded(
                child: Semantics(
                  selected: value == currency,
                  button: true,
                  child: OutlinedButton(
                    style: design
                        .outline(height: 35, radius: 8)
                        .copyWith(
                          side: WidgetStatePropertyAll(
                            value == currency
                                ? BorderSide(color: design.border)
                                : BorderSide.none,
                          ),
                          backgroundColor: WidgetStatePropertyAll(
                            value == currency
                                ? design.surface
                                : Colors.transparent,
                          ),
                        ),
                    onPressed: () => onChanged(currency),
                    child: Text(label),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SpAnimatedHeroSurface extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  const SpAnimatedHeroSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: context.brandGradient,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: context.brandPrimary.withValues(alpha: 0.22),
            blurRadius: 28,
            spreadRadius: -12,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            const Positioned.fill(child: SpAnimatedHeroGlowBackdrop()),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

class SpAnimatedHeroGlowBackdrop extends StatefulWidget {
  const SpAnimatedHeroGlowBackdrop({super.key});

  @override
  State<SpAnimatedHeroGlowBackdrop> createState() =>
      _SpAnimatedHeroGlowBackdropState();
}

class _SpAnimatedHeroGlowBackdropState extends State<SpAnimatedHeroGlowBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            final wave = Curves.easeInOutCubic.transform(_controller.value);
            final shift = (wave * 2) - 1;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: -62,
                  top: -58,
                  child: Transform.translate(
                    offset: Offset(-10 * shift, 6 * shift),
                    child: _SpHeroGlowCircle(
                      size: 154,
                      color: Colors.white.withValues(alpha: 0.13),
                    ),
                  ),
                ),
                Positioned(
                  right: 22,
                  bottom: -68,
                  child: Transform.translate(
                    offset: Offset(9 * shift, -7 * shift),
                    child: _SpHeroGlowCircle(
                      size: 152,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
                Positioned(
                  right: -14,
                  bottom: 16,
                  child: Transform.translate(
                    offset: Offset(5 * shift, -4 * shift),
                    child: _SpHeroGlowCircle(
                      size: 82,
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SpHeroGlowCircle extends StatelessWidget {
  final double size;
  final Color color;

  const _SpHeroGlowCircle({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    );
  }
}
