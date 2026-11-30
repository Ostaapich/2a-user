import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'agent_palette.dart';
import 'app_colors.dart';

class CargoIcon extends StatelessWidget {
  const CargoIcon(
    this.name, {
    super.key,
    this.color,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.colorMapper,
  });

  final String name;
  final Color? color;
  final double? width;
  final double? height;
  final BoxFit fit;
  final ColorMapper? colorMapper;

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
    excludeFromSemantics: true,
  );
}

/// Colours and type from Pixso's Cargo home and menu.
class CargoDesign {
  const CargoDesign(this.context);
  final BuildContext context;

  AgentPalette? get palette => AgentPalette.of(context);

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

  BoxDecoration box({Color? color, double radius = 16}) => BoxDecoration(
    color: color ?? surface,
    border: Border.all(color: border),
    borderRadius: BorderRadius.circular(radius),
  );

  ButtonStyle outline({Color? fill, double radius = 11, double height = 44}) =>
      OutlinedButton.styleFrom(
        backgroundColor: fill ?? surface,
        foregroundColor: ink,
        minimumSize: Size(0, height),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        side: BorderSide(color: border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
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
          borderRadius: BorderRadius.circular(radius),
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
  }) : assert(dashLength > 0);
  final Color background;
  final double height;
  final double lineInset;
  final double strokeWidth;
  final double dashLength;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: CustomPaint(
      painter: _PerforationPainter(
        CargoDesign(context).border,
        background,
        lineInset,
        strokeWidth,
        dashLength,
      ),
    ),
  );
}

class _PerforationPainter extends CustomPainter {
  const _PerforationPainter(
    this.border,
    this.background,
    this.lineInset,
    this.strokeWidth,
    this.dashLength,
  );
  final Color border;
  final Color background;
  final double lineInset;
  final double strokeWidth;
  final double dashLength;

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
    canvas.drawCircle(Offset(0, middle), 5, paint);
    canvas.drawCircle(Offset(size.width, middle), 5, paint);
  }

  @override
  bool shouldRepaint(_PerforationPainter previous) =>
      previous.border != border ||
      previous.background != background ||
      previous.lineInset != lineInset ||
      previous.strokeWidth != strokeWidth ||
      previous.dashLength != dashLength;
}
