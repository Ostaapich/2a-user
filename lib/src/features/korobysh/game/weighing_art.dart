part of 'weighing_game.dart';

/// Small cabinet projection shared by the scale deck and individual props.
class _Drawing {
  _Drawing(this.c, Size size) {
    c.scale(size.width / 100, size.height / 100);
  }
  final Canvas c;

  void panel(
    double x,
    double y,
    double w,
    double h,
    Color color, [
    double radius = 0,
  ]) {
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, w, h),
        Radius.circular(radius),
      ),
      Paint()..color = color,
    );
  }

  void face(List<double> points, Color color) {
    final path = Path()..moveTo(points.first, points[1]);
    for (int i = 2; i < points.length; i += 2) {
      path.lineTo(points[i], points[i + 1]);
    }
    c.drawPath(path..close(), Paint()..color = color);
  }

  void disc(double x, double y, double width, double height, Color color) {
    c.drawOval(
      Rect.fromCenter(center: Offset(x, y), width: width, height: height),
      Paint()..color = color,
    );
  }

  void deck(
    double x,
    double y,
    double w,
    double depth,
    Color light,
    Color dark,
  ) {
    face([x, y, x + 3, y - depth, x + w - 3, y - depth, x + w, y], light);
    panel(x, y, w, 2, dark, .35);
    panel(x, y, w, .48, Colors.white38);
  }
}

class _BayArt extends CustomPainter {
  const _BayArt({required this.home});
  final bool home;

  @override
  void paint(Canvas canvas, Size size) {
    const StageLight().paint(canvas, size);
    final d = _Drawing(canvas, size);
    // A Moscow skyline viewed through loading dock windows, or a striped
    // apartment wall and a plant once the boxes make it home.
    const frame = Color(0xff51726e);
    const metal = Color(0xff345358);
    const shadow = Color(0x240d3433);
    if (home) {
      d.panel(0, 0, 100, 100, const Color(0xffffe6bb));
      for (double x = 0; x < 100; x += 4) {
        d.panel(x, 0, .45, 70, const Color(0x150e3024));
      }
      d.panel(0, 62, 100, 3, const Color(0xfff8f5e8));
      d.panel(50, 39, 1, 14, frame);
      for (final i in [-1, 1]) {
        d.disc(50.5 + i * 2.1, 38 + i * 2, 4.7, 9, const Color(0xff82ab76));
        d.disc(50.5 + i * 2, 46 + i * 2, 4, 7, warehouseJade);
      }
      d.face([46, 50, 55, 50, 54, 60, 47, 60], const Color(0xffbd633e));
      d.panel(45.6, 49, 9.8, 2.6, const Color(0xffec9662), .6);
    }
    d.panel(4, 4, home ? 36 : 53, 36, frame, 1.4);
    d.panel(5.2, 5.7, home ? 33.6 : 50.6, 32, const Color(0xffb1dde8), .8);
    d.disc(11, 13, 7, 9, const Color(0xffffefc5));
    d.disc(22, 14, 11, 2, const Color(0xffebf7f5));
    d.disc(25, 13, 5, 3, const Color(0xffebf7f5));
    for (int i = 0; i < (home ? 9 : 14); i++) {
      final x = 5.4 + 3.6 * i, height = 6.0 + (i * 7) % 13;
      d.panel(
        x,
        37.7 - height,
        3.4,
        height,
        i.isEven ? const Color(0xff72a7af) : const Color(0xff95bbc2),
      );
      for (double y = 35; y > 39 - height; y += -3) {
        d.panel(x + .45, y, .9, 1.35, Colors.white54);
        d.panel(x + 2, y, .9, 1.35, Colors.white54);
      }
    }
    if (!home) {
      d.panel(44, 20, 5, 17.7, const Color(0xffcc8566));
      d.face([43, 20, 46.5, 8, 50, 20], frame);
      d.disc(46.5, 23.3, 3.2, 4.2, const Color(0xfff6dec0));
    }
    for (double x = home ? 21 : 18; x < (home ? 38 : 55); x += 12.2) {
      d.panel(x, 5, .85, 33, frame);
    }
    d.panel(3, 39, home ? 38 : 55, 2, metal, .45);
    d.panel(
      0,
      65,
      100,
      36,
      home ? const Color(0xffd4b889) : const Color(0xffa8c8c4),
    );
    for (double x = 0; x < 120; x += 16) {
      d.face([x, 65, x + .55, 65, x - 12, 100, x - 12.55, 100], Colors.black12);
    }
    d.panel(0, 78, 100, .55, Colors.black12);
    d.panel(0, 95, 100, .55, Colors.black12);
    // Two receiving shelf positions on the right.
    final rail = home ? const Color(0xff885b43) : metal;
    final lip = home ? const Color(0xffd18a59) : const Color(0xffe79247);
    d.disc(80, 80, 37, 9, shadow);
    d.panel(64, 4, 32, 71, frame.withValues(alpha: .20), 1);
    for (final x in [62.0, 94.5]) {
      d.panel(x, 3.5, 3.3, 78, rail, .7);
      d.panel(x + .25, 4, .65, 77, Colors.white30);
      for (double y = 7; y < 79; y += 6) {
        d.panel(x + 1.55, y, .65, 2, Colors.black26, .2);
      }
    }
    for (final y in [34.0, 72.5]) {
      d.deck(61.5, y, 37, 6, const Color(0xffe7dcc1), rail);
      d.panel(61.5, y + .35, 37, 2.25, lip, .4);
      d.panel(77, y + .4, 6, 1.6, ink, .35);
    }
    // A floor scale with a raised stainless steel pan, bumper and LCD.
    d.disc(30, 94, 58, 10, shadow);
    d.panel(5.5, 94, 7, 4, metal, 1);
    d.panel(48, 94, 7, 4, metal, 1);
    d.panel(2.5, 64, 55, 32, metal, 3);
    d.panel(2.5, 68, 55, 27, const Color(0xff4d6f72), 2);
    d.deck(2, 65, 56, 12, const Color(0xffd7e7e6), metal);
    for (double y = 55; y < 65; y += 2.6) {
      d.panel(7, y, 46, .45, shadow);
    }
    d.panel(2, 66, 56, 3.8, metal, .4);
    for (double x = 3; x < 55; x += 4) {
      d.face([x, 69.8, x + 1.5, 66, x + 3.6, 66, x + 2.1, 69.8], warehouseGold);
    }
    d.panel(4, 72, 52, 22, const Color(0xff122d31), 2.4);
    d.panel(6, 73, 31, .45, Colors.white24);
  }

  @override
  bool shouldRepaint(_BayArt oldDelegate) => oldDelegate.home != home;
}

class _ItemArt extends CustomPainter {
  const _ItemArt(this.piece);
  final _Piece piece;

  @override
  void paint(Canvas canvas, Size size) {
    final d = _Drawing(canvas, size);
    d.disc(50, 89, 97, 17, const Color(0x330d3231));
    if (piece == _Piece.pallet) {
      d.panel(1, 79, 98, 7, const Color(0xff975731));
      for (final x in [1.0, 45.0, 90.0]) {
        d.panel(x, 53, 9, 26, const Color(0xffb87440));
        d.panel(x, 53, 2, 26, const Color(0xff784427));
      }
      for (int i = 0; i < 7; i++) {
        final x = 1.0 + i * 14.15;
        final u = 4 + i * 13.25;
        d.face([x, 52, u, 15, u + 12, 15, x + 13, 52], const Color(0xffeeb875));
        d.panel(x, 52, 13, 11, const Color(0xffb77442));
        d.disc(x + 5, 44, 1.6, 4, metalPin);
      }
      return;
    }
    if (piece == _Piece.snow) {
      d.disc(50, 64, 98, 50, const Color(0xff6fa6ce));
      for (int i = 0; i < 7; i++) {
        d.disc(
          12.0 + i * 12,
          49.0 - (i * 17) % 15,
          22,
          44,
          const Color(0xffe9f9ff),
        );
        d.disc(10.0 + i * 12, 36.0 - (i * 17) % 15, 12, 12, Colors.white);
      }
      d.disc(52, 57, 83, 35, const Color(0xffd0ecff));
      d.disc(64, 54, 9, 6, Colors.white);
      d.disc(30, 58, 5, 5, Colors.white);
      return;
    }
    final (top, front, side) = switch (piece) {
      _Piece.a => (
        const Color(0xffffd397),
        const Color(0xffdf9853),
        const Color(0xffb86d3f),
      ),
      _Piece.b => (
        const Color(0xffa6e0cf),
        const Color(0xff4ca89a),
        const Color(0xff22796e),
      ),
      _ => (
        const Color(0xffffaa94),
        const Color(0xffe1584a),
        const Color(0xffa93834),
      ),
    };
    d.face([4, 20, 24, 5, 97, 14, 77, 30], top);
    d.face([4, 20, 77, 30, 77, 94, 4, 83], front);
    d.face([77, 30, 97, 14, 97, 76, 77, 94], side);
    d.face([32, 24, 52, 8.5, 68, 10.5, 48, 26], const Color(0xffffedc0));
    d.face([32, 24, 48, 26, 48, 47, 40, 42, 32, 45], const Color(0xffffdd9b));
    d.face([42, 44, 72, 48, 72, 84, 42, 80], ink);
    d.face([10, 60, 33, 63, 33, 78, 10, 75], Colors.white70);
    for (final x in [12.0, 15.0, 17.0, 21.0, 23.0, 25.0, 29.0]) {
      d.panel(x, 62 + x * .14, 1.4, 9, metalPin);
    }
  }

  static const metalPin = Color(0xff41413b);
  @override
  bool shouldRepaint(_ItemArt oldDelegate) => oldDelegate.piece != piece;
}
