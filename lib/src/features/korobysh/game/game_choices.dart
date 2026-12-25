import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'catalog.dart';
import 'progress.dart';
import 'warehouse_art.dart';

const freeGameIds = ['match', 'load', 'carrier', 'reweigh', 'shift'];

Goods? gameGoods(String id) => Goods.values
    .where((item) => item.department == Department.games && item.name == id)
    .firstOrNull;

Need gameNeed(String id) => switch (id) {
  'food' => Need.food,
  'order' => Need.order,
  'bath' => Need.bath,
  _ => Need.fun,
};

String warehouseGameTitle(BuildContext context, String id) {
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  return switch (id) {
    'food' => t('Покормить', '喂食'),
    'bath' => t('Помыть', '洗澡'),
    'order' => t('Убрать склад', '打扫仓库'),
    'match' => t('Три в ряд', '三消分拣'),
    'load' => t('Погрузка', '装箱'),
    'carrier' => t('Ну где там груз?', '货到哪儿了？'),
    'reweigh' => t('Куда делись килограммы?', '重量去哪儿了？'),
    'shift' => t('Смена с Коробышем', '和小龙一起值班'),
    _ => goodsTitle(context, gameGoods(id)!),
  };
}

// Start with a familiar board, then rotate after each win and each new day.
// Purchased boards join the same rotation with no extra daily reward.
String recommendedGameId(GameProgress game, {String? except}) {
  final ids = [
    ...freeGameIds,
    for (final item in Goods.of(Department.games).where(game.owns)) item.name,
  ];
  final wins = ids.fold(0, (sum, id) => sum + game.stageFor(id) - 1);
  final index = (game.day - chinaDay(game.demoStartedAt) + wins) % ids.length;
  return ids[index] == except ? ids[(index + 1) % ids.length] : ids[index];
}

Need? nextRequest(GameProgress game, {Need? except}) {
  final due = Need.values.where((n) => n != except && game.due(n));
  if (due.isEmpty) return null;
  // Rotate similar requests, but don't let a full bowl outrank an empty one.
  final lowest = due.map(game.level).reduce((a, b) => a < b ? a : b);
  final today = game.day - chinaDay(game.demoStartedAt);
  int turn(Need n) => (n.index - today) % Need.values.length;
  return due
      .where((n) => game.level(n) <= lowest + 12)
      .reduce((a, b) => turn(a) < turn(b) ? a : b);
}

String skillTitle(BuildContext context, SkillMode mode) => switch (mode) {
  SkillMode.beginner => tr(context, ru: 'Новичок', zh: '新手'),
  SkillMode.experienced => tr(context, ru: 'Опытный', zh: '熟练'),
  SkillMode.master => tr(context, ru: 'Мастер', zh: '大师'),
};

String scoreKey(String id, SkillMode mode) => '${mode.name}.$id';

int medalRank(int accuracy) => accuracy == 100
    ? 3
    : accuracy >= 80
    ? 2
    : 1;

class RecordMedal extends StatelessWidget {
  const RecordMedal(this.accuracy, {super.key});
  final int accuracy;

  @override
  Widget build(BuildContext context) {
    final rank = medalRank(accuracy);
    return Semantics(
      label: tr(
        context,
        ru: ['Бронза', 'Серебро', 'Золото'][rank - 1],
        en: const ['Bronze', 'Silver', 'Gold'][rank - 1],
        be: const ['Бронза', 'Срэбра', 'Золата'][rank - 1],
        zh: ['铜牌', '银牌', '金牌'][rank - 1],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const [
            Color(0xffefad88),
            Color(0xffcbd9e1),
            warehouseGold,
          ][rank - 1],
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: const Padding(
          padding: EdgeInsets.all(3),
          child: Icon(
            Icons.workspace_premium_rounded,
            size: 18,
            color: warehouseInk,
          ),
        ),
      ),
    );
  }
}
