part of 'journey_ui.dart';

const _packingText = TextStyle(
  fontSize: 14,
  height: 1.15,
  fontWeight: FontWeight.w800,
  color: warehouseInk,
);
const _packed = Color(0xff14796b);
const _problem = Color(0xff993918);

/// Complete once, after the item settles. Leaving a lesson cancels its ticker.
abstract class _Worktop<T extends StatefulWidget> extends State<T>
    with SingleTickerProviderStateMixin {
  late final motion = AnimationController(vsync: this)
    ..addListener(() => setState(() {}));
  bool busy = false;
  String word(String ru, String zh) => _word(context, ru, zh);

  Future<void> play(int ms, VoidCallback finish) async {
    if (busy) return;
    busy = true;
    motion.duration = warehouseMotion(context, ms);
    await motion.forward(from: 0);
    if (mounted) finish();
  }

  @override
  void dispose() {
    motion.dispose();
    super.dispose();
  }

  Widget surface(List<Widget> children) => _ConsoleShell(
    child: Material(
      color: const Color(0xffd9ede5),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}

class _PackStation extends StatefulWidget {
  const _PackStation({required this.variation, required this.onDone});
  final int variation;
  final VoidCallback onDone;
  @override
  State<_PackStation> createState() => _PackStationState();
}

class _PackStationState extends _Worktop<_PackStation> {
  // Items and packaging move independently. Each run stays stable while
  // dragging, showing hints and retrying the same item.
  static const orders = [
    (items: [0, 1, 2], slots: [0, 1, 2]),
    (items: [1, 2, 0], slots: [2, 0, 1]),
    (items: [2, 0, 1], slots: [1, 2, 0]),
    (items: [0, 2, 1], slots: [0, 1, 2]),
    (items: [2, 1, 0], slots: [1, 2, 0]),
    (items: [1, 0, 2], slots: [2, 0, 1]),
  ];
  late final order = orders[widget.variation % orders.length];
  int get product => order.items[item];
  int get target => order.slots.indexOf(const [2, 0, 1][product]);
  int item = 0;
  int? wrong;
  void choose(int id) {
    if (busy) return;
    _floorClick(context);
    if (id != target) {
      setState(() => wrong = id);
      return;
    }
    wrong = null;
    play(510, () {
      if (item == order.items.length - 1) {
        widget.onDone();
      } else {
        busy = false;
        motion.reset();
        setState(() => item++);
      }
    });
  }

  String get hint => switch (product) {
    0 => word('Толстовке хватит мягкой защиты.', '卫衣只需要软包装。'),
    1 => word('Чашке нужен мягкий вкладыш.', '瓷杯需要缓冲填充物。'),
    _ => word('Тяжёлый мотор укрепи деревом.', '重型电机需要木架加固。'),
  };

  Widget slot(int id) {
    final pack = order.slots[id];
    final label = [
      word('Коробка', '内衬纸箱'),
      word('Обрешётка', '木架'),
      word('Мешок', '编织袋'),
    ][pack];
    final solved = busy && id == target;
    return Expanded(
      child: DragTarget<int>(
        onWillAcceptWithDetails: (d) => d.data == item && !busy,
        onAcceptWithDetails: (d) => choose(id),
        builder: (_, over, _) {
          final color = solved
              ? _packed
              : over.isNotEmpty
              ? warehouseGold
              : wrong == id
              ? const Color(0xffffd9c9)
              : Colors.white;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: color,
              borderRadius: BorderRadius.circular(13),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: ValueKey('lesson-cell-$id'),
                onTap: () => choose(id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 7,
                    horizontal: 2,
                  ),
                  child: Column(
                    children: [
                      if (solved && motion.value > .6)
                        const Icon(
                          Icons.check_circle_rounded,
                          color: Colors.white,
                          size: 51,
                        )
                      else
                        _FreightArt(_Piece.values[3 + pack]).image(64, 51),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          textAlign: TextAlign.center,
                          style: _packingText.copyWith(
                            fontSize: 13,
                            color: solved ? Colors.white : warehouseInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = [
      word('Толстовка', '卫衣'),
      word('Фарфоровая чашка', '瓷杯'),
      word('Мотор · 45 кг', '电机 · 45公斤'),
    ][product];
    final art = _FreightArt(_Piece.values[product]).image(85, 73);
    final phase = Curves.easeInOutCubic.transform(
      (motion.value * 1.6).clamp(0.0, 1.0),
    );
    return surface([
      Padding(
        padding: const EdgeInsets.fromLTRB(13, 10, 13, 0),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(label, style: _packingText),
              ),
            ),
            for (int i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: i < item
                      ? _packed
                      : i == item
                      ? warehouseGold
                      : Colors.white,
                  child: i < item
                      ? const Icon(Icons.check, size: 14, color: Colors.white)
                      : Text(
                          '${i + 1}',
                          style: _packingText.copyWith(fontSize: 12),
                        ),
                ),
              ),
          ],
        ),
      ),
      LayoutBuilder(
        builder: (_, c) => Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            const Positioned(
              top: 35,
              left: 0,
              right: 0,
              height: 46,
              child: CustomPaint(painter: _FreightArt(_Piece.belt)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 89, 4, 8),
              child: Row(children: [for (int i = 0; i < 3; i++) slot(i)]),
            ),
            Transform.translate(
              offset: Offset(
                (target - 1) * phase * (c.maxWidth - 8) / 3,
                78 * phase,
              ),
              child: Transform.scale(
                scale: 1 - phase * .98,
                child: Draggable<int>(
                  key: const ValueKey('lesson-freight'),
                  data: item,
                  maxSimultaneousDrags: busy ? 0 : 1,
                  feedback: art,
                  childWhenDragging: Opacity(opacity: .2, child: art),
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey(item),
                    tween: Tween(begin: -c.maxWidth * .43, end: 0),
                    curve: Curves.easeOutCubic,
                    duration: warehouseMotion(context, 300),
                    child: art,
                    builder: (_, dx, child) => Transform.translate(
                      offset: Offset(dx, 0),
                      child: child,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      if (wrong != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 5),
          child: Semantics(
            liveRegion: true,
            child: Text(
              hint,
              style: _packingText.copyWith(color: _problem),
              textAlign: TextAlign.center,
            ),
          ),
        ),
    ]);
  }
}

class _VolumeBench extends StatefulWidget {
  const _VolumeBench({required this.parcel, required this.onDone});
  final JourneyParcel parcel;
  final VoidCallback onDone;
  @override
  State<_VolumeBench> createState() => _VolumeBenchState();
}

class _VolumeBenchState extends _Worktop<_VolumeBench> {
  JourneyParcel get order => widget.parcel;
  List<int> get sizes => order.boxSizes;
  int get initial => order.litres == sizes.last ? sizes.first : sizes.last;
  late int volume = initial;
  bool tried = false;
  bool get tooSmall => volume < order.litres;
  static const scaleText = TextStyle(
    fontFamily: 'IBM Plex Mono',
    fontFamilyFallback: ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
    fontSize: 14,
    height: 1.2,
    fontWeight: FontWeight.w500,
  );
  String cubicMeters(double v) => word(
    '${v.toStringAsFixed(3).replaceAll(".", ",")} м³',
    '${v.toStringAsFixed(3)} m³',
  );

  void testVolume(int v) {
    if (busy) return;
    _floorClick(context);
    setState(() {
      volume = v;
      tried = true;
    });
    if (v == order.litres) play(630, widget.onDone);
  }

  @override
  Widget build(BuildContext context) {
    final density = (order.massTenths * 100 / volume).round();
    final readout = tooSmall
        ? word('Не помещается', '放不下')
        : word('$density кг/м³', '$density kg/m³');
    return surface([
      Padding(
        padding: const EdgeInsets.all(10),
        child: Semantics(
          liveRegion: true,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 5,
            children: [
              Text(
                cubicMeters(volume / 1000),
                style: scaleText.copyWith(color: warehouseInk),
              ),
              Text(
                readout,
                style: scaleText.copyWith(color: tooSmall ? _problem : _packed),
              ),
            ],
          ),
        ),
      ),
      LayoutBuilder(
        builder: (_, c) => GestureDetector(
          key: const ValueKey('lesson-wall'),
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) {
            if (busy) return;
            setState(() {
              tried = false;
              final percent =
                  (d.localPosition.dx / c.maxWidth * 300 - 26) / 224;
              volume = (percent.clamp(0, 1) * sizes.last).round();
              if (volume < sizes.first) volume = sizes.first;
            });
          },
          onHorizontalDragCancel: () {
            if (!busy) setState(() => volume = initial);
          },
          onHorizontalDragEnd: (_) => testVolume(
            sizes.reduce(
              (a, b) => (volume - a).abs() <= (volume - b).abs() ? a : b,
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 115,
            child: CustomPaint(
              painter: _FreightArt(
                _Piece.volume,
                volume / sizes.last,
                order.litres / sizes.last,
              ),
              child: busy
                  ? const Center(
                      child: CircleAvatar(
                        backgroundColor: _packed,
                        child: Icon(Icons.check, color: Colors.white),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 5, 6, 8),
        child: Row(
          children: [
            for (final (i, v) in sizes.indexed)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: TextButton(
                    key: ValueKey('lesson-volume-$i'),
                    onPressed: () => testVolume(v),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      minimumSize: const Size(48, 48),
                      backgroundColor: v == volume
                          ? warehouseInk
                          : Colors.white,
                      foregroundColor: v == volume
                          ? Colors.white
                          : warehouseInk,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                      textStyle: scaleText,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        tr(
                          context,
                          ru: '$v л',
                          zh: '$v 升',
                          en: '$v L',
                          be: '$v л',
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (tried && !busy)
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 9),
          child: Semantics(
            liveRegion: true,
            child: Text(
              tooSmall
                  ? word('Часть груза осталась снаружи.', '货物超出箱子。')
                  : word('В коробке осталось место.', '箱子里还有空隙。'),
              style: _packingText.copyWith(color: _problem),
              textAlign: TextAlign.center,
            ),
          ),
        ),
    ]);
  }
}

class _OpenParcel extends StatefulWidget {
  const _OpenParcel({required this.onDone});
  final VoidCallback onDone;
  @override
  State<_OpenParcel> createState() => _OpenParcelState();
}

class _OpenParcelState extends _Worktop<_OpenParcel> {
  double pulled = 0;
  void open() => play(590, widget.onDone);
  @override
  Widget build(BuildContext context) => surface([
    LayoutBuilder(
      builder: (_, c) => GestureDetector(
        onHorizontalDragUpdate: (d) {
          if (!busy) {
            setState(
              () => pulled = (pulled + d.delta.dx / (c.maxWidth * .58)).clamp(
                0.0,
                1.0,
              ),
            );
          }
        },
        onHorizontalDragCancel: () {
          if (!busy) setState(() => pulled = 0);
        },
        onHorizontalDragEnd: (d) {
          if (busy) return;
          if (pulled > .62 ||
              (pulled > .08 && d.velocity.pixelsPerSecond.dx > 350)) {
            open();
          } else {
            setState(() => pulled = 0);
          }
        },
        child: Semantics(
          label: word('Открыть коробку', '打开包裹'),
          button: true,
          child: InkWell(
            key: const ValueKey('lesson-unbox'),
            onTap: open,
            child: SizedBox(
              height: 190,
              width: double.infinity,
              child: CustomPaint(
                painter: _FreightArt(
                  _Piece.parcel,
                  pulled + (2 - pulled) * motion.value,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ]);
}

enum _Piece { hoodie, cup, motor, box, crate, sack, belt, volume, parcel }

/// Artwork uses either a 100 × 80 item tile or a 300-unit work surface.
class _FreightArt extends CustomPainter {
  const _FreightArt(this.piece, [this.amount = 0, this.fill = 0]);
  final _Piece piece;
  final double amount, fill;

  Widget image(double w, double h) =>
      CustomPaint(painter: this, size: Size(w, h));
  @override
  bool shouldRepaint(_FreightArt old) =>
      old.piece != piece || old.amount != amount || old.fill != fill;

  @override
  void paint(Canvas canvas, Size size) {
    final brush = _PackingBrush(canvas);
    canvas.save();
    switch (piece) {
      case _Piece.belt:
        canvas.scale(size.width / 300, size.height / 46);
        brush.belt();
      case _Piece.volume:
        canvas.scale(size.width / 300, size.height / 115);
        brush.volume(amount, fill);
      case _Piece.parcel:
        canvas.translate(size.width / 2, size.height / 2);
        final scale = (size.width / 300).clamp(.4, 1.12);
        canvas.scale(scale);
        canvas.translate(-150, -95);
        brush.parcel(amount);
      default:
        canvas.scale(size.width / 100, size.height / 80);
        brush.item(piece);
    }
    canvas.restore();
  }
}

class _PackingBrush {
  _PackingBrush(this.c);
  final Canvas c;
  static const ink = 0xff163d43,
      mint = 0xff36b69e,
      jade = 0xff137a69,
      white = 0xfffffcf3,
      honey = 0xffffc15a,
      apricot = 0xfff78d43,
      oak = 0xffb66a35,
      sand = 0xffedb06b,
      light = 0xffffda9d,
      steel = 0xff637885,
      navy = 0xff344e5f;

  void line(
    double a,
    double b,
    double x,
    double y,
    int color, [
    double width = 2,
  ]) => c.drawLine(
    Offset(a, b),
    Offset(x, y),
    Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = Color(color),
  );
  void box(double x, double y, double w, double h, int color, [double r = 0]) =>
      c.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        Paint()..color = Color(color),
      );
  void oval(double x, double y, double w, double h, int color) => c.drawOval(
    Rect.fromCenter(center: Offset(x, y), width: w, height: h),
    Paint()..color = Color(color),
  );
  void shape(int color, List<double> xy) {
    final path = Path()..moveTo(xy[0], xy[1]);
    for (int i = 2; i < xy.length; i += 2) {
      path.lineTo(xy[i], xy[i + 1]);
    }
    c.drawPath(path..close(), Paint()..color = Color(color));
  }

  void label(double x, double y) {
    box(x, y, 22, 14, white, 1);
    for (final i in [3, 5, 9, 12, 14, 18]) {
      line(x + i, y + 3, x + i, y + 10, ink, i % 2 == 0 ? 1 : 2);
    }
  }

  void item(_Piece piece) {
    oval(51, 70, 80, 10, 0x26062826);
    switch (piece) {
      case _Piece.hoodie:
        oval(49, 23, 41, 42, 0xff126c71);
        oval(49, 22, 32, 27, ink);
        // Cuffs, waist and a folded sleeve on each side of the torso.
        box(27, 26, 47, 45, jade);
        shape(jade, [34, 16, 13, 25, 4, 57, 18, 64, 34, 32]);
        shape(jade, [65, 16, 86, 25, 97, 57, 82, 64, 65, 32]);
        shape(mint, [34, 16, 14, 25, 5, 52, 19, 58, 33, 28]);
        shape(mint, [65, 16, 85, 25, 93, 51, 80, 55, 65, 30]);
        shape(mint, [34, 16, 30, 34, 73, 34, 65, 16, 49, 28]);
        box(30, 34, 43, 30, mint);
        shape(jade, [42, 46, 58, 46, 65, 57, 35, 57]);
        line(44, 26, 44, 37, white, 2.7);
        line(55, 26, 55, 35, white, 2.7);
        line(59, 33, 64, 32, honey, 4);
      case _Piece.cup:
        oval(47, 61, 90, 17, 0xff799da2);
        oval(47, 58, 90, 16, white);
        oval(47, 57, 72, 11, 0xffd3ebe8);
        oval(76, 34, 35, 33, white);
        oval(76, 34, 20, 18, jade);
        oval(76, 34, 15, 13, 0xffd9ede5);
        box(15, 16, 59, 42, white, 15);
        box(15, 16, 59, 24, white);
        oval(45, 17, 60, 18, white);
        oval(45, 17, 53, 12, 0xff9dbec6);
        oval(45, 19, 47, 8, 0xffd0e6e8);
        line(16, 31, 73, 31, 0xff3b7fa0, 4);
        line(16, 36, 73, 36, 0xffe89a36);
        for (int i = 0; i < 4; i++) {
          final x = 23.0 + i * 14;
          shape(0xff3b7fa0, [x, 39, x + 5, 44, x, 49, x - 5, 44]);
        }
      case _Piece.motor:
        box(13, 62, 73, 8, navy, 2);
        box(10, 19, 64, 44, navy, 9);
        box(15, 19, 57, 43, steel, 6);
        for (int i = 0; i < 5; i++) {
          box(17 + i * 7, 21, 4, 40, ink, 2);
          box(17 + i * 7, 21, 2, 36, 0xff9fb6c2, 2);
        }
        box(23, 7, 24, 15, navy, 3);
        box(22, 6, 24, 10, apricot, 2);
        oval(65, 41, 38, 46, ink);
        oval(66, 41, 32, 41, honey);
        oval(67, 41, 22, 30, navy);
        box(66, 35, 26, 12, steel, 4);
        line(68, 37, 91, 37, white);
        oval(92, 41, 9, 12, ink);
      case _Piece.box:
        shape(oak, [17, 31, 84, 31, 84, 60, 70, 70, 17, 70]);
        box(17, 31, 53, 39, sand);
        label(41, 50);
        shape(0xff75422c, [17, 31, 35, 16, 84, 16, 70, 31]);
        shape(light, [17, 31, 70, 31, 57, 45, 4, 45]);
        shape(light, [35, 16, 84, 16, 91, 6, 41, 6]);
        shape(0xffd18b48, [70, 31, 84, 16, 97, 25, 84, 40]);
        for (int i = 0; i < 4; i++) {
          oval(34 + i * 11, 25, 12, 8, white);
          oval(35 + i * 11, 26, 7, 3, 0xffc8e8e5);
        }
      case _Piece.crate:
        box(9, 19, 77, 49, oak, 2);
        shape(0xff8a4924, [86, 19, 94, 10, 94, 59, 86, 68]);
        shape(light, [9, 19, 18, 10, 94, 10, 86, 19]);
        for (int i = 0; i < 4; i++) {
          box(10, 21 + i * 12, 75, 10, sand);
        }
        line(23, 57, 72, 32, oak, 9);
        line(23, 54, 72, 29, light, 8);
        for (final x in [15.0, 72.0]) {
          box(x, 19, 8, 51, light);
          for (final y in [24.0, 63.0]) {
            oval(x + 4, y, 4, 4, navy);
          }
        }
      case _Piece.sack:
        box(18, 21, 64, 49, jade, 14);
        box(19, 19, 59, 45, mint, 12);
        shape(mint, [29, 9, 65, 7, 58, 21, 39, 24]);
        line(37, 18, 61, 18, honey, 5);
        line(35, 35, 65, 35, jade, 5);
        line(35, 55, 65, 55, jade, 5);
        label(39, 38);
      default:
        break;
    }
  }

  void belt() {
    box(0, 3, 300, 40, ink);
    for (int i = 0; i < 19; i++) {
      box(3 + i * 16, 6, 13, 27, steel, 4);
      box(5 + i * 16, 6, 5, 27, 0xffb5cbd1, 3);
    }
    box(0, 34, 300, 9, honey);
    for (int i = 0; i < 11; i++) {
      final x = i * 30.0;
      shape(ink, [x, 34, x + 7, 34, x + 1, 43, x - 6, 43]);
    }
    for (final x in [24.0, 50.0, 235.0, 261.0]) {
      line(x, 13, x + 8, 19, white, 4);
      line(x, 25, x + 8, 19, white, 4);
    }
  }

  void volume(double v, double fill) {
    final x = 26 + 224 * v;
    final edge = 26 + 224 * fill;
    box(19, 11, 251, 81, 0xffbdcec8, 4);
    box(26, 18, 243, 66, 0xfffaf8e9);
    box(x, 11, 270 - x, 81, 0x4d6d8681);
    for (double left = edge + 2; left + 13 < x; left += 12) {
      line(left, 77, left + 13, 24, 0xffe6e5d4, 5);
    }
    final count = (fill * 3).round();
    final width = (edge - 26) / count;
    for (int i = 0; i < count; i++) {
      final a = 26 + width * i;
      box(a, 18, width, 66, oak, 3);
      box(a, 18, width - 1, 62, sand, 2);
      box(a + width / 2 - 5, 18, 10, 62, light);
      label(a + 6, 53);
    }
    if (v < fill) box(x, 18, edge - x, 66, 0x99c74220);
    for (int i = 0; i <= 16; i++) {
      final a = 26.0 + i * 14;
      line(a, 97, a, i % 4 == 0 ? 107 : 101, ink, i % 4 == 0 ? 2 : 1);
    }
    box(x, 10, 15, 83, ink, 2);
    box(x, 9, 11, 82, honey, 2);
    box(x - 16, 33, 44, 36, ink, 12);
    box(x - 16, 30, 44, 36, jade, 12);
    for (final sign in [-1.0, 1.0]) {
      line(x + 6 + sign * 13, 48, x + 6 + sign * 7, 42, white, 3);
      line(x + 6 + sign * 13, 48, x + 6 + sign * 7, 54, white, 3);
    }
  }

  void parcel(double progress) {
    final peel = progress.clamp(.0, 1.0);
    final lift = (progress - 1).clamp(.0, 1.0);
    final edge = 65 + 170 * peel;
    oval(150, 165, 213, 24, 0x30163a33);
    box(59, 39, 182, 129, oak, 6);
    box(59, 35, 182, 128, oak, 6);
    box(65, 41, 170, 116, ink);
    box(65, 99, 170, 44, sand);
    for (final s in [-1.0, 1.0]) {
      c.save();
      c.translate(150, 99 + 64 * s);
      c.scale(1, (1 - 1.33 * lift) * s);
      box(-91, -63, 182, 63, s < 0 ? light : sand, 3);
      if (s > 0) {
        label(53, -28);
        box(-73, -27, 21, 15, oak, 1);
        for (final x in [-67.0, -59.0]) {
          line(x, -23, x, -15, white);
          shape(white, [x - 3, -20, x, -25, x + 3, -20]);
        }
      } else {
        line(-77, -14, 80, -14, white, 1);
        label(50, -48);
        box(-68, -49, 23, 19, white, 1);
        line(-63, -45, -50, -45, ink);
        line(-63, -40, -56, -40, ink);
      }
      c.restore();
    }
    if (peel < 1) {
      box(edge, 85, 235 - edge, 28, jade);
      for (int i = 0; i < 7; i++) {
        final x = 72 + i * 23.0;
        if (x < edge) continue;
        line(x, 93, x + 6, 99, white, 3);
        line(x, 105, x + 6, 99, white, 3);
      }
      oval(edge, 101, 37, 37, oak);
      oval(edge, 98, 37, 37, honey);
      line(edge - 7, 98, edge + 7, 98, ink, 3);
      line(edge + 1, 91, edge + 8, 98, ink, 3);
      line(edge + 1, 105, edge + 8, 98, ink, 3);
    }
    if (lift > 0) {
      oval(150, 99, 132 * lift, 63 * lift, 0xffeb9f3e);
      oval(150, 99, 125 * lift, 56 * lift, light);
      for (int i = 0; i < 7; i++) {
        final x = 51 + i * 32.0;
        final s = i.isEven ? -1.0 : 1.0;
        final y = 98 + s * (15 + (35 + i * 5) * lift);
        line(x, y, x + 6, y + 5, i % 2 == 0 ? honey : mint, 5);
      }
    }
  }
}
