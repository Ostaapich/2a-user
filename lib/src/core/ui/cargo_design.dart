import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'agent_palette.dart';
import 'app_colors.dart';
import 'app_interface_style.dart';

class CargoIcon extends StatelessWidget {
  const CargoIcon(
    this.name, {
    super.key,
    this.color,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.colorMapper,
    this.rasterize = false,
  });

  final String name;
  final Color? color;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ColorMapper? colorMapper;

  /// Reuse pixels for small, fixed-size icons during scrolling on Android.
  final bool rasterize;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/images/cargo_home/$name.svg',
    width: width,
    height: height,
    fit: fit,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
    colorMapper: colorMapper,
    renderingStrategy:
        rasterize && !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? .raster
        : .picture,
    excludeFromSemantics: true,
  );
}

/// Colours and type from Pixso's Cargo home and menu.
class CargoDesign {
  const CargoDesign(this.context);
  final BuildContext context;

  AgentPalette? get palette => AgentPalette.of(context);

  bool get bubble => AppInterfaceStyle.isBubble(context);
  bool get dark => Theme.of(context).brightness == Brightness.dark;
  Color get background =>
      palette?.background ??
      (dark ? const Color(0xFF1C1A17) : const Color(0xFFF1EFE9));
  Color get surface =>
      palette?.surface ??
      (dark ? const Color(0xFF262420) : const Color(0xFFFFFDFA));
  Color get inset =>
      palette?.inset ??
      (dark ? const Color(0xFF302D26) : const Color(0xFFF5F2EB));
  Color get muted =>
      palette?.muted ??
      (dark ? const Color(0xFF38342C) : const Color(0xFFE7E4DA));
  Color get border =>
      palette?.border ??
      (dark ? const Color(0xFF565146) : const Color(0xFFCEC9BB));
  Color get divider => palette?.divider ?? border;
  Color get inputSurface => bubble ? inset : surface;
  Color get inputBorder => palette?.inputBorder ?? border;
  Color get ink =>
      palette?.ink ??
      (dark ? const Color(0xFFF7F3EC) : const Color(0xFF292822));
  Color get secondary =>
      palette?.secondary ??
      (dark ? const Color(0xFFCEC9BB) : const Color(0xFF555348));
  Color get notification =>
      palette?.notification ??
      (dark ? const Color(0xFFEDF4F7) : const Color(0xFF142632));
  Color get accentInk => palette?.foregroundOn(surface) ?? accent;
  Color get dangerInk =>
      dark ? const Color(0xFFFFADA8) : const Color(0xFFA03436);
  Color get dangerFill =>
      dark ? const Color(0xFF482C2B) : const Color(0xFFFBE6E3);

  Color statusInk(String code, {Color? fallback}) => switch (code) {
    'pending' ||
    'new' ||
    'ready_to_ship' => dark ? const Color(0xFFA5CCFF) : const Color(0xFF225C98),
    'in_warehouse' ||
    'arrived_terminal' ||
    'ready_for_pickup' ||
    'delivered' => dark ? const Color(0xFF8ED2B2) : const Color(0xFF206148),
    'in_assembly' || 'return_requested' =>
      dark ? const Color(0xFFF9C881) : const Color(0xFF815000),
    'returned' => dangerInk,
    'shipped' => dark ? const Color(0xFFD7B7FF) : const Color(0xFF643C9A),
    _ => dark ? secondary : fallback ?? secondary,
  };

  Color get accent {
    if (palette case final configured?) return configured.primary;
    final brand = context.brandPrimary;
    return brand == BrandColors.defaultColors.primary
        ? const Color(0xFFFF6B35)
        : brand;
  }

  Color get strongAccent =>
      palette?.secondaryAccent ??
      (accent == const Color(0xFFFF6B35) ? const Color(0xFFFF5F02) : accent);
  Color get brandSurface => palette?.brandSurface ?? accent;
  Color get decorativeAccent => palette?.decorativeAccent ?? strongAccent;
  Color get onAccent =>
      palette?.onPrimary ??
      (accent == const Color(0xFFFF6B35) ||
              ThemeData.estimateBrightnessForColor(accent) == Brightness.dark
          ? Colors.white
          : const Color(0xFF292822));

  TextStyle text(
    double size,
    FontWeight weight, {
    Color? color,
    double? lineHeight,
  }) => TextStyle(
    fontFamily: 'Gilroy',
    fontFamilyFallback: Theme.of(
      context,
    ).textTheme.bodyMedium?.fontFamilyFallback,
    fontSize: size,
    fontWeight: weight,
    height: lineHeight == null ? 1.23 : lineHeight / size,
    color: color ?? ink,
  );

  BorderRadius corners(double strictRadius, double bubbleRadius) =>
      BorderRadius.circular(bubble ? bubbleRadius : strictRadius);

  Color get bubbleShadowColor => dark
      ? const Color(0xFF01020C).withValues(alpha: .34)
      : const Color(0xFF152246).withValues(alpha: .115);

  List<BoxShadow> get cardShadows => bubble
      ? [
          BoxShadow(
            color: bubbleShadowColor,
            offset: const Offset(0, 9),
            blurRadius: 20,
          ),
        ]
      : const [];

  Widget withCardShadow(Widget child, {double radius = 24}) => bubble
      ? DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: cardShadows,
          ),
          child: child,
        )
      : child;

  BoxDecoration box({
    Color? color,
    double radius = 16,
    double? bubbleRadius,
    bool raised = false,
  }) => BoxDecoration(
    color: color ?? surface,
    border: Border.all(color: border),
    borderRadius: corners(
      radius,
      bubbleRadius ??
          (radius < 24 ? (radius * 1.6).clamp(0.0, 24.0).toDouble() : radius),
    ),
    boxShadow: raised && bubble ? cardShadows : null,
  );

  ButtonStyle outline({
    Color? fill,
    Color? foreground,
    double radius = 11,
    double height = 44,
  }) => OutlinedButton.styleFrom(
    backgroundColor: fill ?? surface,
    foregroundColor: foreground ?? ink,
    minimumSize: Size(0, height),
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    side: BorderSide(color: border),
    shape: RoundedRectangleBorder(borderRadius: corners(radius, height / 2)),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: text(13.5, FontWeight.w800),
  );

  ButtonStyle filled({double radius = 12, double height = 48}) =>
      FilledButton.styleFrom(
        elevation: 0,
        backgroundColor: accent,
        foregroundColor: onAccent,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: corners(radius, height / 2),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        textStyle: text(15.5, FontWeight.w800),
      );
}

class CargoSheetHandle extends StatelessWidget {
  const CargoSheetHandle({super.key, this.bottom = 10});
  final double bottom;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      margin: EdgeInsets.only(top: 10, bottom: bottom),
      width: 42,
      height: 5,
      decoration: BoxDecoration(
        color: CargoDesign(context).border,
        borderRadius: BorderRadius.circular(2.5),
      ),
    ),
  );
}

class CargoPerforation extends StatelessWidget {
  const CargoPerforation({
    super.key,
    required this.background,
    required this.height,
    this.lineInset = 14,
    this.strokeWidth = 0,
    this.dashLength = 5,
    this.cutoutOffset = 0,
  }) : assert(dashLength > 0);
  final Color background;
  final double height;
  final double lineInset;
  final double strokeWidth;
  final double dashLength;
  final double cutoutOffset;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    if (design.bubble) {
      return Divider(
        height: height,
        thickness: 1,
        indent: lineInset,
        endIndent: lineInset,
        color: design.divider,
      );
    }
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _PerforationPainter(
          design.divider,
          background,
          lineInset,
          strokeWidth,
          dashLength,
          cutoutOffset,
        ),
      ),
    );
  }
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter(
    this.border,
    this.background,
    this.lineInset,
    this.strokeWidth,
    this.dashLength,
    this.cutoutOffset,
  );
  final Color border;
  final Color background;
  final double lineInset;
  final double strokeWidth;
  final double dashLength;
  final double cutoutOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final paint = Paint()
      ..color = border
      ..strokeWidth = strokeWidth;
    final end = size.width - lineInset;
    for (var x = lineInset; x < end; x += dashLength + 4) {
      canvas.drawLine(
        Offset(x, middle),
        Offset((x + dashLength).clamp(x, end), middle),
        paint,
      );
    }
    paint.color = background;
    canvas.drawCircle(Offset(0, middle + cutoutOffset), 5, paint);
    canvas.drawCircle(Offset(size.width, middle + cutoutOffset), 5, paint);
  }

  @override
  bool shouldRepaint(_PerforationPainter previous) =>
      previous.border != border ||
      previous.background != background ||
      previous.lineInset != lineInset ||
      previous.strokeWidth != strokeWidth ||
      previous.dashLength != dashLength ||
      previous.cutoutOffset != cutoutOffset;
}
