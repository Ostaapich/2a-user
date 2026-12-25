import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'growth_panel.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'catalog.dart';
import 'carrier_avatar.dart';
import 'food.dart';
import 'product_picture.dart';
import 'store.dart';
import 'progress.dart';
import 'game_cover.dart';
import 'game_run.dart';
import 'game_choices.dart';
import 'warehouse_art.dart';
import 'wallet_panel.dart';
import 'scene.dart';

export 'game_choices.dart' show recommendedGameId, warehouseGameTitle;

Future<void> playWarehouseGame(
  BuildContext context, {
  required String id,
  required GameProgress game,
  required Widget dragon,
  required VoidCallback changed,
  required ValueChanged<bool> onPlay,
}) async {
  final need = gameNeed(id);
  if (need == Need.fun && !freeGameIds.contains(id)) {
    final item = gameGoods(id);
    if (item == null || !game.owns(item)) return;
  }
  await showGameRun(
    context,
    GameRun(
      title: warehouseGameTitle(context, id),
      need: need,
      id: id,
      game: game,
      dragon: dragon,
      changed: changed,
    ),
    onPlay,
  );
}

enum PageMode { warehouse, companion, store }

class GamePanel extends StatelessWidget {
  const GamePanel({
    super.key,
    required this.game,
    required this.mode,
    required this.showPortrait,
    required this.changed,
    required this.dragon,
    required this.openGames,
    required this.initialDepartment,
    required this.onPlay,
    required this.onDeparture,
    this.freightAlbum,
    this.onShowWarehouse,
  });
  final GameProgress game;
  final PageMode mode;
  final bool showPortrait;
  final VoidCallback changed, onDeparture;
  final Widget dragon;
  final Widget? freightAlbum;
  final VoidCallback? onShowWarehouse;
  final VoidCallback openGames;
  final Department initialDepartment;
  final ValueChanged<bool> onPlay;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    const icons = [
      Icons.rice_bowl_outlined,
      Icons.sports_esports_outlined,
      Icons.water_drop_outlined,
      Icons.cleaning_services_outlined,
    ];
    final games = Goods.of(Department.games);
    final dessert = game.activeIn(Department.food).firstOrNull;
    final recommended = recommendedGameId(game);
    final request = nextRequest(game);

    Future<void> play(String id) => playWarehouseGame(
      context,
      id: id,
      game: game,
      dragon: dragon,
      changed: changed,
      onPlay: onPlay,
    );

    String progress(String id) {
      final stage = game.stageFor(id);
      final best = game.bestScore(scoreKey(id, game.skillMode));
      return [
        tr(
          context,
          ru: 'Уровень $stage',
          en: 'Level $stage',
          be: 'Узровень $stage',
          zh: '第 $stage 关',
        ),
        if (best != null)
          tr(
            context,
            ru: 'Рекорд $best%',
            en: 'Record $best%',
            be: 'Рэкорд $best%',
            zh: '最佳 $best%',
          ),
      ].join(' · ');
    }

    bool send() {
      if (!game.send()) return false;
      onDeparture();
      return true;
    }

    Future<void> confirm(
      String title,
      String copy,
      String action,
      String item,
      bool Function() run,
    ) async {
      final version = game.walletVersion;
      final yes = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (ctx) => AlertDialog(
          title: Text(title, style: _heading.copyWith(color: ink)),
          content: Text(copy),
          actions: [
            TextButton(
              style: TextButton.styleFrom(foregroundColor: jade),
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(t('Назад', '返回')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(action),
            ),
          ],
        ),
      );
      if (yes != true || !context.mounted) return;
      if (game.usesWallet) {
        final accepted = await purchaseFromWallet(
          context,
          game,
          item,
          version,
          changed,
        );
        if (!context.mounted || !accepted) return;
        if (item == 'dispatch') onDeparture();
        changed();
      } else if (run()) {
        changed();
      }
    }

    Widget line(
      String label,
      String detail,
      IconData icon,
      String action,
      VoidCallback? tap,
      String id, {
      Widget? picture,
      bool featured = false,
    }) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Material(
        color: featured ? const Color(0xffd5f2dd) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: ValueKey(id),
          borderRadius: BorderRadius.circular(14),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    picture ??
                        Icon(icon, color: const Color(0xff1d7968), size: 21),
                    if (game.bestScore(scoreKey(id, game.skillMode))
                        case final best?)
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: RecordMedal(best),
                      ),
                  ],
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Color(0xff153e36),
                        ),
                      ),
                      Text(detail, style: _small),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                if (action == '✓')
                  Icon(
                    Icons.check_circle_rounded,
                    color: warehouseJade,
                    size: 24,
                    semanticLabel: t('Выполнено', '已完成'),
                  )
                else if (action == '›')
                  const Icon(Icons.chevron_right_rounded, color: warehouseJade)
                else
                  Text(
                    action,
                    style: TextStyle(
                      color: tap == null
                          ? const Color(0xff57746c)
                          : const Color(0xff965113),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    final taskReward = game.remainingCoins.clamp(0, GameProgress.dailyReward);
    const month = GameProgress.monthlyLimit;
    const daily = GameProgress.dailyReward;
    const visit = GameProgress.visitReward;
    Widget allowance({required bool compact}) {
      final labels = [
        (t('Сегодня', '今日'), game.earnedToday, game.dayLimit),
        (t('За месяц', '本月'), game.earnedMonth, month),
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (name, earned, total) in labels)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('$name  $earned / $total', style: _small),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: (earned / total).clamp(0, 1),
                    minHeight: 6,
                    color: warehouseJade,
                    backgroundColor: compact ? Colors.white : warehouseSky,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    final balance = game.usesWallet
        ? WalletEntry(game: game, changed: changed)
        : Row(
            children: [
              const Icon(
                Icons.toll_outlined,
                size: 22,
                color: Color(0xffaf632a),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  tr(
                    context,
                    ru: '${game.coins} монет',
                    en: '${game.coins} coins',
                    be: '${game.coins} манет',
                    zh: '${game.coins} 金币',
                  ),
                  style: _heading,
                ),
              ),
            ],
          );
    if (mode == PageMode.store) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          balance,
          allowance(compact: false),
          const SizedBox(height: 8),
          WarehouseStore(
            onShowWarehouse: onShowWarehouse,
            dragon: dragon,
            initialDepartment: initialDepartment,
            game: game,
            changed: changed,
            playGame: (slot) => play(games[slot].name),
            picture: (item) => ProductPicture(item: item),
            operations: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 18),
                Text(t('Работа склада', '仓库运营'), style: _heading),
                line(
                  t('Аренда на 7 дней', '租用七天'),
                  game.daysLeft > 0
                      ? t('Дополнительная секция', '已增加仓储区')
                      : t(
                          'Ещё один стеллаж. Без автопродления.',
                          '增加一个货架，不自动续费。',
                        ),
                  Icons.warehouse_outlined,
                  game.daysLeft > 0
                      ? tr(
                          context,
                          ru: '${game.daysLeft} д.',
                          zh: '${game.daysLeft}天',
                          en: '${game.daysLeft} d',
                          be: '${game.daysLeft} дз.',
                        )
                      : t('100 монет', '100 金币'),
                  (game.visibleCoins ?? 0) >= GameProgress.rent &&
                          game.daysLeft == 0
                      ? () => confirm(
                          t('Аренда секции', '租用仓储区'),
                          t(
                            'Списать 100 монет на 7 дней? Базовый зал остаётся бесплатным.',
                            '花费 100 金币租用七天？基础仓库永久免费。',
                          ),
                          t('Арендовать', '租用'),
                          'rent',
                          game.lease,
                        )
                      : null,
                  'lease',
                ),
                line(
                  t('Перевозчик', '承运人'),
                  game.paid
                      ? t('Машина уже в пути', '车辆已出发')
                      : freightAlbum == null
                      ? t(
                          'Один игровой рейс в день · 10 кг',
                          '每天一趟游戏运输 · 10 公斤',
                        )
                      : t('Один игровой рейс в день', '每天一趟游戏运输'),
                  Icons.local_shipping_outlined,
                  game.paid ? '✓' : t('15 монет', '15 金币'),
                  game.paid || (game.visibleCoins ?? 0) < GameProgress.freight
                      ? null
                      : () => confirm(
                          t('Отправить машину', '派车'),
                          t('Списать 15 монет за игровой рейс?', '花费15金币派车？'),
                          t('Оплатить', '支付'),
                          'dispatch',
                          send,
                        ),
                  'freight',
                ),
              ],
            ),
          ),
        ],
      );
    }
    String activity(Need n) => n == Need.fun ? recommended : n.name;
    String requestLine(Need need) => switch (need) {
      Need.food => t('Пообедаем вместе?', '一起吃饭吧！'),
      Need.fun => t('Давай сыграем!', '来玩一局吧！'),
      Need.bath => t('Искупаемся?', '一起洗泡泡澡吧！'),
      Need.order => t('Поможешь с уборкой?', '帮我打扫一下吧！'),
    };
    String condition(Need need) => switch (need) {
      Need.food => t('Сытость', '饱腹'),
      Need.fun => t('Настроение', '心情'),
      Need.bath => t('Чистота', '清洁'),
      Need.order => t('Порядок', '整洁'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showPortrait && game.usesWallet)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: balance),
        if (showPortrait)
          Container(
            padding: const EdgeInsets.fromLTRB(0, 10, 15, 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xffd5f2dd), Color(0xffe6f4ea)],
              ),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Expanded(flex: 4, child: SizedBox(height: 132, child: dragon)),
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!game.usesWallet)
                        Row(
                          children: [
                            const Icon(
                              Icons.toll_outlined,
                              size: 22,
                              color: Color(0xff9e5012),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                tr(
                                  context,
                                  ru: '${game.coins} монет',
                                  en: '${game.coins} coins',
                                  be: '${game.coins} манет',
                                  zh: '${game.coins} 金币',
                                ),
                                style: _heading,
                              ),
                            ),
                          ],
                        ),
                      allowance(compact: true),
                    ],
                  ),
                ),
              ],
            ),
          )
        else ...[
          balance,
          allowance(compact: false),
        ],
        const SizedBox(height: 10),
        Text(
          game.remainingMonth == 0
              ? t(
                  'Лимит монет за месяц достигнут. Можно продолжать играть и открывать уровни.',
                  '本月金币已达上限，可以继续游戏并解锁新关卡。',
                )
              : taskReward == 0
              ? t(
                  'Лимит монет на сегодня достигнут. Можно продолжать играть и открывать уровни.',
                  '今日金币已达上限，可以继续游戏并解锁新关卡。',
                )
              : !game.serverRewards
              ? tr(
                  context,
                  ru: 'По $daily монет за первое выполнение каждого задания дня.',
                  en: '$daily coins for the first day of each day\'s work.',
                  be: 'Па $daily манет за першае выкананне кожнага задання дня.',
                  zh: '每天首次完成每项任务可获$daily金币。',
                )
              : tr(
                  context,
                  ru: 'За первое выполнение каждого задания дня — до $daily монет. За помощь каждому соседу из подборки — до $visit монет.',
                  en: 'Earn up to $daily coins the first time you complete each daily task and up to $visit coins for helping each featured neighbor.',
                  be: 'За першае выкананне кожнага задання дня - да $daily манет. За дапамогу кожнаму суседу з падборкі - да $visit манеты.',
                  zh: '每天首次完成每项任务最多可获$daily金币。帮助每日名单中的邻居，每人最多获得$visit枚金币。',
                ),
          style: _small,
        ),
        const SizedBox(height: 5),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  request == null
                      ? t('Все задания дня выполнены', '今日任务全部完成')
                      : t('Просьба Коробыша', '小龙的心愿'),
                  style: _heading.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.toll_rounded,
                size: 16,
                color: const Color(0xff965113),
              ),
              const SizedBox(width: 4),
              Text(t('Награда', '奖励'), style: _small),
            ],
          ),
        ),
        for (final n in [
          if (request != null) request,
          ...Need.values.where((n) => n != request),
        ])
          line(
            request == n
                ? requestLine(n)
                : n == Need.fun
                ? t('Поиграть', '玩游戏')
                : warehouseGameTitle(context, n.name),
            [
              if (n == Need.fun) warehouseGameTitle(context, recommended),
              '${condition(n)} ${game.level(n)}%',
            ].join(' · '),
            icons[n.index],
            game.due(n) ? (taskReward == 0 ? '›' : '+$taskReward') : '✓',
            () => play(activity(n)),
            'need-${n.name}',
            featured: request == n,
            picture: n == Need.food && dessert != null
                ? SizedBox.square(
                    dimension: 36,
                    child: FoodPicture(item: FoodId.values[dessert]),
                  )
                : null,
          ),
        const SizedBox(height: 16),
        _SkillSelector(game: game, changed: changed),
        const SizedBox(height: 12),
        GrowthPanel(game: game, freightAlbum: freightAlbum),
        const SizedBox(height: 16),
        Text(t('Игры с Коробышем', '和小龙玩游戏'), style: _heading),
        Text(
          t(
            'Все игры выполняют одно задание «Поиграть». После победы можно продолжить.',
            '所有游戏共享“玩游戏”任务。过关后可继续挑战。',
          ),
          style: _small,
        ),
        for (final id in freeGameIds)
          line(
            warehouseGameTitle(context, id),
            progress(id),
            Icons.sports_esports_outlined,
            '›',
            () => play(id),
            id,
            picture: switch (id) {
              'carrier' => const SizedBox(
                width: 64,
                child: Center(child: CarrierAvatar(patience: 4, size: 48)),
              ),
              'shift' => const WarehouseArt.zone(0, width: 64),
              'reweigh' => const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(9)),
                child: SizedBox(width: 64, child: GameCover(index: 4)),
              ),
              _ => WarehouseArt.zone(id == 'match' ? 1 : 5, width: 64),
            },
          ),
        for (final item in games.where(game.owns))
          line(
            goodsTitle(context, item),
            progress(item.name),
            Icons.sports_esports_outlined,
            '›',
            () => play(item.name),
            item.name,
            picture: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: SizedBox(
                width: 64,
                child: GameCover(index: item.slotIndex),
              ),
            ),
          ),
        if (!games.every(game.owns))
          TextButton.icon(
            key: const ValueKey('more-games'),
            onPressed: openGames,
            icon: const Icon(Icons.add_rounded),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xff146757),
            ),
            label: Text(t('Ещё игры в магазине', '在商店解锁更多游戏')),
          ),
        Material(
          color: Colors.transparent,
          child: SwitchListTile.adaptive(
            key: const ValueKey('haptics'),
            contentPadding: EdgeInsets.zero,
            title: Text(
              t('Тактильный отклик', '触觉反馈'),
              style: _heading.copyWith(fontSize: 16),
            ),
            activeTrackColor: const Color(0xff146757),
            value: game.hapticsEnabled,
            onChanged: (enabled) {
              game.hapticsEnabled = enabled;
              if (enabled) HapticFeedback.selectionClick();
              changed();
            },
          ),
        ),
      ],
    );
  }
}

class _SkillSelector extends StatelessWidget {
  const _SkillSelector({required this.game, required this.changed});
  final GameProgress game;
  final VoidCallback changed;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              t('Сложность игр', '游戏难度'),
              style: _heading.copyWith(fontSize: 16),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: [
                for (final mode in SkillMode.values)
                  ChoiceChip(
                    key: ValueKey('skill-${mode.name}'),
                    selected: mode == game.skillMode,
                    label: Text(skillTitle(context, mode)),
                    showCheckmark: false,
                    labelStyle: _small.copyWith(
                      color: mode == game.skillMode
                          ? Colors.white
                          : warehouseInk,
                      fontWeight: FontWeight.w700,
                    ),
                    backgroundColor: warehousePaper,
                    selectedColor: warehouseJade,
                    side: BorderSide.none,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 6,
                    ),
                    onSelected: (selected) {
                      if (!selected || game.skillMode == mode) return;
                      game.skillMode = mode;
                      changed();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(switch (game.skillMode) {
              SkillMode.beginner => t(
                'Короткие партии. Сложность не влияет на награду.',
                '轻松短局，难度不影响奖励。',
              ),
              SkillMode.experienced => t(
                'Больше грузов и сложнее задачи. Награды те же.',
                '更多货物，更难的任务。奖励相同。',
              ),
              SkillMode.master => tr(
                context,
                ru: 'Самые сложные задания. Награды те же. Игр пройдено на мастере · ${game.masteredCount} / 13',
                en: 'The most difficult tasks. The awards are the same. The games were played by Master ${game.masteredCount} / 13',
                be: 'Самыя складаныя заданні. Узнагароды тыя ж. Гульняў пройдзена на майстры · ${game.masteredCount} / 13',
                zh: '难度最高，奖励相同。大师通关 ${game.masteredCount} / 13',
              ),
            }, style: _small),
          ],
        ),
      ),
    );
  }
}

const _heading = TextStyle(
  fontWeight: FontWeight.w800,
  fontSize: 20,
  color: Color(0xff153e36),
);
const _small = TextStyle(
  fontWeight: FontWeight.w500,
  fontSize: 13,
  color: Color(0xff475f59),
  height: 1.32,
);
