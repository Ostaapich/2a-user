import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Decorative artwork. The surrounding store card supplies the game title.
class GameCover extends StatelessWidget {
  const GameCover({super.key, required this.index})
    : assert(index >= 0 && index < 5);
  final int index;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1.52,
    child: CustomPaint(painter: _Cover(index)),
  );
}

const _sky = [0xffc4ebeb, 0xffffdccd, 0xffdcd7fa, 0xffcedffa, 0xffc7eada];
const _floor = [0xff96cdb4, 0xfff3bda5, 0xffbbb8dc, 0xffa5c0de, 0xff9bcfbf];
const _milk = 0xfffff9ed,
    _dark = 0xff233c49,
    _steel = 0xff4a6975,
    _aqua = 0xff35988e;
const _orange = 0xffef7042, _gold = 0xfffbb54b;

class _Cover extends CustomPainter {
  const _Cover(this.index);
  final int index;
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final scale = math.max(size.width / 304, size.height / 200);
    canvas.translate(
      (size.width - 304 * scale) / 2,
      (size.height - 200 * scale) / 2,
    );
    canvas.scale(scale);
    final art = _Art(canvas);
    art.backdrop(index);
    switch (index) {
      case 0:
        art.route();
      case 1:
        art.pairs();
      case 2:
        art.dispatch();
      case 3:
        art.crane();
      case 4:
        art.scales();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Cover oldDelegate) => oldDelegate.index != index;
}

class _Art {
  _Art(this.c);
  final Canvas c;
  Paint ink(int value) => Paint()..color = Color(value);
  Paint line(int value, double w) => ink(value)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  void rect(
    double x,
    double y,
    double w,
    double h,
    int color, [
    double radius = 0,
    int? shade,
  ]) {
    final r = Rect.fromLTWH(x, y, w, h);
    final p = ink(color);
    if (shade != null) {
      p.shader = ui.Gradient.linear(r.topLeft, r.bottomLeft, [
        Color(color),
        Color(shade),
      ]);
    }
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), p);
  }

  void dot(double x, double y, double r, int color) =>
      c.drawCircle(Offset(x, y), r, ink(color));
  void oval(double x, double y, double w, double h, int color) => c.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: w, height: h),
    ink(color),
  );
  void stroke(
    double x1,
    double y1,
    double x2,
    double y2,
    int color,
    double w,
  ) => c.drawLine(Offset(x1, y1), Offset(x2, y2), line(color, w));
  void poly(int color, List<double> xy) {
    final p = Path()..moveTo(xy[0], xy[1]);
    for (int i = 2; i < xy.length; i += 2) {
      p.lineTo(xy[i], xy[i + 1]);
    }
    c.drawPath(p..close(), ink(color));
  }

  void at(
    double x,
    double y,
    double scale,
    void Function() draw, {
    double angle = 0,
  }) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.scale(scale);
    draw();
    c.restore();
  }

  void backdrop(int index) {
    rect(-100, -100, 504, 400, _sky[index], 0, _milk);
    dot(index == 3 ? 75 : 228, 60, 44, 0x85fff9e6);
    if (index == 0 || index == 3) {
      for (final x in <double>[-12, 33, 226, 264]) {
        rect(x, 88, 39, 43, 0x388999a6, 3);
        rect(x + 6, 72, 25, 60, 0x338999a6, 3);
        for (int i = 0; i < 3; i++) {
          rect(x + 10, 79.0 + i * 9, 14, 4, 0x68ffffff, 1);
        }
      }
    }
    rect(-100, 126, 504, 174, _floor[index], 0, _sky[index]);
    for (int i = 0; i < 10; i++) {
      stroke(46.0 * i - 48, 127, 46.0 * i - 102, 208, 0x44ffffff, 1.5);
    }
    for (final y in [140.0, 161.0, 189.0]) {
      stroke(-10, y, 314, y, 0x4fffffff, 1.5);
    }
  }

  void box(double x, double y, double s) => at(x, y, s, () {
    poly(0xffcc7b3e, [0, 15, 24, 4, 24, -25, 0, -15]);
    poly(0xffefaa5e, [-24, 4, 0, 15, 0, -15, -24, -25]);
    poly(0xffffd58d, [-24, -25, 0, -35, 24, -25, 0, -15]);
    poly(0xffffefbf, [
      -16,
      -21.7,
      8,
      -31.7,
      16,
      -28.3,
      -8,
      -18.3,
      -8,
      -7,
      -16,
      -10,
    ]);
    poly(_milk, [7, -8, 19, -13, 19, -4, 7, 1]);
    stroke(10, -7, 16, -9, _steel, 1.3);
  });

  void pin(double x, double y, double s, int color) => at(x, y, s, () {
    oval(1, 1, 22, 6, 0x291e4655);
    poly(color, [-13, -18, 0, 0, 13, -18]);
    dot(0, -24, 14.5, color);
    dot(0, -24, 7, _milk);
  });

  void route() {
    final path = Path()
      ..moveTo(-24, 163)
      ..lineTo(217, 163)
      ..cubicTo(283, 163, 290, 99, 246, 99)
      ..lineTo(185, 99)
      ..cubicTo(145, 99, 138, 58, 100, 58)
      ..lineTo(40, 58);
    c.drawPath(path, line(0xfff3e8cd, 28));
    c.drawPath(path, line(0xff647e80, 22));
    final road = path.computeMetrics().first;
    for (double m = 0; m < road.length; m += 19) {
      c.drawPath(road.extractPath(m, m + 8), line(_milk, 2.7));
    }
    for (final x in [22.0, 51.0, 288.0]) {
      final y = x == 51 ? 134.0 : 128.0;
      rect(x - 3, y - 25, 6, 26, 0xff966442, 2);
      oval(x, y - 36, 25, 46, 0xff4b9d7e);
      oval(x - 4, y - 40, 15, 33, 0xff71bb93);
    }
    pin(41, 58, .97, _aqua);
    pin(245, 98, 1.55, _orange);
    oval(149, 172, 169, 15, 0x48355550);
    rect(67, 128, 154, 24, _dark, 6);
    rect(68, 77, 99, 64, 0xfffffcf2, 7, 0xffd2d8d2);
    rect(68, 124, 99, 15, _aqua, 3);
    rect(71, 132, 92, 3, 0xff64c4b4, 1);
    box(118, 108, .72);
    poly(0xffcc5228, [
      167,
      145,
      167,
      89,
      196,
      89,
      211,
      115,
      220,
      119,
      220,
      145,
    ]);
    poly(_orange, [169, 127, 169, 89, 196, 89, 211, 115, 220, 119, 220, 127]);
    poly(_dark, [176, 96, 193, 96, 204, 115, 176, 115]);
    poly(0xff628392, [179, 99, 191, 99, 197, 110, 179, 110]);
    rect(176, 120, 9, 3, _dark, 1.5);
    rect(210, 130, 11, 8, _milk, 2);
    rect(208, 142, 18, 8, _steel, 3);
    for (final x in [93.0, 190.0]) {
      dot(x, 153, 17, _dark);
      dot(x, 153, 9, 0xffb7cacc);
      dot(x, 153, 4, _steel);
    }
  }

  void sparkle(double x, double y, double s) => at(x, y, s, () {
    poly(_milk, [0, -12, 3, -3, 10, 0, 3, 3, 0, 12, -3, 3, -10, 0, -3, -3]);
  });

  void pairs() {
    oval(152, 170, 224, 20, 0x21ac5c39);
    for (final (x, y, angle, color) in [
      (92.0, 105.0, -.31, _aqua),
      (217.0, 102.0, .30, 0xff456584),
    ]) {
      at(x, y, 1, () {
        rect(-46, -57, 94, 130, 0x27a05b3c, 12);
        rect(-46, -62, 92, 128, 0xffb99982, 12);
        rect(-46, -65, 92, 127, _milk, 12);
        rect(-40, -59, 80, 115, color, 9);
        rect(-40, -59, 80, 65, 0x1affffff, 9);
        for (int i = 0; i < 3; i++) {
          stroke(-23.0 + i * 12, -47, -14.0 + i * 12, -47, 0x91ffffff, 2.5);
        }
        oval(1, 25, 59, 11, 0x29253037);
        box(0, 10, 1.2);
        dot(26, 42, 10, _milk);
        stroke(21, 42, 25, 46, color, 2.5);
        stroke(25, 46, 31, 38, color, 2.5);
      }, angle: angle);
    }
    sparkle(152, 49, 1.45);
    sparkle(167, 23, .7);
    sparkle(23, 78, .85);
    sparkle(281, 124, 1);
  }

  void dispatch() {
    final colors = [_aqua, 0xff7163ac, _orange];
    for (int i = 0; i < 3; i++) {
      final x = 65.0 + 87 * i;
      final tint = colors[i];
      final dy = i == 1 ? 0.0 : 15.0;
      at(x, dy, 1, () {
        rect(-36, 30, 72, 88, _steel, 6);
        rect(-29, 51, 58, 68, _dark, 3);
        rect(-38, 27, 76, 22, tint, 5);
        for (int j = 0; j < 3; j++) {
          rect(-29, 50.0 + j * 6, 58, 4, 0xff8397a3, 1);
        }
        dot(0, 38, 6, _milk);
        if (i == 0) dot(0, 38, 3, _aqua);
        if (i == 1) rect(-3, 35, 6, 6, tint);
        if (i == 2) poly(tint, [0, 34, -3.5, 40, 3.5, 40]);
        for (final side in [-1.0, 1.0]) {
          rect(30 * side - 2.5, 73, 5, 15, _gold, 2);
          rect(30 * side - 2.5, 92, 5, 15, _gold, 2);
        }
        rect(-27, 107, 54, 79 - dy, _dark, 4);
        rect(-23, 107, 46, 76 - dy, 0xffbac5c4, 2);
        for (double y = 110; y < 182 - dy; y += 9) {
          rect(-21, y, 42, 4, _steel, 2);
        }
        final p = 116.0 + 22 * i - dy;
        oval(0, p + 12, 48, 10, 0x5537454b);
        box(0, p, .87);
        dot(-10, p - 6, 7, tint);
        if (i == 0) dot(-10, p - 6, 3, _milk);
        if (i == 1) rect(-13, p - 9, 6, 6, _milk);
        if (i == 2) poly(_milk, [-10, p - 10, -14, p - 4, -6, p - 4]);
      });
    }
  }

  void container(double x, double y, double s, int color) => at(x, y, s, () {
    rect(-57, -22, 114, 48, _dark, 4);
    rect(-55, -22, 111, 45, color, 3);
    for (double dx = -47; dx < 50; dx += 10) {
      rect(dx, -17, 5, 34, 0x36052632, 1);
      rect(dx + 4, -17, 2, 34, 0x3dffffff, 1);
    }
    rect(-55, -22, 110, 4, 0x5fffffff, 2);
    rect(-45, -13, 24, 12, _milk, 1);
    for (int i = 0; i < 7; i++) {
      rect(-42 + i * 2.6, -11, i.isEven ? 1 : 2, 7, _dark);
    }
  });

  void crane() {
    for (final x in [38.0, 264.0]) {
      rect(x - 8, 19, 17, 157, 0xffd88b32, 2);
      rect(x - 8, 19, 6, 157, _gold);
      rect(x - 13, 148, 26, 19, _steel, 3);
      rect(x - 15, 165, 30, 7, _dark, 2);
      stroke(x, 70, x < 100 ? 79 : 225, 28, _gold, 8);
    }
    rect(14, 18, 276, 19, 0xffce7c28, 4);
    rect(14, 15, 276, 16, _gold, 4);
    rect(24, 23, 256, 3, 0xffe79834, 2);
    rect(116, 12, 72, 31, _steel, 4);
    rect(121, 16, 62, 17, _dark, 2);
    for (double x = 128; x < 179; x += 12) {
      stroke(x, 29, x + 5, 20, _gold, 4);
    }
    for (final side in [-1.0, 1.0]) {
      stroke(152 + side * 21, 41, 152 + side * 21, 59, _dark, 3);
      stroke(152 + side * 21, 59, 152 + side * 61, 78, _dark, 3);
    }
    rect(87, 76, 130, 10, _gold, 3);
    oval(152, 172, 209, 19, 0x28334761);
    container(63, 158, .90, _orange);
    container(242, 158, .90, 0xff547aa5);
    container(152, 105, 1.15, _aqua);
    for (final y in [142.0, 154.0]) {
      stroke(143, y, 152, y + 5, _milk, 4);
      stroke(152, y + 5, 161, y, _milk, 4);
    }
  }

  void scales() {
    oval(151, 174, 224, 20, 0x26305756);
    rect(95, 156, 116, 22, _dark, 7);
    rect(87, 103, 132, 64, _aqua, 16, 0xff157268);
    rect(79, 89, 148, 17, _dark, 7);
    rect(75, 86, 156, 13, 0xffebeee6, 5, 0xffa0b3b9);
    rect(80, 89, 146, 3, _milk, 2);
    oval(152, 85, 105, 13, 0x30213e48);
    box(152, 66, 1.43);
    dot(153, 135, 37, _dark);
    dot(153, 135, 33, 0xffc8d7d3);
    dot(153, 135, 30, _milk);
    for (int i = 0; i <= 12; i++) {
      final a = (i - 6) * .34;
      final radius = i % 3 == 0 ? 19.0 : 23.0;
      stroke(
        153 + radius * math.sin(a),
        135 - radius * math.cos(a),
        153 + 26 * math.sin(a),
        135 - 26 * math.cos(a),
        _steel,
        2,
      );
    }
    stroke(153, 135, 170, 121, _orange, 3.6);
    dot(153, 135, 5, _dark);
    rect(145, 148, 16, 4, 0xffa7b8b3, 2);
    for (final (x, s) in [(62.0, 1.0), (244.0, .79)]) {
      at(x, 170, s, () {
        oval(0, 0, 47, 9, 0x26305756);
        dot(0, -32, 11, _steel);
        dot(0, -32, 5, 0xffabcdbf);
        poly(_dark, [-13, -27, 13, -27, 21, 0, -21, 0]);
        poly(_steel, [-13, -27, -4, -27, -7, 0, -21, 0]);
        rect(-7, -19, 15, 5, _gold, 2);
      });
    }
  }
}
