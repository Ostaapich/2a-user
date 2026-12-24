part of 'freight_scene.dart';

class ShopBannerScene extends CustomPainter {
  ShopBannerScene(this.progress) : super(repaint: progress);

  final Animation<double> progress;
  static const background = Color(0xff241943);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final scale = math.min(size.height / 72, size.width / 170);
    final width = size.width / scale;
    canvas.translate(0, size.height - 72 * scale);
    canvas.scale(scale);
    final art = _Illustration(canvas, true);
    final trip = progress.value;
    final phase = trip % 1;
    final center = width * .5 - 7;
    art.glow(center, 48, width * .72, 85, const Color(0xff9861ff));
    for (var i = 0; i * 23 < width; i++) {
      final x = i * 23.0;
      final y = 16.0 + (i * 19) % 31;
      art.box(x, y, 21, 57 - y, const Color(0x66301c63));
      for (double row = y + 4; row < 55; row += 6) {
        art.box(x + 4, row, 5, 2, const Color(0x777a8dff));
        art.box(x + 12, row, 5, 2, const Color(0x88ef95ff));
      }
    }
    art.box(0, 56, width, 16, background);
    art.box(0, 56, width, 2, const Color(0xfff9cbff));
    art.box(0, 68, width, 1, const Color(0xff8a63ce));
    final pitch = math.max(160.0, (width / 16).ceil() * 16.0);
    for (double x = trip * pitch % 16 - 16; x < width; x += 16) {
      art.line(x, 66, x + 5, 60, 6, const Color(0xff9964e7));
    }
    // Groups repeat one belt pitch apart so a replay starts at the parked frame.
    final first = (center + trip * pitch) % pitch - pitch;
    for (double x = first; x < width + pitch; x += pitch) {
      for (double offset = 102; offset <= pitch - 80; offset += 64) {
        _parcel(art, x + offset, offset % 128 < 64 ? 22 : 30);
      }
      if (x < -60 || x > width + 60) continue;
      canvas.save();
      canvas.translate(x, 56);
      if (width < 220) canvas.scale(.78);
      _bag(
        art,
        -34,
        .78,
        const Color(0xff87fff2),
        const Color(0xff09b5c4),
        const Color(0xff157096),
      );
      _bag(
        art,
        32,
        .72,
        const Color(0xffffea86),
        const Color(0xffff922f),
        const Color(0xffc24e32),
      );
      _bag(
        art,
        0,
        1,
        const Color(0xffff95a4),
        const Color(0xfffc335e),
        const Color(0xffae2556),
      );
      _heart(art);
      canvas.restore();
    }
    for (final (x, y, r) in [
      (center - 47, 12.0, 4.0),
      (center + 29, 11.0, 5.0),
      (center + 56, 22.0, 3.0),
    ]) {
      final radius = r * (1 + .45 * math.sin(phase * math.pi * 4 + x));
      art.glow(x, y, 12, 12, const Color(0xaaffcb76));
      canvas.drawPath(
        Path()
          ..moveTo(x, y - radius)
          ..quadraticBezierTo(x, y, x + radius, y)
          ..quadraticBezierTo(x, y, x, y + radius)
          ..quadraticBezierTo(x, y, x - radius, y)
          ..quadraticBezierTo(x, y, x, y - radius),
        art.ink(const Color(0xfffffbd2)),
      );
    }
    final beam = width * phase;
    art.glow(
      beam,
      32,
      23,
      56,
      Color.fromARGB((165 * math.sin(phase * math.pi)).round(), 137, 255, 255),
    );
    final fade = Rect.fromLTWH(
      0,
      72 - size.height / scale,
      width,
      size.height / scale,
    );
    canvas.drawRect(
      fade,
      Paint()
        ..shader = LinearGradient(
          colors: [
            background,
            background.withAlpha(0),
            background.withAlpha(0),
            background,
          ],
          stops: [18 / width, 46 / width, 1 - 62 / width, 1 - 24 / width],
        ).createShader(fade),
    );
    canvas.restore();
  }

  static void _heart(_Illustration art) {
    art.canvas.drawPath(
      Path()
        ..moveTo(2, -11)
        ..cubicTo(-16, -22, -3, -29, 2, -23)
        ..cubicTo(7, -29, 20, -22, 2, -11),
      art.ink(const Color(0xfffff5ee)),
    );
  }

  static void _parcel(_Illustration art, double x, double height) {
    final y = 56 - height;
    final face = Rect.fromLTWH(x - 16, y, 36, height);
    art.canvas.drawRect(
      face,
      art.gradient(face, const [Color(0xffffcf91), Color(0xffd78559)]),
    );
    art.box(x - 24, y, 8, height, const Color(0xffaa574a));
    art.box(x - 2, y, 7, 9, const Color(0xfffff1bc));
    art.box(x + 3, 44, 14, 9, const Color(0xfffff1de));
    for (final bar in [5, 7, 10, 11, 14]) {
      art.box(x + bar, 46, 1, 5, background);
    }
  }

  static void _bag(
    _Illustration art,
    double x,
    double scale,
    Color top,
    Color bottom,
    Color side,
  ) {
    final canvas = art.canvas;
    canvas.save();
    canvas.translate(x, 0);
    canvas.scale(scale);
    art.glow(0, 0, 32, 4, const Color(0xbb180c3a));
    canvas.drawPath(
      Path()
        ..moveTo(-19, -36)
        ..lineTo(-13, -36)
        ..lineTo(-15, 0)
        ..lineTo(-24, -2)
        ..close(),
      art.ink(side),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-13, -36)
        ..lineTo(17, -36)
        ..lineTo(21, 0)
        ..lineTo(-15, 0)
        ..close(),
      art.gradient(const Rect.fromLTWH(-15, -36, 36, 36), [top, bottom]),
    );
    art.line(-13, -36, 17, -36, 1, const Color(0xddffffff));
    final handles = Path()
      ..moveTo(-6, -30)
      ..cubicTo(-7, -55, 11, -55, 10, -30);
    canvas.drawPath(
      handles,
      art.ink(side)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      handles,
      art.ink(const Color(0xfffff1cd))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShopBannerScene oldDelegate) =>
      progress != oldDelegate.progress;
}
