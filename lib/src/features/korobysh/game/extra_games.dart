import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'scene.dart';

class ExtraGame extends StatelessWidget {
  const ExtraGame({
    super.key,
    required this.dispatcher,
    required this.onWin,
    this.onPrecision,
    this.stage = 1,
  });
  final bool dispatcher;
  final int stage;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;

  @override
  Widget build(BuildContext context) => dispatcher
      ? _Dispatch(onWin, stage, onPrecision)
      : _Pairs(onWin, stage, onPrecision);
}

const _icons = [
  Icons.headphones_outlined,
  Icons.watch_outlined,
  Icons.camera_alt_outlined,
  Icons.umbrella_outlined,
  Icons.directions_bike_outlined,
  Icons.weekend_outlined,
  Icons.sports_basketball_outlined,
  Icons.piano_outlined,
  Icons.rocket_launch_outlined,
  Icons.diamond_outlined,
];
const _colors = [
  jade,
  brass,
  Color(0xffa6c8fa),
  Color(0xfff3aba1),
  Color(0xffbcb8fc),
  Color(0xffd2d994),
  Color(0xfff3a678),
  Color(0xffedbde6),
  Color(0xfff9ecbb),
  Color(0xff82e6ff),
];

String _cargo(BuildContext context, int i) => tr(
  context,
  ru: const [
    'Наушники',
    'Часы',
    'Камера',
    'Зонт',
    'Велосипед',
    'Диван',
    'Мяч',
    'Пианино',
    'Ракета',
    'Бриллиант',
  ][i],
  en: const [
    'Headphones',
    'Watch',
    'Camera',
    'Umbrella',
    'Bicycle',
    'Sofa',
    'Ball',
    'Piano',
    'Rocket',
    'Diamond',
  ][i],
  be: const [
    'Навушнікі',
    'Гадзіннік',
    'Камера',
    'Парасон',
    'Веласіпед',
    'Канапа',
    'Мяч',
    'Піяніна',
    'Ракета',
    'Дыямент',
  ][i],
  zh: const ['耳机', '手表', '相机', '雨伞', '自行车', '沙发', '篮球', '钢琴', '火箭', '钻石'][i],
);

Duration _duration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

class _Round extends StatelessWidget {
  const _Round({
    required this.hint,
    required this.progress,
    required this.points,
    required this.board,
  });
  final String hint, progress, points;
  final Widget board;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        children: [
          Text(
            progress,
            style: const TextStyle(color: jade, fontWeight: FontWeight.w800),
          ),
          Text(
            points,
            style: const TextStyle(color: brass, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      const SizedBox(height: 12),
      board,
      const SizedBox(height: 12),
      Semantics(
        liveRegion: true,
        child: Text(
          hint,
          style: const TextStyle(color: ink, height: 1.35, fontSize: 15),
        ),
      ),
    ],
  );
}

class _Pairs extends StatefulWidget {
  const _Pairs(this.win, this.stage, this.onPrecision);
  final ValueChanged<int>? onPrecision;
  final int stage;
  final VoidCallback win;

  @override
  State<_Pairs> createState() => _PairsState();
}

class _PairsState extends State<_Pairs> {
  late final pairCount = 6 + 2 * (widget.stage - 1).clamp(0, 2);
  late final deck = List.generate(
    pairCount * 2,
    (i) => (i % pairCount + widget.stage - 1) % _icons.length,
  )..shuffle();
  final matched = <int>{};
  int? first, second;
  int attempts = 0;
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  bool visible(int i) => matched.contains(i) || i == first || i == second;

  Future<void> open(int i) async {
    if (second != null || visible(i)) return;
    if (first == null) {
      setState(() => first = i);
      return;
    }
    final same = deck[first!] == deck[i];
    setState(() {
      attempts++;
      second = i;
      if (same) matched.addAll([first!, i]);
    });
    // Keep mismatched labels visible long enough to remember their positions,
    // including when the player has disabled movement.
    await Future<void>.delayed(
      same ? _duration(context, 330) : const Duration(milliseconds: 940),
    );
    if (!mounted) return;
    if (matched.length == deck.length) {
      widget.onPrecision?.call(pairCount * 100 ~/ attempts);
      widget.win();
      return;
    }
    setState(() => first = second = null);
  }

  @override
  Widget build(BuildContext context) {
    final count = matched.length ~/ 2;
    return _Round(
      hint: count == pairCount
          ? t('Все пары собраны!', '全部配对成功！')
          : t(
              'Найдите все пары. Коснитесь карточки или смахните вбок.',
              '找出相同的货物。点击卡片或左右滑动翻牌。',
            ),
      progress: tr(
        context,
        ru: 'Пары  $count / $pairCount',
        zh: '配对  $count / $pairCount',
        en: 'Pairs  $count / $pairCount',
        be: 'Пары  $count / $pairCount',
      ),
      points: tr(
        context,
        ru: 'Попытки  $attempts',
        en: 'Attempts $attempts',
        be: 'Спробы  $attempts',
        zh: '尝试  $attempts',
      ),
      board: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int row = 0; row < deck.length ~/ 4; row++)
            Row(
              children: [
                for (int col = 0; col < 4; col++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: AspectRatio(
                        aspectRatio: pairCount > 6 ? 1.04 : .86,
                        child: card(row * 4 + col),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget card(int i) {
    final id = deck[i], found = matched.contains(i);
    final number = (i + 1).toString().padLeft(2, '0');
    final active = second == null && !visible(i);
    final label = visible(i)
        ? _cargo(context, id)
        : tr(
            context,
            ru: 'Коробка $number',
            en: 'Box $number',
            be: 'Скрынка $number',
            zh: '货箱 $number',
          );
    return Semantics(
      label: found
          ? tr(
              context,
              ru: '$label, пара собрана',
              en: '$label, pair assembled',
              be: '$label, пара сабрана',
              zh: '$label，已配对',
            )
          : label,
      button: true,
      enabled: active,
      child: GestureDetector(
        onHorizontalDragEnd: active ? (_) => open(i) : null,
        child: TextButton(
          key: ValueKey('card-$i'),
          onPressed: active ? () => open(i) : null,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: TweenAnimationBuilder<double>(
            duration: _duration(context, 275),
            tween: Tween(begin: 0, end: visible(i) ? 1 : 0),
            curve: Curves.easeInOut,
            builder: (context, turn, _) {
              final face = turn >= .5;
              final color = face ? _colors[id] : muted;
              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .001)
                  ..rotateY(math.pi * (face ? turn - 1 : turn)),
                child: Container(
                  decoration: BoxDecoration(
                    color: face
                        ? color.withValues(alpha: found ? .09 : .20)
                        : background,
                    border: Border.all(
                      color: face ? color : hairline,
                      width: face ? 1.5 : 1,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (!face)
                        Align(
                          alignment: Alignment.topCenter,
                          child: Container(
                            width: 12,
                            height: 13,
                            color: hairline,
                          ),
                        ),
                      Center(
                        child: Icon(
                          face ? _icons[id] : Icons.inventory_2_outlined,
                          size: face ? 29 : 23,
                          color: color,
                        ),
                      ),
                      if (face && found)
                        const Positioned(
                          top: 4,
                          right: 4,
                          child: Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: jade,
                          ),
                        ),
                      if (!face)
                        Positioned(
                          bottom: 4,
                          left: 0,
                          right: 0,
                          child: ExcludeSemantics(
                            child: Text(
                              number,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11,
                                letterSpacing: 1,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Dispatch extends StatefulWidget {
  const _Dispatch(this.win, this.stage, this.onPrecision);
  final ValueChanged<int>? onPrecision;
  final int stage;
  final VoidCallback win;
  @override
  State<_Dispatch> createState() => _DispatchState();
}

class _DispatchState extends State<_Dispatch> {
  late final queue = List.generate(
    10 + (widget.stage - 1).clamp(0, 5) * 2,
    (i) => i % 3,
  )..shuffle();
  int get offset => widget.stage < 2 ? 0 : sent ~/ (widget.stage == 2 ? 4 : 3);
  int label(int lane) => (lane + offset) % 3;
  int chain = 0;
  int sent = 0, points = 0, misses = 0;
  int? destination, pointer;
  Offset drag = Offset.zero, origin = Offset.zero;
  bool missed = false;
  bool get complete => sent == queue.length;
  int get cargo => queue[complete ? sent - 1 : sent];
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  Future<void> send(int lane) async {
    if (complete || destination != null) return;
    final correct = label(lane) == cargo;
    setState(() {
      pointer = null;
      drag = Offset.zero;
      destination = lane;
      missed = !correct;
      if (!correct) {
        misses++;
        points = math.max(0, points - 5);
        chain = 0;
      }
    });
    await Future<void>.delayed(_duration(context, correct ? 320 : 260));
    if (!mounted) return;
    setState(() {
      destination = null;
      if (correct) {
        chain++;
        points += chain >= 3 ? 15 : 10;
        sent++;
      }
    });
    if (!complete) return;
    await Future<void>.delayed(_duration(context, 480));
    if (!mounted) return;
    widget.onPrecision?.call(sent * 100 ~/ (sent + misses));
    widget.win();
  }

  void release(PointerUpEvent event) {
    if (pointer != event.pointer) return;
    final delta = event.position - origin;
    if (delta.distance < 20 || delta.dy > delta.dx.abs()) {
      setState(() {
        pointer = null;
        drag = Offset.zero;
      });
      return;
    }
    send(
      -delta.dy > delta.dx.abs() * 1.35
          ? 1
          : delta.dx < 0
          ? 0
          : 2,
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = _cargo(context, cargo);
    return _Round(
      progress: tr(
        context,
        ru: 'Отправлено  $sent / ${queue.length}',
        en: 'Sent $sent / ${queue.length}',
        be: 'Адпраўлена $sent / ${queue.length}',
        zh: '已发货  $sent / ${queue.length}',
      ),
      points: tr(
        context,
        ru: 'Очки  $points',
        en: 'Glasses $points',
        be: 'Ачкі  $points',
        zh: '得分  $points',
      ),
      hint: complete
          ? t('Все грузы отправлены!', '货物已全部发出！')
          : missed
          ? t(
              'Другие ворота. Найдите такой же знак, как на посылке.',
              '请找和包裹上标记相同的出口。',
            )
          : offset > 0 && sent % (widget.stage == 2 ? 4 : 3) == 0
          ? t(
              'Знаки на воротах сменились. Найдите совпадение!',
              '出口标志变了，找到匹配的图案！',
            )
          : chain >= 3
          ? tr(
              context,
              ru: 'Серия $chain! За точное попадание +15 очков.',
              en: 'The $chain series for the exact score of +15 points.',
              be: 'Серыя $chain! За дакладнае трапленне +15 ачкоў.',
              zh: '连对 $chain 件！每件加 15 分。',
            )
          : t(
              'Смахните к такому же знаку или нажмите на ворота. +10 за точность, −5 за промах.',
              '滑向相同标志或点击出口。正确加10分，错误扣5分。',
            ),
      board: AspectRatio(
        aspectRatio: 1.15,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: BorderRadius.circular(18),
          ),
          child: LayoutBuilder(
            builder: (context, bounds) {
              final w = bounds.maxWidth, h = bounds.maxHeight;
              final size = w * .24;
              final center = Offset(w / 2, h * .66);
              final gates = [
                Offset(w * .155, h * .44),
                Offset(w * .5, h * .17),
                Offset(w * .845, h * .44),
              ];
              final target = destination == null
                  ? center + drag
                  : Offset.lerp(center, gates[destination!], missed ? .24 : 1)!;
              return Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(painter: _Lanes(gates, center)),
                  ),
                  for (int i = 0; i < 3; i++)
                    Positioned(
                      left: gates[i].dx - size / 2,
                      top: gates[i].dy - size / 2,
                      width: size,
                      height: size,
                      child: Semantics(
                        label: tr(
                          context,
                          ru: 'Ворота ${i + 1}, ${_cargo(context, label(i))}',
                          zh: '${i + 1}号出口，${_cargo(context, label(i))}',
                          en: 'Gate ${i + 1}, ${_cargo(context, label(i))}',
                          be: 'Вароты ${i + 1}, ${_cargo(context, label(i))}',
                        ),
                        child: TextButton(
                          key: ValueKey('gate-$i'),
                          onPressed: complete || destination != null
                              ? null
                              : () => send(i),
                          style: TextButton.styleFrom(
                            backgroundColor: _colors[label(i)].withValues(
                              alpha: .14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(color: _colors[label(i)]),
                            ),
                            padding: EdgeInsets.zero,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                _icons[label(i)],
                                size: size * .36,
                                color: _colors[label(i)],
                              ),
                              Icon(
                                [
                                  Icons.arrow_back_rounded,
                                  Icons.arrow_upward_rounded,
                                  Icons.arrow_forward_rounded,
                                ][i],
                                size: size * .26,
                                color: _colors[label(i)],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  AnimatedPositioned(
                    key: ValueKey(sent),
                    duration: pointer != null
                        ? Duration.zero
                        : _duration(context, 240),
                    curve: Curves.easeOutCubic,
                    left: target.dx - size / 2,
                    top: target.dy - size / 2,
                    width: size,
                    height: size,
                    child: Listener(
                      key: const ValueKey('dispatch-parcel'),
                      onPointerDown: (e) {
                        if (pointer != null ||
                            destination != null ||
                            complete) {
                          return;
                        }
                        pointer = e.pointer;
                        origin = e.position;
                      },
                      onPointerMove: (e) {
                        if (pointer != e.pointer ||
                            MediaQuery.disableAnimationsOf(context)) {
                          return;
                        }
                        final offset = e.position - origin;
                        setState(
                          () => drag = Offset(
                            offset.dx.clamp(-w * .32, w * .32),
                            offset.dy.clamp(-h * .47, h * .1),
                          ),
                        );
                      },
                      onPointerUp: release,
                      onPointerCancel: (e) {
                        if (pointer == e.pointer) {
                          setState(() {
                            pointer = null;
                            drag = Offset.zero;
                          });
                        }
                      },
                      child: RawGestureDetector(
                        behavior: HitTestBehavior.opaque,
                        gestures: {
                          EagerGestureRecognizer:
                              GestureRecognizerFactoryWithHandlers<
                                EagerGestureRecognizer
                              >(EagerGestureRecognizer.new, (_) {}),
                        },
                        child: Semantics(
                          label: tr(
                            context,
                            ru: 'Груз $name',
                            zh: '货物 $name',
                            en: 'Cargo $name',
                            be: 'Груз $name',
                          ),
                          child: AnimatedScale(
                            duration: _duration(context, 220),
                            scale: destination != null && !missed ? .45 : 1,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: complete ? jade : _colors[cargo],
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black45,
                                    offset: Offset(0, 4),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Icon(
                                complete ? Icons.check_rounded : _icons[cargo],
                                size: size * .5,
                                color: background,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 14,
                    child: Row(
                      children: [
                        for (int i = 0; i < queue.length; i++)
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              height: 5,
                              color: i < sent ? jade : hairline,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Lanes extends CustomPainter {
  const _Lanes(this.gates, this.start);
  final List<Offset> gates;
  final Offset start;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = hairline
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final gate in gates) {
      for (int n = 0; n < 8; n++) {
        canvas.drawLine(
          Offset.lerp(start, gate, n / 8)!,
          Offset.lerp(start, gate, (n + .4) / 8)!,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Lanes old) => old.start != start;
}
