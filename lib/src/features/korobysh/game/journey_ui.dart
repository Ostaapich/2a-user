import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'progress.dart';
import 'journey_parcel.dart';
import 'warehouse_art.dart';
import 'mission_brief.dart';
import 'zones.dart';
import 'carrier_game.dart';
import 'weighing_game.dart';
import 'scene.dart' show panel;
import 'shift_game.dart';

part 'journey_tasks.dart';
part 'journey_route.dart';
part 'journey_order.dart';
part 'journey_compare.dart';
part 'journey_controls.dart';
part 'journey_intake.dart';
part 'journey_art.dart';
part 'journey_floor.dart';
part 'journey_truck.dart';
part 'journey_packing.dart';

String _word(BuildContext c, String ru, String zh) => tr(c, ru: ru, zh: zh);

/// Change the position of the target on each attempt. The same rotation is
/// used on rebuilds, including after an error or a language change.
List<T> _choices<T>(int variant, List<T> values) {
  final n = values.length;
  final lap = variant ~/ n;
  final slot = variant % n;
  // Visit each bin once before starting another lap at a different slot.
  final start = (slot + (n == 2 ? 0 : lap)) % n;
  return [...values.skip(start), ...values.take(start)];
}

String chapterLabel(BuildContext c, int chapter) {
  final (ru, zh) = const [
    ('Первая покупка', '第一次购物'),
    ('Где посылка?', '包裹去哪儿了？'),
    ('На складе', '仓库探险'),
    ('Собираем груз', '合箱打包'),
    ('Большое путешествие', '运输之旅'),
  ][chapter];
  return _word(c, ru, zh);
}

String lessonTitle(BuildContext context, Lesson step) => _title(context, step);

String _title(BuildContext c, Lesson lesson) {
  final (ru, zh) = switch (lesson) {
    Lesson.desk => ('Моя первая посылка', '我的第一个包裹'),
    Lesson.item => ('Заказ без сюрпризов', '核对订单'),
    Lesson.address => ('Адрес склада', '仓库地址'),
    Lesson.seller => ('Продавец на связи', '卖家备货中'),
    Lesson.tracking => ('Найди трек', '找到运单号'),
    Lesson.request => ('Нужны фото?', '要拍照吗？'),
    Lesson.terminal => ('Курьер у ворот', '快递员到门口了'),
    Lesson.receiving => ('Чья коробка?', '谁的包裹？'),
    Lesson.noCode => ('Безымянный груз', '无主件认领'),
    Lesson.photo => ('Коробыш-фотограф', '小龙摄影师'),
    Lesson.defect => ('Найди отличие', '找不同'),
    Lesson.sorting => ('Девять рядов', '九排货架'),
    Lesson.cart => ('Тележка на ходу', '手推车出发'),
    Lesson.storage => ('Найди свою ячейку', '找到自己的货位'),
    Lesson.night => ('Ночная смена', '夜班'),
    Lesson.assembly => ('Собери отправление', '选择合箱商品'),
    Lesson.packing => ('Упакуй меня нежно', '小心轻放'),
    Lesson.density => ('Повелитель плотности', '密度大师'),
    Lesson.dispatch => ('Фура не резиновая', '货车装载挑战'),
    Lesson.road => ('Где едет груз?', '货到哪儿了？'),
    Lesson.weigh => ('Лишние килограммы', '多出来的重量'),
    Lesson.home => ('Посылка дома!', '包裹到家！'),
    Lesson.finish => ('Первая доставка', '首次送达'),
  };
  return _word(c, ru, zh);
}

const lessonPaper = Color(0xffedf6f1);

const _bold = TextStyle(
  fontWeight: FontWeight.w800,
  color: warehouseInk,
  fontSize: 16,
  height: 1.16,
);
const _small = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w500,
  height: 1.3,
  color: Color(0xff385b54),
);

/// Never covers the gate controls or captures taps on the live scene.
class JourneyInvite extends StatelessWidget {
  const JourneyInvite({
    super.key,
    this.compact = false,
    required this.game,
    required this.start,
    required this.changed,
  });
  final GameProgress game;
  final VoidCallback start, changed;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final route = game.journey;
    String t(String ru, String zh) => _word(context, ru, zh);
    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
          color: warehouseInk,
          borderRadius: BorderRadius.circular(16),
          child: Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  key: const ValueKey('journey-start'),
                  onPressed: start,
                  icon: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: warehouseGold,
                  ),
                  label: Text(
                    _title(context, Lesson.desk),
                    style: _bold.copyWith(fontSize: 14, color: Colors.white),
                  ),
                ),
              ),
              IconButton(
                key: const ValueKey('journey-skip'),
                tooltip: t('Пропустить', '跳过'),
                onPressed: () {
                  route.dismissed = true;
                  changed();
                },
                icon: const Icon(
                  Icons.close_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [warehouseInk, Color(0xff186957)],
          ),
          borderRadius: BorderRadius.circular(21),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            children: [
              Row(
                children: [
                  const WarehouseArt.hud(1, width: 56),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _title(context, Lesson.desk),
                          style: _bold.copyWith(
                            color: Colors.white,
                            fontSize: 19,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          t(
                            'Привет! Проведём твою коробку от продавца до дома?',
                            '你好！一起把包裹从卖家送到家吧。',
                          ),
                          style: _small.copyWith(
                            color: const Color(0xffd7f6eb),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('journey-start'),
                      onPressed: start,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        backgroundColor: warehouseGold,
                        foregroundColor: warehouseInk,
                      ),
                      child: Text(t('Поехали!', '出发！'), style: _bold),
                    ),
                  ),
                  TextButton(
                    key: const ValueKey('journey-skip'),
                    onPressed: () {
                      route.dismissed = true;
                      changed();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(44, 44),
                    ),
                    child: Text(t('Пропустить', '跳过')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LessonBoard extends StatefulWidget {
  const LessonBoard({
    super.key,
    required this.step,
    required this.practice,
    this.replayIndex = 0,
    required this.game,
    required this.onPass,
    required this.replay,
    required this.onClose,
    required this.onAlbum,
    required this.saveError,
    this.onParcelOpened,
    this.onReplacementArrived,
    this.onRackHint,
    this.onPracticePassed,
    this.onPhotoTaken,
    this.onSortingRound,
    this.practiceAward,
    this.practiceThanks,
  });
  final String? practiceAward, practiceThanks;
  final VoidCallback? onParcelOpened, onPracticePassed;
  final VoidCallback? onReplacementArrived, onRackHint;
  final ValueChanged<int>? onPhotoTaken, onSortingRound;
  final Lesson step;
  final bool practice, saveError;
  final int replayIndex;
  final GameProgress game;
  final VoidCallback onPass, onClose, onAlbum, replay;
  @override
  State<LessonBoard> createState() => _LessonBoardState();
}

class _LessonBoardState extends State<LessonBoard> {
  late final route = widget.practice
      ? (Journey()
          ..step = widget.step
          ..way = PurchaseWay.values[variation % PurchaseWay.values.length]
          ..missingCode =
              widget.step == Lesson.noCode ||
              (widget.step == Lesson.receiving && variation % 4 == 2)
          ..requested = widget.step != Lesson.home || parcel.practiceRequested)
      : widget.game.journey;
  late final int variation = widget.practice
      ? widget.replayIndex
      : widget.game.journey.variant;
  late final parcel = JourneyParcel.forGame(
    widget.game,
    practiceIndex: widget.practice ? variation : null,
  );
  Lesson get step => widget.step;
  String t(String ru, String zh) => _word(context, ru, zh);
  final scroll = ScrollController(keepScrollOffset: false);
  void resetScroll() {
    if (mounted && scroll.hasClients && scroll.offset != 0) scroll.jumpTo(0);
  }

  final _message = GlobalKey();
  String? error;
  bool passed = false;
  int turn = 0;
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  void feedback(String reason) {
    if (!mounted || passed) return;
    if (widget.game.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() => error = reason);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = _message.currentContext;
      if (current != null) {
        Scrollable.ensureVisible(
          current,
          duration: warehouseMotion(context),
          alignment: .15,
        );
      }
    });
  }

  void pass() {
    if (!mounted || passed) return;
    if (widget.game.hapticsEnabled) HapticFeedback.lightImpact();
    setState(() {
      error = null;
      passed = true;
    });
    if (widget.practice) {
      resetScroll();
      widget.onPracticePassed?.call();
    } else {
      widget.onPass();
    }
  }

  void tick() {
    if (!mounted || passed) return;
    if (widget.game.hapticsEnabled) HapticFeedback.selectionClick();
    resetScroll();
    setState(() {
      turn++;
      error = null;
    });
  }

  Widget choice(
    String key,
    String text,
    VoidCallback tap, {
    IconData? icon,
    bool hot = false,
    bool selected = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: _Keycap(
        id: 'lesson-$key',
        hot: hot,
        selected: selected,
        tap: () {
          if (mounted && (!passed || key == 'return' || key == 'again')) tap();
        },
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 22),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                text,
                style: _bold.copyWith(
                  color: selected && !hot ? Colors.white : warehouseInk,
                ),
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : hot
                  ? Icons.arrow_forward_rounded
                  : Icons.chevron_right_rounded,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget card(String text, {Widget? art}) => _LabelStrip(text: text, art: art);

  @override
  Widget build(BuildContext context) {
    final won = passed && widget.practice;
    final (copy, body) = won
        ? (
            widget.practiceThanks ?? _result(context, step, route),
            [
              _Medal(
                icon: _sign(step),
                text: widget.practiceAward ?? _title(context, step),
              ),
              choice(
                'again',
                t('Ещё раз', '再练一次'),
                widget.replay,
                icon: Icons.replay_rounded,
              ),
              choice(
                'return',
                t('Вернуться на склад', '返回仓库'),
                widget.onClose,
                hot: true,
              ),
            ],
          )
        : task();
    return ColoredBox(
      color: lessonPaper,
      child: CustomPaint(
        painter: const _RoutePaper(),
        child: SingleChildScrollView(
          controller: scroll,
          primary: false,
          padding: MediaQuery.sizeOf(context).height < 700
              ? const EdgeInsets.fromLTRB(9, 8, 9, 10)
              : const EdgeInsets.fromLTRB(12, 12, 12, 16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (copy != null || error != null) ...[
                    MissionBrief(
                      key: _message,
                      roleIndex: step.role.index,
                      title: Text(
                        won
                            ? t('Задание выполнено', '任务完成')
                            : step == Lesson.finish && route.runs > 1
                            ? tr(
                                context,
                                ru: 'Рейс №${route.runs} завершён',
                                en: 'Flight №${route.runs} completed',
                                be: 'Рэйс №${route.runs} скончыўся',
                                zh: '第${route.runs}趟已送达',
                              )
                            : _title(context, step),
                        style: _bold.copyWith(
                          fontSize: MediaQuery.sizeOf(context).height < 700
                              ? 17
                              : 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      message: error ?? copy!,
                      problem: error != null,
                    ),
                    const SizedBox(height: 10),
                  ],
                  if (widget.saveError)
                    Text(
                      t(
                        'Не удалось сохранить шаг. Проверьте свободное место.',
                        '进度未保存，请检查设备存储空间。',
                      ),
                      style: _small,
                    ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: warehouseMotion(context, 260),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, child) => Transform.translate(
                      offset: Offset(0, (1 - v) * 12),
                      child: child,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: body,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
