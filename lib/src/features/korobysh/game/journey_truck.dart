part of 'journey_ui.dart';

class _LoadTruck extends StatefulWidget {
  const _LoadTruck({
    required this.variation,
    required this.onDone,
    required this.skill,
  });
  final SkillMode skill;
  final int variation;
  final VoidCallback onDone;
  @override
  State<_LoadTruck> createState() => _LoadTruckState();
}

class _LoadTruckState extends State<_LoadTruck> {
  static const manifests = [
    [3, 3, 2],
    [2, 3, 3],
    [3, 2, 3],
    [4, 2, 2],
    [2, 4, 2],
    [2, 2, 4],
    [3, 1, 2, 2],
    [2, 2, 2, 2],
    [1, 3, 1, 3],
    [2, 1, 3, 2],
    [1, 2, 2, 3],
    [4, 1, 1, 2],
  ];
  static const challenges = [
    [2, 1, 2, 1, 2],
    [1, 1, 3, 1, 2],
    [1, 2, 1, 3, 1],
    [3, 1, 1, 2, 1],
  ];
  List<int> get sizes => switch (widget.skill) {
    SkillMode.beginner => manifests[widget.variation % manifests.length],
    SkillMode.experienced => manifests[6 + widget.variation % 6],
    SkillMode.master => challenges[widget.variation % challenges.length],
  };
  bool get guided => widget.skill == SkillMode.beginner;
  bool assisting = false;
  final cargo = <List<int>>[];
  late Set<(int, bool)> legal = options();
  late bool down = guided && legal.every((s) => s.$2);
  int? hover;
  String? failure;
  bool get loaded => cargo.length == sizes.length;
  int get length => loaded ? sizes.last : sizes[cargo.length];
  Set<int> get occupied => cargo.expand((strip) => strip).toSet();
  List<int> span(int i) => List.generate(length, (d) => i + d * (down ? 4 : 1));

  // One bit per square of the 4×2 bed. Only offer starts that still allow
  // every remaining parcel to fit, including a possible 90-degree turn.
  Set<(int, bool)> options() {
    if (loaded) return {};
    bool fits(int n, int used, int start, bool vertical) {
      final size = sizes[n];
      if (vertical ? size != 2 || start >= 4 : start % 4 + size > 4) {
        return false;
      }
      final mask = (vertical ? 0x11 : (1 << size) - 1) << start;
      if ((used & mask) != 0) return false;
      final next = used | mask;
      if (n == sizes.length - 1) return next == 0xff;
      for (int i = 0; i < 8; i++) {
        if (fits(n + 1, next, i, false) || fits(n + 1, next, i, true)) {
          return true;
        }
      }
      return false;
    }

    final used = occupied.fold(0, (mask, i) => mask | (1 << i));
    return {
      for (final vertical in [false, true])
        for (int i = 0; i < 8; i++)
          if (fits(cargo.length, used, i, vertical)) (i, vertical),
    };
  }

  void nextPiece() {
    legal = options();
    assisting = false;
    down = !loaded && guided && legal.every((s) => s.$2);
  }

  String? obstruction(List<int> strip) {
    if (legal.contains((strip.first, down))) return null;
    if (!legal.any((s) => s.$2 == down)) return down ? 'turn' : 'upright';
    if (strip.last >= 8 ||
        (!down && strip.last ~/ 4 != strip.first ~/ 4) ||
        strip.any(occupied.contains)) {
      return 'overlap';
    }
    return 'gap';
  }

  void place(int i) {
    if (loaded) return;
    final strip = span(i);
    _floorClick(context);
    setState(() {
      hover = null;
      failure = obstruction(strip);
      if (failure != null) return;
      cargo.add(strip);
      nextPiece();
    });
    if (loaded && MediaQuery.disableAnimationsOf(context)) widget.onDone();
  }

  void edit({bool reset = false, bool rotate = false}) {
    if (loaded || (!reset && !rotate && cargo.isEmpty)) return;
    _floorClick(context);
    setState(() {
      hover = null;
      failure = null;
      if (rotate) {
        down = !down;
        assisting = false;
      } else {
        reset ? cargo.clear() : cargo.removeLast();
        nextPiece();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    final headline = switch (failure) {
      'turn' => t('Поверни груз вдоль кузова', '请将货物转为横向'),
      'upright' => t('Поверни груз поперёк кузова', '请将货物转为纵向'),
      'gap' => t('Оставь место для других грузов', '请为其他货物预留空间'),
      'overlap' => t('Ищи свободные клетки', '请选择空位'),
      _ when assisting => t('Начни с зелёной стрелки', '从绿色箭头开始'),
      _ when !guided && !loaded => tr(
        context,
        ru: 'Очередь · ${sizes.skip(cargo.length).join(' → ')}',
        en: 'Release · ${sizes.skip(cargo.length).join(' → ')}',
        be: 'Чарга · ${sizes.skip(cargo.length).join(' → ')}',
        zh: '队列 · ${sizes.skip(cargo.length).join(' → ')}',
      ),
      _ =>
        loaded
            ? t('В путь!', '出发！')
            : tr(
                context,
                ru: 'Загружено · ${occupied.length} / 8',
                en: 'Loaded — ${occupied.length} / 8',
                be: 'Загружана · ${occupied.length} / 8',
                zh: '已装车 · ${occupied.length} / 8',
              ),
    };
    final piece = _TrayLoad(
      index: loaded ? sizes.length - 1 : cargo.length,
      vertical: down,
    );
    return _ConsoleShell(
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    headline,
                    style: _bold.copyWith(
                      fontSize: 14,
                      color: failure == null ? Colors.white : warehouseGold,
                    ),
                  ),
                ),
              ),
              if (!guided)
                IconButton(
                  key: const ValueKey('truck-hint'),
                  tooltip: t('Подсказать ход', '提示下一步'),
                  onPressed: loaded
                      ? null
                      : () => setState(() {
                          assisting = true;
                          failure = null;
                          if (!legal.any((s) => s.$2 == down)) down = !down;
                        }),
                  icon: const Icon(Icons.lightbulb_outline_rounded),
                  color: warehouseGold,
                ),
              IconButton(
                key: const ValueKey('truck-undo'),
                tooltip: t('Снять последний груз', '撤销'),
                onPressed: loaded || cargo.isEmpty ? null : () => edit(),
                icon: const Icon(Icons.undo_rounded),
                color: warehouseSky,
                disabledColor: const Color(0xff70948d),
              ),
              IconButton(
                key: const ValueKey('truck-reset'),
                tooltip: t('Начать заново', '重新开始'),
                onPressed: loaded ? null : () => edit(reset: true),
                icon: const Icon(Icons.replay_rounded),
                color: warehouseSky,
              ),
            ],
          ),
          LayoutBuilder(
            builder: (_, box) {
              final tile = Size((box.maxWidth - 62) / 4, 53);
              final highlight = hover == null ? <int>[] : span(hover!);
              final canDrop =
                  highlight.isNotEmpty && obstruction(highlight) == null;
              final space = occupied;
              return CustomPaint(
                painter: const _TruckBody(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(6, 11, 56, 11),
                  child: SizedBox(
                    height: tile.height * 2,
                    child: Stack(
                      children: [
                        for (int i = 0; i < 8; i++)
                          Positioned.fromRect(
                            rect: _bay(i, tile),
                            child: Semantics(
                              button: true,
                              label:
                                  '${i + 1} · ${space.contains(i) ? t("Занято", "已占用") : t("Свободно", "空位")}',
                              child: DragTarget<_TrayLoad>(
                                onWillAcceptWithDetails: (_) {
                                  if (loaded) return false;
                                  setState(() => hover = i);
                                  return true;
                                },
                                onLeave: (_) {
                                  if (mounted && hover == i) {
                                    setState(() => hover = null);
                                  }
                                },
                                onAcceptWithDetails: (_) => place(i),
                                builder: (_, _, _) => Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    key: ValueKey('lesson-truck-$i'),
                                    onTap: () => place(i),
                                    child: AnimatedContainer(
                                      duration: warehouseMotion(context, 90),
                                      margin: const EdgeInsets.all(1.7),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: const Color(0xffa1b8b8),
                                        ),
                                        color: highlight.contains(i)
                                            ? (canDrop
                                                  ? const Color(0xff7fddbc)
                                                  : const Color(0xffffa489))
                                            : const Color(0xffdbe6e3),
                                      ),
                                      child: Icon(
                                        down
                                            ? Icons.south_rounded
                                            : Icons.east_rounded,
                                        color:
                                            (guided || assisting) &&
                                                obstruction(span(i)) == null
                                            ? warehouseJade
                                            : const Color(0xffafc5c1),
                                        size: 19,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        for (final (id, strip) in cargo.indexed)
                          Positioned.fromRect(
                            key: ValueKey('loaded-$id'),
                            rect: _bay(strip.first, tile)
                                .expandToInclude(_bay(strip.last, tile))
                                .deflate(1),
                            child: IgnorePointer(
                              child: TweenAnimationBuilder<double>(
                                duration: warehouseMotion(context, 220),
                                tween: Tween(begin: .7, end: 1.0),
                                curve: Curves.easeOutBack,
                                onEnd: id == sizes.length - 1
                                    ? widget.onDone
                                    : null,
                                builder: (_, scale, child) =>
                                    Transform.scale(scale: scale, child: child),
                                child: _TrayLoad(
                                  index: id,
                                  vertical:
                                      strip.length == 2 &&
                                      strip.last - strip.first == 4,
                                ),
                              ),
                            ),
                          ),
                        if (canDrop)
                          Positioned.fromRect(
                            rect: _bay(highlight.first, tile)
                                .expandToInclude(_bay(highlight.last, tile))
                                .deflate(2),
                            child: IgnorePointer(
                              child: Opacity(opacity: .63, child: piece),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  label: length == 1
                      ? t('Груз занимает одну клетку', '货物占1格')
                      : tr(
                          context,
                          ru: 'Груз занимает $length клетки',
                          en: 'The cargo is occupied by $length cells',
                          be: 'Груз займае $length клеткі',
                          zh: '货物占$length格',
                        ),
                  child: Draggable<_TrayLoad>(
                    key: const ValueKey('truck-cargo'),
                    data: piece,
                    maxSimultaneousDrags: loaded ? 0 : 1,
                    dragAnchorStrategy: pointerDragAnchorStrategy,
                    feedback: IgnorePointer(
                      child: FractionalTranslation(
                        translation: const Offset(-.5, -1.2),
                        child: SizedBox(
                          width: down ? 38 : length * 28.0,
                          height: down ? 72 : 49,
                          child: piece,
                        ),
                      ),
                    ),
                    childWhenDragging: SizedBox(
                      height: 58,
                      child: Opacity(opacity: .25, child: piece),
                    ),
                    child: SizedBox(
                      height: 58,
                      child: loaded
                          ? const Icon(Icons.check_circle, color: warehouseGold)
                          : AnimatedSwitcher(
                              duration: warehouseMotion(context, 130),
                              child: SizedBox(
                                key: ValueKey((cargo.length, down)),
                                height: 56,
                                width: down ? 36 : length * 35.0,
                                child: piece,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Text('×$length', style: _bold.copyWith(color: Colors.white)),
              const SizedBox(width: 14),
              IconButton.filled(
                key: const ValueKey('truck-turn'),
                tooltip: t('Повернуть', '旋转'),
                onPressed: loaded || length == 1
                    ? null
                    : () => edit(rotate: true),
                icon: const Icon(Icons.rotate_right_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: warehouseGold,
                  foregroundColor: warehouseInk,
                  minimumSize: const Size.square(48),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrayLoad extends StatelessWidget {
  const _TrayLoad({required this.index, required this.vertical});
  final int index;
  final bool vertical;
  @override
  Widget build(BuildContext context) => RotatedBox(
    quarterTurns: vertical ? 1 : 0,
    child: CustomPaint(painter: _ParcelSkin(index)),
  );
}

class _ParcelSkin extends CustomPainter {
  const _ParcelSkin(this.index);
  final int index;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final base = const [
      Color(0xffea9543),
      Color(0xff25877b),
      Color(0xff467fb2),
      Color(0xff9662a5),
      Color(0xffb44e4e),
    ][index];
    final lit = Color.lerp(base, Colors.white, .25)!;
    final shade = Color.lerp(base, Colors.black, .32)!;
    final p = Paint();
    void box(
      double x,
      double y,
      double dx,
      double dy,
      Color color, [
      double radius = 0,
    ]) => c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x * w, y * h, dx * w, dy * h),
        Radius.circular(radius),
      ),
      p..color = color,
    );
    box(0, .01, 1, .99, shade, 6);
    box(.005, .01, .99, .86, base, 5);
    box(.005, .01, .99, .74, lit, 5);
    box(.01, .36, .98, .032, shade);
    for (final x in [.14, .79]) {
      box(x, .02, .065, .96, warehouseInk);
      box(x, .01, .065, .74, const Color(0xff416165));
      box(x - .015, .28, .095, .18, const Color(0xffd7d7bc), 1);
      box(x, .34, .065, .06, warehouseInk);
    }
    box(.34, .15, .32, .44, Colors.white, 2);
    for (int i = 0; i < 10; i++) {
      box(.369 + i * .028, .225, i.isOdd ? .01 : .019, .235, warehouseInk);
    }
    box(.37, .49, .17, .035, shade);
  }

  @override
  bool shouldRepaint(_ParcelSkin old) => old.index != index;
}

class _TruckBody extends CustomPainter {
  const _TruckBody();

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final p = Paint();
    void plate(
      double x,
      double y,
      double dx,
      double dy,
      Color color, [
      double r = 2,
    ]) => c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, dx, dy), Radius.circular(r)),
      p..color = color,
    );
    plate(0, 5, w - 50, h - 10, const Color(0xff6e8f8f), 5);
    plate(2, 7, w - 54, h - 14, const Color(0xffa6bcba), 3);
    for (final y in [0.0, h - 7]) {
      for (final x in [13.0, 36.0, w - 91, w - 42]) {
        plate(x, y, 20, 7, const Color(0xff081f27));
        plate(x + 4, y + 1, 12, 4, const Color(0xff426169));
      }
    }
    plate(w - 52, 14, 50, h - 28, const Color(0xff133f46), 10);
    plate(w - 48, 12, 45, h - 28, const Color(0xffe48c31), 10);
    plate(w - 47, 12, 44, h - 33, warehouseGold, 9);
    plate(w - 28, 22, 20, h - 50, const Color(0xff173344), 7);
    plate(w - 26, 24, 13, h - 55, const Color(0xff396574), 6);
    plate(w - 44, 18, 21, h - 45, const Color(0xffffd78d), 5);
    for (final y in [18.0, h - 40]) {
      plate(w - 6, y, 4, 15, Colors.white);
    }
    for (final y in [6.0, h - 26]) {
      plate(w - 27, y, 6, 15, const Color(0xff28474b));
    }
  }

  @override
  bool shouldRepaint(_TruckBody old) => false;
}
