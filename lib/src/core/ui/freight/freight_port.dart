part of 'freight_scene.dart';

extension _Port on _Illustration {
  void port(
    double w,
    double t,
    double road,
    double distance, {
    bool sunrise = false,
  }) {
    const horizon = 548.0;
    final sun = w * (sunrise ? .81 : .71) - 34 * (t - .5);
    final radius = math.min(w * .158, 95.0);
    final sky = Rect.fromLTRB(0, 0, w, horizon);
    canvas.drawRect(
      sky,
      gradient(
        sky,
        sunrise
            ? const [
                Color(0xff152752),
                Color(0xff6973a5),
                Color(0xffef937b),
                Color(0xffffe49c),
              ]
            : night
            ? const [
                Color(0xff071429),
                Color(0xff092f4e),
                Color(0xff248e8f),
                Color(0xfff0ffc0),
              ]
            : const [
                Color(0xff322852),
                Color(0xff9c536f),
                Color(0xffff885b),
                Color(0xffffdf8a),
              ],
      ),
    );
    glow(
      sun,
      356,
      510,
      430,
      night ? const Color(0x7952ffd0) : const Color(0x88ffb650),
    );
    for (var i = 1; i <= w / 13; i++) {
      final x = ((i * i * 131 + i * 47.47) - t * 8) % w;
      final y = (i * 93.47 + i * i * 74) % 294;
      final size = i % 5 == 1 ? 1.64 : .91;
      canvas.drawCircle(
        Offset(x, y),
        size,
        ink(light.withAlpha(night ? 192 : 85)),
      );
      if (night && i % 9 == 1) {
        final r = 4 + 1.5 * math.sin(8 * t + i);
        glow(x, y, r * 2, r * 2, light.withAlpha(77));
        line(x - r, y, x + r, y, 1, light);
        line(x, y - r, x, y + r, 1, light);
      }
    }
    final disc = Rect.fromCircle(center: Offset(sun, 350), radius: radius);
    glow(sun, 350, radius * 1.7, radius * 1.7, light);
    canvas.drawCircle(
      disc.center,
      radius,
      gradient(disc, [
        const Color(0xffffffff),
        night ? light : const Color(0xffffda73),
      ]),
    );
    // Wisps pass between the sun and the viewer.
    for (var i = 0; i < 10; i++) {
      final x = (i * 317.9 - distance * .05) % (w + 460) - 230;
      final y = 212 + i * 72.5 % 216;
      final strip = Rect.fromLTWH(x - 180, y, 375, 8 + i % 3 * 3.0);
      canvas.drawPath(
        Path()
          ..moveTo(strip.left, y)
          ..lineTo(x, strip.bottom)
          ..lineTo(strip.right, y + 2)
          ..lineTo(x + 63, y)
          ..lineTo(x + 30, y - 3)
          ..close(),
        gradient(strip, [
          light.withAlpha(0),
          light.withAlpha(81),
          light.withAlpha(0),
        ], across: true),
      );
    }
    _plane(w, t);
    _ridge(
      w,
      distance * .027,
      409,
      night ? const Color(0xff59ac9b) : const Color(0xffe7805e),
    );
    _ridge(
      w,
      distance * .058 + 377,
      454,
      night ? const Color(0xff337d7b) : const Color(0xffa7575c),
    );
    _skyline(w, distance * .085);
    for (
      double x =
          (w * .25 - (sunrise ? distance * .13 : (t - .5) * 166)) % 830 - 830;
      x < w + 200;
      x += 830
    ) {
      _crane(x, horizon, 1.03);
      _crane(x + 194, horizon, .69);
    }

    final water = Rect.fromLTRB(0, horizon, w, road);
    canvas.drawRect(
      water,
      gradient(
        water,
        night
            ? const [Color(0xff419f98), Color(0xff1a4554), Color(0xff0e2236)]
            : const [Color(0xffdb7361), Color(0xff66375b), Color(0xff302341)],
      ),
    );
    glow(sun, horizon + 28, radius * 1.75, 68, light.withAlpha(150));
    for (int i = 0; i < 26; i++) {
      final y = horizon + (i * 37.0 + 3) % 90;
      final dx = (i * 23.3 + t * 8) % 120;
      box(sun - 90 + dx, y, 10 + i * 17.1 % 72, 1.35, light.withAlpha(132));
    }
    for (double x = -distance * .16 % 460 - 460; x < w; x += 460) {
      for (var i = 0; i < 9; i++) {
        box(x + i * 51, horizon - 5, 3.5, 3, light);
        box(
          x + i * 51 - 9,
          horizon + 6 + i * 23.0 % 70,
          32,
          1.6,
          light.withAlpha(109),
        );
      }
    }
  }

  void _plane(double w, double t) {
    final x = w * (.04 + .76 * t);
    final y = 287 - t * 242 + t * t * 55;
    _flight(x, y, math.max(w, 700.0), w < 700 ? .8 : 1.12);
  }

  void _flight(double x, double y, double length, double scale) {
    for (final delta in [0.0, 7.0]) {
      final path = Path()
        ..moveTo(x - length, y + 185 + delta)
        ..quadraticBezierTo(x - length * .44, y + 165 + delta, x, y + delta)
        ..quadraticBezierTo(
          x - length * .44,
          y + 175 + delta,
          x - length,
          y + 195 + delta,
        )
        ..close();
      canvas.drawPath(
        path,
        gradient(Rect.fromLTRB(x - length, y, x, y + 196), [
          light.withAlpha(0),
          light.withAlpha(180),
        ], across: true),
      );
    }
    canvas.save();
    canvas.translate(x, y + 3);
    canvas.rotate(-math.atan(373 / length));
    canvas.scale(scale);
    canvas.drawPath(
      Path()
        ..moveTo(-6, 3)
        ..lineTo(-14, -11)
        ..lineTo(-9, -11)
        ..lineTo(2, -2)
        ..lineTo(21, -2)
        ..lineTo(6, -18)
        ..lineTo(13, -18)
        ..lineTo(38, -2)
        ..lineTo(52, -2)
        ..quadraticBezierTo(66, 2, 52, 5)
        ..lineTo(39, 5)
        ..lineTo(11, 22)
        ..lineTo(5, 22)
        ..lineTo(22, 5)
        ..lineTo(2, 5)
        ..lineTo(-9, 11)
        ..lineTo(-13, 11)
        ..close(),
      ink(light),
    );
    for (double i = 7; i <= 46; i += 5) {
      canvas.drawCircle(Offset(i, 1.5), 1, ink(dark.withAlpha(168)));
    }
    line(-7, -8, -1, -2, 2, accent);
    glow(52, 2, 13, 8, light);
    canvas.restore();
  }

  void _ridge(double w, double distance, double y, Color color) {
    final path = Path()..moveTo(-750, 550);
    for (double x = -distance % 750 - 750; x <= w; x += 750) {
      path
        ..lineTo(x, y + 15)
        ..lineTo(x + 93, y - 16)
        ..lineTo(x + 115, y - 12)
        ..lineTo(x + 148, y - 24)
        ..lineTo(x + 259, y + 11)
        ..lineTo(x + 295, y + 7)
        ..lineTo(x + 408, y + 38)
        ..lineTo(x + 535, y + 17)
        ..lineTo(x + 573, y + 22)
        ..lineTo(x + 657, y - 9)
        ..lineTo(x + 750, y + 15);
    }
    canvas.drawPath(
      path
        ..lineTo(w + 750, 550)
        ..close(),
      ink(color),
    );
  }

  void _skyline(double w, double distance) {
    final city = night ? const Color(0xff225261) : const Color(0xff6d3851);
    for (double x = -distance % 636 - 636; x < w; x += 636) {
      for (int i = 0; i < 18; i++) {
        final left = x + i * 35;
        if (left < -55 || left > w) continue;
        final h = 16 + i * 37.4 % 69;
        final y = 548 - h;
        box(left, y, 42, h, city);
        box(left + 3, y - 6, 17, 8, city);
        if (i % 4 == 1) line(left + 12, y - 27, left + 12, y, 2, city);
        for (int j = 0; j < 4; j++) {
          box(
            left + 6 + j * 6,
            y + 5 + (i + j * 3) % 4 * 3,
            3,
            1.7,
            light.withAlpha(139),
          );
        }
      }
    }
    box(0, 536, w, 12, dark);
  }

  void _crane(double x, double y, double scale) {
    canvas.save();
    canvas.translate(x, y);
    canvas.scale(scale);
    final steel = night ? const Color(0xff123847) : const Color(0xff382943);
    line(-49, 0, -8, -122, 12, steel);
    line(47, 0, 13, -122, 10, steel);
    line(-38, -35, 37, -35, 9, steel);
    line(0, -88, 0, -212, 10, steel);
    line(-87, -128, 175, -128, 8, steel);
    for (final anchor in [-82.0, 77.0, 167.0]) {
      line(0, -208, anchor, -131, 2.4, steel);
    }
    box(-88, -149, 55, 21, steel);
    box(-52, -125, 27, 21, steel);
    box(-48, -122, 18, 6, light.withAlpha(179));
    box(94, -127, 28, 7, steel);
    line(101, -123, 101, -74, 1.8, steel);
    line(115, -123, 115, -74, 1.8, steel);
    box(77, -80, 62, 24, steel);
    for (double k = 82; k < 136; k += 6) {
      box(k, -77, 2, 18, const Color(0x26ffffff));
    }
    for (final point in const [Offset(0, -213), Offset(172, -131)]) {
      glow(point.dx, point.dy, 11, 11, const Color(0xffff7849));
      canvas.drawCircle(point, 2, ink(const Color(0xffffe097)));
    }
    canvas.restore();
  }
}

extension _Highway on _Illustration {
  void highway(
    double w,
    double road,
    double distance,
    double x,
    double length,
  ) {
    final top = road - length * .06;
    final rail = dark;
    final edge = night ? const Color(0xff4ea098) : const Color(0xffd97c64);
    final asphalt = Rect.fromLTRB(0, top, w, 1000);
    canvas.drawRect(
      asphalt,
      gradient(asphalt, [dark, const Color(0xff090f20)]),
    );
    for (double i = -distance % 126 - 126; i < w; i += 126) {
      box(i, top - 46, 9, 47, rail);
      box(i + 6, top - 46, 3, 47, edge);
      box(i, top - 47, 13, 4, light);
      glow(i, top - 45, 39, 9, accent.withAlpha(129));
    }
    box(0, top - 40, w, 8, rail);
    box(0, top - 40, w, 2, edge);
    box(0, top - 18, w, 5, rail);
    box(0, top - 18, w, 1.2, edge);
    box(0, top, w, 3, edge);
    box(0, top + 8, w, 2, light.withAlpha(125));
    glow(x, road + 22, length * .86, 94, accent.withAlpha(86));
    for (var i = 0; i < 16; i++) {
      final y = road + 12 + i * 41.6 % 203;
      final start =
          (97.3 * i - distance * (1 + (y - road) / 300)) % (w + 330) - 330;
      box(start, y, 120 + i * 137.0 % 204, 1.1 + (i % 3), accent.withAlpha(56));
    }
    for (double i = -distance * 1.4 % 556 - 556; i < w; i += 556) {
      canvas.drawPath(
        Path()
          ..moveTo(i, road + 87)
          ..relativeLineTo(252, 0)
          ..relativeLineTo(-30, 10)
          ..relativeLineTo(-252, 0)
          ..close(),
        ink(light.withAlpha(197)),
      );
    }
    box(0, road + 161, w, 5, edge);
    box(0, road + 174, w, 2, accent);
    final front = Rect.fromLTRB(0, road + 176, w, 1000);
    canvas.drawRect(front, gradient(front, [dark, const Color(0xff070d19)]));
    for (double i = -distance * 2.2 % 762 - 762; i < w; i += 762) {
      box(i, road + 204, 383, 7, accent.withAlpha(61));
      box(i + 46, road + 234, 430, 3, edge.withAlpha(99));
    }
  }
}
