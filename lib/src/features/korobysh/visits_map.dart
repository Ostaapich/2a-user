part of 'visits.dart';

class _TravelButton extends StatelessWidget {
  const _TravelButton({
    required this.label,
    required this.onPressed,
    required this.id,
    this.withTruck = true,
  });
  final String label, id;
  final VoidCallback? onPressed;
  final bool withTruck;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xffffe69c), Color(0xffffc451)],
      ),
      boxShadow: const [
        BoxShadow(color: Color(0xffdc8d32), offset: Offset(0, 3)),
        BoxShadow(
          color: Color(0x29123831),
          offset: Offset(0, 5),
          blurRadius: 8,
        ),
      ],
    ),
    child: TextButton(
      key: ValueKey(id),
      style: TextButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        minimumSize: const Size(0, 46),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        foregroundColor: warehouseInk,
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (withTruck) ...[
            const WarehouseArt.hud(3, width: 30),
            const SizedBox(width: 7),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
          if (!withTruck) const Icon(Icons.chevron_right_rounded, size: 20),
        ],
      ),
    ),
  );
}

class _RouteMap extends StatelessWidget {
  const _RouteMap({
    required this.next,
    required this.empty,
    required this.busy,
    required this.onVisit,
  });
  final DailyPlayer? next;
  final bool empty, busy;
  final VoidCallback? onVisit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final scale = width / 500;
      final large =
          MediaQuery.textScalerOf(context).scale(15) > 18 || width < 360;
      final height = 218 * scale;
      final call = _TravelButton(
        id: 'visit-next',
        label: tr(context, ru: 'К соседу', zh: '拜访邻居'),
        onPressed: onVisit,
        withTruck: false,
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: height,
            child: ClipRect(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: _Valley()),
                    ),
                  ),
                  Positioned(
                    left: 345 * scale,
                    top: 9 * scale,
                    child: WarehouseArt.hud(0, width: 120 * scale),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: warehouseMotion(context, 1570),
                    curve: Curves.easeInOutCubic,
                    child: Stack(
                      children: [
                        Positioned(
                          bottom: 5 * scale,
                          left: 2 * scale,
                          right: 4 * scale,
                          child: Container(
                            height: 20 * scale,
                            decoration: BoxDecoration(
                              color: const Color(0x41132e26),
                              borderRadius: BorderRadius.all(
                                Radius.elliptical(46 * scale, 11 * scale),
                              ),
                            ),
                          ),
                        ),
                        WarehouseArt.hud(3, width: 84 * scale),
                      ],
                    ),
                    builder: (context, progress, child) => Positioned(
                      left: (291 - 81 * progress) * scale,
                      top: (68 + 42 * progress) * scale,
                      child: child!,
                    ),
                  ),
                  Positioned(
                    left: 59 * scale,
                    top: (large || next == null ? 50 : 26) * scale,
                    child: ExcludeSemantics(
                      child: GestureDetector(
                        onTap: onVisit,
                        child: Container(
                          width: 96 * scale,
                          height: 96 * scale,
                          padding: EdgeInsets.all(4 * scale),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white,
                              width: 4 * scale,
                            ),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xffffedb2), warehouseGold],
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xff307667),
                                offset: Offset(0, 3),
                              ),
                              BoxShadow(
                                color: Color(0x350e483c),
                                offset: Offset(0, 7),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                          child: next != null
                              ? WarehouseArt.hud(1, width: 80 * scale)
                              : Icon(
                                  busy
                                      ? Icons.more_horiz_rounded
                                      : empty
                                      ? Icons.access_time_filled_rounded
                                      : Icons.done_all_rounded,
                                  color: warehouseInk,
                                  size: 51 * scale,
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (next != null && !large)
                    Positioned(
                      left: 14 * scale,
                      width: 186 * scale,
                      top: 117 * scale,
                      child: call,
                    ),
                ],
              ),
            ),
          ),
          if (large && next != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: call,
            ),
        ],
      );
    },
  );
}

// Coordinates are shared with the truck and the two stops above.
class _Valley extends CustomPainter {
  const _Valley();
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 500);
    final p = Paint();
    void ellipse(double x, double y, double w, double h, Color color) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: w, height: h),
        p..color = color,
      );
    }

    void line(Path path, double width, Color color) {
      c.drawPath(
        path,
        p
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width
          ..color = color,
      );
      p.style = PaintingStyle.fill;
    }

    void dashes(
      Path path,
      double step,
      double length,
      Color color,
      double width,
    ) {
      for (final metric in path.computeMetrics()) {
        for (double d = 0; d < metric.length; d += step) {
          line(metric.extractPath(d, d + length), width, color);
        }
      }
    }

    const deep = Color(0xff488476);
    const pale = Color(0xffd8efdd);
    const road = Color(0xff608180);
    c.drawRect(
      const Rect.fromLTWH(0, 0, 500, 218),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_mist, pale, Color(0xffabdfc9)],
        ).createShader(const Rect.fromLTWH(0, 0, 500, 218)),
    );
    for (final (x, y, w, h) in const [
      (26.0, 135.0, 341.0, 205.0),
      (410.0, 123.0, 301.0, 195.0),
      (196.0, 224.0, 277.0, 209.0),
    ]) {
      ellipse(x, y + 4, w, h, const Color(0x3891cab5));
      ellipse(x, y, w, h, const Color(0x88c1e7b3));
    }
    final river = Path()
      ..moveTo(207, -40)
      ..cubicTo(187, 64, 340, 55, 321, 132)
      ..cubicTo(307, 193, 395, 164, 415, 249);
    line(river, 60, const Color(0xffe5f3c8));
    line(river, 52, const Color(0xff6cbfaa));
    line(river, 46, const Color(0xff80dcd3));
    dashes(river, 39, 13, const Color(0x99e4fff4), 2.6);
    final creek = river.shift(const Offset(11, -4));
    dashes(creek, 55, 7, const Color(0x74e4fff4), 2);
    void tree(double x, double y, double h) {
      ellipse(x + 4, y, h * .86, h * .26, const Color(0x345a9368));
      line(
        Path()
          ..moveTo(x, y - 1)
          ..lineTo(x, y - 9),
        4,
        const Color(0xff886340),
      );
      for (final i in [0, 1]) {
        final top = y - h + i * -h * .19;
        final b = y - h * (.12 + i * .31);
        final r = h * (.38 - .09 * i);
        c.drawPath(
          Path()
            ..moveTo(x, top)
            ..lineTo(x - r, b - 3)
            ..quadraticBezierTo(x, b + 5, x + r, b - 3)
            ..close(),
          p..color = i == 0 ? deep : const Color(0xff30846b),
        );
        c.drawPath(
          Path()
            ..moveTo(x, top)
            ..lineTo(x - r, b - 3)
            ..lineTo(x - 1, b)
            ..close(),
          p..color = i == 0 ? const Color(0xff50ae80) : const Color(0xff79c68d),
        );
      }
    }

    void grass(double x, double y) {
      ellipse(x, y, 6, 3, const Color(0xff98cf9e));
      ellipse(x + 8, y - 3, 4, 2, const Color(0xff8ac99b));
      ellipse(x - 4, y - 5, 3, 2, const Color(0xfffcf6c8));
    }

    for (var i = 0; i < 38; i++) {
      grass((i * 91 % 493).toDouble(), (i * 53 % 181).toDouble() + 30);
    }
    for (final (x, y, h) in const [
      (8, 79, 54),
      (35, 83, 42),
      (13, 101, 28),
      (162, 58, 37),
      (187, 67, 25),
      (213, 121, 42),
      (233, 118, 25),
      (267, 106, 34),
      (341, 56, 36),
      (478, 101, 52),
      (496, 116, 32),
      (363, 177, 30),
      (390, 184, 45),
      (424, 202, 26),
      (453, 164, 21),
      (480, 189, 38),
      (15, 205, 39),
    ]) {
      tree(x.toDouble(), y.toDouble(), h.toDouble());
    }

    final path = Path()
      ..moveTo(400, 92)
      ..cubicTo(381, 117, 375, 117, 338, 136)
      ..lineTo(247, 183)
      ..cubicTo(177, 217, 159, 154, 105, 162)
      ..cubicTo(50, 168, 102, 225, 10, 235);
    line(path.shift(const Offset(0, 3)), 40, const Color(0x47437660));
    line(path, 40, const Color(0xfffaf1d1));
    line(path, 30, road);
    final bridge = Path()
      ..moveTo(360, 124.5)
      ..lineTo(294, 158.7);
    line(bridge.shift(const Offset(2, 7)), 44, const Color(0x5034544b));
    line(bridge, 44, const Color(0xffa87948));
    line(bridge, 38, const Color(0xffffca6d));
    line(bridge, 30, road);
    dashes(path, 19, 8, const Color(0xfffbefc9), 2.8);
    ellipse(402, 111, 135, 33, const Color(0x3b3c785b));

    ellipse(106, 154, 92, 21, const Color(0x40304d34));
    for (final (x, y) in const [(305, 48), (463, 133), (149, 191)]) {
      final at = Offset(x.toDouble(), y.toDouble());
      c.drawCircle(at, 4, p..color = Colors.white);
      c.drawCircle(at, 2.6, p..color = const Color(0xfff5af37));
    }
  }

  @override
  bool shouldRepaint(_Valley oldDelegate) => false;
}
