import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'food.dart';
import 'scene.dart';

enum CareTask { feed, wash, clean }

class CareGame extends StatefulWidget {
  const CareGame({
    super.key,
    required this.task,
    required this.dragon,
    required this.onWin,
    this.onPrecision,
    required this.premiumFood,
    this.food,
    this.stage = 1,
  });
  final CareTask task;
  final int stage;
  final Widget dragon;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;
  final bool premiumFood;
  final FoodId? food;

  @override
  State<CareGame> createState() => _CareGameState();
}

enum _Bin { paper, plastic, metal }

enum _Waste { box, envelope, wrap, bottle, clip, can }

const _positions = [
  Offset(.43, .27),
  Offset(.66, .46),
  Offset(.31, .61),
  Offset(.56, .79),
  Offset(.77, .74),
  Offset(.28, .42),
  Offset(.53, .57),
  Offset(.68, .24),
];
const _blue = Color(0xffa6d4ff);
// Foreground on the pale StageLight surface, separate from the dark controls.
const _stageInk = Color(0xff153e36);
const _stageAccent = Color(0xff146757);

class _CareGameState extends State<CareGame> {
  late final dessert =
      widget.food ?? (widget.premiumFood ? FoodId.mango : null);
  late final menu = <MealItem>[
    Staple.rice,
    Staple.fish,
    dessert ?? Staple.eggs,
  ];
  late final order = <MealItem>[
    Staple.rice,
    Staple.fish,
    if (dessert == null) Staple.eggs,
  ]..shuffle();
  late final spots = _positions.take(5 + widget.stage.clamp(1, 4) - 1).toList();
  late final litter = <_Waste>[
    ...(_Waste.values.toList()..shuffle()),
    ...(_Waste.values.toList()..shuffle()).take(
      ((widget.stage - 1) * 2).clamp(0, 6),
    ),
  ];
  final lather = <int>{};
  int step = 0;
  bool miss = false;
  int mistakes = 0;
  bool finishing = false;
  Offset? previous;
  double? rinseStart;

  @override
  void initState() {
    super.initState();
    if (dessert != null) order.add(dessert!);
    if (widget.stage > 1) {
      if (litter[5] == litter[6]) litter.add(litter.removeAt(6));
      if (widget.stage.isEven) {
        for (int i = 0; i < spots.length; i++) {
          spots[i] = Offset(1 - spots[i].dx, spots[i].dy);
        }
      }
    }
  }

  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  Duration motion(int ms) => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: ms);

  Future<void> finish() async {
    if (finishing) return;
    setState(() => finishing = true);
    final duration = motion(620);
    if (duration != Duration.zero) await Future<void>.delayed(duration);
    if (!mounted) return;
    if (widget.task != CareTask.wash && step > 0) {
      widget.onPrecision?.call(step * 100 ~/ (step + mistakes));
    }
    widget.onWin();
  }

  @override
  Widget build(BuildContext context) => switch (widget.task) {
    CareTask.feed => meal(),
    CareTask.wash => bath(),
    CareTask.clean => recycle(),
  };

  Widget layout(
    String hint,
    int done,
    int total,
    Widget stage,
    Widget controls,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  hint,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    height: 1.25,
                    color: miss ? brass : ink,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '$done / $total',
              style: const TextStyle(
                fontFamily: 'IBM Plex Mono',
                fontSize: 13,
                color: jade,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              Expanded(
                child: AnimatedContainer(
                  duration: motion(160),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i < done ? jade : hairline,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: CustomPaint(painter: const StageLight(), child: stage),
        ),
        const SizedBox(height: 12),
        IgnorePointer(ignoring: finishing, child: controls),
      ],
    );
  }

  Widget action(String label, IconData icon) => FilledButton.icon(
    key: const ValueKey('care-finish'),
    onPressed: finishing ? null : finish,
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 52),
      backgroundColor: brass,
      foregroundColor: background,
    ),
    label: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
    icon: Icon(icon, size: 20),
  );

  Widget choice(
    String key,
    String label,
    Widget picture,
    Color color,
    VoidCallback onTap, {
    bool highlight = false,
  }) {
    return TextButton(
      key: ValueKey(key),
      style: TextButton.styleFrom(
        foregroundColor: ink,
        backgroundColor: highlight ? color.withValues(alpha: .13) : background,
        minimumSize: const Size(0, 76),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: highlight ? color : hairline),
        ),
      ),
      onPressed: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          picture,
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  String food(MealItem item) => switch (item) {
    Staple.rice => t('Рис', '米饭'),
    Staple.fish => t('Рыба', '鱼'),
    Staple.eggs => t('Яйцо', '鸡蛋'),
    FoodId id => foodTitle(context, id),
  };

  String foodKey(MealItem item) => switch (item) {
    Staple id => id.name,
    FoodId id => id.name,
  };

  Widget picture(MealItem item, double size) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: switch (item) {
        Staple staple => StaplePicture(item: staple),
        FoodId id => FoodPicture(item: id),
      },
    ),
  );

  void pick(MealItem item, {bool dropped = false}) {
    if (step == order.length || finishing) return;
    setState(() {
      miss = item != order[step];
      if (miss) {
        mistakes++;
      } else {
        step++;
      }
    });
    if (dropped && step == order.length) finish();
  }

  Widget token(IconData icon) => Material(
    shape: const CircleBorder(),
    color: brass,
    elevation: 5,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Icon(icon, size: 32, color: background),
    ),
  );

  Widget dish(MealItem item) {
    return Draggable<MealItem>(
      data: item,
      maxSimultaneousDrags: 1,
      feedback: picture(item, 52),
      dragAnchorStrategy: (_, _, _) => const Offset(26, 26),
      childWhenDragging: const SizedBox(
        height: 76,
        child: Icon(Icons.arrow_upward_rounded, color: jade),
      ),
      child: choice(
        'food-${foodKey(item)}',
        food(item),
        picture(item, 42),
        jade,
        () => pick(item),
      ),
    );
  }

  Widget lunchSpot() => DragTarget<MealItem>(
    key: const ValueKey('feed-dragon'),
    onAcceptWithDetails: (drop) => pick(drop.data, dropped: true),
    builder: (_, items, _) => AnimatedContainer(
      duration: motion(130),
      width: 186,
      height: 150,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: items.isEmpty ? Colors.transparent : jade,
          width: 2,
        ),
        color: items.isEmpty ? Colors.transparent : jade.withValues(alpha: .09),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedScale(
            scale: items.isEmpty ? 1 : 1.13,
            duration: motion(170),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: step.toDouble()),
              duration: motion(430),
              builder: (_, value, child) {
                final bite = math.sin(value * math.pi).abs();
                return Transform.translate(
                  offset: Offset(0, -9 * bite),
                  child: Transform.rotate(angle: .08 * bite, child: child),
                );
              },
              child: widget.dragon,
            ),
          ),
          if (step > 0 && !miss)
            Positioned(
              top: 18,
              right: 17,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(step),
                tween: Tween(begin: 0, end: 1),
                duration: motion(560),
                builder: (_, value, child) => Transform.translate(
                  offset: Offset(0, 22 * (1 - value)),
                  child: Opacity(opacity: 1 - value, child: child),
                ),
                child: Icon(
                  Icons.favorite_rounded,
                  color: dessert != null && step == order.length
                      ? const Color(0xffed5353)
                      : const Color(0xffdb7726),
                  size: 30,
                ),
              ),
            ),
        ],
      ),
    ),
  );

  Widget meal() {
    final packed = step == order.length;
    final next = packed ? '' : food(order[step]);
    final hint = finishing
        ? (dessert != null
              ? t('Любимый десерт! Ещё кусочек?', '最爱的甜点！再来一口？')
              : t('Вкусно!', '好吃！'))
        : packed
        ? t('Обед собран. Угостите Коробыша!', '午餐备好了，喂小龙吧！')
        : miss
        ? tr(
            context,
            ru: 'Сейчас Коробыш ждёт «$next». Попробуйте ещё раз.',
            en: 'Now the Box is waiting for $next. Try again.',
            be: 'Цяпер Карабыш чакае «$next». Паспрабуйце яшчэ раз.',
            zh: '现在该选$next，再试一次。',
          )
        : t(
            'Дайте угощения слева направо. Тяните их к Коробышу или нажимайте.',
            '按从左到右的顺序把食物拖给小龙，也可以点选。',
          );
    return layout(
      hint,
      step,
      order.length,
      Column(
        children: [
          lunchSpot(),
          AnimatedSlide(
            duration: motion(480),
            curve: Curves.easeInOutCubic,
            offset: finishing ? const Offset(-.03, -1.98) : Offset.zero,
            child: AnimatedScale(
              scale: finishing ? 0.03 : 1,
              duration: motion(560),
              curve: Curves.easeInCubic,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final (i, item) in order.indexed)
                    Semantics(
                      label: '${i + 1}. ${food(item)}',
                      child: AnimatedContainer(
                        key: ValueKey('order-${foodKey(item)}'),
                        duration: motion(180),
                        width: 62,
                        height: 56,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: i == step ? brass : hairline,
                          ),
                          color: i < step ? jade : panel,
                        ),
                        child: AnimatedSwitcher(
                          duration: motion(200),
                          child: Stack(
                            key: ValueKey(i < step),
                            alignment: Alignment.center,
                            fit: StackFit.expand,
                            children: [
                              Center(child: picture(item, 39)),
                              if (i < step && !finishing)
                                const Positioned(
                                  top: 2,
                                  right: 2,
                                  child: Icon(
                                    Icons.check_rounded,
                                    size: 15,
                                    color: background,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
      ),
      packed
          ? action(t('Покормить', '喂食'), Icons.restaurant_rounded)
          : Row(
              children: [
                for (final item in menu) ...[
                  if (item != Staple.rice) const SizedBox(width: 6),
                  Expanded(child: dish(item)),
                ],
              ],
            ),
    );
  }

  void scrub(int i) {
    if (lather.contains(i) || finishing) return;
    setState(() => lather.add(i));
  }

  Widget bath() {
    final ready = lather.length == spots.length;
    return layout(
      ready
          ? t(
              'Проведите по Коробышу сверху вниз, чтобы смыть пену.',
              '从上往下划过小龙，冲掉泡沫。',
            )
          : t('Проведите по пятнам или коснитесь каждого.', '滑过或点按每个污渍。'),
      lather.length,
      spots.length,
      Center(
        child: SizedBox.square(
          dimension: 264,
          child: LayoutBuilder(
            builder: (context, box) {
              Offset center(int i) =>
                  spots[i].scale(box.maxWidth, box.maxHeight);
              void brush(Offset from, Offset to) {
                final v = to - from;
                for (var i = 0; i < spots.length; i++) {
                  final d = center(i) - from;
                  final k = v.distanceSquared == 0
                      ? 0.0
                      : ((v.dx * d.dx + v.dy * d.dy) / v.distanceSquared).clamp(
                          0.0,
                          1.0,
                        );
                  if ((d - v * k).distance < 28) scrub(i);
                }
              }

              void begin(DragStartDetails event) {
                previous = event.localPosition;
                rinseStart = ready ? event.localPosition.dy : null;
              }

              void stroke(DragUpdateDetails event) {
                final here = event.localPosition;
                if (rinseStart != null) {
                  if (here.dy - rinseStart! > box.maxHeight * .35) finish();
                } else {
                  brush(previous ?? here, here);
                }
                previous = here;
              }

              // Child axis recognizers claim the gesture before the scrolling
              // sheet. Track both coordinates to support diagonal scrubbing.
              return GestureDetector(
                key: const ValueKey('bath-dragon'),
                dragStartBehavior: DragStartBehavior.down,
                onVerticalDragStart: begin,
                onVerticalDragUpdate: stroke,
                onHorizontalDragStart: begin,
                onHorizontalDragUpdate: stroke,
                behavior: HitTestBehavior.opaque,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    widget.dragon,
                    for (int i = 0; i < spots.length; i++)
                      Positioned(
                        left: center(i).dx - 23,
                        top: center(i).dy - 23,
                        width: 46,
                        height: 46,
                        child: AnimatedOpacity(
                          opacity: finishing ? 0 : 1,
                          duration: motion(420),
                          child: AnimatedSwitcher(
                            duration: motion(200),
                            child: lather.contains(i)
                                ? const Icon(
                                    Icons.bubble_chart_rounded,
                                    color: _blue,
                                    size: 42,
                                  )
                                : Semantics(
                                    label: tr(
                                      context,
                                      ru: 'Оттереть пятно ${i + 1}',
                                      en: 'Wipe the stain ${i + 1}',
                                      be: 'Адцерці пляму ${i + 1}',
                                      zh: '擦掉污渍 ${i + 1}',
                                    ),
                                    child: IconButton(
                                      key: ValueKey('spot-$i'),
                                      onPressed: () => scrub(i),
                                      padding: EdgeInsets.zero,
                                      icon: const CustomPaint(
                                        size: Size.square(42),
                                        painter: _Stain(),
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    if (finishing)
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: -1, end: 1),
                        duration: motion(580),
                        builder: (_, position, child) => FractionalTranslation(
                          translation: Offset(0, position),
                          child: child,
                        ),
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Color(0x902bcdeb),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
      ready
          ? action(t('Смыть пену', '冲洗'), Icons.shower_outlined)
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.soap_outlined, color: _blue),
                const SizedBox(width: 8),
                Text(
                  t('Намыливаем', '正在打泡'),
                  style: const TextStyle(color: muted),
                ),
              ],
            ),
    );
  }

  (String, IconData, _Bin) waste(_Waste item) => switch (item) {
    _Waste.box => (
      t('Картонная коробка', '纸箱'),
      Icons.inventory_2_outlined,
      _Bin.paper,
    ),
    _Waste.envelope => (
      t('Бумажный конверт', '纸信封'),
      Icons.local_post_office_outlined,
      _Bin.paper,
    ),
    _Waste.wrap => (
      t('Упаковочная плёнка', '塑料薄膜'),
      Icons.reorder_outlined,
      _Bin.plastic,
    ),
    _Waste.bottle => (
      t('ПЭТ-бутылка', '塑料瓶'),
      Icons.local_drink_outlined,
      _Bin.plastic,
    ),
    _Waste.clip => (
      t('Стальная скрепка', '钢制回形针'),
      Icons.attach_file_rounded,
      _Bin.metal,
    ),
    _Waste.can => (
      t('Жестяная банка', '铁罐'),
      Icons.oil_barrel_outlined,
      _Bin.metal,
    ),
  };

  (String, Color) bin(_Bin item) => switch (item) {
    _Bin.paper => (t('Бумага', '纸类'), brass),
    _Bin.plastic => (t('Пластик', '塑料'), _blue),
    _Bin.metal => (t('Металл', '金属'), jade),
  };

  void sort(_Bin into, _Waste item) {
    if (finishing || step == litter.length || litter[step] != item) return;
    setState(() {
      miss = waste(item).$3 != into;
      if (miss) {
        mistakes++;
      } else {
        step++;
      }
    });
    if (step == litter.length) finish();
  }

  Widget recycle() {
    final sorted = step == litter.length;
    final item = sorted ? null : litter[step];
    final card = item == null ? null : waste(item);
    final hint = card == null
        ? t('На складе чисто!', '仓库打扫干净啦！')
        : miss
        ? tr(
            context,
            ru: 'Подойдёт контейнер «${bin(card.$3).$1}».',
            en: 'The ${bin(card.$3).$1} container will be fine.',
            be: 'Падыдзе кантэйнер «${bin(card.$3).$1}».',
            zh: '请放到「${bin(card.$3).$1}」桶里。',
          )
        : t(
            'Перетащите предмет в нужный контейнер или нажмите на него.',
            '把物品拖进回收桶，或点选对应的桶。',
          );
    return layout(
      hint,
      step,
      litter.length,
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 176),
        child: AnimatedSwitcher(
          duration: motion(220),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(.25, 0),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          child: item == null || card == null
              ? const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 72,
                  color: _stageAccent,
                )
              : Draggable<_Waste>(
                  key: ValueKey('waste-${item.name}'),
                  data: item,
                  hitTestBehavior: HitTestBehavior.opaque,
                  feedback: token(card.$2),
                  maxSimultaneousDrags: 1,
                  dragAnchorStrategy: (_, _, _) => const Offset(26, 26),
                  childWhenDragging: const Icon(
                    Icons.arrow_downward_rounded,
                    color: _stageAccent,
                    size: 42,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(card.$2, size: 64, color: _stageAccent),
                        const SizedBox(height: 10),
                        Text(
                          card.$1,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _stageInk,
                            fontWeight: FontWeight.w700,
                            fontSize: 19,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Icon(
                          Icons.south_rounded,
                          size: 22,
                          color: _stageAccent,
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
      Row(
        children: [
          for (final b in _Bin.values) ...[
            if (b != _Bin.paper) const SizedBox(width: 6),
            Expanded(
              child: DragTarget<_Waste>(
                onAcceptWithDetails: (d) => sort(b, d.data),
                builder: (_, candidates, _) => choice(
                  'bin-${b.name}',
                  bin(b).$1,
                  Icon(Icons.recycling_rounded, size: 26, color: bin(b).$2),
                  bin(b).$2,
                  () {
                    if (item != null) sort(b, item);
                  },
                  highlight: candidates.isNotEmpty,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Stain extends CustomPainter {
  const _Stain();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xff6c3f25);
    final dirt = Path()
      ..moveTo(7, 21)
      ..quadraticBezierTo(1, 10, 16, 13)
      ..cubicTo(20, 8, 28, 5, 30, 16)
      ..cubicTo(44, 17, 40, 29, 29, 29)
      ..quadraticBezierTo(11, 40, 7, 21)
      ..close();
    canvas.drawPath(
      dirt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = brass,
    );
    canvas.drawPath(dirt, paint);
    canvas.drawCircle(const Offset(8, 32), 3, paint);
    canvas.drawCircle(const Offset(35, 10), 2, paint);
  }

  @override
  bool shouldRepaint(_Stain oldDelegate) => false;
}
