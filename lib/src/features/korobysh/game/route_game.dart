import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'scene.dart';

const _side = 5;
typedef _MapPlan = ({
  int start,
  int end,
  List<int> stops,
  List<int> blocked,
  int limit,
});
const _maps = <_MapPlan>[
  (start: 20, end: 4, stops: [6, 18], blocked: [7, 8, 10, 16, 17], limit: 12),
  (start: 0, end: 24, stops: [3, 16], blocked: [5, 6, 7, 10, 19], limit: 12),
  (start: 24, end: 0, stops: [8, 15], blocked: [5, 13, 14, 16, 17], limit: 14),
  (start: 4, end: 20, stops: [5, 18], blocked: [1, 2, 13, 21, 23], limit: 12),
];

bool _adjacent(int a, int b) =>
    (a % _side - b % _side).abs() + (a ~/ _side - b ~/ _side).abs() == 1;

class RouteGame extends StatefulWidget {
  const RouteGame({
    super.key,
    required this.onWin,
    this.onPrecision,
    this.stage = 1,
    this.leg = 1,
  });
  final int stage, leg;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;

  @override
  State<RouteGame> createState() => _RouteGameState();
}

class _RouteGameState extends State<RouteGame> {
  late int index = (widget.stage + widget.leg - 2) % _maps.length;
  late List<int> path = [map.start];
  bool delivered = false;
  int moves = 0;
  int? pointer, obstruction;
  Offset? previous;
  bool offRoad = false;

  late _MapPlan map = plan();

  // Mirror and rotate whole boards. Distances and solutions stay valid.
  _MapPlan plan() {
    final source = _maps[index];
    final turn = (widget.stage - 1) % 8;
    if (turn == 0) return source;
    int transform(int cell) {
      int x = cell % _side, y = cell ~/ _side;
      if (turn >= 4) x = _side - 1 - x;
      for (int i = 0; i < turn % 4; i++) {
        (x, y) = (_side - 1 - y, x);
      }
      return x + y * _side;
    }

    return (
      start: transform(source.start),
      end: transform(source.end),
      limit: source.limit,
      stops: source.stops.map(transform).toList(),
      blocked: source.blocked.map(transform).toList(),
    );
  }

  int get packages => map.stops.where(path.contains).length;
  int get left => map.limit - path.length + 1;
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  Duration get travel => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 190);

  bool canMove(int i) =>
      !delivered &&
      left > 0 &&
      !map.blocked.contains(i) &&
      _adjacent(path.last, i) &&
      (i != map.end || packages == map.stops.length);

  Future<void> move(int i) async {
    if (!canMove(i)) {
      if (!delivered &&
          left > 0 &&
          _adjacent(path.last, i) &&
          obstruction != i) {
        setState(() => obstruction = i);
      }
      return;
    }
    setState(() {
      obstruction = null;
      moves++;
      path = [...path, i];
      delivered = i == map.end;
    });
    if (!delivered) return;
    if (travel != Duration.zero) {
      await Future<void>.delayed(const Duration(milliseconds: 540));
    }
    if (!mounted) return;
    widget.onPrecision?.call((path.length - 1) * 100 ~/ moves);
    widget.onWin();
  }

  void undo() {
    if (delivered || path.length == 1) return;
    setState(() {
      path = path.sublist(0, path.length - 1);
      obstruction = null;
    });
  }

  void restart({bool next = false}) {
    if (delivered) return;
    setState(() {
      if (next) {
        index = (index + 1) % _maps.length;
        map = plan();
      }
      pointer = obstruction = null;
      path = [map.start];
    });
  }

  void drawRoute(PointerMoveEvent event, double cell) {
    if (pointer != event.pointer || delivered || cell <= 0) return;
    final from = previous!;
    final to = event.localPosition / cell;
    previous = to;
    // Sample the segment between events, including skipped cells on a fast
    // swipe. Keep a small dead band at cell edges for thumb jitter.
    final count = ((to - from).distance * 5).ceil().clamp(1, 50);
    for (int step = 1; step <= count && !delivered; step++) {
      final point = Offset.lerp(from, to, step / count)!;
      if (point.dx < 0 ||
          point.dx >= _side ||
          point.dy < 0 ||
          point.dy >= _side) {
        offRoad = true;
        continue;
      }
      final x = point.dx.floor(), y = point.dy.floor();
      if ((point.dx - x - .5).abs() > .4 || (point.dy - y - .5).abs() > .4) {
        continue;
      }
      final i = y * _side + x;
      if (i == path.last) {
        offRoad = false;
        if (obstruction != null) setState(() => obstruction = null);
        continue;
      }
      if (offRoad) continue;
      if (path.length > 1 && i == path[path.length - 2]) {
        undo();
      } else {
        offRoad = !canMove(i);
        move(i);
      }
    }
  }

  void endGesture(PointerEvent event) {
    if (pointer == event.pointer) pointer = null;
  }

  @override
  Widget build(BuildContext context) {
    final message = delivered
        ? t('Груз доставлен!', '货物已送达！')
        : left == 0
        ? t(
            'Ходы закончились. Отмените ход или начните заново.',
            '步数用完了，请撤销或重新开始。',
          )
        : obstruction != null
        ? obstruction == map.end
              ? t('Сначала заберите обе посылки.', '请先取齐两件包裹。')
              : t(
                  'Проезд закрыт. Вернитесь к машине и объедьте препятствие.',
                  '道路封闭，请回到货车处绕行。',
                )
        : packages == map.stops.length
        ? t('Обе посылки в машине. Езжайте к получателю.', '两件包裹已装车，送到收件人处。')
        : t(
            'Заберите обе посылки и везите к дому. Ведите машину пальцем или нажимайте на точки.',
            '拖动车辆或点击相邻站点，取两件包裹后送到家。往回滑动可撤销。',
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          children: [
            Text(
              tr(
                context,
                ru: 'Посылки  $packages / 2',
                en: 'Messages $packages / 2',
                be: 'Пасылкі  $packages / 2',
                zh: '包裹  $packages / 2',
              ),
              style: const TextStyle(color: brass, fontWeight: FontWeight.w700),
            ),
            Text(
              tr(
                context,
                ru: 'Осталось ходов  $left',
                en: '$left remaining moves',
                be: 'Засталося хадоў  $left',
                zh: '剩余步数  $left',
              ),
              style: const TextStyle(color: jade, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),
        AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(18),
            ),
            child: LayoutBuilder(
              builder: (context, bounds) {
                final cell = bounds.maxWidth / _side;
                return Listener(
                  onPointerDown: (event) {
                    final point = event.localPosition / cell;
                    if (pointer != null ||
                        delivered ||
                        point.dx.floor() != path.last % _side ||
                        point.dy.floor() != path.last ~/ _side) {
                      return;
                    }
                    pointer = event.pointer;
                    previous = point;
                    offRoad = false;
                  },
                  onPointerMove: (event) => drawRoute(event, cell),
                  onPointerUp: endGesture,
                  onPointerCancel: endGesture,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: _Roads(path, map.blocked)),
                      ),
                      for (int i = 0; i < _side * _side; i++)
                        Positioned(
                          left: i % _side * cell,
                          top: i ~/ _side * cell,
                          width: cell,
                          height: cell,
                          child: tile(i),
                        ),
                      AnimatedPositioned(
                        key: ValueKey(index),
                        duration: pointer != null && travel != Duration.zero
                            ? const Duration(milliseconds: 80)
                            : travel,
                        curve: Curves.easeInOut,
                        left: path.last % _side * cell,
                        top: path.last ~/ _side * cell,
                        width: cell,
                        height: cell,
                        child: IgnorePointer(
                          child: Center(
                            child: DecoratedBox(
                              key: ValueKey('truck-${path.last}'),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: jade,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0x608ce2ca),
                                    blurRadius: 12,
                                  ),
                                ],
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Icon(
                                  delivered
                                      ? Icons.check
                                      : Icons.local_shipping_outlined,
                                  size: 22,
                                  color: background,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Only a drag starting on the van should win against the
                      // enclosing modal scroll view. Other cells keep normal taps.
                      if (!delivered)
                        Positioned(
                          left: path.last % _side * cell,
                          top: path.last ~/ _side * cell,
                          width: cell,
                          height: cell,
                          child: RawGestureDetector(
                            behavior: HitTestBehavior.translucent,
                            gestures: {
                              EagerGestureRecognizer:
                                  GestureRecognizerFactoryWithHandlers<
                                    EagerGestureRecognizer
                                  >(EagerGestureRecognizer.new, (_) {}),
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            message,
            style: TextStyle(color: delivered ? jade : ink, height: 1.35),
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton.icon(
              key: const ValueKey('undo'),
              onPressed: delivered || path.length == 1 ? null : undo,
              icon: const Icon(Icons.undo_rounded, size: 18),
              label: Text(t('Назад', '撤销')),
            ),
            IconButton(
              key: const ValueKey('restart'),
              onPressed: delivered || path.length == 1 ? null : restart,
              tooltip: t('Начать заново', '重新开始'),
              icon: const Icon(Icons.refresh_rounded),
            ),
            TextButton(
              key: const ValueKey('next-map'),
              onPressed: delivered ? null : () => restart(next: true),
              child: Text(t('Другая карта', '换张地图')),
            ),
          ],
        ),
      ],
    );
  }

  Widget tile(int i) {
    final active = canMove(i);
    final adjacent = !delivered && left > 0 && _adjacent(path.last, i);
    final collected = path.contains(i);
    final (label, icon, color) = switch (i) {
      _ when i == path.last => (t('Машина', '货车'), null, jade),
      _ when map.blocked.contains(i) => (
        t('Проезд закрыт', '禁止通行'),
        Icons.block_rounded,
        const Color(0xff976556),
      ),
      _ when i == map.end => (t('Получатель', '收件人'), Icons.home_outlined, ink),
      _ when map.stops.contains(i) && collected => (
        t('Посылка в машине', '已取件'),
        Icons.check_circle_outline,
        jade,
      ),
      _ when map.stops.contains(i) => (
        t('Забрать посылку', '取件'),
        Icons.inventory_2_outlined,
        brass,
      ),
      _ when i == map.start => (
        t('Склад', '仓库'),
        Icons.warehouse_outlined,
        muted,
      ),
      _ => (t('Дорога', '道路'), null, collected || active ? jade : muted),
    };
    final row = i ~/ _side + 1, col = i % _side + 1;
    return Semantics(
      label: tr(
        context,
        ru: '$label, ряд $row, столбец $col',
        en: '$label, row $row, column $col',
        be: '$label, шэраг $row, слупок $col',
        zh: '$label，第$row行，第$col列',
      ),
      enabled: adjacent,
      button: adjacent,
      child: TextButton(
        key: ValueKey('road-$i'),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          shape: const CircleBorder(),
        ),
        onPressed: adjacent ? () => move(i) : null,
        child: AnimatedContainer(
          duration: travel,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: active
                ? const Color(0xff234a44)
                : icon == null
                ? Colors.transparent
                : panel,
            border: i == obstruction
                ? Border.all(color: brass, width: 2)
                : active
                ? Border.all(color: jade, width: 1.5)
                : null,
          ),
          width: 39,
          height: 39,
          child: Icon(
            icon ?? Icons.circle,
            size: icon != null
                ? 21
                : active
                ? 11
                : 7,
            color: color,
          ),
        ),
      ),
    );
  }
}

class _Roads extends CustomPainter {
  const _Roads(this.path, this.blocked);
  final List<int> path, blocked;

  @override
  void paint(Canvas canvas, Size size) {
    final step = size.width / _side;
    Offset point(int n) =>
        Offset((n % _side + .5) * step, (n ~/ _side + .5) * step);
    final pen = Paint()
      ..strokeWidth = 5
      ..color = const Color(0xff36464a)
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < _side * _side; i++) {
      if (blocked.contains(i)) continue;
      for (final next in [i + 1, i + _side]) {
        if (next < _side * _side &&
            _adjacent(i, next) &&
            !blocked.contains(next)) {
          canvas.drawLine(point(i), point(next), pen);
        }
      }
    }
    pen
      ..color = jade
      ..strokeWidth = 3;
    for (int i = 1; i < path.length; i++) {
      canvas.drawLine(point(path[i - 1]), point(path[i]), pen);
    }
  }

  @override
  bool shouldRepaint(_Roads old) => old.path != path || old.blocked != blocked;
}
