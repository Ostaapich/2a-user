import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'scene.dart';

part 'puzzle_tiles.dart';

/// Puzzle scoring is local and independent of the daily reward.
class PuzzleGame extends StatelessWidget {
  const PuzzleGame({
    super.key,
    required this.loadingBay,
    required this.onWin,
    this.onPrecision,
    this.stage = 1,
  });

  final bool loadingBay;
  final int stage;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;

  @override
  Widget build(BuildContext context) =>
      _Round(key: ValueKey(loadingBay), game: this);
}

const _size = 6;
const _cells = _size * _size;
const _colors = [
  brass,
  jade,
  Color(0xff96c5ff),
  Color(0xffefa9a4),
  Color(0xffbcb1ff),
];
const _icons = [
  Icons.inventory_2_outlined,
  Icons.eco_outlined,
  Icons.headphones,
  Icons.wine_bar_outlined,
  Icons.checkroom_outlined,
];

// Index offsets from the top left of each freight unit. With the right turns
// the first five units fill three rows, leaving two spare units.
const _manifest = [
  [0, 1, 2],
  [0, 6, 12],
  [0, 6, 7],
  [0, 1, 7],
  [0, 1, 6, 7, 12, 13],
  [0, 1, 6, 7],
  [0, 1, 2],
];

class _Parcel {
  _Parcel(this.kind);
  final int kind;
}

List<int> _turn(List<int> shape) {
  final bottom = shape.reduce(math.max) ~/ _size;
  return [for (final i in shape) (i % _size) * _size + bottom - i ~/ _size];
}

int _lastColumn(List<int> shape) =>
    _size - 1 - shape.map((i) => i % _size).reduce(math.max);

class _Round extends StatefulWidget {
  const _Round({super.key, required this.game});
  final PuzzleGame game;

  @override
  State<_Round> createState() => _RoundState();
}

class _RoundState extends State<_Round> {
  final random = math.Random();
  final board = List<_Parcel?>.filled(_cells, null);
  final removing = <int>{};
  int? selected;
  (int, int)? hint;
  bool busy = false, lost = false, invalid = false;
  bool? showControls;
  Offset? dragStart;
  Offset dragDelta = Offset.zero;
  int initialColumn = 0;
  int score = 0, used = 0, misses = 0;
  int column = 0;
  List<int> shape = const [];

  bool get loading => widget.game.loadingBay;
  int get difficulty => (widget.game.stage - 1).clamp(0, 5);
  int get limit => loading ? manifest.length : 10 + difficulty;
  int get goal => loading ? 5 + 2 * difficulty : 240 + 40 * difficulty;
  // Each block tiles 6×2. Leave two spare pieces at the end.
  late final manifest = [
    ..._manifest.take(5),
    for (int i = 0; i <= difficulty; i++)
      ...switch (i % 3) {
        0 => [_manifest[4], _turn(_manifest[4])],
        1 => List.filled(3, _manifest[5]),
        _ => [_manifest[0], _manifest[1], _manifest[4]],
      },
    ..._manifest.skip(5),
  ];
  int cascade = 0;
  bool get reduced => MediaQuery.disableAnimationsOf(context);
  bool get controls =>
      showControls ?? MediaQuery.accessibleNavigationOf(context);
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  @override
  void initState() {
    super.initState();
    reset();
  }

  void reset() {
    score = used = cascade = misses = 0;
    lost = busy = invalid = false;
    selected = null;
    dragStart = null;
    hint = null;
    removing.clear();
    board.fillRange(0, _cells, null);
    if (loading) {
      nextFreight();
    } else {
      deal();
    }
  }

  Duration delay(int ms) => Duration(milliseconds: reduced ? 0 : ms);

  // Seed one guaranteed exchange, then prohibit triples while filling.
  void deal() {
    final kinds = List.generate(_icons.length, (i) => i)..shuffle(random);
    for (int i = 0; i < _cells; i++) {
      final fixed = switch (i) {
        0 || 2 || 7 => kinds[0],
        1 => kinds[1],
        _ => null,
      };
      if (fixed != null) {
        board[i] = _Parcel(fixed);
        continue;
      }
      final choices = kinds.toList();
      if (i % _size >= 2 && board[i - 1]!.kind == board[i - 2]!.kind) {
        choices.remove(board[i - 1]!.kind);
      }
      if (i >= 2 * _size &&
          board[i - _size]!.kind == board[i - 2 * _size]!.kind) {
        choices.remove(board[i - _size]!.kind);
      }
      board[i] = _Parcel(choices[random.nextInt(choices.length)]);
    }
  }

  Set<int> matches() {
    final found = <int>{};
    for (int i = 0; i < _cells; i++) {
      final kind = board[i]?.kind;
      if (kind == null) continue;
      for (final stride in const [1, _size]) {
        if (stride == 1 ? i % _size > _size - 3 : i >= _cells - 2 * _size) {
          continue;
        }
        if (board[i + stride]?.kind == kind &&
            board[i + 2 * stride]?.kind == kind) {
          found.addAll([i, i + stride, i + stride * 2]);
        }
      }
    }
    return found;
  }

  void swap(int a, int b) {
    final tile = board[a];
    board[a] = board[b];
    board[b] = tile;
  }

  (int, int)? suggest() {
    for (var i = 0; i < _cells; i++) {
      for (final j in [
        if (i % _size < _size - 1) i + 1,
        if (i < _cells - _size) i + _size,
      ]) {
        swap(i, j);
        final valid = matches().isNotEmpty;
        swap(i, j);
        if (valid) return (i, j);
      }
    }
    return null;
  }

  void rotateFreight() {
    shape = _turn(shape);
    column = math.min(column, _lastColumn(shape));
  }

  void touchFreight(int i) {
    if (busy || lost) return;
    final at = landing(shape, column);
    final onShape =
        shape.contains(i - column) || (at != null && shape.contains(i - at));
    if (onShape && !(controls && i < _size)) {
      setState(rotateFreight);
    } else {
      choose(i);
    }
  }

  int cellAt(Offset point, double side) {
    final c = (point.dx / side).floor().clamp(0, _size - 1);
    final r = (point.dy / side).floor().clamp(0, _size - 1);
    return r * _size + c;
  }

  // Separate axis recognizers let the board win vertical swipes over its
  // parent ScrollView. Dragging the hint or margins still scrolls the dialog.
  void startDrag(DragStartDetails event, double side) {
    if (busy || lost) return;
    dragStart = event.localPosition;
    dragDelta = Offset.zero;
    initialColumn = column;
    if (!loading) {
      setState(() {
        hint = null;
        selected = cellAt(event.localPosition, side);
      });
    }
  }

  void updateDrag(DragUpdateDetails event, double side) {
    final start = dragStart;
    if (busy || lost || start == null) return;
    dragDelta = event.localPosition - start;
    if (!loading) return;
    final next = (initialColumn + (dragDelta.dx / side).round()).clamp(
      0,
      _lastColumn(shape),
    );
    if (next != column) setState(() => column = next);
  }

  void finishDrag(double side) {
    final start = dragStart;
    dragStart = null;
    if (busy || lost || start == null) return;
    final dx = dragDelta.dx, dy = dragDelta.dy;
    if (loading) {
      if (dy >= side * .55 && dy > dx.abs() * .65) load();
      return;
    }
    final first = cellAt(start, side);
    final horizontal = dx.abs() > dy.abs();
    final delta = horizontal ? dx : dy;
    final next = first + delta.sign.toInt() * (horizontal ? 1 : _size);
    if (delta.abs() < side * .34 ||
        next < 0 ||
        next >= _cells ||
        (horizontal && first ~/ _size != next ~/ _size)) {
      setState(() => selected = null);
      return;
    }
    choose(next);
  }

  void cancelDrag() {
    if (dragStart == null) return;
    dragStart = null;
    if (!mounted || busy || lost) return;
    setState(() {
      selected = null;
      column = initialColumn;
    });
  }

  Future<void> choose(int index) async {
    if (busy || lost) return;
    if (loading) {
      setState(() => column = math.min(index % _size, _lastColumn(shape)));
      return;
    }
    final first = selected;
    final adjacent =
        first != null &&
        ((first % _size - index % _size).abs() +
                (first ~/ _size - index ~/ _size).abs() ==
            1);
    if (!adjacent) {
      setState(() {
        invalid = false;
        selected = index == first ? null : index;
      });
      return;
    }
    setState(() {
      busy = true;
      hint = null;
      selected = null;
      invalid = false;
      used++;
      cascade = 0;
      swap(first, index);
    });
    await Future<void>.delayed(delay(180));
    if (!mounted) return;
    var groups = matches();
    if (groups.isEmpty) {
      setState(() {
        invalid = true;
        misses++;
        swap(first, index);
      });
      await Future<void>.delayed(delay(185));
      if (!mounted) return;
    }
    while (groups.isNotEmpty) {
      setState(() {
        removing.addAll(groups);
        cascade++;
        score += groups.length * 10 + (cascade > 1 ? 10 : 0);
      });
      await Future<void>.delayed(delay(170));
      if (!mounted) return;
      setState(() {
        for (var c = 0; c < _size; c++) {
          var write = _cells - _size + c;
          for (var i = write; i >= 0; i -= _size) {
            if (groups.contains(i)) continue;
            board[write] = board[i];
            write -= _size;
          }
          for (; write >= 0; write -= _size) {
            board[write] = _Parcel(random.nextInt(_colors.length));
          }
        }
        removing.clear();
      });
      await Future<void>.delayed(delay(190));
      if (!mounted) return;
      groups = score >= goal ? {} : matches();
    }
    if (score < goal && used < limit && suggest() == null) deal();
    finishTurn();
  }

  void nextFreight() {
    shape = manifest[used];
    column = _lastColumn(shape) ~/ 2;
  }

  // A unit descends as a whole. It cannot teleport under an overhang.
  int? landing(List<int> freight, int x) {
    var at = x;
    bool fits(int base) =>
        freight.every((i) => base + i < _cells && board[base + i] == null);
    if (!fits(at)) return null;
    while (fits(at + _size)) {
      at += _size;
    }
    return at;
  }

  bool canLoad() {
    var test = shape;
    for (int r = 0; r < 4; r++) {
      for (int x = 0; x <= _lastColumn(test); x++) {
        if (landing(test, x) != null) return true;
      }
      test = _turn(test);
    }
    return false;
  }

  Future<void> load() async {
    if (busy || lost) return;
    final at = landing(shape, column);
    if (at == null) return;
    final freight = List.generate(
      shape.length,
      (_) => _Parcel(used % _colors.length),
    );
    setState(() {
      busy = true;
      for (var i = 0; i < shape.length; i++) {
        board[column + shape[i]] = freight[i];
      }
    });
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() {
      for (final i in shape) {
        board[column + i] = null;
      }
      for (var i = 0; i < shape.length; i++) {
        board[at + shape[i]] = freight[i];
      }
      used++;
    });
    await Future<void>.delayed(delay(225));
    if (!mounted) return;
    final full = [
      for (var i = 0; i < _cells; i += _size)
        if (board.getRange(i, i + _size).every((cell) => cell != null)) i,
    ];
    if (full.isNotEmpty) {
      setState(() {
        score += full.length;
        for (final start in full) {
          removing.addAll(List.generate(_size, (i) => i + start));
        }
      });
      await Future<void>.delayed(delay(175));
      if (!mounted) return;
      setState(() {
        for (final start in full) {
          board.setRange(_size, start + _size, board);
          board.fillRange(0, _size, null);
        }
        removing.clear();
      });
      await Future<void>.delayed(delay(220));
      if (!mounted) return;
    }
    if (score < goal && used < limit) nextFreight();
    finishTurn();
  }

  void finishTurn() {
    if (score >= goal) {
      final loaded = score * _size;
      widget.game.onPrecision?.call(
        loading
            ? loaded * 100 ~/ (loaded + board.whereType<_Parcel>().length)
            : (used - misses) * 100 ~/ used,
      );
      widget.game.onWin();
      return;
    }
    setState(() {
      lost = used >= limit || (loading && !canLoad());
      busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final target = loading ? t('Ряды', '行数') : t('Очки', '得分');
    final left = loading ? t('Грузы', '货物') : t('Ходы', '步数');
    final at = loading ? landing(shape, column) : null;
    final message = lost
        ? used >= limit
              ? tr(
                  context,
                  ru: 'Ходы закончились. До цели осталось ${goal - score}.',
                  en: 'It\'s over. ${goal - score} remains to target.',
                  be: 'Хады скончыліся. Да мэты засталося ${goal - score}.',
                  zh: '步数用完了，还差 ${goal - score}。',
                )
              : t(
                  'Для груза нет места. Попробуйте другую расстановку.',
                  '货物放不下了，试试其他摆法。',
                )
        : loading
        ? at == null && !busy
              ? t('Здесь тесно. Сдвиньте или поверните груз.', '空间不足，请移动或旋转货物。')
              : t(
                  'Заполняйте ряды. Тяните вбок, касайтесь для поворота, смахивайте вниз для погрузки.',
                  '装满整行。左右拖动货物，轻触旋转，向下滑动装货。',
                )
        : invalid
        ? t('Ряд не сложился. Попробуйте другую пару.', '未能连成一排，请尝试其他组合。')
        : cascade > 1
        ? tr(
            context,
            ru: 'Каскад ×$cascade! Ещё ${(cascade - 1) * 10} очков за цепочку.',
            en: 'Cascade ×$cascade! Another ${(cascade - 1) * 10} points for the chain.',
            be: 'Каскад ×$cascade! яшчэ ${(cascade - 1) * 10} ачкоў за ланцужок.',
            zh: '连消 ×$cascade！额外获得 ${(cascade - 1) * 10} 分。',
          )
        : t(
            'Меняйте соседние грузы свайпом или касаниями. Три в ряд дают по 10 очков за груз.',
            '向相邻货物滑动或依次轻触两件货物。三个连成一排，每件得10分。',
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 6,
          children: [
            Text(
              '$target  $score / $goal',
              style: const TextStyle(
                color: jade,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            Text(
              '$left  ${limit - used}',
              style: const TextStyle(
                color: brass,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: (score / goal).clamp(0, 1),
          color: jade,
          backgroundColor: hairline,
          borderRadius: BorderRadius.circular(4),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  height: 1.3,
                  color: invalid || lost
                      ? brass
                      : cascade > 1
                      ? jade
                      : muted,
                  fontSize: 14,
                ),
              ),
            ),
            if (loading && !lost) ...[const SizedBox(width: 10), nextPreview()],
          ],
        ),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (_, box) {
              final side = box.maxWidth / _size;
              return Listener(
                onPointerCancel: (_) => cancelDrag(),
                child: GestureDetector(
                  key: const ValueKey('puzzle-grid'),
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  dragStartBehavior: DragStartBehavior.down,
                  onHorizontalDragStart: (event) => startDrag(event, side),
                  onVerticalDragStart: (event) => startDrag(event, side),
                  onHorizontalDragUpdate: (event) => updateDrag(event, side),
                  onVerticalDragUpdate: (event) => updateDrag(event, side),
                  onHorizontalDragEnd: (_) => finishDrag(side),
                  onVerticalDragEnd: (_) => finishDrag(side),
                  child: grid(side, at),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        if (lost)
          FilledButton.icon(
            key: const ValueKey('retry'),
            onPressed: () => setState(reset),
            icon: const Icon(Icons.replay),
            label: Text(t('Ещё раз', '再来一次')),
          )
        else if (loading) ...[
          TextButton.icon(
            key: const ValueKey('controls'),
            onPressed: busy
                ? null
                : () => setState(() => showControls = !controls),
            icon: Icon(controls ? Icons.expand_less : Icons.tune, size: 18),
            label: Text(
              controls
                  ? t('Скрыть кнопки', '隐藏按钮')
                  : t('Управление кнопками', '按钮操作'),
            ),
          ),
          if (controls)
            Row(
              children: [
                move(
                  'left',
                  Icons.arrow_back,
                  t('Влево', '左移'),
                  column > 0 ? () => column = math.max(0, column - 1) : null,
                ),
                move(
                  'turn',
                  Icons.rotate_right,
                  t('Повернуть', '旋转'),
                  rotateFreight,
                ),
                move(
                  'right',
                  Icons.arrow_forward,
                  t('Вправо', '右移'),
                  column < _lastColumn(shape)
                      ? () => column = math.min(_lastColumn(shape), column + 1)
                      : null,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: FilledButton(
                    key: const ValueKey('drop'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 46),
                    ),
                    onPressed: busy || at == null ? null : load,
                    child: Text(
                      t('Погрузить', '装货'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
        ] else
          OutlinedButton.icon(
            key: const ValueKey('hint'),
            onPressed: busy
                ? null
                : () => setState(() {
                    invalid = false;
                    selected = null;
                    hint = suggest();
                  }),
            icon: const Icon(Icons.lightbulb_outline_rounded),
            label: Text(t('Показать ход', '提示')),
          ),
      ],
    );
  }

  Widget move(String key, IconData icon, String label, VoidCallback? change) =>
      IconButton(
        key: ValueKey(key),
        tooltip: label,
        icon: Icon(icon),
        onPressed: busy || change == null
            ? null
            : () {
                // A drop may have started since these controls were built.
                if (!busy && !lost) setState(change);
              },
      );

  Widget nextPreview() {
    final index = used + 1;
    final label = t('Дальше', '下一件');
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: muted)),
        SizedBox.square(
          dimension: 30,
          child: index >= manifest.length
              ? const Icon(Icons.flag_outlined, size: 17, color: brass)
              : Stack(
                  children: [
                    for (final i in manifest[index])
                      Positioned(
                        left: i % _size * 10.0,
                        top: i ~/ _size * 10.0,
                        child: Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            color: _colors[index % _colors.length],
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget grid(double side, int? at) {
    final ready = loading && !busy && !lost;
    final freight = <int>{
      if (ready)
        for (final i in shape) column + i,
    };
    final preview = <int>{
      if (ready && at != null)
        for (final i in shape)
          if (!freight.contains(at + i)) at + i,
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(13),
      ),
      child: Stack(
        children: [
          for (int i = 0; i < _cells; i++)
            Positioned(
              left: i % _size * side,
              top: i ~/ _size * side,
              width: side,
              height: side,
              child: Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: hairline,
                ),
              ),
            ),
          for (int i = 0; i < _cells; i++)
            if (board[i] != null)
              AnimatedPositioned(
                key: ObjectKey(board[i]),
                duration: delay(loading ? 210 : 165),
                curve: loading ? Curves.easeInQuad : Curves.easeOutCubic,
                left: i % _size * side,
                top: i ~/ _size * side,
                width: side,
                height: side,
                child: AnimatedScale(
                  scale: removing.contains(i) ? .02 : 1,
                  duration: delay(150),
                  child: _parcelTile(
                    context,
                    board[i]!.kind,
                    i == selected || i == hint?.$1 || i == hint?.$2,
                    side,
                  ),
                ),
              ),
          for (final i in preview)
            Positioned(
              key: ValueKey('landing-$i'),
              left: i % _size * side,
              top: i ~/ _size * side,
              width: side,
              height: side,
              child: _parcelTile(
                context,
                used % _colors.length,
                true,
                side,
                ghost: true,
              ),
            ),
          for (final i in freight)
            Positioned(
              key: ValueKey('freight-$i'),
              left: i % _size * side,
              top: i ~/ _size * side,
              width: side,
              height: side,
              child: _parcelTile(
                context,
                used % _colors.length,
                true,
                side,
                blocked: at == null,
              ),
            ),
          for (int i = 0; i < _cells; i++)
            Positioned(
              left: i % _size * side,
              top: i ~/ _size * side,
              width: side,
              height: side,
              child: loading && i >= _size
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      excludeFromSemantics: true,
                      onTap: () => touchFreight(i),
                    )
                  : target(i),
            ),
        ],
      ),
    );
  }

  Widget target(int i) {
    final labels = [
      t('Посылка', '包裹'),
      t('Растение', '植物'),
      t('Наушники', '耳机'),
      t('Стекло', '玻璃'),
      t('Одежда', '衣物'),
    ];
    final x = i % _size + 1, y = i ~/ _size + 1;
    final name = board[i] == null ? '' : labels[board[i]!.kind];
    final mark = hint?.$1 == i || hint?.$2 == i;
    final disabled = busy || lost;
    return Semantics(
      label: loading
          ? !controls && shape.contains(i - column)
                ? t('Повернуть груз', '旋转货物')
                : tr(
                    context,
                    ru: 'Столбец $x',
                    en: 'Column $x',
                    be: 'Слупок $x',
                    zh: '第$x列',
                  )
          : tr(
              context,
              ru: '$name, ряд $y, столбец $x',
              en: '$name, row $y, column $x',
              be: '$name, шэраг $y, слупок $x',
              zh: '$name，第$y行第$x列',
            ),
      button: true,
      selected: selected == i || mark,
      child: TextButton(
        key: ValueKey('cell-$i'),
        onPressed: disabled
            ? null
            : () => loading ? touchFreight(i) : choose(i),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}
