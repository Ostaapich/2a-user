import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/freight_album.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_progress.dart';
import 'progress.dart';

const _green = Color(0xff153e36);
const _jade = Color(0xff16735f);
const _copper = Color(0xff965113);
const _title = TextStyle(
  color: _green,
  fontSize: 15,
  fontWeight: FontWeight.w800,
);
const _detail = TextStyle(color: Color(0xff475f59), fontSize: 13, height: 1.3);

// Thirteen sample tracks, two still in transit, two photo requests.
FreightProgress demoFreight(int trips) => FreightProgress(
  shippedGrams: trips * 10000,
  shipments: trips,
  tracks: 13,
  received: 11,
  photos: 2,
);

Future<void> showGameAchievements(
  BuildContext context,
  GameProgress game,
  Widget? freightAlbum,
) => showDialog<void>(
  context: context,
  useRootNavigator: false,
  builder: (_) => _Achievements(
    earned: game.milestones,
    freightAlbum:
        freightAlbum ?? FreightAlbum(progress: demoFreight(game.demoTrips)),
  ),
);

class GrowthPanel extends StatelessWidget {
  const GrowthPanel({super.key, required this.game, this.freightAlbum});
  final GameProgress game;
  final Widget? freightAlbum;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final level = game.levelNumber;
    final left = game.experienceToNext;
    final earned = game.milestones;
    final count = '${earned.length} / ${Milestone.values.length}';
    final heading = tr(
      context,
      ru: 'Уровень $level',
      en: 'Level $level',
      be: 'Узровень $level',
      zh: '第 $level 级',
    );
    final xp = t('${game.xp} XP', '${game.xp} 经验');
    final next = tr(
      context,
      ru: 'До уровня ${level + 1} ещё $left XP',
      en: 'Up to ${level + 1} additional $left XP',
      be: 'Да ўзроўню ${level + 1} яшчэ $left XP',
      zh: '距 ${level + 1} 级还差 $left 经验',
    );
    final achievements = t('Достижения', '成就');
    final freight = freightAlbum == null ? demoFreight(game.demoTrips) : null;
    final cargoCount = freight == null
        ? t('Достижения за грузы', '货运成就')
        : tr(
            context,
            ru: 'Достижения за грузы · ${freight.earned} / ${FreightProgress.total}',
            en: 'Achievements for goods · ${freight.earned} / ${FreightProgress.total}',
            be: 'Дасягненні за грузы · ${freight.earned} / ${FreightProgress.total}',
            zh: '货运成就 · ${freight.earned} / ${FreightProgress.total}',
          );
    final corners = BorderRadius.circular(14);
    return Material(
      color: Colors.white,
      borderRadius: corners,
      child: InkWell(
        key: const ValueKey('growth'),
        borderRadius: corners,
        onTap: () => showGameAchievements(context, game, freightAlbum),
        child: Semantics(
          label: '$heading. $xp. $next. $achievements $count. $cargoCount',
          excludeSemantics: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(heading, style: _title),
                          Text(
                            xp,
                            style: _detail.copyWith(
                              color: _jade,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xffffefd4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.emoji_events_rounded,
                              size: 17,
                              color: _copper,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              count,
                              style: _detail.copyWith(
                                color: _copper,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: _jade,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                LinearProgressIndicator(
                  value: game.levelProgress,
                  minHeight: 6,
                  color: _jade,
                  backgroundColor: const Color(0xffdceee7),
                  borderRadius: BorderRadius.circular(6),
                ),
                const SizedBox(height: 5),
                Text(next, style: _detail),
                const SizedBox(height: 7),
                Text(
                  cargoCount,
                  style: _detail.copyWith(
                    color: _jade,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Achievements extends StatefulWidget {
  const _Achievements({required this.earned, required this.freightAlbum});
  final Set<Milestone> earned;
  final Widget freightAlbum;
  @override
  State<_Achievements> createState() => _AchievementsState();
}

class _AchievementsState extends State<_Achievements> {
  bool cargo = false;

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      backgroundColor: const Color(0xfff6faf8),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      t('Достижения', '成就'),
                      style: _title.copyWith(fontSize: 20),
                    ),
                  ),
                  IconButton(
                    tooltip: t('Закрыть', '关闭'),
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded, color: _green),
                  ),
                ],
              ),
              Row(
                children: [
                  for (final freight in [false, true])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Semantics(
                          selected: cargo == freight,
                          child: TextButton(
                            key: ValueKey(
                              freight ? 'cargo-goals' : 'pet-goals',
                            ),
                            onPressed: () => setState(() => cargo = freight),
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 44),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              backgroundColor: cargo == freight
                                  ? _green
                                  : const Color(0xffe3eee9),
                              foregroundColor: cargo == freight
                                  ? Colors.white
                                  : _green,
                            ),
                            child: Text(
                              freight ? t('Грузы', '货运') : t('Коробыш', '小龙'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  key: ValueKey(cargo),
                  child: cargo
                      ? widget.freightAlbum
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                t(
                                  'За первое выполнение каждого задания в день вы получаете 10 XP. Каждые 100 XP дают новый уровень.',
                                  '每天首次完成每项任务可获得 10 点经验。每积累 100 点经验升一级。',
                                ),
                                style: _detail,
                              ),
                            ),
                            for (final goal in Milestone.values)
                              _row(context, goal),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, Milestone goal) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final (icon, title, detail) = switch (goal) {
      Milestone.firstCare => (
        Icons.favorite_outline_rounded,
        t('Первая забота', '初次照料'),
        t('Выполните любое задание дня.', '完成任意一项每日任务。'),
      ),
      Milestone.fullDay => (
        Icons.wb_sunny_outlined,
        t('Полная смена', '圆满一天'),
        t('Выполните все четыре задания за день.', '在同一天完成全部四项任务。'),
      ),
      Milestone.firstPurchase => (
        Icons.shopping_bag_outlined,
        t('Первая покупка', '首次购物'),
        t('Купите любой товар в магазине.', '在商店购买任意商品。'),
      ),
      Milestone.helper => (
        Icons.volunteer_activism_outlined,
        t('Хороший сосед', '好邻居'),
        t('Помогите на складе в гостях.', '到访好友的仓库并帮忙。'),
      ),
      Milestone.outfitter => (
        Icons.checkroom_rounded,
        t('Стилист', '造型师'),
        t(
          'Наденьте на Коробыша три вещи разного вида одновременно.',
          '让小龙同时穿戴三种不同的服饰。',
        ),
      ),
      Milestone.operator => (
        Icons.precision_manufacturing_outlined,
        t('Механик', '机械师'),
        t('Купите первое оборудование для склада.', '购买第一件仓库设备。'),
      ),
    };
    final done = widget.earned.contains(goal);
    final status = done ? t('Получено', '已获得') : t('Пока закрыто', '未解锁');
    return Semantics(
      label: '$title. $status. $detail',
      excludeSemantics: true,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: done ? const Color(0xffdef3e7) : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: done ? _jade : const Color(0xff647a73)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _title),
                  const SizedBox(height: 3),
                  Text(detail, style: _detail),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              done ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
              color: done ? _jade : const Color(0xff647a73),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
