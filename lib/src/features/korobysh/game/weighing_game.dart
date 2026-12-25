import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'journey_parcel.dart';
import 'scene.dart';
import 'warehouse_art.dart';

part 'weighing_art.dart';

/// Investigate a discrepancy at the carrier, then record each package at home.
/// All masses are integer tenths of a kilogram and only exist in this round.
class WeighingGame extends StatelessWidget {
  const WeighingGame({
    super.key,
    required this.stage,
    required this.onWin,
    this.onPrecision,
    this.journey = false,
    this.parcel,
  });
  final JourneyParcel? parcel;
  final bool journey;

  final int stage;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;

  @override
  Widget build(BuildContext context) => _Inspection(
    key: ValueKey(stage),
    stage: stage,
    onWin: onWin,
    onPrecision: onPrecision,
    journey: journey,
    parcel: parcel,
  );
}

enum _Piece { a, b, pallet, snow, stranger }

enum _Note { loaded, zero, stacked, missing, separate, wrong, clear, empty }

class _Inspection extends StatefulWidget {
  const _Inspection({
    super.key,
    required this.stage,
    required this.onWin,
    required this.journey,
    required this.onPrecision,
    required this.parcel,
  });
  final JourneyParcel? parcel;
  final bool journey;
  final int stage;
  final VoidCallback onWin;
  final ValueChanged<int>? onPrecision;

  @override
  State<_Inspection> createState() => _InspectionState();
}

class _InspectionState extends State<_Inspection> {
  bool get single => widget.parcel != null;
  List<_Piece> get parcels =>
      single ? const [_Piece.a] : const [_Piece.a, _Piece.b];
  // Each pass introduces a different cause. Later passes combine causes.
  static const cases = [
    (base: _Piece.pallet, stranger: false, drift: 0),
    (base: null, stranger: false, drift: 8),
    (base: null, stranger: true, drift: 0),
    (base: _Piece.snow, stranger: false, drift: 0),
    (base: _Piece.pallet, stranger: false, drift: 9),
    (base: _Piece.pallet, stranger: true, drift: 0),
    (base: _Piece.snow, stranger: false, drift: 12),
    (base: _Piece.snow, stranger: true, drift: 5),
  ];
  late final run = widget.stage - 1;
  late final job = cases[run % cases.length];
  late final cargo = <_Piece, int>{
    _Piece.a: widget.parcel?.massTenths ?? 86 + (run * 13) % 45,
    if (!single) _Piece.b: 114 - (run * 7) % 33,
    if (job.base == _Piece.pallet) _Piece.pallet: 25,
    if (job.base == _Piece.snow) _Piece.snow: 7,
    if (job.stranger) _Piece.stranger: 18,
  };
  late final tray = cargo.keys.toSet();
  late int drift = job.drift;
  final recorded = <_Piece>{};
  bool home = false, done = false;
  _Note? note;
  int revision = 0, mistakes = 0;

  int sum(Iterable<_Piece> items) => items.fold(0, (v, p) => v + cargo[p]!);
  int get weight => sum(tray) + drift;
  int get packed => sum(parcels);
  int get intake => sum(cargo.keys) + job.drift;
  bool get extras => tray.any((item) => !parcels.contains(item));
  bool get matched => !extras && drift == 0 && tray.containsAll(parcels);
  bool get finished => recorded.length == parcels.length;
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  String kg(int n) {
    final whole = n ~/ 10;
    final part = n % 10;
    final frac = part == 0 ? '' : '${t(",", ".")}$part';
    return tr(
      context,
      ru: '$whole$frac кг',
      zh: '$whole$frac 公斤',
      en: '$whole$frac kg',
      be: '$whole$frac кг',
    );
  }

  String name(_Piece piece) => switch (piece) {
    _Piece.a => widget.parcel?.code ?? t('Коробка A', '包裹 A'),
    _Piece.b => t('Коробка B', '包裹 B'),
    _Piece.pallet => t('Поддон', '托盘'),
    _Piece.snow => t('Снег', '积雪'),
    _Piece.stranger => t('Чужая посылка', '别人的包裹'),
  };

  void act(int expected, void Function() action) {
    if (!mounted || done || expected != revision) return;
    setState(() {
      revision++;
      note = null;
      action();
    });
  }

  void move(_Piece piece, int expected) => act(expected, () {
    if (recorded.contains(piece)) return;
    if (tray.contains(piece)) {
      if (piece == job.base && tray.length > 1) {
        note = _Note.stacked;
        return;
      }
      tray.remove(piece);
    } else if (home && tray.isNotEmpty) {
      note = _Note.separate;
    } else {
      tray.add(piece);
      if (home && single) recorded.add(piece);
    }
  });

  void zero(int expected) => act(expected, () {
    if (tray.isNotEmpty) {
      note = _Note.loaded;
      return;
    }
    drift = 0;
    note = _Note.zero;
  });

  void check(int expected) {
    if (home && finished && !done && expected == revision) {
      done = true;
      // One manifest and one measurement per parcel. Moving cargo or
      // checking how the scales behave never counts as a submission.
      final measurements = 1 + recorded.length;
      widget.onPrecision?.call(measurements * 100 ~/ (measurements + mistakes));
      widget.onWin();
      return;
    }
    act(expected, () {
      if (!home) {
        if (!matched) {
          mistakes++;
          note = tray.containsAll(parcels) ? _Note.wrong : _Note.missing;
          return;
        }
        home = true;
        tray.clear();
      } else if (tray.isEmpty) {
        mistakes++;
        note = _Note.empty;
      } else {
        recorded.add(tray.single);
        tray.clear();
      }
    });
  }

  String hint() {
    if (note != null) {
      return switch (note!) {
        _Note.loaded => t('Стоп! Обнуляй только пустые весы.', '等等！只能在空秤上归零。'),
        _Note.zero => t('Есть ноль! Теперь можно взвешивать.', '已归零！现在可以称重了。'),
        _Note.stacked => t(
          'Тяжеловато! Сначала сними всё сверху.',
          '太重啦！先搬走上面的物品。',
        ),
        _Note.wrong when single => t(
          'Сними коробку и проверь весы.',
          '先拿下包裹，检查秤台。',
        ),
        _Note.wrong => t(
          'Вес не сходится. Сними коробки и осмотри платформу.',
          '重量不符。搬下包裹，检查秤台。',
        ),
        _Note.missing when single && !extras && drift == 0 => t(
          'Верни коробку на весы.',
          '把包裹放回秤上。',
        ),
        _Note.missing =>
          extras || drift > 0
              ? t('Сначала освободи весы и проверь ноль.', '先清空秤台，再检查零点。')
              : t('Для сверки нужны обе коробки на весах.', '把两件包裹一起放上秤再核对。'),
        _Note.separate => t(
          'По одной! Запиши вес первой коробки.',
          '一次一件！先记录第一件的重量。',
        ),
        _Note.empty => t(
          'Положи одну коробку на домашние весы.',
          '取一件包裹放到家里的秤上。',
        ),
        _Note.clear => t(
          'Мимо! Перетащи на другую сторону или нажми на предмет.',
          '没放好！拖到另一侧或直接点物品。',
        ),
      };
    }
    if (home) {
      if (single) {
        return finished
            ? tr(
                context,
                ru: 'Вес совпал · ${kg(packed)}',
                en: 'Weight matched · ${kg(packed)}',
                be: 'Вага супала · ${kg(packed)}',
                zh: '重量一致 · ${kg(packed)}',
              )
            : t('Положи свою коробку на домашние весы.', '把自己的包裹放到家里的秤上。');
      }
      if (finished) {
        final a = kg(cargo[_Piece.a]!);
        final b = kg(cargo[_Piece.b]!);
        return tr(
          context,
          ru: 'Дома $a + $b = ${kg(sum(recorded))}. Всё на месте!',
          en: '$a + $b = ${kg(sum(recorded))}',
          be: 'Дома $a + $b = ${kg(sum(recorded))}. Усё на месцы!',
          zh: '家里复称 $a + $b = ${kg(sum(recorded))}，一件不少！',
        );
      }
      if (tray.isNotEmpty) {
        final label = name(tray.single);
        return tr(
          context,
          ru: '$label на весах. Запиши показание.',
          en: '$label on the balance.',
          be: '$label на вагах. Запішы паказанні.',
          zh: '$label 已上秤。请记录重量。',
        );
      }
      return recorded.isEmpty
          ? t(
              'Дома взвесь A и B по одной. Перетащи первую коробку на весы.',
              '到家啦！把 A 和 B 分开称，先拖一件到秤上。',
            )
          : t('Осталась одна коробка. Её тоже на весы!', '还剩一件，也放上秤吧！');
    }
    if (matched) {
      final joke = job.stranger
          ? t('Попутчик вышел на своей остановке!', '搭便车的包裹到站啦！')
          : job.base == _Piece.pallet
          ? t('Поддон хотел поехать с тобой!', '托盘也想跟你回家！')
          : job.base == _Piece.snow
          ? t('Сугроб в доставку не входит!', '配送可不含雪堆！')
          : t('Весы прибавили себе пару граммов.', '秤偷偷给自己加了点分量。');
      return tr(
        context,
        ru: '$joke Груз снова весит ${kg(packed)}.',
        en: '$joke Cargo back to ${kg(packed)}.',
        be: '$joke Груз зноў важыць ${kg(packed)}.',
        zh: '$joke 货物恢复到 ${kg(packed)}。',
      );
    }
    if (tray.contains(_Piece.stranger)) {
      if (single) return t('Красная коробка чужая. Сними её.', '红色包裹是别人的，请拿走。');
      return t(
        'В накладной только A и B. Чья красная коробка? Сними её.',
        '运单上只有 A 和 B。红色包裹是谁的？把它移走。',
      );
    }
    if (extras || drift > 0) {
      if (tray.any(parcels.contains)) {
        if (single) {
          return tr(
            context,
            ru: 'Лишние ${kg(weight - packed)}. Сними коробку и проверь весы.',
            en: 'Excess: ${kg(weight - packed)}. Remove the box and check the scales.',
            be: 'Залішнія ${kg(weight - packed)}. Знімі скрынку і правер вагі.',
            zh: '多了${kg(weight - packed)}。拿下包裹检查秤台。',
          );
        }
        return tr(
          context,
          ru: 'Лишние ${kg(intake - packed)} у ТК. Сними коробки, чтобы осмотреть весы.',
          en: 'Excess at the carrier: ${kg(intake - packed)}. Remove the boxes to inspect the scales.',
          be: 'Залішнія ${kg(intake - packed)} ў ТК. Знімі скрынкі, каб агледзець вагі.',
          zh: '承运商多称了 ${kg(intake - packed)}。搬下包裹检查秤台。',
        );
      }
      if (tray.contains(_Piece.pallet)) {
        return t('А вот и поддон! Сними его с платформы.', '原来还有托盘！把它从秤上移走。');
      }
      if (tray.contains(_Piece.snow)) {
        return t('На весах целый сугроб! Смахни его вправо.', '秤台上堆了雪！向右扫掉它。');
      }
      return tr(
        context,
        ru: 'На пустых весах ${kg(weight)}. Нажми «Ноль».',
        en: 'On empty scales ${kg(weight)}, press Zero.',
        be: 'На пустых вагах ${kg(weight)}. Націсні «Ноль».',
        zh: '空秤显示 ${kg(weight)}。请按「归零」。',
      );
    }
    if (single) return t('Верни коробку на весы.', '把包裹放回秤上。');
    return t(
      'Теперь верни обе коробки на весы. Сверим со складом.',
      '把两件包裹放回秤上，与仓库记录核对。',
    );
  }

  Widget ticket(String title, String value, {bool active = false}) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        title,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: active ? warehouseGold : muted,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      Text(
        value,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: active ? warehouseGold : ink,
          fontSize: 17,
          fontWeight: FontWeight.w900,
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final version = revision;
    final label = home
        ? finished
              ? t('Груз сверён', '完成核对')
              : tray.isEmpty
              ? t('Записать вес', '记录重量')
              : tr(
                  context,
                  ru: 'Записать ${kg(weight)}',
                  en: 'Write down ${kg(weight)}',
                  be: 'Запісаць ${kg(weight)}',
                  zh: '记录 ${kg(weight)}',
                )
        : matched
        ? t('Перевзвесить дома', '回家复称')
        : t('Сверить со складом', '核对仓库重量');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: ticket(
                widget.parcel?.code ?? t('Склад', '仓库'),
                kg(packed),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: muted, size: 18),
            Expanded(
              child: ticket(
                t('ТК · Москва', '莫斯科承运商'),
                kg(intake),
                active: !home,
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: muted, size: 18),
            Expanded(
              child: ticket(
                t('Дома', '家里'),
                recorded.isEmpty ? '—' : kg(sum(recorded)),
                active: home,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: LayoutBuilder(
            builder: (_, constraints) {
              final width = constraints.maxWidth;
              return SizedBox(
                height: widget.journey
                    ? MediaQuery.sizeOf(context).height < 700
                          ? 180
                          : 204
                    : (width * .73).clamp(212, 278),
                child: LayoutBuilder(
                  builder: (_, board) => scene(board.biggest, version),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Text(
            hint(),
            key: const ValueKey('weigh-hint'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: note != null && note != _Note.zero ? brass : ink,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              height: 1.25,
            ),
          ),
        ),
        if (!finished)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              t('Перетаскивай или нажимай на предметы', '拖动或点按物品即可操作'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 13),
            ),
          ),
        const SizedBox(height: 8),
        if (single && finished)
          TweenAnimationBuilder<double>(
            duration: warehouseMotion(context, 800),
            tween: Tween(begin: 0, end: 1),
            onEnd: () => WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) check(version);
            }),
            builder: (context, progress, child) => Transform.scale(
              scale: .75 + .25 * Curves.easeOutBack.transform(progress),
              child: child,
            ),
            child: const Center(
              child: Icon(Icons.check_circle, size: 42, color: jade),
            ),
          )
        else
          FilledButton.icon(
            key: const ValueKey('weigh-check'),
            onPressed: () => check(version),
            style: FilledButton.styleFrom(
              backgroundColor:
                  matched || (home && (tray.isNotEmpty || finished))
                  ? warehouseGold
                  : warehouseSky,
              foregroundColor: warehouseInk,
              minimumSize: const Size(0, 48),
            ),
            icon: Icon(
              finished
                  ? Icons.check_rounded
                  : matched
                  ? Icons.home_rounded
                  : Icons.fact_check_outlined,
            ),
            label: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
      ],
    );
  }

  Widget scene(Size size, int version) {
    final w = size.width, h = size.height;
    final side = (w * .237).clamp(48.0, (h * .34).clamp(48.0, 86.0));
    final base = tray.contains(job.base);
    final floor = h * (base ? .515 : .633);
    final stack = tray.contains(_Piece.stranger);
    final boxHeight = stack ? side * .77 : side * .94;
    final zeroNeeded = drift > 0 && tray.isEmpty;
    return Stack(
      key: const ValueKey('weigh-scene'),
      children: [
        Positioned.fill(
          child: CustomPaint(painter: _BayArt(home: home)),
        ),
        for (final left in [true, false])
          Positioned(
            left: left ? 0 : w * .6,
            top: 0,
            width: w * (left ? .6 : .4),
            height: h,
            child: target(
              left,
              version,
              key: ValueKey(left ? 'weigh-scale' : 'weigh-rack'),
              builder: (over) => DecoratedBox(
                decoration: BoxDecoration(
                  color: !over ? null : warehouseJade.withValues(alpha: .12),
                  border: !over
                      ? null
                      : Border.all(color: warehouseJade, width: 3),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ),
        if (base)
          item(
            job.base!,
            Rect.fromCenter(
              center: Offset(w * .3, h * .586),
              width: w * .50,
              height: h * .23,
            ),
            version,
          ),
        for (final piece in parcels)
          item(
            piece,
            Rect.fromCenter(
              center: tray.contains(piece)
                  ? Offset(
                      w *
                          (single
                              ? .30
                              : piece == _Piece.a
                              ? .18
                              : .42),
                      floor - boxHeight / 2,
                    )
                  : Offset(
                      w * .800,
                      h * (piece == _Piece.a ? .329 : .714) - side * .44,
                    ),
              width: side,
              height: tray.contains(piece) ? boxHeight : side * .94,
            ),
            version,
          ),
        if (stack)
          item(
            _Piece.stranger,
            Rect.fromCenter(
              center: Offset(w * .30, floor - boxHeight - 24),
              width: side * .83,
              height: 48,
            ),
            version,
          ),
        Positioned(
          left: w * .057,
          top: h * .732,
          width: w * .488,
          height: (h * .222).clamp(44, 64),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Semantics(
                      liveRegion: true,
                      label: tr(
                        context,
                        ru: 'На весах ${kg(weight)}',
                        en: 'On weights ${kg(weight)}',
                        be: 'На вагах ${kg(weight)}',
                        zh: '秤上 ${kg(weight)}',
                      ),
                      child: ExcludeSemantics(
                        child: Text(
                          kg(weight),
                          key: const ValueKey('weigh-reading'),
                          style: const TextStyle(
                            color: jade,
                            fontSize: 23,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: (w * .172).clamp(48, 68),
                height: 48,
                child: TextButton(
                  key: const ValueKey('weigh-zero'),
                  style: TextButton.styleFrom(
                    backgroundColor: zeroNeeded ? warehouseGold : warehouseSky,
                    foregroundColor: warehouseInk,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: home ? null : () => zero(version),
                  child: home
                      ? Icon(
                          finished
                              ? Icons.done_all_rounded
                              : Icons.home_rounded,
                          color: warehouseInk,
                        )
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            t('Ноль', '归零'),
                            style: const TextStyle(fontWeight: FontWeight.w900),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // A parcel may cover a shelf's drop zone. Treat a drop on that parcel
  // exactly like a drop on the uncovered part of the same shelf.
  Widget target(
    bool left,
    int version, {
    Key? key,
    required Widget Function(bool) builder,
  }) {
    return DragTarget<_Piece>(
      key: key,
      onWillAcceptWithDetails: (d) => left != tray.contains(d.data),
      onAcceptWithDetails: (d) {
        if (left != tray.contains(d.data)) move(d.data, version);
      },
      builder: (_, over, _) => builder(over.isNotEmpty),
    );
  }

  Widget item(_Piece piece, Rect rect, int version) {
    final left = tray.contains(piece);
    final sealed = recorded.contains(piece);
    final label = name(piece);
    final symbol = switch (piece) {
      _Piece.a => widget.parcel?.code.substring(2) ?? 'A',
      _Piece.b => 'B',
      _Piece.stranger => 'X',
      _ => '',
    };
    Widget face() => CustomPaint(
      painter: _ItemArt(piece),
      child: symbol.isEmpty
          ? null
          : Align(
              alignment: const Alignment(.26, .31),
              child: Text(
                symbol,
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  height: 1,
                  color: warehouseInk,
                ),
                textScaler: TextScaler.noScaling,
              ),
            ),
    );
    return AnimatedPositioned.fromRect(
      key: ValueKey(piece),
      rect: rect,
      duration: warehouseMotion(context, 220),
      curve: Curves.easeOutCubic,
      child: target(
        left,
        version,
        builder: (_) => Stack(
          fit: StackFit.expand,
          children: [
            if (sealed) ...[
              Opacity(opacity: .6, child: face()),
              const Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: warehouseJade,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 30,
                    color: Colors.white,
                  ),
                ),
              ),
            ] else
              Draggable<_Piece>(
                data: piece,
                maxSimultaneousDrags: 1,
                feedback: Material(
                  type: MaterialType.transparency,
                  child: SizedBox.fromSize(
                    size: rect.size,
                    child: Transform.rotate(angle: -.085, child: face()),
                  ),
                ),
                childWhenDragging: Opacity(opacity: .25, child: face()),
                onDraggableCanceled: (_, _) =>
                    act(version, () => note = _Note.clear),
                child: Semantics(
                  button: true,
                  label: left
                      ? tr(
                          context,
                          ru: 'Снять · $label',
                          en: 'Delete · $label',
                          be: 'Зняць · $label',
                          zh: '拿下 · $label',
                        )
                      : tr(
                          context,
                          ru: 'На весы · $label',
                          en: 'Weights · $label',
                          be: 'На вагі · $label',
                          zh: '放到秤上 · $label',
                        ),
                  child: TextButton(
                    key: ValueKey('weigh-${piece.name}'),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: () => move(piece, version),
                    child: ExcludeSemantics(
                      child: SizedBox.expand(child: face()),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
