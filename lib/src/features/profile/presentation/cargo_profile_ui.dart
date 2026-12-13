import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_confirmation_dialog.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';

class CargoProfileHeader extends StatelessWidget {
  const CargoProfileHeader({
    super.key,
    required this.title,
    this.onBack,
    this.rasterizeIcon = false,
  });

  final String title;
  final VoidCallback? onBack;
  final bool rasterizeIcon;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Row(
        spacing: 12,
        children: [
          SizedBox.square(
            dimension: 44,
            child: IconButton.outlined(
              tooltip: tr(context, ru: 'Назад', zh: '返回'),
              onPressed:
                  onBack ??
                  () {
                    final router = GoRouter.maybeOf(context);
                    if (router == null) {
                      Navigator.of(context).maybePop();
                    } else if (router.canPop()) {
                      router.pop();
                    } else {
                      router.go('/profile');
                    }
                  },
              style: design
                  .outline(radius: 12)
                  .copyWith(
                    padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                  ),
              icon: CargoIcon(
                'profileBack',
                rasterize: rasterizeIcon,
                width: 20,
                height: 20,
                color: design.ink,
              ),
            ),
          ),
          Expanded(
            child: Text(
              title,
              style: design.text(25, FontWeight.w800, lineHeight: 30),
            ),
          ),
        ],
      ),
    );
  }
}

EdgeInsets cargoProfilePagePadding(BuildContext context) => EdgeInsets.fromLTRB(
  16,
  AppLayout.useSideNavigation(context)
      ? 12
      : AppLayout.topBarTotalHeight(context) + 6,
  16,
  math.max(28, MediaQuery.paddingOf(context).bottom),
);

class CargoProfileCard extends StatelessWidget {
  const CargoProfileCard({
    super.key,
    required this.children,
    this.radius = 15,
    this.bubbleRadius,
    this.bubbleRaised = true,
    this.hasEdgeCutouts = false,
  });
  final List<Widget> children;
  final double radius;
  final double? bubbleRadius;
  final bool bubbleRaised;
  final bool hasEdgeCutouts;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final corners = design.corners(
      radius,
      bubbleRadius ?? math.max(radius, 24.0),
    );
    final card = Material(
      color: design.surface,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: design.bubble || !hasEdgeCutouts,
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: BorderSide(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return bubbleRaised
        ? design.withCardShadow(card, radius: corners.topLeft.x)
        : card;
  }
}

class CargoProfileSection extends StatelessWidget {
  const CargoProfileSection({
    super.key,
    required this.title,
    required this.child,
  });
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(
        title,
        style: CargoDesign(context).text(19, FontWeight.w800, lineHeight: 24),
      ),
      child,
    ],
  );
}

class CargoProfileIcon extends StatelessWidget {
  const CargoProfileIcon(
    this.icon, {
    super.key,
    this.size = 34,
    this.rasterize = false,
    this.fill,
    this.color,
  });
  final String icon;
  final double size;
  final bool rasterize;
  final Color? fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill ?? (design.bubble ? design.muted : design.inset),
        borderRadius: design.corners(9, size / 2),
      ),
      child: CargoIcon(
        icon,
        rasterize: rasterize,
        width: 19,
        height: 19,
        color: color ?? design.ink,
      ),
    );
  }
}

class CargoProfileDivider extends StatelessWidget {
  const CargoProfileDivider({super.key});
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, color: CargoDesign(context).border);
}

Color cargoProfileDanger(BuildContext context) =>
    CargoDesign(context).dangerInk;

Color cargoProfileDangerFill(BuildContext context) =>
    CargoDesign(context).dangerFill;

class CargoProfileRow extends StatelessWidget {
  const CargoProfileRow({
    super.key,
    required this.title,
    required this.icon,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.danger = false,
    this.rasterizeIcons = false,
  });
  final String title;
  final String icon;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool danger;
  final bool rasterizeIcons;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = danger ? cargoProfileDanger(context) : design.ink;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          spacing: 10,
          children: [
            CargoProfileIcon(
              icon,
              rasterize: rasterizeIcons,
              color: ink,
              fill: danger ? cargoProfileDangerFill(context) : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: design.text(
                      15,
                      FontWeight.w800,
                      color: ink,
                      lineHeight: 19,
                    ),
                  ),
                  if (subtitle case final description?)
                    Text(
                      description,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 17,
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null)
              trailing!
            else if (onTap != null)
              CargoIcon(
                'profileNext',
                rasterize: rasterizeIcons,
                width: 17,
                height: 17,
                color: design.secondary,
              ),
          ],
        ),
      ),
    );
  }
}

class CargoProfileDatum extends StatelessWidget {
  const CargoProfileDatum(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          spacing: 9,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth / 2),
              child: Text(
                label,
                style: design.text(
                  14,
                  FontWeight.w600,
                  color: design.secondary,
                  lineHeight: 19,
                ),
              ),
            ),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: design.text(14, FontWeight.w800, lineHeight: 19),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CargoProfileSkeleton extends StatelessWidget {
  const CargoProfileSkeleton(this.widths, {super.key, this.gap = 16});
  final List<double> widths;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: [
              for (final width in widths)
                Container(
                  width: width,
                  height: 13,
                  decoration: BoxDecoration(
                    color: design.muted,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class CargoProfileNotice extends StatelessWidget {
  const CargoProfileNotice({
    super.key,
    required this.title,
    this.message,
    this.icon = 'notifyError',
    this.error = true,
  });
  final String title;
  final String? message;
  final String icon;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final color = error ? cargoProfileDanger(context) : design.ink;
    return Container(
      decoration: BoxDecoration(
        color: error ? cargoProfileDangerFill(context) : design.inset,
        borderRadius: design.corners(13, 20),
      ),
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          CargoProfileIcon(icon, color: color, fill: design.surface),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  title,
                  style: design.text(15, FontWeight.w800, lineHeight: 19),
                ),
                if (message != null)
                  Text(
                    message!,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 17,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CargoProfileRetryCard extends StatelessWidget {
  const CargoProfileRetryCard({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });
  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => CargoProfileCard(
    children: [
      Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            CargoProfileNotice(title: title, message: message),
            OutlinedButton(
              style: CargoDesign(context).outline(height: 42, radius: 10),
              onPressed: onRetry,
              child: Text(tr(context, ru: 'Повторить', zh: '重试')),
            ),
          ],
        ),
      ),
    ],
  );
}

const _profileScrim = Color(0x57171611);
const _profileSheetRadius = BorderRadius.vertical(top: Radius.circular(29));

Future<T?> showCargoProfileSheet<T>(
  BuildContext context,
  WidgetBuilder builder,
) => showBlurredModalBottomSheet<T>(
  context: context,
  builder: builder,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  barrierColor: _profileScrim,
  mobileBorderRadius: _profileSheetRadius,
  backdropBlurSigma: 6,
);

class CargoProfileSheet extends StatelessWidget {
  const CargoProfileSheet({
    super.key,
    required this.title,
    required this.child,
    this.footer,
  });
  final String title;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: design.surface,
      borderRadius: _profileSheetRadius,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          math.max(22, MediaQuery.paddingOf(context).bottom),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CargoSheetHandle(bottom: 14),
            Text(
              title,
              style: design.text(25, FontWeight.w800, lineHeight: 31),
            ),
            const SizedBox(height: 13),
            Flexible(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: child,
              ),
            ),
            if (footer != null) ...[const SizedBox(height: 13), footer!],
          ],
        ),
      ),
    );
  }
}

class CargoProfileActions extends StatelessWidget {
  const CargoProfileActions({
    super.key,
    required this.label,
    required this.onSubmit,
    required this.onCancel,
    this.cancelLabel,
    this.danger = false,
  });
  final String label;
  final VoidCallback? onSubmit;
  final VoidCallback? onCancel;
  final String? cancelLabel;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: 8,
        children: [
          SizedBox(
            width: math.min(112, (constraints.maxWidth - 8) * .4),
            child: OutlinedButton(
              style: design.outline(radius: 12, height: 52),
              onPressed: onCancel,
              child: Text(
                cancelLabel ?? tr(context, ru: 'Отмена', zh: '取消'),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          Expanded(
            child: FilledButton(
              style: danger
                  ? design
                        .filled(height: 52)
                        .copyWith(
                          backgroundColor: WidgetStatePropertyAll(
                            cargoProfileDangerFill(context),
                          ),
                          foregroundColor: WidgetStatePropertyAll(
                            cargoProfileDanger(context),
                          ),
                        )
                  : design.filled(height: 52),
              onPressed: onSubmit,
              child: Text(label, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool> confirmCargoProfileAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  required String icon,
  String? cancelLabel,
}) => confirmCargoDestructiveAction(
  context,
  title: title,
  message: message,
  action: action,
  cancelLabel: cancelLabel ?? tr(context, ru: 'Отмена', zh: '取消'),
  icon: icon,
);
