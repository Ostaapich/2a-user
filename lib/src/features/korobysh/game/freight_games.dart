import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'scene.dart';

class FreightGame extends StatelessWidget {
  const FreightGame({
    super.key,
    required this.crane,
    required this.onWin,
    this.onPrecision,
    this.stage = 1,
    this.orderVariant,
  });

  final bool crane;
  final int stage;
  final int? orderVariant;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;

  @override
  Widget build(BuildContext context) => crane
      ? _Crane(onWin: onWin, stage: stage, onPrecision: onPrecision)
      : _Scales(
          onWin: onWin,
          stage: stage,
          orderVariant: orderVariant ?? stage,
          onPrecision: onPrecision,
        );
}

const _copper = Color(0xffeb986e);
const _blue = Color(0xff84b6ca);
const _freightColors = [_blue, _copper, jade];

String _t(BuildContext context, String ru, String zh) =>
    tr(context, ru: ru, zh: zh);
Duration _duration(BuildContext context, int ms) =>
    MediaQuery.disableAnimationsOf(context)
    ? Duration.zero
    : Duration(milliseconds: ms);

class _Status extends StatelessWidget {
  const _Status(this.title, this.count, this.hint);

  final String title, count, hint;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 10,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            count,
            style: const TextStyle(
              color: jade,
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Semantics(
        liveRegion: true,
        child: Text(
          hint,
          style: const TextStyle(color: muted, fontSize: 14, height: 1.3),
        ),
      ),
      const SizedBox(height: 12),
    ],
  );
}

class _Crane extends StatefulWidget {
  const _Crane({required this.onWin, required this.stage, this.onPrecision});
  final ValueChanged<int>? onPrecision;
  final int stage;
  final VoidCallback onWin;

  @override
  State<_Crane> createState() => _CraneState();
}

class _CraneState extends State<_Crane> with TickerProviderStateMixin {
  late final pendulum = AnimationController(vsync: this);
  late final fall = AnimationController(vsync: this);
  final stack = <double>[];
  int drops = 0;
  bool? manual;
  bool missed = false, dropping = false;
  int? pointer;
  double manualX = .30;
  double fromX = 0, fromY = 0, toX = 0, toY = 0;
  double get target => stack.isEmpty ? .5 : stack.last;
  int get difficulty => (widget.stage - 1).clamp(0, 5);
  double get tolerance => .084 - stack.length * .015 - difficulty * .004;
  double get anchor => .5;
  bool get slow => MediaQuery.disableAnimationsOf(context);
  bool get assist =>
      manual ?? (slow || MediaQuery.accessibleNavigationOf(context));
  String t(String ru, String zh) => _t(context, ru, zh);

  @override
  void dispose() {
    pendulum.dispose();
    fall.dispose();
    super.dispose();
  }

  // The cargo is carried on a horizontal spreader. Distances are fractions
  // of the square stage width. Its shadow shows where inertia will take it.
  ({double x, double y, double landing}) position() {
    if (dropping) {
      final u = fall.value;
      return (
        x: fromX + (toX - fromX) * u,
        y: fromY + (toY - fromY) * u * u,
        landing: toX,
      );
    }
    if (assist || slow) return (x: manualX, y: .35, landing: manualX);
    final phase = pendulum.value * 2 * math.pi;
    final angle = -.91 * math.cos(phase);
    final x = anchor + .31 * math.sin(angle);
    final y = .063 + .31 * math.cos(angle);
    final drift = .052 * math.sin(phase) * math.cos(angle);
    return (x: x, y: y, landing: x + drift);
  }

  void start(PointerDownEvent event, double side) {
    if (pointer != null || dropping) return;
    pointer = event.pointer;
    setState(() {
      missed = false;
      if (assist || slow) {
        manualX = (event.localPosition.dx / side).clamp(.18, .82);
      } else {
        pendulum.duration = Duration(
          milliseconds: 3200 - stack.length * 360 - difficulty * 115,
        );
        pendulum.repeat();
      }
    });
  }

  void move(PointerMoveEvent event, double side) {
    if (pointer != event.pointer || dropping || (!assist && !slow)) return;
    setState(() => manualX = (event.localPosition.dx / side).clamp(.18, .82));
  }

  void cancel() {
    pointer = null;
    pendulum.reset();
    setState(() => missed = false);
  }

  Future<void> release() async {
    if (dropping || stack.length >= 3) return;
    final here = position();
    final good = (here.landing - target).abs() <= tolerance;
    pointer = null;
    pendulum.stop();
    setState(() {
      fromX = here.x;
      fromY = here.y;
      toX = here.landing;
      toY = .84 - stack.length * .114;
      dropping = true;
    });
    try {
      await fall
          .animateTo(1, duration: _duration(context, 380 - stack.length * 55))
          .orCancel;
    } on TickerCanceled {
      return;
    }
    if (!mounted) return;
    drops++;
    if (good) {
      stack.add(toX);
    }
    if (stack.length == 3) {
      widget.onPrecision?.call(300 ~/ drops);
      widget.onWin();
      return;
    }
    setState(() {
      dropping = false;
      manualX = stack.length.isOdd ? .70 : .30;
      missed = !good;
      fall.reset();
      pendulum.reset();
    });
  }

  @override
  Widget build(BuildContext context) {
    final hint = missed
        ? t(
            'Груз вернули на кран. Совместите метку с платформой.',
            '货物已收回，请对准平台。',
          )
        : assist || slow
        ? t(
            'Ведите груз к светлой метке и отпустите над ней.',
            '拖动货物，对准亮色标记后松手。',
          )
        : t(
            'Удерживайте палец на поле. Отпустите, когда метка под грузом станет зелёной.',
            '按住场地，等货物下方的标记变绿后松手。',
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Status(t('Контейнеры', '集装箱'), '${stack.length} / 3', hint),
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (_, box) {
              final side = box.maxWidth;
              return RawGestureDetector(
                key: const ValueKey('crane-stage'),
                behavior: HitTestBehavior.opaque,
                gestures: {
                  EagerGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        EagerGestureRecognizer
                      >(EagerGestureRecognizer.new, (_) {}),
                },
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (event) => start(event, side),
                  onPointerMove: (event) => move(event, side),
                  onPointerUp: (event) {
                    if (pointer == event.pointer) release();
                  },
                  onPointerCancel: (event) {
                    if (pointer == event.pointer) cancel();
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: AnimatedBuilder(
                      animation: Listenable.merge([pendulum, fall]),
                      builder: (_, child) {
                        final pos = position();
                        return CustomPaint(
                          painter: _Dock(
                            stack: stack,
                            position: Offset(pos.x, pos.y),
                            projection: pos.landing,
                            target: target,
                            tolerance: tolerance,
                            dropping: dropping,
                          ),
                          child: child,
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        if (!slow)
          TextButton.icon(
            key: const ValueKey('assist'),
            icon: const Icon(Icons.tune, size: 18),
            onPressed: dropping || pointer != null
                ? null
                : () => setState(() => manual = !assist),
            label: Text(
              assist
                  ? t('Включить качание', '开启摆动')
                  : t('Точное наведение', '精准定位'),
            ),
          ),
        if (assist || slow) ...[
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              (manualX - target).abs() <= tolerance
                  ? t('Можно опускать', '可以放下')
                  : manualX < target
                  ? t('Сдвиньте вправо', '向右移动')
                  : t('Сдвиньте влево', '向左移动'),
              style: const TextStyle(color: jade, fontWeight: FontWeight.w700),
              textAlign: TextAlign.center,
            ),
          ),
          Row(
            children: [
              for (final step in [-1, 1])
                IconButton(
                  key: ValueKey('nudge-$step'),
                  tooltip: step < 0 ? t('Влево', '左移') : t('Вправо', '右移'),
                  onPressed: dropping
                      ? null
                      : () => setState(
                          () =>
                              manualX = (manualX + step * .05).clamp(.18, .82),
                        ),
                  icon: Icon(step < 0 ? Icons.arrow_back : Icons.arrow_forward),
                ),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('lower'),
                  onPressed: dropping ? null : release,
                  child: Text(t('Опустить', '放下')),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Dock extends CustomPainter {
  const _Dock({
    required this.stack,
    required this.position,
    required this.projection,
    required this.target,
    required this.tolerance,
    required this.dropping,
  });
  final List<double> stack;
  final Offset position;
  final double projection, target, tolerance;
  final bool dropping;

  @override
  void paint(Canvas canvas, Size size) {
    const StageLight().paint(canvas, size);
    canvas.save();
    canvas.scale(size.width);
    final paint = Paint();
    void rect(
      double x,
      double y,
      double w,
      double h,
      Color color, [
      double r = 0,
    ]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        paint..color = color,
      );
    }

    void line(
      double x,
      double y,
      double endX,
      double endY,
      Color color,
      double width,
    ) {
      canvas.drawLine(
        Offset(x, y),
        Offset(endX, endY),
        paint
          ..strokeWidth = width
          ..color = color,
      );
    }

    void container(double x, double y, Color color) {
      rect(x - .16, y - .056, .32, .112, color, .01);
      rect(x - .15, y + .04, .30, .009, Colors.black26);
      for (int i = 0; i < 11; i++) {
        final u = x - .136 + i * .026;
        rect(u, y - .04, .011, .076, Colors.black26, .003);
        rect(u + .011, y - .04, .003, .076, Colors.white24);
      }
      for (final i in [-1, 1]) {
        rect(x + i * .144 - .008, y - .05, .016, .012, background, .002);
        rect(x + i * .144 - .008, y + .038, .016, .012, background, .002);
      }
      rect(x + .068, y - .03, .067, .043, ink, .003);
      for (final i in [0, 1, 3, 5, 6, 7, 9]) {
        rect(x + .074 + i * .0055, y - .021, .003, .024, background);
      }
    }

    // Overhead rail, trolley and striped loading platform.
    rect(0, .025, 1, .027, muted);
    for (var i = 0; i < 20; i++) {
      line(.05 * i, .05, .05 * i + .03, .026, background, .01);
    }
    rect(.42, .008, .16, .062, brass, .012);
    rect(.445, .023, .11, .031, background, .005);
    rect(.47, .035, .06, .005, brass);
    rect(0, .92, 1, .08, background);
    rect(.235, .898, .53, .061, muted, .008);
    for (var i = 0; i < 11; i++) {
      line(.25 + .046 * i, .948, .278 + .046 * i, .91, background, .02);
    }
    for (int i = 0; i < stack.length; i++) {
      container(stack[i], .84 - i * .114, _freightColors[i]);
    }
    if (stack.length < 3) {
      final y = .898 - stack.length * .114;
      final ready = (projection - target).abs() <= tolerance;
      const targetColor = Color(0xff117458);
      final tint = ready ? targetColor : const Color(0xffa94a1d);
      rect(
        target - tolerance,
        y - .025,
        tolerance * 2,
        .018,
        targetColor.withValues(alpha: .72),
        .004,
      );
      for (double v = position.dy + .075; v < y - .055; v += .034) {
        line(projection, v, projection, v + .016, tint, .004);
      }
      line(projection - .023, y - .052, projection, y - .03, tint, .009);
      line(projection + .023, y - .052, projection, y - .03, tint, .009);
      final yoke = dropping ? .15 : position.dy - .075;
      final center = dropping ? .5 : position.dx;
      for (final sign in [-1, 1]) {
        line(.50 + sign * .041, .063, center + sign * .11, yoke, muted, .005);
      }
      rect(center - .135, yoke, .27, .018, brass, .005);
      container(position.dx, position.dy, _freightColors[stack.length]);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Dock old) =>
      old.position != position ||
      old.dropping != dropping ||
      old.target != target ||
      old.projection != projection ||
      old.tolerance != tolerance;
}

class _Scales extends StatefulWidget {
  const _Scales({
    required this.onWin,
    required this.stage,
    required this.orderVariant,
    this.onPrecision,
  });
  final ValueChanged<int>? onPrecision;
  final int stage, orderVariant;
  final VoidCallback onWin;
  @override
  State<_Scales> createState() => _ScalesState();
}

class _ScalesState extends State<_Scales> {
  static const weights = [2, 3, 4, 5, 7, 8];
  // Each target is a subset sum of the available weights.
  static const targets = [13, 19, 17, 12, 23, 15, 22, 14, 20, 16, 21, 18, 24];
  late final orders = List.generate(
    3 + (widget.stage - 1).clamp(0, 3),
    (i) => targets[((widget.orderVariant - 1) * 3 + i) % targets.length],
  );
  final tray = <int>{};
  int round = 0, removals = 0;
  bool confirmed = false;
  int get total => tray.fold(0, (s, w) => s + w);
  int get goal => orders[round];
  String t(String ru, String zh) => _t(context, ru, zh);
  String kg(int n) =>
      tr(context, ru: '$n кг', zh: '$n 千克', en: '$n kg', be: '$n кг');

  Future<void> place(int weight, bool onTray) async {
    if (confirmed || tray.contains(weight) == onTray) return;
    setState(() {
      if (onTray) {
        tray.add(weight);
      } else {
        removals++;
        tray.remove(weight);
      }
      confirmed = total == goal;
    });
    if (!confirmed) return;
    await Future<void>.delayed(_duration(context, 720));
    if (!mounted) return;
    if (round == orders.length - 1) {
      widget.onPrecision?.call(
        orders.length * 100 ~/ (orders.length + removals),
      );
      widget.onWin();
      return;
    }
    setState(() {
      tray.clear();
      round++;
      confirmed = false;
    });
  }

  Widget parcel(int w, double side, bool onTray) {
    final tint = _freightColors[weights.indexOf(w) % 3];
    final label = kg(w);
    Widget face() => Container(
      width: side,
      height: side * .83,
      decoration: BoxDecoration(
        color: Color.alphaBlend(tint.withValues(alpha: .85), panel),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: tint),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: side * .22,
                height: side * .22,
                color: Colors.white38,
              ),
            ),
          ),
          Positioned(
            left: side * .08,
            right: side * .08,
            bottom: side * .08,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(4),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final button = Semantics(
      label: onTray
          ? tr(
              context,
              ru: 'Снять $label',
              en: 'Delete $label',
              be: 'Зняць $label',
              zh: '移除 $label',
            )
          : tr(
              context,
              ru: 'Положить $label',
              en: 'Set $label',
              be: 'Пакласці $label',
              zh: '放入 $label',
            ),
      button: true,
      child: TextButton(
        key: ValueKey('parcel-$w'),
        onPressed: confirmed ? null : () => place(w, !onTray),
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          minimumSize: Size.zero,
        ),
        child: ExcludeSemantics(child: face()),
      ),
    );
    return Draggable<int>(
      data: w,
      maxSimultaneousDrags: confirmed ? 0 : 1,
      feedback: Material(
        type: MaterialType.transparency,
        child: Transform.rotate(angle: -.08, child: face()),
      ),
      childWhenDragging: Opacity(opacity: .22, child: face()),
      child: button,
    );
  }

  Widget bay(bool onTray) {
    final contents = weights.where((w) => tray.contains(w) == onTray).toList();
    return DragTarget<int>(
      key: ValueKey(onTray ? 'tray' : 'stock'),
      onWillAcceptWithDetails: (data) =>
          !confirmed && tray.contains(data.data) != onTray,
      onAcceptWithDetails: (data) => place(data.data, onTray),
      builder: (context, candidates, rejected) => AnimatedContainer(
        duration: _duration(context, 180),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: onTray ? jade.withValues(alpha: .06) : background,
          border: Border.all(
            color: candidates.isNotEmpty || confirmed && onTray
                ? jade
                : hairline,
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(14),
        ),
        child: LayoutBuilder(
          builder: (_, box) {
            final side = math.min(80.0, (box.maxWidth - 16) / 3);
            final height = side * .83;
            return SizedBox(
              height: height * 2 + 8,
              child: Stack(
                children: [
                  if (contents.isEmpty)
                    Center(
                      child: Icon(
                        onTray
                            ? Icons.scale_outlined
                            : Icons.inventory_2_outlined,
                        color: muted,
                        size: 32,
                      ),
                    ),
                  for (int i = 0; i < contents.length; i++)
                    AnimatedPositioned(
                      key: ValueKey('slot-${contents[i]}'),
                      duration: _duration(context, 185),
                      curve: Curves.easeOutCubic,
                      left:
                          (box.maxWidth - 3 * side - 16) / 2 +
                          (i % 3) * (side + 8),
                      top: (i ~/ 3) * (height + 8),
                      child: parcel(contents[i], side, onTray),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final delta = goal - total;
    final status = confirmed
        ? t('Вес совпал', '重量匹配')
        : delta > 0
        ? tr(
            context,
            ru: 'Добавьте ${kg(delta)}',
            en: 'Add ${kg(delta)}',
            be: 'Дадайце ${kg(delta)}',
            zh: '还差 ${kg(delta)}',
          )
        : tr(
            context,
            ru: 'Уберите ${kg(-delta)}',
            en: 'Remove ${kg(-delta)}',
            be: 'Прыбірайце ${kg(-delta)}',
            zh: '超出 ${kg(-delta)}',
          );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Status(
          t('Взвешивание', '称重'),
          '${round + 1} / ${orders.length}',
          t(
            'Переносите коробки на весы или касайтесь их. Соберите точный вес.',
            '拖动或轻触箱子放上秤，凑出准确重量。',
          ),
        ),
        bay(true),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Container(
            height: 8,
            decoration: const BoxDecoration(
              color: muted,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(18, 0, 18, 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: const BoxDecoration(
            color: background,
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
          ),
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                children: [
                  Text(
                    '${kg(total)} / ${kg(goal)}',
                    style: TextStyle(
                      color: delta < 0 ? _copper : jade,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      status,
                      style: const TextStyle(color: ink, fontSize: 14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TweenAnimationBuilder<double>(
                duration: _duration(context, 220),
                tween: Tween(end: total / goal),
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v.clamp(0, 1),
                  backgroundColor: hairline,
                  color: v > 1 ? _copper : jade,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
        bay(false),
      ],
    );
  }
}
