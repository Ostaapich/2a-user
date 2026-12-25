import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'progress.dart';
import 'warehouse_art.dart';

const _ink = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w800,
  height: 1.2,
  color: warehouseInk,
);
const _hint = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w500,
  height: 1.25,
  color: Color(0xff3c6156),
);
String _text(BuildContext context, String ru, String zh) =>
    tr(context, ru: ru, zh: zh);

const _series = [
  ('Профессии', '职业'),
  ('Китай', '中国'),
  ('Склад', '仓库'),
  ('В пути', '在途'),
  ('Транспорт', '交通'),
  ('Вот это поворот', '意外惊喜'),
  ('Праздник', '庆典'),
  ('Золото', '黄金'),
];

const _roles = [
  ('Закупщик', '采购员'),
  ('Кладовщик', '仓管员'),
  ('Фотограф', '摄影师'),
  ('Упаковщик', '打包员'),
  ('Водитель', '司机'),
  ('Праздничный', '新春'),
  ('Золотой', '金色'),
];
const _roleTasks = [
  ('Выбери нужную пару', '选对鞋子'),
  ('Найди ячейку', '找到货位'),
  ('Сделай два снимка', '拍两张照片'),
  ('Упакуй три груза', '打包三件货'),
  ('Загрузи фуру', '装满货车'),
  ('Получи первую посылку', '收到第一个包裹'),
  (
    'Заверши доставку и освой пропущенные задания на карте',
    '完成配送，在地图上练习未掌握的任务',
  ),
];

/// Returned to the warehouse only after both album routes have closed.
class AlbumTarget {
  const AlbumTarget.story() : gameId = null, practice = null, care = false;
  const AlbumTarget.care() : gameId = null, practice = null, care = true;
  const AlbumTarget.game(this.gameId) : practice = null, care = false;
  const AlbumTarget.drill(this.practice) : gameId = null, care = false;
  final String? gameId;
  final Lesson? practice;
  final bool care;
}

typedef JourneySticker = ({
  bool earned,
  String hint,
  AlbumTarget target,
  int? xpNeeded,
});

/// Permanent local discoveries. Never used as balance or proof of shipment.
List<JourneySticker> journeyStickers(BuildContext context, GameProgress game) {
  final route = game.journey;
  String t(String ru, String zh) => _text(context, ru, zh);
  final stamps = <JourneySticker>[];
  void add(
    bool earned,
    String ru,
    String zh, {
    AlbumTarget target = const AlbumTarget.story(),
    int? xpNeeded,
    String? en,
    String? be,
  }) {
    stamps.add((
      earned: earned,
      hint: tr(context, ru: ru, zh: zh, en: en, be: be),
      target: target,
      xpNeeded: xpNeeded,
    ));
  }

  void xp(int n) => add(
    game.xp >= n,
    'Набери $n XP',
    '积累 $n XP',
    en: 'Earn $n XP',
    be: 'Набяры $n XP',
    target: const AlbumTarget.care(),
    xpNeeded: n,
  );
  void run(int n) => add(
    route.runs >= n,
    'Доставь посылки · $n',
    '完成送货 · $n',
    en: 'Deliver parcels · $n',
    be: 'Дастаў пасылкі · $n',
  );
  void learned(Lesson step, String ru, String zh) =>
      add(route.mastered(step), ru, zh, target: AlbumTarget.drill(step));
  void play(String id, int n, String ru, String zh) => add(
    game.stageFor(id) > n,
    '«$ru» · пройди уровень $n',
    '《$zh》完成第 $n 关',
    en: '“${t(ru, zh)}” · Complete level $n',
    be: '«${t(ru, zh)}» · Прайдзі ўзровень $n',
    target: AlbumTarget.game(id),
  );
  const professions = {
    Profession.buyer: Lesson.item,
    Profession.keeper: Lesson.storage,
    Profession.photographer: Lesson.photo,
    Profession.packer: Lesson.packing,
    Profession.driver: Lesson.dispatch,
  };
  final missed = Lesson.values
      .where((step) => step != Lesson.finish && !route.mastered(step))
      .firstOrNull;
  final gold = route.runs > 0 && missed != null
      ? AlbumTarget.drill(missed)
      : const AlbumTarget.story();
  for (final p in Profession.values) {
    final hint = _roleTasks[p.index];
    final drill = professions[p];
    add(
      route.unlocked(p),
      hint.$1,
      hint.$2,
      target: p == Profession.gold
          ? gold
          : drill == null
          ? const AlbumTarget.story()
          : AlbumTarget.drill(drill),
    );
  }
  for (final i in [1, 2, 3]) {
    play('shift', i, 'Смена с Коробышем', '和小龙一起值班');
  }
  learned(Lesson.desk, 'Выбери способ покупки', '选择购买方式');
  learned(Lesson.address, 'Укажи адрес при самовыкупе', '自购时填写地址');
  learned(Lesson.seller, 'Дождись продавца', '等待卖家发货');
  learned(Lesson.tracking, 'Найди трек', '找到运单号');
  learned(Lesson.request, 'Реши, нужны ли фото', '决定是否拍照');
  for (final i in [10, 30, 60, 120, 200]) {
    xp(i);
  }
  learned(Lesson.receiving, 'Разберись, чья коробка', '核对包裹主人');
  learned(Lesson.noCode, 'Найди посылку без кода', '认领无主件');
  learned(Lesson.sorting, 'Рассортируй посылки', '为包裹分拣');
  learned(Lesson.cart, 'Довези тележку', '推车到终点');
  learned(Lesson.storage, 'Найди ячейку', '找到货位');
  learned(Lesson.night, 'Дождись утра', '等到早上');
  learned(Lesson.assembly, 'Создай сборку', '创建合箱');
  learned(Lesson.packing, 'Подбери защиту', '选择保护包装');
  learned(Lesson.density, 'Разберись с плотностью', '计算密度');
  learned(Lesson.photo, 'Сделай фото', '完成拍照');
  learned(Lesson.road, 'Узнай, где груз', '查询货物位置');
  learned(Lesson.weigh, 'Разберись с перевесом', '核对重量');
  for (final i in [1, 2, 3, 5]) {
    play('carrier', i, 'Ну где там груз?', '货到哪儿了？');
    play('reweigh', i, 'Куда делись килограммы?', '重量去哪儿了？');
  }
  for (final i in [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) {
    play('load', i, 'Погрузка', '装箱');
  }
  learned(Lesson.defect, 'Сверь фото с заказом', '对照订单检查照片');
  for (var i = 1; i <= 9; i++) {
    play('match', i, 'Три в ряд', '三消分拣');
  }
  run(1);
  for (final i in [20, 40, 80, 100, 150, 250, 300, 400, 500]) {
    xp(i);
  }
  for (final i in [2, 3, 4, 5]) {
    run(i);
  }
  for (final i in [600, 700, 800, 900, 1000]) {
    xp(i);
  }
  add(
    route.unlocked(Profession.gold),
    _roleTasks.last.$1,
    _roleTasks.last.$2,
    target: gold,
  );
  assert(stamps.length == 80);
  return stamps;
}

class AlbumLink extends StatelessWidget {
  const AlbumLink({super.key, required this.game, required this.open});
  final GameProgress game;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final count = journeyStickers(context, game).where((e) => e.earned).length;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: const ValueKey('album-link'),
        onTap: open,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10),
        leading: const Icon(
          Icons.auto_awesome_motion_rounded,
          color: warehouseJade,
        ),
        title: Text(_text(context, 'Альбом Коробыша', '小龙收藏册'), style: _ink),
        trailing: Text('$count / 80  ›', style: _ink),
      ),
    );
  }
}

class JourneyAlbum extends StatefulWidget {
  const JourneyAlbum({
    super.key,
    required this.game,
    required this.save,
    this.merch,
  });
  final GameProgress game;
  final VoidCallback save;
  final Widget? merch;
  @override
  State<JourneyAlbum> createState() => _AlbumState();
}

class _AlbumState extends State<JourneyAlbum> {
  static const _albumWidth = BoxConstraints(maxWidth: 630);

  String t(String ru, String zh) => _text(context, ru, zh);
  String pair((String, String) v) => t(v.$1, v.$2);
  Journey get route => widget.game.journey;
  int? selected;
  @override
  Widget build(BuildContext context) {
    final stickers = journeyStickers(context, widget.game);
    final count = stickers.where((e) => e.earned).length;
    final index = selected ?? 0;
    final role = route.outfit;
    return Scaffold(
      backgroundColor: warehousePaper,
      appBar: AppBar(
        backgroundColor: warehousePaper,
        foregroundColor: warehouseInk,
        surfaceTintColor: Colors.transparent,
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            t('Альбом Коробыша', '小龙收藏册'),
            style: _ink.copyWith(fontSize: 20),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: _albumWidth,
            child: ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [warehouseInk, warehouseJade],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          if (role == null)
                            const WarehouseArt.hud(1, width: 60)
                          else
                            DragonRoleArt(role.index, 76),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t('Мои наклейки', '我的贴纸'),
                                  style: _ink.copyWith(color: Colors.white),
                                ),
                                Text(
                                  '$count / 80',
                                  style: _ink.copyWith(
                                    fontSize: 25,
                                    color: warehouseGold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: count / 80,
                        minHeight: 7,
                        color: warehouseGold,
                        backgroundColor: const Color(0xff39786c),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        t(
                          'Наклейки остаются в альбоме. Нажми на любую, чтобы узнать, как её получить.',
                          '贴纸永久保留在本地收藏册。点击查看获取方法。',
                        ),
                        style: _hint.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (i, name) in _series.indexed)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            key: ValueKey('series-$i'),
                            label: Text(
                              pair(name),
                              style: _ink.copyWith(
                                color: index == i ? Colors.white : warehouseInk,
                                fontSize: 14,
                              ),
                            ),
                            showCheckmark: false,
                            backgroundColor: Colors.white,
                            selectedColor: warehouseJade,
                            side: BorderSide.none,
                            selected: i == index,
                            onSelected: (_) => setState(() => selected = i),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (_, box) {
                    final size = (box.maxWidth - 24) / 5;
                    return Wrap(
                      spacing: 6,
                      runSpacing: 8,
                      children: [
                        for (var id = index * 10; id < index * 10 + 10; id++)
                          Semantics(
                            button: true,
                            label: label(id),
                            child: InkResponse(
                              key: ValueKey('sticker-$id'),
                              onTap: () => showSticker(id, stickers[id]),
                              child: SizedBox.square(
                                dimension: size,
                                child: stickers[id].earned
                                    ? _Stamp(id)
                                    : Container(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: warehouseSky,
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 2,
                                          ),
                                        ),
                                        child: Center(
                                          child: FittedBox(
                                            child: Text(
                                              '${id + 1}',
                                              style: _hint,
                                            ),
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),
                Text(
                  t('Образы Коробыша', '小龙装扮'),
                  style: _ink.copyWith(fontSize: 20),
                ),
                const SizedBox(height: 6),
                Text(
                  role == null
                      ? t('Сейчас на нём вещи из магазина.', '当前使用商店装扮。')
                      : tr(
                          context,
                          ru: 'На складе выбран образ «${pair(_roles[role.index])}».',
                          en: 'The warehouse features ${pair(_roles[role.index])}.',
                          be: 'На складзе выбраны вобраз «${pair(_roles[role.index])}».',
                          zh: '仓库形象为「${pair(_roles[role.index])}」。',
                        ),
                  style: _hint,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final p in Profession.values)
                      ActionChip(
                        key: ValueKey('outfit-${p.name}'),
                        avatar: route.unlocked(p)
                            ? null
                            : const Icon(
                                Icons.lock_outline,
                                color: warehouseInk,
                                size: 16,
                              ),
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (route.unlocked(p)) DragonRoleArt(p.index, 42),
                            Flexible(
                              child: Text(
                                pair(_roles[p.index]),
                                style: _ink.copyWith(fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                        backgroundColor: role == p
                            ? warehouseGold
                            : Colors.white,
                        side: BorderSide.none,
                        onPressed: () {
                          if (!route.unlocked(p)) {
                            showSticker(p.index, stickers[p.index]);
                            return;
                          }
                          setState(() => route.outfit = role == p ? null : p);
                          widget.save();
                        },
                      ),
                  ],
                ),
                if (role != null)
                  TextButton(
                    onPressed: () {
                      setState(() => route.outfit = null);
                      widget.save();
                    },
                    child: Text(
                      t('Вернуть одежду из магазина', '恢复商店装扮'),
                      style: _hint,
                    ),
                  ),
                if (widget.merch case final merch?) ...[
                  const SizedBox(height: 16),
                  merch,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  String label(int id) =>
      id < 7 ? pair(_roles[id]) : '${pair(_series[id ~/ 10])} · № ${id + 1}';
  void showSticker(int id, JourneySticker info) async {
    final destination = info.target;
    final action = destination.gameId != null
        ? t('Играть', '开始游戏')
        : destination.practice != null
        ? t('Тренироваться', '去练习')
        : destination.care
        ? t('К заданиям дня', '查看每日任务')
        : route.finished
        ? t('Новая доставка', '开始新配送')
        : route.started
        ? t('Продолжить доставку', '继续配送')
        : t('Начать доставку', '开始配送');
    final target = await showModalBottomSheet<AlbumTarget>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      constraints: _albumWidth,
      backgroundColor: warehousePaper,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('sticker-sheet'),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (info.earned)
                Center(
                  child: SizedBox.square(dimension: 118, child: _Stamp(id)),
                )
              else
                const Icon(
                  Icons.lock_outline_rounded,
                  color: warehouseJade,
                  size: 48,
                ),
              const SizedBox(height: 12),
              Text(
                label(id),
                style: _ink.copyWith(fontSize: 22),
                textAlign: TextAlign.center,
              ),
              Text(
                info.earned
                    ? t('В коллекции', '已收藏')
                    : t('Как получить', '获取方法'),
                style: _hint,
                textAlign: TextAlign.center,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  info.hint,
                  style: _ink,
                  textAlign: TextAlign.center,
                ),
              ),
              if (!info.earned) ...[
                FilledButton(
                  key: const ValueKey('sticker-action'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    backgroundColor: warehouseJade,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(c, destination),
                  child: Text(action),
                ),
                const SizedBox(height: 6),
              ],
              FilledButton(
                key: const ValueKey('sticker-close'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  backgroundColor: warehouseInk,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.pop(c),
                child: Text(t('Закрыть', '关闭')),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || target == null || ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    Navigator.of(context).pop(target);
  }
}

class WonStickers extends StatelessWidget {
  const WonStickers(this.ids, {super.key});
  final List<int> ids;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (final id in ids.take(3))
        SizedBox.square(dimension: 38, child: _Stamp(id)),
      const SizedBox(width: 6),
      Flexible(
        child: Text(
          tr(
            context,
            ru: 'В альбоме +${ids.length}',
            en: 'On the album +${ids.length}',
            be: 'У альбоме +${ids.length}',
            zh: '新增 ${ids.length} 张贴纸',
          ),
          style: _ink.copyWith(fontSize: 15),
        ),
      ),
    ],
  );
}

class _Stamp extends StatelessWidget {
  const _Stamp(this.id);
  final int id;
  static const shades = [
    Color(0xff7ecfb0),
    Color(0xffff9986),
    Color(0xff88cede),
    Color(0xffa2bafb),
    Color(0xffffb97b),
    Color(0xffcebcfd),
    Color(0xfff3aace),
    warehouseGold,
  ];
  static const badges = [
    Icons.shopping_bag,
    Icons.inventory,
    Icons.photo_camera,
    Icons.widgets,
    Icons.local_shipping,
    Icons.celebration,
    Icons.star_rounded,
    Icons.cloud,
    Icons.flash_on,
    Icons.favorite,
  ];
  @override
  Widget build(BuildContext context) {
    final series = id ~/ 10;
    return FittedBox(
      child: SizedBox.square(
        dimension: 84,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              margin: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [const Color(0xfffff6dc), shades[series]],
                ),
              ),
            ),
            if (id < 7)
              DragonRoleArt(id, 65)
            else if (series == 7)
              const DragonRoleArt(6, 65)
            else if (series == 1 || series == 6)
              DragonRoleArt(id % 7, 65)
            else if (id % 10 < 8)
              WarehouseArt.zone((id + series) % 8, width: 64)
            else
              WarehouseArt.hud(id % 10 == 8 ? 1 : 0, width: 60),
            Positioned(
              right: 1,
              bottom: 1,
              child: CircleAvatar(
                radius: 15,
                backgroundColor: warehouseInk,
                child: Icon(badges[id % 10], color: shades[series], size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
