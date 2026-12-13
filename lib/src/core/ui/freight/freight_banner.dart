part of 'freight_scene.dart';

/// A shallow panorama for the home entry. One unit of progress is a drive.
/// Keep the odometer across replays so the road never jumps on hover.
class FreightBanner extends CustomPainter {
  FreightBanner({
    required this.progress,
    required this.title,
    required this.toPost,
  }) : _sign = _freightSign(title.toUpperCase(), toPost),
       super(repaint: progress);

  final bool toPost;
  final String title;
  Color get background =>
      toPost ? const Color(0xff0c3036) : const Color(0xff302039);
  static const _tripLength = 440.0;
  final Animation<double> progress;
  final TextPainter _sign;

  void dispose() => _sign.dispose();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.min(size.height / 72, math.max(1.0, size.width / 190));
    final w = size.width / scale;
    final top = 72 - size.height / scale;
    final scene = _Illustration(canvas, toPost);
    final trip = progress.value;
    final phase = trip % 1;
    final speed = math.sin(math.pi * phase);
    final distance = trip * _tripLength;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(scale);
    canvas.translate(0, -top);
    canvas.save();
    if (!toPost) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    scene._valley(w, top, distance, speed);
    scene._bridge(w, distance);

    const road = 61.0;
    final length = math.min(151.0, (w - 42) * .59);
    final left = math.min(
      w - (w < 340 ? 51 : 68) - length,
      w * .76 - length * .5,
    );
    final end = toPost ? left : w - left - length;
    final arrival = trip.clamp(0.0, 1.0);
    final x = end - (1 - arrival) * math.max(98.0, end * .82) + 5 * speed;
    if (length > 0) {
      canvas.save();
      canvas.translate(x, road);
      canvas.scale(length / 1000);
      scene.truck(
        (distance + x) * 1000 / length,
        phase,
        _sign,
        suspension: math.sin(distance * .13) * speed * 1.7,
        speed: speed,
      );
      canvas.restore();
    }
    canvas.restore();
    final shade = Rect.fromLTRB(-1, top - 1, math.min(w * .35, 108.0), 73);
    canvas.drawRect(
      shade,
      scene.gradient(shade, [
        background,
        background.withAlpha(236),
        background.withAlpha(0),
      ], across: true),
    );
    final edge = Rect.fromLTRB(w - 55, top, w, 72);
    canvas.drawRect(
      edge,
      scene.gradient(edge, [
        scene.dark.withAlpha(0),
        scene.dark.withAlpha(223),
      ], across: true),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(FreightBanner oldDelegate) => oldDelegate != this;
}

extension _BannerLandscape on _Illustration {
  void _valley(double w, double top, double distance, double speed) {
    final sky = Rect.fromLTRB(0, top, w, 54);
    canvas.drawRect(
      sky,
      gradient(
        const Rect.fromLTRB(0, 0, 1, 48),
        night
            ? const [
                Color(0xff06152e),
                Color(0xff0d4056),
                Color(0xff3cb6ad),
                Color(0xffffe6ad),
              ]
            : const [
                Color(0xff392454),
                Color(0xffa24862),
                Color(0xffff8a52),
                Color(0xffffdd8a),
              ],
      ),
    );
    final orb = w * (w < 340 ? (night ? .30 : .70) : .445);
    final altitude = w < 340 ? 18.0 : 24.0;
    glow(
      orb,
      30,
      112,
      48,
      night ? const Color(0x9983fff0) : const Color(0xc0ffb45c),
    );
    for (double x = 9; x < w; x += 13) {
      final y = (x * 3.72) % 25;
      canvas.drawCircle(
        Offset(x, y),
        x % 3 == 0 ? .81 : .46,
        ink(light.withAlpha(190)),
      );
    }

    // Overlapping veils of aurora rise above the ridgeline.
    for (final offset in [0.0, 34.0]) {
      final drift = offset + 14 * speed;
      final ribbon = Path()
        ..moveTo(-100, -50)
        ..lineTo(-100, 24);
      for (double x = -100; x < w; x += 440) {
        ribbon
          ..cubicTo(x + 96, 25, x + 179 + drift, -14, x + 231 + drift, 9)
          ..cubicTo(x + 260 + drift, 21, x + 305, 11, x + 440, 24);
      }
      ribbon.lineTo(w + 440, -50);
      canvas.drawPath(
        ribbon,
        gradient(const Rect.fromLTRB(0, -6, 1, 23), [
          const Color(0x0022d9c2),
          accent.withAlpha(offset == 0 ? 105 : 56),
          const Color(0x0053f8b5),
        ]),
      );
    }
    glow(orb, altitude, 43, 43, const Color(0xaafffede));
    canvas.drawCircle(
      Offset(orb, altitude),
      w < 340 ? 11 : 18,
      ink(const Color(0xffffffe1)),
    );
    if (w > 340) {
      canvas.save();
      final flight = (distance / FreightBanner._tripLength).clamp(0.0, 1.0);
      canvas.translate(w * (w < 600 ? .32 : .55) * flight, 30 - flight * 20);
      canvas.scale(.24);
      _flight(0, 0, 1480, 1.17);
      canvas.restore();
    }
    // The far and near peaks scroll more slowly than the bridge deck.
    for (final near in [false, true]) {
      final h = near ? 43.0 : 35.0;
      final span = near ? 214.0 : 313.0;
      final offset = distance * (near ? .11 : .038);
      final ridge = Path()..moveTo(-span, 55);
      for (double x = -offset % span - span; x < w; x += span) {
        ridge
          ..lineTo(x, h + 7)
          ..lineTo(x + span * .16, h - 3)
          ..lineTo(x + span * .21, h - 2)
          ..lineTo(x + span * .32, h - 11)
          ..lineTo(x + span * .38, h - 6)
          ..lineTo(x + span * .41, h - 7)
          ..lineTo(x + span * .6, h + 3)
          ..lineTo(x + span * .75, h - 3)
          ..lineTo(x + span, h + 7);
      }
      final colors = switch ((night, near)) {
        (true, true) => const [Color(0xff0c3348), Color(0xff185665)],
        (true, false) => const [Color(0xff227587), Color(0xff70beb3)],
        (false, true) => const [Color(0xff452750), Color(0xff7e3e5d)],
        (false, false) => const [Color(0xff9c415c), Color(0xffffa16c)],
      };
      canvas.drawPath(
        ridge
          ..lineTo(w + span, 55)
          ..close(),
        gradient(Rect.fromLTRB(0, h - 10, 1, 52), colors),
      );
    }
    box(0, 51, w, 7, night ? const Color(0xff2a727c) : const Color(0xffa75b6e));
    glow(orb, 52, 98, 7, const Color(0xc4ffefb2));
    for (double x = -(distance * .18) % 17 - 17; x < w; x += 17) {
      box(x, 50, 2, 1, const Color(0xffffd38a));
      box(x + 4, 50, 1, 1, light);
      box(x, 53, 6, .7, accent.withAlpha(119));
    }
  }

  void _bridge(double w, double distance) {
    const amber = Color(0xffffcc80);
    if (w > 340) {
      const span = 358.0;
      final firstTower = w * .23 + (FreightBanner._tripLength - distance) * .35;
      for (double x = firstTower % span - span; x < w + 135; x += span) {
        for (final side in [-1, 1]) {
          for (var i = 1; i <= 8; i++) {
            final foot = x + side * (12 + i * 14);
            line(x, 29 - 2.3 * i, foot, 56, .72, dark.withAlpha(206));
            line(x, 28 - 2.3 * i, foot, 55, .48, light.withAlpha(148));
            box(foot, 54, 2, 2, amber);
          }
          line(x, 8, x + side * 5, 57, 3, dark);
        }
        box(x - 2, 7, 4, 28, dark);
        box(x + 1, 7, 1, 28, accent);
        glow(x, 6, 9, 9, const Color(0xbaff844d));
        box(x - 1, 5.5, 2, 1.5, amber);
      }
    }
    box(0, 56, w, 16, dark);
    box(0, 56, w, 1, accent);
    box(0, 60, w, 4, night ? const Color(0xff1d4251) : const Color(0xff603956));
    box(0, 67, w, 1, accent.withAlpha(108));
    for (double x = -distance % 68 - 68; x < w; x += 68) {
      box(x, 57, 4, 1.5, amber);
      box(x, 64, 29, 1, light.withAlpha(171));
      box(x + 13, 69, 40, 1, accent.withAlpha(54));
    }
  }
}
