part of 'journey_ui.dart';

void _floorClick(BuildContext context) {
  if (context
          .findAncestorWidgetOfExactType<LessonBoard>()
          ?.game
          .hapticsEnabled ==
      true) {
    HapticFeedback.selectionClick();
  }
}

class _ConsoleShell extends StatelessWidget {
  const _ConsoleShell({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 9, bottom: 4),
    padding: const EdgeInsets.all(8),
    decoration: BoxDecoration(
      color: warehouseInk,
      borderRadius: BorderRadius.circular(21),
      boxShadow: const [
        BoxShadow(color: Color(0xff082d27), offset: Offset(0, 4)),
      ],
    ),
    child: child,
  );
}

class _Cart extends StatefulWidget {
  const _Cart({
    required this.row,
    required this.variation,
    required this.skill,
    required this.onDone,
  });
  final int row, variation;
  final SkillMode skill;
  final VoidCallback onDone;
  @override
  State<_Cart> createState() => _CartState();
}

class _CartState extends State<_Cart> {
  // Reflect the entire floor, including optional pick-up points.
  int _tile(int index) {
    final row = index ~/ 4, col = index % 4;
    final y = (widget.variation ~/ 2).isOdd ? 2 - row : row;
    final x = widget.variation.isOdd ? 3 - col : col;
    return 4 * y + x;
  }

  late final route = <int>[_tile(8)];
  late final goal = _tile(3);
  int get pos => route.last;
  Offset drag = Offset.zero;
  late final layout = widget.variation % 3;
  late final crates =
      (widget.skill == SkillMode.beginner
              ? const [
                  [0, 6, 9],
                  [0, 5, 11],
                  [2, 4, 10],
                ]
              : const [
                  [1, 6],
                  [4, 10],
                  [6, 9],
                ])[layout]
          .map(_tile)
          .toSet();
  late final pickups =
      const [
            [0, 5],
            [0, 11],
            [5, 0],
          ][layout]
          .take(switch (widget.skill) {
            SkillMode.beginner => 0,
            SkillMode.experienced => 1,
            SkillMode.master => 2,
          })
          .map(_tile)
          .toList();
  int moves = 0, collected = 0;
  bool get collecting => collected < pickups.length;
  int get target => collecting ? pickups[collected] : goal;
  bool get arrived => !collecting && pos == goal;
  int? suggestion;
  int? blocked;
  bool adjacent(int from, int i) =>
      !crates.contains(i) &&
      i >= 0 &&
      i < 12 &&
      (from % 4 - i % 4).abs() + (from ~/ 4 - i ~/ 4).abs() == 1;
  bool allowed(int i) => adjacent(pos, i);

  // Every suggestion is recomputed from the current tile, even after a detour.
  int? nextMove() {
    final pending = [pos];
    final first = <int, int>{pos: pos};
    for (int n = 0; n < pending.length; n++) {
      final from = pending[n];
      for (final i in [from - 4, from + 4, from - 1, from + 1]) {
        if (!adjacent(from, i) || first.containsKey(i)) continue;
        first[i] = from == pos ? i : first[from]!;
        if (i == target) return first[i];
        pending.add(i);
      }
    }
    return null;
  }

  void move(int i) {
    if (arrived || i == pos) return;
    if (!allowed(i)) {
      if (i != blocked) setState(() => blocked = i);
      return;
    }
    _floorClick(context);
    setState(() {
      moves++;
      suggestion = null;
      if (collecting && i == target) collected++;
      final previous = route.indexOf(i);
      if (previous >= 0) {
        route.length = previous + 1;
      } else {
        route.add(i);
      }
      blocked = null;
    });
    if (arrived && MediaQuery.disableAnimationsOf(context)) widget.onDone();
  }

  void steer(Offset at, Size tile) {
    final delta = at - drag;
    final across = delta.dx.abs() / tile.width > delta.dy.abs() / tile.height;
    final stride = across ? tile.width : tile.height;
    final amount = across ? delta.dx : delta.dy;
    if (amount.abs() < stride * .52) return;
    final sign = amount.sign.toInt();
    final previous = pos;
    move(pos + sign * (across ? 1 : 4));
    if (pos != previous) {
      drag = across
          ? Offset(drag.dx + sign * stride, drag.dy)
          : Offset(drag.dx, drag.dy + sign * stride);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _word(context, ru, zh);
    final hint = blocked != null
        ? (crates.contains(blocked)
              ? t('Проход занят', '此路不通')
              : t('На соседнюю клетку', '走到相邻格子'))
        : arrived
        ? t('На месте!', '到达！')
        : collecting
        ? tr(
            context,
            ru: 'Забери груз ${collected + 1}/${pickups.length}',
            en: 'Pick up the cargo ${collected + 1}/${pickups.length}',
            be: 'Забяры груз ${collected + 1}/${pickups.length}',
            zh: '取货 ${collected + 1}/${pickups.length}',
          )
        : tr(
            context,
            ru: 'Ряд ${widget.row}',
            en: 'Several ${widget.row}',
            be: 'Шэраг ${widget.row}',
            zh: '第${widget.row}排',
          );
    return _ConsoleShell(
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 6),
              Icon(
                blocked != null
                    ? Icons.warning_amber_rounded
                    : Icons.flag_rounded,
                color: warehouseGold,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    hint,
                    style: _bold.copyWith(color: Colors.white, fontSize: 15),
                  ),
                ),
              ),
              if (blocked == null) ...[
                const Icon(
                  Icons.route_outlined,
                  color: Color(0xff92dfc0),
                  size: 18,
                ),
                const SizedBox(width: 4),
                Text(
                  pickups.isEmpty ? '$moves / 5' : '$moves',
                  style: _bold.copyWith(
                    color: pickups.isEmpty && moves > 5
                        ? warehouseGold
                        : Colors.white,
                    fontSize: 14,
                  ),
                ),
              ],
              IconButton(
                key: const ValueKey('cart-hint'),
                tooltip: t('Подсказать ход', '提示下一步'),
                icon: const Icon(Icons.lightbulb_outline_rounded),
                color: warehouseGold,
                onPressed: arrived
                    ? null
                    : () => setState(() {
                        suggestion = nextMove();
                        blocked = null;
                      }),
              ),
              IconButton(
                key: const ValueKey('cart-reset'),
                tooltip: t('Начать заново', '重新开始'),
                icon: const Icon(Icons.replay_rounded),
                color: warehouseSky,
                onPressed: arrived
                    ? null
                    : () => setState(() {
                        route.length = 1;
                        collected = moves = 0;
                        suggestion = null;
                        blocked = null;
                      }),
              ),
            ],
          ),
          LayoutBuilder(
            builder: (_, box) {
              final tile = Size(
                box.maxWidth / 4,
                (box.maxWidth * .21).clamp(53, 69),
              );
              final duration = warehouseMotion(context, 165);
              return GestureDetector(
                key: const ValueKey('lesson-cart-field'),
                behavior: HitTestBehavior.opaque,
                // Match the scroll view's drag threshold on either axis so a
                // slow first step stays on the field, even on short screens.
                onVerticalDragDown: (d) => drag = d.localPosition,
                onVerticalDragStart: (d) => steer(d.localPosition, tile),
                onVerticalDragUpdate: (d) => steer(d.localPosition, tile),
                onHorizontalDragDown: (d) => drag = d.localPosition,
                onHorizontalDragStart: (d) => steer(d.localPosition, tile),
                onHorizontalDragUpdate: (d) => steer(d.localPosition, tile),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    height: tile.height * 3,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomPaint(
                          painter: _DockPaint(List.of(route), crates, goal),
                        ),
                        for (int i = 0; i < 12; i++)
                          Positioned.fromRect(
                            rect: _bay(i, tile),
                            child: Semantics(
                              button: true,
                              label:
                                  '${i + 1} · ${i == pos
                                      ? t("Тележка", "推车")
                                      : crates.contains(i)
                                      ? t("Поддон", "托盘")
                                      : i == target && collecting
                                      ? t("Забрать груз", "取货")
                                      : i == goal
                                      ? t("Финиш", "终点")
                                      : t("Свободно", "空位")}',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: ValueKey('lesson-cart-$i'),
                                  onTap: () => move(i),
                                  child: AnimatedContainer(
                                    duration: duration,
                                    color: i == blocked
                                        ? const Color(0x99e56134)
                                        : i == suggestion
                                        ? warehouseGold
                                        : Colors.transparent,
                                    child: Center(
                                      child: crates.contains(i)
                                          ? WarehouseArt.zone(
                                              5,
                                              width: tile.width.clamp(0, 72),
                                            )
                                          : i == target && collecting
                                          ? const Icon(
                                              Icons.inventory_2_rounded,
                                              color: Color(0xff8a360e),
                                              size: 30,
                                            )
                                          : i == goal
                                          ? const Icon(
                                              Icons.flag_rounded,
                                              color: Color(0xff8a360e),
                                              size: 31,
                                            )
                                          : allowed(i) &&
                                                (widget.skill ==
                                                        SkillMode.beginner ||
                                                    suggestion == i)
                                          ? Icon(
                                              switch (i - pos) {
                                                -1 => Icons.arrow_back_rounded,
                                                1 =>
                                                  Icons.arrow_forward_rounded,
                                                -4 =>
                                                  Icons.arrow_upward_rounded,
                                                _ =>
                                                  Icons.arrow_downward_rounded,
                                              },
                                              color: warehouseJade,
                                              size: 23,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        AnimatedPositioned(
                          duration: duration,
                          curve: Curves.easeOutCubic,
                          left: tile.width * (pos % 4),
                          top: tile.height * (pos ~/ 4),
                          width: tile.width,
                          height: tile.height,
                          onEnd: arrived ? widget.onDone : null,
                          child: const IgnorePointer(
                            child: FittedBox(
                              child: SizedBox(
                                width: 65,
                                height: 58,
                                child: CustomPaint(painter: _TrolleyArt()),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

Rect _bay(int index, Size tile) =>
    Offset(tile.width * (index % 4), tile.height * (index ~/ 4)) & tile;

class _DockPaint extends CustomPainter {
  const _DockPaint(this.route, this.crates, this.goal);
  final int goal;
  final List<int> route;
  final Set<int> crates;

  @override
  void paint(Canvas c, Size size) {
    final p = Paint();
    final tile = Size(size.width / 4, size.height / 3);
    for (int i = 0; i < 12; i++) {
      final cell = _bay(i, tile);
      c.drawRect(
        cell,
        p
          ..color = i == goal
              ? warehouseGold
              : crates.contains(i)
              ? const Color(0xffabbdb9)
              : (i + (i ~/ 4)).isEven
              ? const Color(0xffe2efe7)
              : const Color(0xffcfe2d9),
      );
      p
        ..color = const Color(0x6643645d)
        ..strokeWidth = 1;
      c.drawLine(cell.topRight, cell.bottomRight, p);
      c.drawLine(cell.bottomLeft, cell.bottomRight, p);
      if (i == goal || crates.contains(i)) {
        p
          ..color = warehouseInk
          ..strokeWidth = 2.4;
        for (double x = 6; x < cell.width - 3; x += 8) {
          c.drawLine(
            cell.bottomLeft + Offset(x, -3),
            cell.bottomLeft + Offset(x - 3, -7),
            p,
          );
        }
      } else {
        c.drawCircle(cell.center, 2.5, p..color = const Color(0x5582a19b));
      }
    }
    p
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xff78bea1);
    for (int i = 1; i < route.length; i++) {
      c.drawLine(
        _bay(route[i - 1], tile).center,
        _bay(route[i], tile).center,
        p,
      );
    }
    for (final i in route.toSet()) {
      c.drawCircle(_bay(i, tile).center, 5, p..color = warehouseJade);
      c.drawCircle(_bay(i, tile).center, 2, p..color = warehousePaper);
    }
  }

  @override
  bool shouldRepaint(_DockPaint old) =>
      route != old.route || crates != old.crates || goal != old.goal;
}

class _TrolleyArt extends CustomPainter {
  const _TrolleyArt();

  @override
  void paint(Canvas c, Size size) {
    final p = Paint();
    void plate(
      double x,
      double y,
      double w,
      double h,
      Color color, [
      double r = 2,
    ]) => c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      p..color = color,
    );
    c.drawOval(
      const Rect.fromLTWH(6, 45, 53, 10),
      p..color = const Color(0x553f655e),
    );
    for (final x in [18.0, 49.0]) {
      c.drawCircle(Offset(x, 46), 6, p..color = warehouseInk);
      c.drawCircle(Offset(x, 46), 2, p..color = warehouseSky);
    }
    plate(10, 36, 49, 9, warehouseInk, 4);
    plate(10, 33, 49, 8, const Color(0xffec853e), 3);
    plate(10, 29, 49, 8, warehouseGold, 4);
    plate(11, 8, 4, 26, warehouseInk);
    plate(3, 7, 13, 5, warehouseInk);
    plate(22, 7, 29, 27, const Color(0xff0f6d62));
    plate(22, 7, 29, 7, const Color(0xff5dc8ad));
    plate(33, 7, 7, 11, const Color(0xffffdfa1), 1);
    plate(26, 23, 10, 6, Colors.white, 1);
    for (double x = 27; x < 36; x += 2) {
      plate(x, 24, 1, 4, warehouseInk);
    }
  }

  @override
  bool shouldRepaint(_TrolleyArt old) => false;
}
