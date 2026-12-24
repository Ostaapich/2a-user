import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The same enamel pin is drawn at list size and on the opened achievement.
class FreightMedal extends StatelessWidget {
  const FreightMedal({
    super.key,
    required this.color,
    required this.earned,
    required this.icon,
    required this.size,
    required this.rank,
  });
  final Color color;
  final bool earned;
  final IconData icon;
  final double size;
  final int rank;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _Pin(color, earned, rank),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: size * .165,
              child: Icon(
                icon,
                color: earned ? Colors.white : const Color(0xff617971),
                size: size * .43,
              ),
            ),
            Positioned(
              bottom: size * .045,
              child: Text(
                '$rank',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  fontSize: size * .26,
                  height: 1.05,
                  fontWeight: FontWeight.w900,
                  color: earned
                      ? const Color(0xff57380f)
                      : const Color(0xff455c54),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Pin extends CustomPainter {
  const _Pin(this.color, this.earned, this.rank);
  final Color color;
  final bool earned;
  final int rank;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.shortestSide / 100);
    const center = Offset(50, 41);
    final rim = earned
        ? switch (rank) {
            <= 3 => const Color(0xfff3ac77),
            <= 6 => const Color(0xffc4d7eb),
            _ => const Color(0xffffca50),
          }
        : const Color(0xffbdcfc9);
    final face = earned ? color : const Color(0xffe9f0ed);
    final paint = Paint();
    final shape = Path();
    final sides = rank == 10 ? 20 : 8;
    for (var i = 0; i < sides; i++) {
      final radius = rank == 10 && i.isOdd ? 38.0 : 43.0;
      final angle = i * math.pi * 2 / sides - math.pi / 2 + math.pi / sides;
      final x = center.dx + radius * math.cos(angle);
      final y = center.dy + radius * math.sin(angle);
      if (i == 0) {
        shape.moveTo(x, y);
      } else {
        shape.lineTo(x, y);
      }
    }
    shape.close();
    canvas.drawPath(
      shape.shift(const Offset(0, 4)),
      paint..color = Color.lerp(rim, Colors.black, .25)!,
    );
    final metal = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        rim,
        Color.lerp(rim, Colors.white, .75)!,
        rim,
        Color.lerp(rim, Colors.black, .12)!,
      ],
      stops: const [0, .27, .5, 1],
    ).createShader(const Rect.fromLTWH(5, 0, 90, 100));
    canvas.drawPath(shape, paint..shader = metal);
    canvas.drawCircle(
      center,
      33,
      paint
        ..shader = null
        ..color = face,
    );
    if (earned) {
      canvas.drawArc(
        const Rect.fromLTWH(21, 12, 58, 58),
        math.pi * 1.08,
        math.pi * .69,
        false,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: .35),
      );
    }
    final ribbon = Path()
      ..moveTo(23, 68)
      ..lineTo(1, 65)
      ..lineTo(9, 78)
      ..lineTo(1, 91)
      ..lineTo(23, 88)
      ..lineTo(77, 88)
      ..lineTo(99, 91)
      ..lineTo(91, 78)
      ..lineTo(99, 65)
      ..lineTo(77, 68)
      ..close();
    canvas.drawPath(
      ribbon,
      paint
        ..style = PaintingStyle.fill
        ..color = Color.lerp(face, Colors.black, .18)!,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, 64, 56, 33),
        const Radius.circular(6),
      ),
      paint..shader = metal,
    );
  }

  @override
  bool shouldRepaint(_Pin old) =>
      old.color != color || old.earned != earned || old.rank != rank;
}
