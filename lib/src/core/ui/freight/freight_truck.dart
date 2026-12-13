part of 'freight_scene.dart';

extension _Truck on _Illustration {
  static const _rubber = Color(0xff070c17);
  static const _steel = Color(0xff516276);
  static const _silver = Color(0xffc0d2d9);
  static const _red = Color(0xffff4335);
  static const _amber = Color(0xffffba5c);

  void truck(
    double travel,
    double t,
    TextPainter? sign, {
    double lift = 0,
    double? suspension,
    double speed = 1,
  }) {
    canvas.drawOval(const Rect.fromLTWH(-24, -26, 1068, 45), ink(_rubber));
    glow(1030, 3, 285, 24, light.withAlpha(106));
    glow(0, 0, 210, 17, _red.withAlpha(110));
    final beams = Path()
      ..moveTo(982, -67)
      ..lineTo(1480, -56)
      ..lineTo(1480, 21)
      ..lineTo(982, -48)
      ..close();
    canvas.drawPath(
      beams,
      gradient(const Rect.fromLTWH(985, -68, 490, 80), [
        light.withAlpha(159),
        light.withAlpha(0),
      ], across: true),
    );

    canvas.save();
    canvas.translate(0, suspension ?? math.sin(t * math.pi * 13) * 1.45);
    box(6, -98, 759, 47, _rubber);
    box(31, -70, 191, 39, _rubber);
    box(626, -63, 137, 34, _rubber);
    box(782, -70, 206, 39, _rubber);
    box(28, -65, 943, 29, _rubber);
    box(606, -76, 324, 15, _steel);
    box(762, -251, 17, 185, _rubber);
    box(767, -249, 3, 153, _silver);
    const tank = Rect.fromLTWH(266, -77, 283, 52);
    canvas.drawRRect(
      RRect.fromRectAndRadius(tank, const Radius.circular(7)),
      gradient(tank, const [_steel, _silver, _steel, _rubber]),
    );
    for (final x in [283.0, 516.0]) {
      box(x, -77, 10, 52, _rubber);
      box(x, -77, 3, 48, _steel);
    }
    for (final y in [-65.0, -40.0]) {
      box(234, y, 375, 9, _steel);
      box(234, y, 375, 2, _silver);
    }
    if (sign == null) {
      box(0, -92, 754, 9, _steel);
      box(0, -92, 754, 3, _silver);
    }
    canvas.save();
    canvas.translate(0, -lift);
    _trailer(sign, t);
    canvas.restore();
    _cab();
    canvas.restore();

    // Angular travel follows the road AND the truck's movement in the frame.
    for (final x in [58.0, 134.0, 210.0, 650.0, 728.0, 902.0]) {
      _wheel(x, travel / 34);
    }
    _lamps(speed, lift);
  }

  void _trailer(TextPainter? sign, double t) {
    const bounds = Rect.fromLTWH(0, -308, 753, 222);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bounds, const Radius.circular(5)),
      gradient(
        bounds,
        sign == null
            ? const [Color(0xff82c2dc), Color(0xff286197), Color(0xff183769)]
            : night
            ? const [Color(0xff398176), Color(0xff124542), Color(0xff0e2b33)]
            : const [Color(0xffffd379), Color(0xffffab49), Color(0xffed5a2f)],
      ),
    );
    for (double x = 18; x < 740; x += 23) {
      box(x, -296, 9, 191, const Color(0x17000000));
      box(x + 9, -296, 2.5, 191, const Color(0x27ffffff));
    }
    for (final x in [2.0, 737.0]) {
      box(x, -305, 14, 209, dark.withAlpha(125));
      box(x, -305, 2, 209, light.withAlpha(168));
      for (final y in [-302.0, -117.0]) {
        box(x + 3, y, 9, 11, _rubber);
        box(x + 3, y + 9, 9, 2, _silver);
      }
    }
    box(3, -308, 747, 4, light);
    box(3, -298, 747, 2, light.withAlpha(127));
    box(0, -102, 752, 13, _steel);
    box(0, -102, 752, 3, _silver);
    box(0, -91, 752, 5, _rubber);
    for (double x = 9; x < 730; x += 64) {
      box(x, -98, 53, 4, _silver);
      box(x, -98, 18, 4, _red);
    }
    if (sign != null) _wordmark(sign);
    final glint = (t - .26) * 2010;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawPath(
      Path()
        ..moveTo(glint, -306)
        ..relativeLineTo(143, 0)
        ..relativeLineTo(-127, 201)
        ..relativeLineTo(-143, 0)
        ..close(),
      gradient(Rect.fromLTWH(glint - 125, -306, 268, 201), const [
        Color(0x00ffffff),
        Color(0x1cffffff),
        Color(0x00ffffff),
      ], across: true),
    );
    canvas.restore();
  }

  void _wordmark(TextPainter sign) {
    // Keep the brand readable when the vehicle heads in the opposite direction.
    canvas.save();
    final scale = math.min(1.04, 435 / sign.width);
    canvas.translate(375, -200);
    if (!night) canvas.scale(-1, 1);
    canvas.translate((435 - scale * sign.width) / 2, 0);
    canvas.skew(-.14, 0);
    final brand = night ? const Color(0xffc0ffdf) : const Color(0xff251b32);
    final logo = Path()
      ..moveTo(-273, -22)
      ..lineTo(-228, -45)
      ..lineTo(-183, -22)
      ..lineTo(-183, 25)
      ..lineTo(-228, 48)
      ..lineTo(-273, 25)
      ..close()
      ..moveTo(-273, -22)
      ..lineTo(-228, 1)
      ..lineTo(-183, -22)
      ..moveTo(-228, 1)
      ..lineTo(-228, 48)
      ..moveTo(-251, -33)
      ..lineTo(-206, -11);
    canvas.drawPath(
      logo,
      ink(brand)
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 9,
    );
    canvas.translate(-148, 0);
    canvas.scale(scale);
    sign.paint(canvas, Offset(0, -sign.height * .49));
    canvas.restore();
  }

  void _cab() {
    final body = Path()
      ..moveTo(781, -285)
      ..quadraticBezierTo(781, -300, 794, -300)
      ..lineTo(857, -297)
      ..quadraticBezierTo(931, -287, 952, -226)
      ..lineTo(971, -164)
      ..lineTo(985, -151)
      ..quadraticBezierTo(996, -142, 996, -124)
      ..lineTo(996, -46)
      ..lineTo(987, -28)
      ..lineTo(944, -28)
      ..quadraticBezierTo(939, -90, 899, -81)
      ..quadraticBezierTo(858, -80, 856, -28)
      ..lineTo(780, -28)
      ..close();
    final paint = gradient(
      body.getBounds(),
      night
          ? const [
              Color(0xfff7ffeb),
              Color(0xffabf9ce),
              Color(0xff36c7a4),
              Color(0xff117679),
            ]
          : const [
              Color(0xfffffff1),
              Color(0xffffe9be),
              Color(0xffe69868),
              Color(0xff994956),
            ],
    );
    canvas.drawPath(body, paint);
    canvas.save();
    canvas.clipPath(body);
    box(785, -300, 6, 238, const Color(0x9dffffff));
    box(802, -300, 4, 259, dark.withAlpha(83));
    box(814, -231, 3, 205, dark.withAlpha(105));
    box(821, -228, 145, 3, light);
    canvas.drawPath(
      Path()
        ..moveTo(780, -136)
        ..lineTo(990, -116)
        ..lineTo(990, -107)
        ..lineTo(827, -115)
        ..lineTo(776, -73)
        ..close(),
      ink(dark),
    );
    canvas.drawPath(
      Path()
        ..moveTo(780, -87)
        ..lineTo(839, -116)
        ..lineTo(879, -113)
        ..lineTo(783, -45)
        ..close(),
      ink(light),
    );
    box(777, -49, 219, 23, dark);
    box(783, -47, 72, 2, _silver);
    box(782, -39, 71, 3, _steel);
    canvas.restore();

    final glass = Path()
      ..moveTo(853, -224)
      ..lineTo(947, -224)
      ..lineTo(969, -154)
      ..lineTo(851, -160)
      ..quadraticBezierTo(841, -161, 841, -173)
      ..lineTo(841, -211)
      ..quadraticBezierTo(841, -224, 853, -224);
    canvas.drawPath(
      glass,
      gradient(glass.getBounds(), [_steel, dark, _rubber]),
    );
    canvas.drawPath(
      Path()
        ..moveTo(877, -220)
        ..lineTo(913, -220)
        ..lineTo(867, -164)
        ..lineTo(851, -165)
        ..lineTo(848, -182)
        ..close(),
      ink(light.withAlpha(54)),
    );
    line(916, -225, 939, -153, 10, _rubber);
    line(922, -226, 945, -154, 2, light);
    line(962, -207, 975, -159, 4, light);
    box(836, -149, 21, 5, dark);
    line(941, -162, 941, -116, 2, dark.withAlpha(146));
    box(913, -192, 20, 5, _rubber);
    canvas.drawRRect(
      RRect.fromLTRBR(909, -202, 923, -170, const Radius.circular(4)),
      ink(_rubber),
    );
    box(910, -198, 3, 19, _silver);
    line(817, -242, 944, -242, 3, dark.withAlpha(135));
    for (double y = -130; y < -81; y += 10) {
      box(976, y, 20, 6, _rubber);
    }
    box(951, -42, 44, 13, _rubber);
    box(956, -38, 30, 3, _silver);
    line(990, -83, 996, -83, 3, _amber);
    glow(935, -247, 31, 12, _amber);
    box(921, -251, 19, 5, light);
  }

  void _wheel(double x, double angle) {
    canvas.save();
    canvas.translate(x, -34);
    canvas.drawCircle(Offset.zero, 35, ink(_rubber));
    canvas.drawCircle(Offset.zero, 30, ink(const Color(0xff182030)));
    canvas.drawCircle(Offset.zero, 26, ink(_rubber));
    canvas.drawCircle(
      Offset.zero,
      21,
      gradient(const Rect.fromLTWH(-21, -21, 42, 42), const [
        _silver,
        _steel,
        _silver,
      ]),
    );
    canvas.rotate(angle);
    canvas.drawCircle(Offset.zero, 14, ink(dark));
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(const Offset(0, 12), 3.4, ink(_silver));
      canvas.rotate(2 * math.pi / 5);
    }
    canvas.drawCircle(Offset.zero, 7, ink(_steel));
    canvas.drawCircle(Offset.zero, 4, ink(_silver));
    canvas.restore();
  }

  void _lamps(double speed, double lift) {
    for (final y in [
      if (lift == 0) ...[-282.0, -114.0],
      -63.0,
    ]) {
      final r = Rect.fromLTWH(-372 * speed, y, 372 * speed + 8, 5);
      canvas.drawRect(
        r,
        gradient(r, const [Color(0x00ff4628), _red], across: true),
      );
      glow(2, y, 34, 15, _red);
      box(0, y - 5, 8, 13, const Color(0xffffb697));
    }
    for (double x = 30; x < 763; x += 135) {
      glow(x, -87, 15, 10, _amber);
      box(x - 4, -90, 10, 4, light);
    }
    glow(983, -60, 100, 36, light.withAlpha(167));
    glow(983, -60, 246, 4, light);
    canvas.drawPath(
      Path()
        ..moveTo(954, -70)
        ..lineTo(997, -70)
        ..lineTo(997, -55)
        ..lineTo(966, -55)
        ..close(),
      ink(const Color(0xffffffff)),
    );
  }
}
