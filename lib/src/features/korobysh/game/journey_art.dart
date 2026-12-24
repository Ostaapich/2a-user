part of 'journey_ui.dart';

class _Sneaker extends StatelessWidget {
  const _Sneaker({this.white = false});
  final bool white;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 84,
    height: 53,
    child: CustomPaint(painter: _ShoePaint(white)),
  );
}

class _ShoePaint extends CustomPainter {
  const _ShoePaint(this.white);
  final bool white;
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 100, size.height / 62);
    final p = Paint()..color = const Color(0x25112430);
    c.drawOval(const Rect.fromLTWH(5, 49, 92, 9), p);
    final upper = Path()
      ..moveTo(5, 36)
      ..lineTo(8, 14)
      ..quadraticBezierTo(10, 9, 16, 14)
      ..quadraticBezierTo(30, 25, 42, 9)
      ..quadraticBezierTo(47, 4, 51, 11)
      ..quadraticBezierTo(63, 27, 84, 31)
      ..quadraticBezierTo(98, 33, 96, 43)
      ..quadraticBezierTo(78, 53, 14, 47)
      ..quadraticBezierTo(4, 47, 5, 36);
    c.drawPath(
      upper,
      p..color = white ? Colors.white : const Color(0xff172530),
    );
    c.drawPath(
      Path()
        ..moveTo(6, 29)
        ..lineTo(17, 22)
        ..lineTo(34, 44)
        ..lineTo(6, 39)
        ..close(),
      p..color = white ? const Color(0xffc0d4de) : const Color(0xff415866),
    );
    c.drawPath(
      Path()
        ..moveTo(5, 36)
        ..quadraticBezierTo(68, 48, 96, 38)
        ..lineTo(96, 45)
        ..quadraticBezierTo(77, 56, 6, 49)
        ..close(),
      p..color = const Color(0xfffff3d8),
    );
    p
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = warehouseInk;
    c.drawPath(
      Path()
        ..moveTo(7, 49)
        ..quadraticBezierTo(77, 56, 95, 46),
      p,
    );
    for (int i = 0; i < 4; i++) {
      final x = i * 5.0;
      c.drawLine(
        Offset(45 + x, 12 + x * .83),
        Offset(39 + x, 18 + x * .83),
        p..color = white ? warehouseJade : Colors.white,
      );
    }
    p
      ..color = const Color(0xfffa9e45)
      ..strokeWidth = 4;
    c.drawPath(
      Path()
        ..moveTo(26, 29)
        ..lineTo(34, 36)
        ..lineTo(43, 30)
        ..lineTo(52, 36),
      p,
    );
  }

  @override
  bool shouldRepaint(_ShoePaint old) => white != old.white;
}

class _Camera extends StatefulWidget {
  const _Camera({
    required this.parcel,
    required this.onDone,
    this.onPhotoTaken,
  });
  final JourneyParcel parcel;
  final ValueChanged<int>? onPhotoTaken;
  final VoidCallback onDone;
  @override
  State<_Camera> createState() => _CameraState();
}

class _CameraState extends State<_Camera> {
  late final lens = PageController(initialPage: frame);
  final photos = <int>{};
  late int frame = widget.parcel.variant % 2;
  bool moving = false;

  @override
  void dispose() {
    lens.dispose();
    super.dispose();
  }

  void rotate() {
    if (moving || photos.length == 2) return;
    final duration = warehouseMotion(context, 240);
    if (duration == Duration.zero) {
      lens.jumpToPage(1 - frame);
    } else {
      lens.animateToPage(
        1 - frame,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    }
  }

  void capture() {
    if (moving || photos.length == 2) return;
    if (photos.contains(frame)) return rotate();
    setState(() => photos.add(frame));
    widget.onPhotoTaken?.call(frame);
    if (photos.length == 1) _floorClick(context);
    if (photos.length == 2 && MediaQuery.disableAnimationsOf(context)) {
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    final other = frame == 0 ? t('Ярлык', '尺码标签') : t('Общий вид', '全貌');
    final taken = photos.contains(frame);
    final action = taken ? other : t('Снять', '拍照');
    return _ConsoleShell(
      child: Column(
        children: [
          Semantics(
            button: true,
            label: other,
            child: GestureDetector(
              key: const ValueKey('lesson-viewfinder'),
              onTap: rotate,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  height: 168,
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      colors: [Color(0xffeaf6e6), Color(0xff80b5ad)],
                      radius: .78,
                      center: Alignment(0, -.5),
                    ),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NotificationListener<ScrollNotification>(
                        onNotification: (event) {
                          if (event is ScrollStartNotification) moving = true;
                          if (event is ScrollEndNotification) moving = false;
                          return false;
                        },
                        child: PageView(
                          controller: lens,
                          onPageChanged: (value) =>
                              setState(() => frame = value),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                22,
                                13,
                                22,
                                10,
                              ),
                              child: Stack(
                                alignment: Alignment.center,
                                fit: StackFit.expand,
                                children: [
                                  Align(
                                    alignment: const Alignment(0, .78),
                                    child: FractionallySizedBox(
                                      widthFactor: .94,
                                      child: Container(
                                        height: 31,
                                        decoration: const ShapeDecoration(
                                          shape: StadiumBorder(),
                                          color: Color(0x6544736b),
                                          shadows: [
                                            BoxShadow(
                                              color: Color(0x3344736b),
                                              blurRadius: 12,
                                              offset: Offset(0, 6),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  FittedBox(
                                    child: _Sneaker(
                                      white: widget.parcel.wrongColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Center(
                              child: Transform.rotate(
                                angle: -.07,
                                child: _SizeTag(widget.parcel),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IgnorePointer(
                        child: CustomPaint(painter: _FinderMark(taken)),
                      ),
                      Positioned(
                        top: 8,
                        left: 10,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: warehouseInk,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              frame == 0 ? '1×' : '3×',
                              style: _bold.copyWith(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 9),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0; i < 2; i++)
                                AnimatedContainer(
                                  duration: warehouseMotion(context),
                                  width: frame == i ? 23 : 8,
                                  height: 7,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: frame == i
                                        ? warehouseInk
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      // Keep a running flash mounted if motion is disabled
                      // between taking the last picture and its completion.
                      if (photos.isNotEmpty)
                        IgnorePointer(
                          child: TweenAnimationBuilder<double>(
                            key: ValueKey(photos.length),
                            tween: Tween(
                              begin: MediaQuery.disableAnimationsOf(context)
                                  ? 0.0
                                  : .86,
                              end: 0.0,
                            ),
                            duration: warehouseMotion(context, 210),
                            onEnd: photos.length == 2 ? widget.onDone : null,
                            builder: (_, opacity, _) => ColoredBox(
                              color: Colors.white.withValues(alpha: opacity),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < 2; i++)
                        Flexible(
                          child: _FrameThumb(
                            white: widget.parcel.wrongColor,
                            tag: i == 1,
                            taken: photos.contains(i),
                            active: i == frame,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Semantics(
                button: true,
                label: '$action · ${photos.length}/2',
                child: IconButton.filled(
                  key: const ValueKey('lesson-shot'),
                  onPressed: capture,
                  style: IconButton.styleFrom(
                    backgroundColor: warehouseGold,
                    foregroundColor: warehouseInk,
                    minimumSize: const Size.square(56),
                    side: const BorderSide(width: 3, color: Colors.white),
                  ),
                  icon: Icon(
                    taken ? Icons.swap_horiz_rounded : Icons.camera_alt_rounded,
                    size: 26,
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('lesson-rotate'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: rotate,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.flip_camera_android_outlined,
                          color: warehouseGold,
                          size: 21,
                        ),
                        Text(
                          other,
                          textAlign: TextAlign.center,
                          style: _bold.copyWith(
                            color: Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FrameThumb extends StatelessWidget {
  const _FrameThumb({
    required this.white,
    required this.tag,
    required this.taken,
    required this.active,
  });
  final bool tag, taken, active, white;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: warehouseMotion(context),
    width: 39,
    height: 39,
    margin: const EdgeInsets.only(right: 4),
    decoration: BoxDecoration(
      color: taken ? const Color(0xff9ee5c7) : const Color(0xff28544d),
      borderRadius: BorderRadius.circular(9),
      border: Border.all(
        color: active ? warehouseGold : const Color(0xff518574),
        width: 2,
      ),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (tag)
          Icon(
            Icons.sell_rounded,
            color: taken ? warehouseInk : warehouseSky,
            size: 20,
          )
        else
          FittedBox(child: _Sneaker(white: white)),
        if (taken)
          const Positioned(
            right: 0,
            bottom: 0,
            child: Icon(Icons.check_circle, color: warehouseJade, size: 14),
          ),
      ],
    ),
  );
}

class _SizeTag extends StatelessWidget {
  const _SizeTag(this.parcel);
  final JourneyParcel parcel;
  @override
  Widget build(BuildContext context) => FittedBox(
    child: Container(
      width: 155,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xffe8e8e5),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x493c514f),
            offset: Offset(0, 6),
            blurRadius: 9,
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: const Color(0xffafbdbe)),
          borderRadius: BorderRadius.circular(6),
        ),
        padding: const EdgeInsets.all(7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'MDL ${parcel.sentModel}   •   ${parcel.order}',
              style: _small.copyWith(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            Text('EU ${parcel.sentSize}', style: _bold.copyWith(fontSize: 27)),
            const SizedBox(height: 5),
            SizedBox(
              height: 17,
              child: Row(
                children: [
                  for (var i = 0; i < 43; i++)
                    Expanded(
                      flex: 1 + (i * 7) % 4,
                      child: ColoredBox(
                        color: i.isEven ? warehouseInk : Colors.white,
                        child: const SizedBox.expand(),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FinderMark extends CustomPainter {
  const _FinderMark(this.taken);
  final bool taken;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final h = size.height;
    paint
      ..color = const Color(0x48ffffff)
      ..strokeWidth = 1;
    for (var i = 1; i <= 2; i++) {
      canvas.drawLine(Offset(w * i / 3, 0), Offset(w * i / 3, h), paint);
      canvas.drawLine(Offset(0, h * i / 3), Offset(w, h * i / 3), paint);
    }
    paint
      ..color = taken ? warehouseJade : Colors.white
      ..strokeWidth = 3;
    for (final sign in [-1.0, 1.0]) {
      for (final vertical in [-1.0, 1.0]) {
        final x = w / 2 + sign * (w / 2 - 22);
        final y = h / 2 + vertical * (h / 2 - 24);
        canvas.drawPath(
          Path()
            ..moveTo(x - sign * 15, y)
            ..lineTo(x, y)
            ..lineTo(x, y - vertical * 15),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FinderMark old) => taken != old.taken;
}

class _Night extends StatelessWidget {
  const _Night({required this.morning});
  final bool morning;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: warehouseMotion(context, 450),
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: morning ? const Color(0xffffe4a6) : const Color(0xff263451),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      children: [
        Icon(
          morning ? Icons.wb_sunny_rounded : Icons.nightlight_round,
          color: morning ? warehouseInk : warehouseGold,
          size: 33,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            morning
                ? _word(context, 'Завтра · 08:00', '次日 · 08:00')
                : _word(context, 'Сегодня · 21:00', '今天 · 21:00'),
            style: _bold.copyWith(color: morning ? warehouseInk : Colors.white),
          ),
        ),
        const WarehouseArt.hud(0, width: 46),
      ],
    ),
  );
}
