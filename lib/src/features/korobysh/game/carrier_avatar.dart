import 'package:flutter/widgets.dart';

/// The chat shows the patience meter separately. This portrait mirrors it.
class CarrierAvatar extends StatelessWidget {
  const CarrierAvatar({super.key, required this.patience, this.size = 52})
    : assert(patience >= 0 && patience <= 4);

  final int patience;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _Driver(patience)),
  );
}

class _Driver extends CustomPainter {
  const _Driver(this.patience);
  final int patience;

  static const _sky = [
    0xffff6251,
    0xffff9355,
    0xffffcf65,
    0xff8de3cf,
    0xff5bd9ce,
  ];
  static const _ink = 0xff152f3a, _hair = 0xff512e2b, _milk = 0xfffffae8;
  static const _sun = 0xffffc344, _teal = 0xff07726e;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = size.shortestSide / 100;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-50, -50);
    canvas.clipPath(Path()..addOval(const Rect.fromLTWH(0, 0, 100, 100)));

    final brush = Paint();
    void oval(double x, double y, double rx, double ry, int color) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2),
        brush..color = Color(color),
      );
    }

    void fill(Path path, int color) =>
        canvas.drawPath(path, brush..color = Color(color));
    void curve(Offset a, Offset control, Offset b, int color, double width) {
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(control.dx, control.dy, b.dx, b.dy),
        brush
          ..color = Color(color)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width,
      );
      brush.style = PaintingStyle.fill;
    }

    final mood = patience - 2.0;
    canvas.drawColor(Color(_sky[patience]), BlendMode.srcOver);
    oval(42, 101, 62, 48, 0x38ffffff);
    // Work jacket, reflective piping and neckline.
    oval(50, 109, 45, 29, _ink);
    oval(50, 109, 41, 26, 0xffef792a);
    oval(50, 101, 18, 25, _teal);
    for (final side in [-1.0, 1.0]) {
      final x = 50 + side * 24;
      curve(
        Offset(x, 86),
        Offset(x - side * 3, 93),
        Offset(x - side * 4, 101),
        _milk,
        5,
      );
    }

    // Warm rim and shadow under the cap.
    oval(50, 53, 35, 39, _ink);
    oval(50, 54, 32, 35, 0xffd36f42);
    oval(49, 54, 30, 32, 0xffffb16e);
    oval(49, 48, 29, 29, 0xffffc88d);
    oval(50, 35, 32, 7, 0x42933f2f);

    for (final side in [-1.0, 1.0]) {
      final x = 50 + side * 13;
      oval(50 + side * 21, 61, 7, 4.5, patience <= 1 ? 0xfff5774b : 0xffffa067);
      oval(x, 53, 8, 7, _milk);
      final gaze = x - side * 1.4 + (patience == 1 ? 2 : 0);
      oval(gaze, 53, 4.6, 6, _ink);
      oval(gaze - 1.3, 51, 1.5, 1.5, _milk);
      curve(
        Offset(x - side * 7, 44 - mood * 2),
        Offset(x, 42 - mood * 2),
        Offset(x + side * 7, 43 + mood * 1.5),
        _hair,
        4.6,
      );
    }

    // Smile and moustache droop together as the driver loses patience.
    if (mood > 0) {
      oval(50, 72, 11, 5 + mood, _hair);
      oval(50, 75 + mood, 5, 2, 0xfff98677);
      oval(50, 71, 9, 3, _milk);
    } else {
      curve(
        Offset(42, 74 - mood),
        Offset(50, 74 + mood * 2),
        Offset(58, 74 - mood),
        _hair,
        3.6,
      );
    }
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(50, 0);
      canvas.scale(side, 1);
      fill(
        Path()
          ..moveTo(-2, 63)
          ..cubicTo(9, 54, 14, 68, 23, 66 - mood * 2)
          ..cubicTo(21, 74, 7, 74, -2, 67)
          ..close(),
        _hair,
      );
      canvas.restore();
    }
    oval(50, 60, 8, 6, 0xffea8352);
    oval(49, 58, 7, 4, 0xffffac70);
    oval(47, 57, 3, 1.5, 0xffffdaa3);

    // Headset, boom mic and the driver's peaked cap.
    for (final x in [14.0, 86.0]) {
      oval(x, 55, 8, 15, _ink);
      oval(x, 55, 4, 10, _sun);
    }
    curve(
      const Offset(86, 61),
      const Offset(85, 79),
      const Offset(67, 79),
      _ink,
      4,
    );
    oval(67, 79, 7, 4.5, _ink);
    oval(65, 78, 2, 1.5, 0xff7fdfcf);
    oval(50, 7, 6, 4, _ink);
    fill(
      Path()
        ..moveTo(15, 37)
        ..cubicTo(14, -5, 86, -5, 85, 37)
        ..close(),
      _ink,
    );
    fill(
      Path()
        ..moveTo(18, 34)
        ..cubicTo(20, 0, 80, 0, 82, 34)
        ..close(),
      _teal,
    );
    fill(
      Path()
        ..moveTo(29, 32)
        ..cubicTo(32, 1, 68, 1, 71, 32)
        ..close(),
      0xff109b91,
    );
    // Twin chevrons on the front panel.
    for (final x in [41.0, 51.0]) {
      fill(
        Path()
          ..moveTo(x, 15)
          ..relativeLineTo(7, 0)
          ..relativeLineTo(5, 6)
          ..relativeLineTo(-5, 6)
          ..relativeLineTo(-7, 0)
          ..relativeLineTo(5, -6)
          ..close(),
        _sun,
      );
    }
    curve(
      const Offset(17, 37),
      const Offset(50, 26),
      const Offset(83, 37),
      _ink,
      8,
    );
    curve(
      const Offset(17, 35),
      const Offset(50, 24),
      const Offset(83, 35),
      _sun,
      4,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Driver oldDelegate) => patience != oldDelegate.patience;
}
