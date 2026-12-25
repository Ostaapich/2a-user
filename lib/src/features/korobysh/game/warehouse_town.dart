import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'catalog.dart';
import 'journey_parcel.dart';
import 'progress.dart';
import 'warehouse_art.dart';

const _jobs = [
  ('Спаси посылку без кода', '找回无主包裹', 'Следопыт', '追踪高手', 0),
  ('Проверь заказ по фото', '核对商品照片', 'Зоркий глаз', '火眼金睛', 3),
  ('Загрузи фургон', '装好货车', 'Точная погрузка', '装车高手', 5),
  ('Довези груз', '完成运输', 'Счастливого пути', '一路顺风', 5),
  ('Сверь вес', '核对重量', 'Грамм в грамм', '分毫不差', 0),
  ('Помоги соседу с сортировкой', '帮邻居分拣', 'Добрый сосед', '好邻居', 1),
  ('Собери заказ', '完成合箱', 'Всё на месте', '整整齐齐', 4),
];

const _stages = [
  (1, 'Первый склад', '第一座仓库', 0),
  (3, 'Новые стеллажи', '新货架', 2),
  (5, 'Фотостудия', '摄影棚', 3),
  (10, 'Автоматический конвейер', '自动传送带', 1),
  (15, 'Новый фургон', '新货车', 5),
  (20, 'Большой терминал', '大型货运站', 4),
  (30, 'Международный центр', '国际物流中心', 7),
];

const _title = TextStyle(
  fontSize: 16,
  height: 1.17,
  fontWeight: FontWeight.w800,
  color: warehouseInk,
);
const _note = TextStyle(
  fontSize: 14,
  height: 1.25,
  fontWeight: FontWeight.w600,
  color: warehouseJade,
);
String _t(BuildContext c, String ru, String zh) => tr(c, ru: ru, zh: zh);

String shiftAward(BuildContext context, Lesson step) {
  final job = _jobs[weeklyJobs.indexOf(step)];
  return tr(
    context,
    ru: 'Открытка «${job.$3}»',
    en: 'Card “${_t(context, job.$3, job.$4)}”',
    be: 'Паштоўка «${_t(context, job.$3, job.$4)}»',
    zh: '明信片《${job.$4}》',
  );
}

String shiftLetter(BuildContext context, Lesson step) {
  final (ru, zh) = switch (step) {
    Lesson.noCode => (
      'Нашли владельца по треку. Коробка отправится домой!',
      '按运单号找到了货主，包裹可以回家了！',
    ),
    Lesson.defect => (
      'Сверка готова. Теперь за эту пару я спокоен!',
      '核对完毕，这双鞋我可以放心了！',
    ),
    Lesson.dispatch => (
      'Всё поместилось в одну машину. Можно ехать!',
      '一辆车就装下了，可以出发了！',
    ),
    Lesson.road => (
      'Передал твою сводку. Клиент теперь знает, где груз.',
      '我转达了你的消息，客户现在知道货物在哪了。',
    ),
    Lesson.weigh => ('Спасибо за точный замер. Вес сошёлся!', '谢谢你认真复称，重量对上了！'),
    Lesson.sorting => (
      'Сосед уже забрал все три коробки. Мы успели!',
      '邻居已经取走了三个包裹，赶上了！',
    ),
    Lesson.assembly => (
      'Заказ собран. Передаю коробку упаковщикам!',
      '货选好了，我把箱子交给打包员！',
    ),
    _ => throw ArgumentError.value(step),
  };
  return tr(
    context,
    ru: 'Чэнь · $ru',
    zh: '陈师傅 · $zh',
    en: 'Chen · ${_t(context, ru, zh)}',
    be: 'Чэнь · ${_t(context, ru, zh)}',
  );
}

class WelcomeBack extends StatelessWidget {
  const WelcomeBack({
    super.key,
    required this.game,
    required this.arrival,
    required this.days,
    required this.onClose,
  });
  final GameProgress game;
  final bool arrival;
  final int days;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) {
    final favourite = game.favouriteDessert;
    final message = arrival
        ? _t(context, 'Ура! На склад пришла твоя посылка!', '太棒了！你的包裹已到仓！')
        : days > 1
        ? _t(context, 'Я соскучился!', '好久不见！见到你真好。')
        : _t(context, 'Рад тебя видеть!', '很高兴见到你！');
    return Row(
      children: [
        const DragonRoleArt(1, 50),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            favourite == null || arrival
                ? message
                : '$message ${tr(context, ru: 'Мой любимый десерт — ${goodsTitle(context, favourite).toLowerCase()}.', en: 'My favorite dessert is ${goodsTitle(context, favourite).toLowerCase()}.', be: 'Мой любімы дэсерт — ${goodsTitle(context, favourite).toLowerCase()}.', zh: '我最爱吃${goodsTitle(context, favourite)}。')}',
            style: _title,
          ),
        ),
        IconButton(
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded, color: warehouseInk),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
        ),
      ],
    );
  }
}

class WarehouseTown extends StatelessWidget {
  const WarehouseTown({super.key, required this.game, required this.start});
  final GameProgress game;
  final VoidCallback start;
  @override
  Widget build(BuildContext context) {
    final job = _jobs[weeklyJobs.indexOf(game.todayJob)];
    final done = game.jobComplete;
    final next = _stages.where((s) => s.$1 > game.levelNumber).firstOrNull;
    String t(String ru, String zh) => _t(context, ru, zh);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Material(
        color: const Color(0xfffff0d3),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              key: const ValueKey('shift-today'),
              onTap: done ? () => showWarehouseJournal(context, game) : start,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    WarehouseArt.zone(job.$5, width: 58),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            done
                                ? t('Смена завершена', '今日已完成')
                                : t('Смена дня · 1–3 мин', '今日值班 · 1–3 分钟'),
                            style: _note,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            done
                                ? shiftAward(context, game.todayJob)
                                : t(job.$1, job.$2),
                            style: _title,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      done
                          ? Icons.mark_email_read_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 30,
                      color: warehouseJade,
                    ),
                  ],
                ),
              ),
            ),
            Material(
              color: const Color(0xffddefe6),
              child: InkWell(
                key: const ValueKey('town-journal'),
                onTap: () => showWarehouseJournal(context, game),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_stories_rounded,
                        color: warehouseJade,
                        size: 21,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          next == null
                              ? t('Международный центр', '国际物流中心')
                              : tr(
                                  context,
                                  ru: 'Дневник · Ур. ${next.$1} · ${next.$2}',
                                  en: 'Diary · Lv. ${next.$1} · ${t(next.$2, next.$3)}',
                                  be: 'Дзённік · Узр. ${next.$1} · ${t(next.$2, next.$3)}',
                                  zh: '日记 · ${next.$1} 级 · ${next.$3}',
                                ),
                          style: _note,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: warehouseJade,
                      ),
                    ],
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

Future<void> showWarehouseJournal(BuildContext context, GameProgress game) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xfff6fbf7),
      builder: (context) =>
          FractionallySizedBox(heightFactor: .85, child: _Journal(game: game)),
    );

class _Journal extends StatelessWidget {
  const _Journal({required this.game});
  final GameProgress game;
  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => _t(context, ru, zh);
    final count = weeklyJobs.where((j) => game.lastCard(j) != null).length;
    const week = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    const cn = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    t('Дневник склада', '仓库日记'),
                    style: _title.copyWith(fontSize: 21),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: warehouseInk),
                  tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Открытки · $count/7',
                    en: 'Cards · $count/7',
                    be: 'Паштоўкі · $count/7',
                    zh: '明信片 · $count/7',
                  ),
                  style: _title,
                ),
                const SizedBox(height: 4),
                Text(
                  t(
                    'Смены повторяются каждую неделю. Можно пропускать дни, открытки останутся.',
                    '任务每周重复，错过一天也不会失去明信片。',
                  ),
                  style: _note,
                ),
                for (final (i, step) in weeklyJobs.indexed)
                  _row(
                    _jobs[i].$5,
                    t(week[i], cn[i]),
                    game.lastCard(step) != null
                        ? shiftAward(context, step)
                        : t(_jobs[i].$1, _jobs[i].$2),
                    game.lastCard(step) != null,
                    letter: game.lastCard(step) == null
                        ? null
                        : shiftLetter(context, step),
                  ),
                const SizedBox(height: 20),
                Text(
                  tr(
                    context,
                    ru: 'Мой склад · Ур. ${game.levelNumber}',
                    zh: '我的仓库 · ${game.levelNumber} 级',
                    en: 'My warehouse · Lv. ${game.levelNumber}',
                    be: 'Мой склад · Узр. ${game.levelNumber}',
                  ),
                  style: _title,
                ),
                for (final (level, ru, zh, icon) in _stages)
                  _row(
                    icon,
                    '$level',
                    t(ru, zh),
                    game.levelNumber >= level,
                    letter: switch (StorageRack.atLevel(level)) {
                      final rack when rack.level == level => tr(
                        context,
                        ru: 'Хранение · ${rack.count} ячеек',
                        en: 'Storage · ${rack.count} cells',
                        be: 'Захоўванне · ${rack.count} ячэйкі',
                        zh: '存放区 · ${rack.count} 个货位',
                      ),
                      _ => null,
                    },
                  ),
                const SizedBox(height: 20),
                Text(
                  tr(
                    context,
                    ru: 'Игр пройдено на «Мастере» · ${game.masteredCount}/13',
                    en: 'Played at Master · ${game.masteredCount}/13',
                    be: 'Пройдзена гульняў на ўзроўні «Майстар» · ${game.masteredCount}/13',
                    zh: '大师通关 · ${game.masteredCount}/13',
                  ),
                  style: _title,
                ),
                const SizedBox(height: 4),
                Text(
                  t(
                    'За победы в разных играх у ворот появляются звёзды и кубок. Для всей коллекции хватит бесплатных игр.',
                    '在大师难度赢得不同游戏，大门就会出现星星和奖杯。只玩免费游戏就能集齐。',
                  ),
                  style: _note,
                ),
                for (final (n, ru, zh) in const [
                  (1, 'Бронзовая звезда', '铜星'),
                  (3, 'Серебряная звезда', '银星'),
                  (5, 'Золотая звезда', '金星'),
                  (8, 'Кубок мастера', '大师奖杯'),
                ])
                  _row(
                    0,
                    '$n',
                    t(ru, zh),
                    game.masteredCount >= n,
                    trophy: n == 8
                        ? Icons.emoji_events_rounded
                        : Icons.star_rounded,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    int zone,
    String tag,
    String text,
    bool owned, {
    String? letter,
    IconData? trophy,
  }) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: owned ? const Color(0xffffefd1) : const Color(0xffe7efea),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
        child: Row(
          children: [
            if (owned && trophy != null)
              SizedBox(width: 48, child: Icon(trophy, color: warehouseJade))
            else if (owned)
              WarehouseArt.zone(zone, width: 48)
            else
              const SizedBox(
                width: 48,
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: warehouseJade,
                  size: 20,
                ),
              ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$tag · $text', style: owned ? _title : _note),
                  if (letter != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(letter, style: _note),
                    ),
                ],
              ),
            ),
            if (owned)
              const Icon(
                Icons.check_circle_rounded,
                size: 18,
                color: warehouseJade,
              ),
          ],
        ),
      ),
    ),
  );
}
