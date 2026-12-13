part of 'freight_scene.dart';

@immutable
class FreightFrame {
  const FreightFrame({this.progress = 0, this.cruise = 0});

  /// Position in the short launch sequence, held at reveal during loading.
  final double progress;

  /// Additional travel in units of one launch duration.
  final double cruise;
}

/// One continuous shot, from the lift to the bridge. No operator branding
/// or client data is available (or required) before preferences load.
class FreightLaunch extends CustomPainter {
  FreightLaunch(this.frame) : super(repaint: frame);

  final ValueListenable<FreightFrame> frame;

  // The haptic and the suspension compression use the same contact frame.
  static const contact = .31;
  static const reveal = .60;
  Path? _visible;
  double _scale = 1;

  // The exposed part of the incoming page is already interactive.
  @override
  bool hitTest(Offset position) =>
      frame.value.progress < 1 &&
      (_visible?.contains(position / _scale) ?? true);

  @override
  void paint(Canvas canvas, Size size) {
    final t = frame.value.progress;
    if (size.isEmpty || t >= 1) return;
    final scale = size.height / 1000;
    final w = size.width / scale;
    final length = math.min(.91 * w, 1040.0);
    final unit = length / 1000;
    final road = 666 + length * .085;
    final released = ((t - contact) / (1 - contact)).clamp(0.0, 1.0);
    final speed = Curves.easeOut.transform((released * 2.8).clamp(0.0, 1.0));
    final cruise = frame.value.cruise;
    final distance = (w * .69 + 1090) * (released * released + 1.2 * cruise);
    final exit = ((t - .54) / .45).clamp(0.0, 1.0);
    final x =
        w * (.486 + .081 * released) +
        (w * .51 + length * .52) * exit * exit * exit;
    final hoist = (t / contact).clamp(0.0, 1.0);
    final lift =
        (road - 308 * unit - 195) * (1 - Curves.easeInOut.transform(hoist));
    final bounce = math.sin(released * 29) * 11 * math.exp(-released * 12);
    final suspension = bounce + speed * math.sin(38 * (t + cruise)) * 1.7;
    final scene = _Illustration(canvas, false);
    canvas.save();
    canvas.scale(scale);
    _scale = scale;
    _visible = t > reveal
        ? scene.wipe(w, (t - reveal) / (1 - reveal), false)
        : null;
    scene.port(
      w,
      .12 + .78 * t + .06 * math.sin(cruise),
      road,
      distance,
      sunrise: true,
    );
    scene.bridge(w, road, distance);
    scene.highway(w, road, distance, x, length);

    final rear = x - length * .5;
    canvas.save();
    canvas.translate(rear, road);
    canvas.scale(unit);
    scene.truck(
      (distance + x) / unit,
      t,
      null,
      lift: lift / unit,
      suspension: suspension,
      speed: speed,
    );
    canvas.restore();

    final retract = (released * 2.65).clamp(0.0, 1.0);
    if (retract < 1) {
      scene.spreader(
        rear - distance,
        road - lift - (308 - suspension) * unit - 720 * retract * retract,
        unit,
      );
    }
    final spark = math.sin(math.pi * (released * 5.4).clamp(0.0, 1.0));
    if (spark > .001) {
      for (final offset in const [16, 738]) {
        final cx = rear + offset * unit;
        final cy = road - (88 - suspension) * unit;
        scene.glow(cx, cy, 139 * spark, 5, scene.light);
        scene.glow(cx, cy, 36 * spark, 29 * spark, scene.light);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FreightLaunch oldDelegate) => oldDelegate.frame != frame;
}

extension _LaunchEquipment on _Illustration {
  void spreader(double left, double top, double unit) {
    if (top < 0) return;
    canvas.save();
    canvas.translate(left, top);
    canvas.scale(unit);
    const gold = Color(0xffffb944);
    final cableTop = -top / unit - 100;
    for (final x in [108.0, 645.0]) {
      for (final dx in [-13.0, 13.0]) {
        line(x + dx, cableTop, x + dx, -36, 5, dark);
        line(x + dx + 2, cableTop, x + dx + 2, -36, 1.5, light);
      }
      canvas.drawCircle(Offset(x, -40), 24, ink(dark));
      canvas.drawCircle(Offset(x, -40), 17, ink(gold));
      canvas.drawCircle(Offset(x, -40), 8, ink(dark));
      box(x - 38, -36, 76, 19, dark);
    }
    const steel = Rect.fromLTWH(10, -35, 733, 28);
    canvas.drawRect(steel, gradient(steel, [const Color(0xff516078), dark]));
    box(10, -35, 733, 4, light);
    box(14, -10, 725, 8, dark);
    for (final x in [10.0, 317.0, 623.0]) {
      box(x, -35, 120, 29, gold);
      for (double i = 0; i < 100; i += 30) {
        canvas.drawPath(
          Path()
            ..moveTo(x + i, -6)
            ..relativeLineTo(15, -29)
            ..relativeLineTo(15, 0)
            ..relativeLineTo(-15, 29)
            ..close(),
          ink(dark),
        );
      }
    }
    for (final x in [21.0, 732.0]) {
      box(x - 15, -11, 30, 13, gold);
      glow(x, -38, 51, 32, gold.withAlpha(174));
      box(x - 7, -44, 14, 9, light);
    }
    canvas.restore();
  }

  void bridge(double w, double road, double distance) {
    final span = math.max(w * .78, 790.0);
    final lead = w + span * .22 - distance * .82;
    final start = lead < -span ? lead % span - span : lead;
    for (double x = start; x < w + span * .47; x += span) {
      if (x < -span * .47) continue;
      for (int i = 1; i <= 9; i++) {
        final height = 158.0 + (9 - i) * 21;
        for (final side in [-1, 1]) {
          line(
            x,
            height,
            x + side * span * .052 * i,
            road,
            2.5,
            dark.withAlpha(194),
          );
          line(
            x + 2,
            height,
            x + 2 + side * span * .052 * i,
            road,
            1,
            light.withAlpha(170),
          );
        }
      }
      final pier = Path()
        ..moveTo(x - 23, road)
        ..lineTo(x - 12, 128)
        ..lineTo(x + 12, 128)
        ..lineTo(x + 23, road)
        ..close();
      canvas.drawPath(pier, ink(dark));
      line(x + 10, 129, x + 20, road, 4, const Color(0xffdc8d69));
      box(x - 12, 121, 24, 8, light);
      glow(x, 124, 42, 29, const Color(0xfffd9261));
      box(x - 6, 119, 12, 9, light);
    }
  }
}
