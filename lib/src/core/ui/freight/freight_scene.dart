import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import '../../../app/theme/web_cjk_font.dart';

part 'freight_banner.dart';
part 'freight_launch.dart';
part 'freight_port.dart';
part 'freight_truck.dart';
part 'shop_banner_scene.dart';
part 'shop_scene.dart';

abstract class JourneyScene extends CustomPainter {
  JourneyScene({required this.progress}) : super(repaint: progress);

  final Animation<double> progress;
  static const coveredAt = .25;
  static const revealAt = .74;

  void dispose();
}

/// The reveal and the truck share a clock, including on browser resize.
/// Scene coordinates are 1000 units high. A tractor and trailer are 1000 wide.
class FreightScene extends JourneyScene {
  FreightScene({
    required super.progress,
    required this.toPost,
    required String title,
  }) : _sign = _freightSign(title, toPost);

  final bool toPost;
  final TextPainter _sign;

  static const coveredAt = JourneyScene.coveredAt;
  static const _revealAt = JourneyScene.revealAt;

  @override
  void dispose() => _sign.dispose();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress.value;
    if (t <= 0 || t >= 1) return;
    final scale = size.height / 1000;
    final w = size.width / scale;
    final length = math.min(w * .91, 960.0);
    final road = 670 + length * .086;
    final distance = (w * .58 + 1120) * t;
    final arrive = ((.40 - t) / .36).clamp(0.0, 1.0);
    final depart = ((t - .60) / .36).clamp(0.0, 1.0);
    final x =
        w * (.5 + (t - .5) * .29) +
        (.48 * w + .51 * length) *
            (depart * depart * depart - arrive * arrive * arrive);

    canvas.save();
    canvas.scale(scale);
    if (!toPost) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final scene = _Illustration(canvas, toPost);
    if (t < coveredAt || t > _revealAt) {
      final entering = t < coveredAt;
      final u = entering ? t / coveredAt : (t - _revealAt) / (1 - _revealAt);
      scene.wipe(w, u, entering);
    }
    scene.port(w, t, road, distance);
    scene.highway(w, road, distance, x, length);
    canvas.translate(x - length / 2, road);
    canvas.scale(length / 1000);
    scene.truck((distance + x) * 1000 / length, t, _sign);
    canvas.restore();
  }

  @override
  bool shouldRepaint(FreightScene oldDelegate) => oldDelegate != this;
}

TextPainter _freightSign(String title, bool toPost) => TextPainter(
  text: TextSpan(
    text: title,
    style: TextStyle(
      fontFamily: 'Gilroy',
      fontFamilyFallback:
          webCjkFallback ?? const ['PingFang SC', 'Noto Sans CJK SC'],
      fontWeight: FontWeight.w900,
      fontSize: 105,
      height: 1,
      color: toPost ? const Color(0xffc0ffdf) : const Color(0xff251b32),
    ),
  ),
  textDirection: TextDirection.ltr,
)..layout();

class _Illustration {
  _Illustration(this.canvas, this.night);
  final Canvas canvas;
  final bool night;
  final _paint = Paint();

  Color get accent => night ? const Color(0xffa0f3c8) : const Color(0xffffae58);
  Color get light => night ? const Color(0xffcefff0) : const Color(0xffffedbf);
  Color get dark => night ? const Color(0xff071a25) : const Color(0xff1f1b36);

  Paint ink(Color color) => _paint
    ..shader = null
    ..style = PaintingStyle.fill
    ..color = color;

  void box(double x, double y, double w, double h, Color color) =>
      canvas.drawRect(Rect.fromLTWH(x, y, w, h), ink(color));

  void line(
    double x,
    double y,
    double dx,
    double dy,
    double width,
    Color color,
  ) {
    canvas.drawLine(
      Offset(x, y),
      Offset(dx, dy),
      ink(color)..strokeWidth = width,
    );
  }

  Paint gradient(Rect rect, List<Color> colors, {bool across = false}) =>
      ink(const Color(0xffffffff))
        ..shader = LinearGradient(
          begin: across ? Alignment.centerLeft : Alignment.topCenter,
          end: across ? Alignment.centerRight : Alignment.bottomCenter,
          colors: colors,
        ).createShader(rect);

  void glow(double x, double y, double rx, double ry, Color color) {
    const bounds = Rect.fromLTRB(-1, -1, 1, 1);
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(rx, ry);
    canvas.drawOval(
      bounds,
      ink(const Color(0xffffffff))
        ..shader = RadialGradient(
          colors: [color, color.withAlpha(0)],
        ).createShader(bounds),
    );
    canvas.restore();
  }

  Path wipe(double w, double u, bool entering) {
    final tilt = math.min(w * .37, 300.0);
    final edge = (w + 2 * tilt) * Curves.easeInOut.transform(u) - tilt / 2;
    final side = entering ? -1.0 : 1.0;
    Path band(double a, double b) => Path()
      ..moveTo(edge + a, 0)
      ..lineTo(edge + b, 0)
      ..lineTo(edge + b - tilt, 1000)
      ..lineTo(edge + a - tilt, 1000)
      ..close();
    canvas.drawPath(
      band(-side * tilt * .46, side * 3),
      ink(accent.withAlpha(68)),
    );
    canvas.drawPath(band(-side * tilt * .29, side * 3), ink(dark));
    canvas.drawPath(band(-side * tilt * .15, side * 3), ink(accent));
    canvas.drawPath(band(-side * 4, side * 3), ink(light));
    final mask = band(0, side * (w + 2 * tilt));
    canvas.clipPath(mask);
    return mask;
  }
}
