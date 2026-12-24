part of 'freight_scene.dart';

/// The parcels from the home banner travel through a night market. Only the
/// canvas repaints while the shop loads underneath the opaque middle frames.
class ShopScene extends JourneyScene {
  ShopScene({required super.progress, required String title})
    : _sign = TextPainter(
        text: TextSpan(
          text: title,
          style: const TextStyle(
            fontFamily: 'Gilroy',
            fontFamilyFallback: ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
            fontWeight: FontWeight.w900,
            fontSize: 100,
            letterSpacing: 3,
            height: 1,
            color: Color(0xfffff8e5),
            shadows: [
              Shadow(color: Color(0xfffc738b), offset: Offset(0, 4)),
              Shadow(color: Color(0xff941f77), offset: Offset(0, 9)),
              Shadow(color: Color(0xff33165b), offset: Offset(0, 13)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

  final TextPainter _sign;

  @override
  void dispose() => _sign.dispose();

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (size.isEmpty || t <= 0 || t >= 1) return;
    final scale = size.height / 1000;
    final w = size.width / scale;
    final art = _Illustration(canvas, true);
    final unit = math.min(w / 135, 7.8);
    final floor = 590 + 16 * unit;
    final travel = (w + 116 * unit) * .5;
    final arrive = ((.42 - t) / .35).clamp(0.0, 1.0);
    final depart = ((t - .60) / .35).clamp(0.0, 1.0);
    final x =
        w / 2 +
        travel * (depart * depart * depart - arrive * arrive * arrive) +
        unit * 22 * (t - .5);
    canvas.save();
    canvas.scale(scale);
    if (t < JourneyScene.coveredAt) {
      art.wipe(w, t / JourneyScene.coveredAt, true);
    } else if (t > JourneyScene.revealAt) {
      art.wipe(
        w,
        (t - JourneyScene.revealAt) / (1 - JourneyScene.revealAt),
        false,
      );
    }
    art.marketSky(w, floor, t);
    art.conveyor(w, floor, x, unit);
    final titleY = floor - unit * 59 - 86;
    final light = Curves.easeOutBack.transform(
      ((t - .17) / .23).clamp(0.0, 1.0),
    );
    if (light > 0) {
      final zoom = math.min(w * .73 / _sign.width, 1.2) * light;
      canvas.save();
      canvas.translate(w / 2, titleY - math.max(0.0, t - .67) * 148);
      canvas.scale(zoom);
      art.glow(0, 0, _sign.width * .79, 167, const Color(0x9aff408f));
      _sign.paint(canvas, Offset(-_sign.width / 2, -_sign.height / 2));
      for (final sign in [-1, 1]) {
        art.spark(sign * (_sign.width / 2 + 32), -8, 16);
      }
      canvas.restore();
    }
    canvas.translate(x, floor);
    canvas.scale(unit);
    art.shoppingBags(t);
    canvas.restore();
  }

  @override
  bool shouldRepaint(ShopScene oldDelegate) => oldDelegate != this;
}

extension _NightMarket on _Illustration {
  void spark(double x, double y, double radius) {
    glow(x, y, radius * 2.3, radius * 2.3, const Color(0xaaffad64));
    canvas.drawPath(
      Path()
        ..moveTo(x, y - radius)
        ..quadraticBezierTo(x, y, x + radius * .8, y)
        ..quadraticBezierTo(x, y, x, y + radius)
        ..quadraticBezierTo(x, y, x - radius * .8, y)
        ..quadraticBezierTo(x, y, x, y - radius),
      ink(const Color(0xfffff7b9)),
    );
  }

  void marketSky(double w, double floor, double t) {
    final sky = Rect.fromLTRB(0, 0, w, floor + 4);
    canvas.drawRect(
      sky,
      gradient(sky, const [
        Color(0xff100e31),
        Color(0xff39206b),
        Color(0xff8540cb),
        Color(0xffff7b98),
      ]),
    );
    glow(w / 2, floor - 31, w * .62, 362, const Color(0xffffbe77));
    final count = math.min(110, (w / 13).ceil());
    for (var i = 1; i <= count; i++) {
      final x = (i * 174.37 + i * i * 78.1 - t * 14) % w;
      final y = (i * 71.3 + i * i * 43.7) % (floor * .65);
      if (i % 9 == 0) {
        spark(x, y, 5 + 2 * math.sin(9 * t + i));
      } else {
        canvas.drawCircle(
          Offset(x, y),
          i.isEven ? 1.5 : 1,
          ink(const Color(0xa4f0cdff)),
        );
      }
    }
    for (var i = 0; i < 3; i++) {
      final x = ((t * 1.35 + i * .37) % 1) * (w + 300);
      final y = 107 + i * 61.0;
      final trail = Path()
        ..moveTo(x, y)
        ..lineTo(x - 185, y + 46)
        ..lineTo(x - 39, y + 5)
        ..close();
      canvas.drawPath(
        trail,
        gradient(trail.getBounds(), const [
          Color(0x00ff8ad1),
          Color(0xccffeabd),
        ], across: true),
      );
      glow(x, y, 9, 9, const Color(0xffffe9ba));
    }
    // Distant roofs and the near waterfront scroll at different speeds.
    for (final near in [false, true]) {
      final pitch = near ? 57.0 : 36.0;
      final drift = (t - .5) * (near ? 134 : 58);
      for (var i = -2; i * pitch < w + 100; i++) {
        final x = i * pitch - drift;
        final y = floor - (near ? 53 : 103) - (i * 71 + i * i * 17) % 113;
        box(
          x,
          y,
          pitch - 2,
          floor - y,
          near ? const Color(0xff302050) : const Color(0x998245a6),
        );
        if (!near) continue;
        box(x + 8, y - 9, 18, 9, const Color(0xff302050));
        box(x + 3, y + 3, pitch - 6, 2, const Color(0xff9966ea));
        for (var row = 0; row * 13 < floor - y - 12; row++) {
          for (var col = 0; col < 4; col++) {
            if ((col * 3 + row + i) % 5 < 2) continue;
            box(
              x + col * 12 + 6,
              y + row * 13 + 11,
              7,
              4,
              (i + row) % 3 == 1
                  ? const Color(0xfff899a7)
                  : const Color(0xff926eff),
            );
          }
        }
      }
    }
  }

  void conveyor(double w, double floor, double x, double unit) {
    final base = Rect.fromLTRB(0, floor, w, 1000);
    canvas.drawRect(
      base,
      gradient(base, const [
        Color(0xff1c123f),
        Color(0xff2e195b),
        Color(0xff100d29),
      ]),
    );
    canvas.save();
    canvas.clipRect(base);
    canvas.translate(0, floor);
    glow(x, 92, unit * 73, 188, const Color(0x88eb479c));
    for (double dx = -w; dx < w; dx += 64) {
      line(w / 2 + dx, 58, w / 2 + dx * 3.8, 426, 1.6, const Color(0x556955bd));
    }
    for (double y = 93; y < 435; y *= 1.32) {
      box(0, y, w, 1.4, const Color(0x886c47c1));
    }
    box(0, 0, w, 72, const Color(0xff1b1036));
    box(0, 10, w, 38, const Color(0xff100c2b));
    box(0, 51, w, 2, const Color(0xffa972e7));
    box(0, 65, w, 3, const Color(0xffff6bc4));
    box(0, 0, w, 6, const Color(0xffffddff));
    for (double p = x % 38 - 38; p < w; p += 38) {
      line(p, 40, p + 15, 17, 17, const Color(0xff894fd4));
      line(p + 6, 43, p + 21, 20, 3, const Color(0xffb496ff));
    }
    glow(x, 1, 295, 16, const Color(0xfffff5f8));
    canvas.restore();

    canvas.save();
    canvas.translate(x, floor);
    canvas.scale(unit);
    for (final direction in [-1, 1]) {
      for (var i = 0; i < 7; i++) {
        final dx = direction * (89.0 + i * 52);
        if (x + (dx - 24) * unit > w || x + (dx + 24) * unit < 0) continue;
        canvas.save();
        canvas.translate(dx, -56);
        ShopBannerScene._parcel(this, 0, i.isEven ? 24 : 30);
        canvas.restore();
      }
    }
    canvas.restore();
  }

  void shoppingBags(double t) {
    glow(0, -17, 78, 52, const Color(0x99ffd690));
    // The rear bags settle first. Each handle moves with its own bag.
    for (final (x, scale, start, top, bottom, side) in const [
      (-32.0, .84, .16, 0xff87fff2, 0xff09b5c4, 0xff157096),
      (34.0, .78, .22, 0xffffea86, 0xffff922f, 0xffc24e32),
      (0.0, 1.08, .28, 0xffff95a4, 0xfffc335e, 0xffae2556),
    ]) {
      final u = ((t - start) / .22).clamp(0.0, 1.0);
      final hop = 1.8 * math.sin(math.pi * u) + 9 * (1 - u) * (1 - u);
      canvas.save();
      canvas.translate(x, -hop);
      canvas.rotate((x / 335) * (1 - u) + .03 * math.sin(13 * t + start * 31));
      canvas.scale(scale);
      ShopBannerScene._bag(this, 0, 1, Color(top), Color(bottom), Color(side));
      if (x == 0) {
        final beat = math.sin(math.pi * ((t - .42) / .23).clamp(0.0, 1.0));
        canvas.translate(2, -18);
        canvas.scale(1 + beat * .22);
        canvas.translate(-2, 18);
        ShopBannerScene._heart(this);
      }
      canvas.restore();
    }
    for (var i = 0; i < 12; i++) {
      final u = ((t - .32 - i % 4 * .04) / .41).clamp(0.0, 1.0);
      if (u <= 0 || u >= 1) continue;
      final dir = i.isEven ? -1 : 1;
      final x = dir * (17.0 + (21 + i * 2) * u);
      final y = -29 - 76 * u * (1 - u) - i % 3 * 5;
      final r = math.sin(u * math.pi);
      if (i % 3 == 0) {
        spark(x, y, 4.8 * r);
      } else {
        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(i + u * 5);
        box(
          -r,
          -2.2 * r,
          2 * r,
          4.4 * r,
          const [
            Color(0xff93fff9),
            Color(0xffffdf6b),
            Color(0xffff6781),
          ][(i ~/ 2) % 3],
        );
        canvas.restore();
      }
    }
  }
}
