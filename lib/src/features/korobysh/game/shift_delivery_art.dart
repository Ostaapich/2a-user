part of 'shift_game.dart';

/// The receipt below the photo repeats both numbers in accessible text.
class _CourierPhoto extends StatelessWidget {
  const _CourierPhoto({required this.house, required this.gate});
  final int house, gate;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: LayoutBuilder(
      builder: (_, box) {
        final height = (box.maxWidth * .30).clamp(76.0, 110.0);
        return CustomPaint(
          painter: _DockPhoto(house, gate),
          child: SizedBox(
            width: double.infinity,
            height: height,
            child: Align(
              alignment: const Alignment(-.93, .91),
              child: WarehouseArt.zone(7, width: height * .64),
            ),
          ),
        );
      },
    ),
  );
}

class _DockPhoto extends CustomPainter {
  const _DockPhoto(this.house, this.gate);
  final int house, gate;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint();
    void panel(
      double x,
      double y,
      double w,
      double h,
      Color color, [
      double r = 0,
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        pen..color = color,
      );
    }

    void number(int n, double x, double y, Color color) {
      final text = TextPainter(
        text: TextSpan(
          text: '$n',
          style: _title.copyWith(
            color: color,
            fontFamily: 'Gilroy',
            fontSize: 24,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, Offset(x - text.width / 2, y - text.height / 2));
      text.dispose();
    }

    // Crop only the skyline on compact screens. Both signs keep their size.
    canvas.save();
    final scale = size.height / 116;
    final half = size.width / scale / 2;
    canvas.translate(size.width / 2, 0);
    canvas.scale(scale);
    final sky = Rect.fromLTRB(-half, 0, half, 75);
    canvas.drawRect(
      sky,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff8cd6e6), Color(0xfffff2cf)],
        ).createShader(sky),
    );
    canvas.drawCircle(
      Offset(half - 17, 18),
      12,
      pen..color = const Color(0xffffedb3),
    );
    for (final side in [-1.0, 1.0]) {
      for (int i = 0; i < 6; i++) {
        final x = side * (85 + i * 22.0);
        final y = 37.0 + (i * 17) % 28;
        panel(x - 12, y, 24, 75 - y, const Color(0xffa7c7c4));
        panel(x - 11, y + 4, 18, 4, const Color(0xff789b9f));
        canvas.drawCircle(
          Offset(x, 73),
          12 + i * 1.1,
          pen..color = const Color(0xff72a78a),
        );
      }
    }
    panel(-half, 74, half * 2, 42, const Color(0xffbbccc6));
    panel(-half, 97, half * 2, 1, Colors.black12);
    for (var i = -5; i <= 5; i++) {
      canvas.drawLine(
        Offset(i * 40.0, 85),
        Offset(i * 55.0, 116),
        pen
          ..color = const Color(0x30103937)
          ..strokeWidth = 1,
      );
    }
    canvas.drawOval(
      Rect.fromLTWH(9 - half, 96, 80, 14),
      pen..color = const Color(0x35234343),
    );
    // The side wall recedes to the right of the sunlit facade.
    canvas.drawPath(
      Path()
        ..moveTo(74, 16)
        ..lineTo(101, 6)
        ..lineTo(101, 71)
        ..lineTo(74, 88)
        ..close(),
      pen..color = const Color(0xff7ca49e),
    );
    for (int i = 1; i < 5; i++) {
      panel(74 + 5.0 * i, 16 - 2.0 * i, 2, 70.0 - i, Colors.black12);
    }
    panel(-77, 16, 151, 72, const Color(0xfffff6e0));
    for (double x = -76; x < 74; x += 7) {
      panel(x, 16, 1, 70, const Color(0xffe6dfc7));
    }
    panel(-77, 75, 151, 13, warehouseJade);
    canvas.drawPath(
      Path()
        ..moveTo(-82, 13)
        ..lineTo(-55, 3)
        ..lineTo(105, 3)
        ..lineTo(78, 13)
        ..close(),
      pen..color = const Color(0xff42948f),
    );
    canvas.drawPath(
      Path()
        ..moveTo(78, 13)
        ..lineTo(105, 3)
        ..lineTo(105, 10)
        ..lineTo(78, 20)
        ..close(),
      pen..color = warehouseInk,
    );
    panel(-82, 13, 160, 7, warehouseJade);
    panel(-77, 20, 151, 4, Colors.black12);
    panel(-69, 28, 56, 32, warehouseInk, 4);
    number(house, -41, 44, Colors.white);
    // The smaller amber plaque is attached directly to the shutter.
    panel(-4, 28, 70, 60, warehouseInk, 3);
    panel(1, 35, 60, 53, const Color(0xff4e7276));
    for (double y = 36; y < 87; y += 6) {
      panel(1, y, 60, 2, Colors.black12);
      panel(1, y + 2, 60, 1, Colors.white24);
    }
    panel(10, 30, 42, 29, warehouseGold, 3);
    number(gate, 31, 44, warehouseInk);
    for (final x in [-7.0, 64.0]) {
      panel(x, 67, 5, 24, warehouseGold, 1);
      panel(x, 72, 5, 5, warehouseInk);
      panel(x, 82, 5, 5, warehouseInk);
    }
    for (double x = -4; x < 60; x += 14) {
      canvas.drawLine(
        Offset(x, 107),
        Offset(x + 6, 97),
        pen
          ..color = warehousePaper
          ..strokeWidth = 7,
      );
    }
    canvas.translate(36, 64);
    const _BoxArt().paint(canvas, const Size(36, 31));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DockPhoto old) => old.house != house || old.gate != gate;
}

class _Conveyor extends StatelessWidget {
  const _Conveyor({required this.remaining});
  final int remaining;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final count = remaining.toDouble();
      return TweenAnimationBuilder<double>(
        tween: Tween(begin: count, end: count),
        duration: warehouseMotion(context, 370),
        curve: Curves.easeInOut,
        builder: (_, value, _) => CustomPaint(
          size: Size(box.maxWidth, (box.maxWidth * .29).clamp(70.0, 102.0)),
          painter: _BeltPainter(value),
        ),
      );
    },
  );
}

class _BeltPainter extends CustomPainter {
  const _BeltPainter(this.remaining);
  final double remaining;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint();
    const steel = Color(0xff36575e);
    void rail(
      double x,
      double y,
      double w,
      double h,
      Color color, [
      double radius = 2,
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h),
          Radius.circular(radius),
        ),
        pen..color = color,
      );
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final sy = size.height / 108;
    final sx = size.width / 280;
    canvas.scale(sx, sy);
    canvas.drawOval(
      const Rect.fromLTWH(2, 87, 276, 16),
      pen..color = const Color(0x25264446),
    );
    for (final x in [21.0, 249.0]) {
      rail(x, 76, 9, 19, steel);
      rail(x - 4, 91, 17, 4, warehouseInk);
    }
    rail(3, 60, 274, 24, steel, 10);
    rail(3, 55, 274, 22, const Color(0xff698c91), 8);
    for (double x = 7; x < 269; x += 11) {
      rail(x, 57, 8, 17, const Color(0xffc1d1d3), 4);
      rail(x + 1, 58, 2, 14, Colors.white70);
    }
    rail(7, 76, 266, 4, const Color(0xffe8993c));
    rail(5, 11, 7, 51, steel);
    rail(6, 7, 62, 9, steel);
    rail(29, 9, 34, 12, warehouseInk, 4);
    rail(35, 16, 22, 3, remaining > 0 ? const Color(0xffff7345) : jade);
    // A departing package rolls out under the scanner as the rest advance.
    final count = remaining.ceil();
    final shift = (count - remaining) * 48;
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(20, 30, 270, 72));
    for (var i = 0; i < count; i++) {
      canvas.save();
      canvas.translate(24 + i * 48 - shift, 32);
      const _BoxArt().paint(canvas, const Size(44, 38));
      canvas.restore();
    }
    canvas.restore();
    if (remaining > 0) {
      canvas.drawPath(
        Path()
          ..moveTo(35, 20)
          ..lineTo(57, 20)
          ..lineTo(76, 52)
          ..lineTo(16, 52)
          ..close(),
        pen..color = const Color(0x32ff441f),
      );
      rail(16, 50, 60, 3, const Color(0xffff4a31));
    } else {
      canvas.translate(140, 39);
      canvas.scale(sy / sx, 1);
      canvas.translate(-140, -39);
      canvas.drawCircle(const Offset(140, 39), 21, pen..color = warehouseJade);
      canvas.drawPath(
        Path()
          ..moveTo(130, 39)
          ..lineTo(137, 46)
          ..lineTo(150, 32),
        pen
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BeltPainter old) => old.remaining != remaining;
}

class _DeliveryPaper extends StatelessWidget {
  const _DeliveryPaper({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: Color(0x24103e38), offset: Offset(0, 3)),
      ],
    ),
    child: child,
  );
}

class _DeliveryStatus extends StatelessWidget {
  const _DeliveryStatus({
    required this.zone,
    required this.label,
    required this.detail,
  });
  final int zone;
  final String label, detail;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      gradient: const LinearGradient(colors: [warehouseJade, warehouseInk]),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        WarehouseArt.zone(zone, width: 62),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: _title.copyWith(color: warehouseGold, fontSize: 14),
              ),
              Text(
                detail,
                style: _title.copyWith(color: Colors.white, fontSize: 18),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DeliveryAction extends StatelessWidget {
  const _DeliveryAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.onTap,
    required this.primary,
    required this.receipt,
  });
  final String id, label;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary, receipt;

  @override
  Widget build(BuildContext context) {
    final border = BorderRadius.circular(16);
    final symbol = Icon(icon, size: 21, color: warehouseJade);
    return Semantics(
      button: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: border,
          boxShadow: [
            BoxShadow(
              color: primary
                  ? const Color(0xffbd7b2d)
                  : const Color(0xffbad4cb),
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Material(
          color: primary ? warehouseGold : Colors.white,
          textStyle: DefaultTextStyle.of(context).style,
          borderRadius: border,
          child: InkWell(
            key: ValueKey('shift-$id'),
            splashColor: const Color(0x30146755),
            onTap: onTap,
            borderRadius: border,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: primary
                      ? MainAxisAlignment.center
                      : MainAxisAlignment.start,
                  spacing: 7,
                  children: [
                    if (icon != Icons.east_rounded) symbol,
                    Flexible(
                      fit: receipt ? FlexFit.tight : FlexFit.loose,
                      child: Text(
                        label,
                        textAlign: primary ? TextAlign.center : TextAlign.start,
                        style: _title.copyWith(fontSize: receipt ? 17 : 15),
                      ),
                    ),
                    if (icon == Icons.east_rounded) symbol,
                    if (receipt) ...[
                      SizedBox(
                        width: 66,
                        height: 32,
                        child: CustomPaint(
                          painter: _Barcode(label, scanning: false),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
