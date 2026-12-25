import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'care_games.dart';
import 'carrier_game.dart';
import 'extra_games.dart';
import 'food.dart';
import 'freight_games.dart';
import 'game_choices.dart';
import 'journey_album.dart';
import 'progress.dart';
import 'puzzle_games.dart';
import 'route_game.dart';
import 'scene.dart';
import 'shift_game.dart';
import 'warehouse_art.dart';
import 'weighing_game.dart';

Future<void> showGameRun(
  BuildContext context,
  GameRun run,
  ValueChanged<bool> onPlay,
) async {
  onPlay(true);
  try {
    await showDialog<void>(
      context: context,
      useRootNavigator: false,
      barrierDismissible: false,
      builder: (_) => run,
    );
  } finally {
    // The panel can be replaced while the warehouse still owns the pause.
    onPlay(false);
  }
}

/// One dialog per play session. The individual games know nothing about
/// rewards. Their final moves signal a win only after the animation ends.
class GameRun extends StatefulWidget {
  const GameRun({
    super.key,
    required this.title,
    required this.need,
    required this.id,
    required this.game,
    required this.dragon,
    required this.changed,
    this.photoFirst = false,
  });

  final String title, id;
  final bool photoFirst;
  final Need need;
  final GameProgress game;
  final Widget dragon;
  final VoidCallback changed;

  @override
  State<GameRun> createState() => _GameRunState();
}

class _GameRunState extends State<GameRun> {
  GameProgress get game => widget.game;
  late String id = widget.id;
  late Need need = widget.need;
  late int stage = game.stageFor(id);
  int sum = 0;
  int? accuracy;
  bool newRecord = false;
  List<int> gained = const [];

  // Change the board, not the saved stage or the economic reward.
  int get challenge {
    if (id == 'reweigh') {
      return 1 + (stage - 1) % 4 + 2 * game.skillMode.index;
    }
    if (id == 'pairs') return 1 + game.skillMode.index;
    if (id == 'route' || id == 'carrier' || id == 'shift') return stage;
    return switch (game.skillMode) {
      SkillMode.beginner => stage.clamp(1, 3),
      SkillMode.experienced => (stage + 1).clamp(2, 5),
      SkillMode.master => stage + 3,
    };
  }

  bool cleared = false;
  int coins = 0, xp = 0, batch = 1;

  int get batches => switch (id) {
    'food' ||
    'crane' ||
    'route' => (2 + (stage - 1) ~/ 2 + game.skillMode.index).clamp(2, 4),
    'shift' when game.skillMode == SkillMode.master => 2,
    _ => 1,
  };
  String get batchLabel => switch (id) {
    'shift' => tr(
      context,
      ru: 'Смена $batch / $batches',
      en: 'Replacement $batch / $batches',
      be: 'Змена $batch / $batches',
      zh: '轮班 $batch / $batches',
    ),
    'food' => tr(
      context,
      ru: 'Подача $batch / $batches',
      en: 'Delivery $batch / $batches',
      be: 'Падача $batch / $batches',
      zh: '第 $batch / $batches 盘',
    ),
    'route' => tr(
      context,
      ru: 'Рейс $batch / $batches',
      en: 'Flight $batch / $batches',
      be: 'Рэйс $batch / $batches',
      zh: '配送 $batch / $batches',
    ),
    'crane' => tr(
      context,
      ru: 'Штабель $batch / $batches',
      en: 'HQ $batch / $batches',
      be: 'Штабэль $batch / $batches',
      zh: '货垛 $batch / $batches',
    ),
    _ => '',
  };
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  void win(String boardId, int played, int part, int? precision) {
    if (!mounted ||
        cleared ||
        boardId != id ||
        played != stage ||
        part != batch ||
        ModalRoute.isCurrentOf(context) != true) {
      return;
    }
    sum += precision ?? 0;
    if (batch < batches) {
      if (game.hapticsEnabled) HapticFeedback.selectionClick();
      setState(() => batch++);
      return;
    }
    final before = game.xp;
    final stickers = journeyStickers(context, game);
    setState(() {
      cleared = true;
      coins = game.complete(need);
      xp = game.xp - before;
      game.advanceStage(id);
      if (game.skillMode == SkillMode.master) game.markMastered(id);
      if (precision != null) {
        accuracy = sum ~/ batch;
        newRecord = game.recordScore(scoreKey(id, game.skillMode), accuracy!);
      }
      final after = journeyStickers(context, game);
      gained = [
        for (final (index, stamp) in after.indexed)
          if (stamp.earned && !stickers[index].earned) index,
      ];
    });
    if (game.hapticsEnabled) HapticFeedback.lightImpact();
    widget.changed();
  }

  Widget board(int level, int part) {
    final boardId = id;
    int? precision;
    void report(int value) => precision = value;
    void finish() => win(boardId, level, part, precision);
    final choice = game.activeIn(Department.food).firstOrNull;
    return switch (id) {
      'carrier' => CarrierGame(
        stage: challenge,
        onWin: finish,
        onPrecision: report,
        haptics: game.hapticsEnabled,
        patience: 4 - game.skillMode.index,
      ),
      'reweigh' => WeighingGame(
        stage: challenge,
        onWin: finish,
        onPrecision: report,
      ),
      'shift' => ShiftGame(
        stage: challenge,
        onPrecision: report,
        photoFirst:
            ((game.skillMode == SkillMode.experienced || part > 1) !=
            widget.photoFirst),
        onWin: finish,
      ),
      'route' => RouteGame(
        stage: challenge,
        leg: part,
        onWin: finish,
        onPrecision: report,
      ),
      'pairs' || 'dispatcher' => ExtraGame(
        dispatcher: id == 'dispatcher',
        stage: challenge,
        onWin: finish,
        onPrecision: report,
      ),
      'crane' || 'scaleGame' => FreightGame(
        crane: id == 'crane',
        stage: challenge,
        orderVariant: level,
        onWin: finish,
        onPrecision: report,
      ),
      'match' || 'load' => PuzzleGame(
        loadingBay: id == 'load',
        stage: challenge,
        onWin: finish,
        onPrecision: report,
      ),
      _ => CareGame(
        task: switch (need) {
          Need.food => CareTask.feed,
          Need.bath => CareTask.wash,
          Need.order => CareTask.clean,
          Need.fun => throw StateError('Unknown game'),
        },
        stage: challenge,
        dragon: widget.dragon,
        food: choice == null ? null : FoodId.values[choice],
        premiumFood: game.uses(Goods.mango),
        onWin: finish,
        onPrecision: report,
      ),
    };
  }

  Widget result() => ValueListenableBuilder<int>(
    valueListenable: game.earningsRevision,
    builder: (_, _, _) => summary(),
  );

  void nextGame(String nextId) {
    if (!cleared) return;
    setState(() {
      id = nextId;
      need = gameNeed(id);
      stage = game.stageFor(id);
      batch = 1;
      sum = 0;
      accuracy = null;
      newRecord = false;
      gained = const [];
      cleared = false;
    });
  }

  String? nextGoal() {
    final missing = journeyStickers(
      context,
      game,
    ).where((item) => !item.earned);
    final board = missing.where((item) => item.target.gameId == id).firstOrNull;
    if (board != null) {
      return tr(
        context,
        ru: 'Следующая наклейка · ${board.hint}',
        en: 'Next sticker · ${board.hint}',
        be: 'Наступная налепка · ${board.hint}',
        zh: '下一张贴纸 · ${board.hint}',
      );
    }
    if (gameGoods(id) != null && accuracy != null) {
      final best = game.bestScore(scoreKey(id, game.skillMode)) ?? 0;
      if (best < 80) return t('Серебро за точность от 80%', '准确率达到 80% 可获银牌');
      if (best < 100) return t('Золото за раунд без ошибок', '零失误可获金牌');
      for (final mode in SkillMode.values.skip(game.skillMode.index + 1)) {
        if (game.bestScore(scoreKey(id, mode)) == 100) continue;
        final label = skillTitle(context, mode);
        return tr(
          context,
          ru: 'Следующая цель · золото на сложности «$label»',
          en: 'Next target · gold on complexity "$label"',
          be: 'Наступная мэта · золата на складанасці «$label»',
          zh: '下一个目标 · 挑战「$label」金牌',
        );
      }
    }
    final points = missing.map((s) => s.xpNeeded).whereType<int>();
    if (points.isEmpty) return null;
    final rest = points.reduce((a, b) => a < b ? a : b) - game.xp;
    return tr(
      context,
      ru: 'До следующей наклейки за опыт · $rest XP',
      en: 'Until the next sticker for the experience · $rest XP',
      be: 'Да наступнай налепкі за вопыт · $rest XP',
      zh: '距离下一张经验贴纸还差 $rest XP',
    );
  }

  Widget summary() {
    final title = switch (need) {
      Need.food => t('Коробыш сыт!', '小龙吃饱啦！'),
      Need.fun => t('Коробыш в восторге!', '小龙玩得真开心！'),
      Need.bath => t('Чисто до блеска!', '洗得亮晶晶！'),
      Need.order => t('Склад в порядке!', '仓库整整齐齐！'),
    };
    final next = game.stageFor(id);
    final goal = nextGoal();
    final request = nextRequest(game, except: need);
    final suggestion = request == null || request == Need.fun
        ? recommendedGameId(game, except: id)
        : request.name;
    final alternative = warehouseGameTitle(context, suggestion);
    final care = need != Need.fun;
    final pending = game.pendingTasks.contains(need);
    final reward = [
      if (coins > 0)
        tr(
          context,
          ru: '+$coins монет',
          en: '+$coins coins',
          be: '+$coins манет',
          zh: '+$coins 金币',
        ),
      if (game.serverRewards && !pending)
        if (game.visibleCoins case final balance?)
          tr(
            context,
            ru: 'На счету $balance',
            en: 'In the invoice $balance',
            be: 'На рахунку $balance',
            zh: '余额 $balance 金币',
          )
        else
          t('Уточните баланс в магазине', '请前往商店核对余额'),
      if (xp > 0)
        tr(
          context,
          ru: '+$xp опыта',
          en: '+$xp experiences',
          be: '+$xp вопыту',
          zh: '+$xp 经验',
        ),
    ];
    final note = game.serverRewards && game.due(need)
        ? t(
            'Начался новый день. Повторите задание, чтобы получить награду.',
            '新的一天开始了，请再次完成任务领取奖励。',
          )
        : game.remainingMonth == 0
        ? t(
            'Лимит монет за месяц достигнут. Уровни по-прежнему сохраняются.',
            '本月金币已达上限，关卡进度仍会保存。',
          )
        : game.remainingCoins == 0
        ? t(
            'Лимит монет на сегодня достигнут. Уровни по-прежнему сохраняются.',
            '今日金币已达上限，关卡进度仍会保存。',
          )
        : pending
        ? t(
            'Монеты появятся после подтверждения. Можно играть дальше.',
            '金币将在确认后到账。可以继续游戏。',
          )
        : request != null
        ? tr(
            context,
            ru: 'Остались задания дня · ${Need.values.where(game.due).length}',
            en: 'The remaining tasks of the day · ${Need.values.where(game.due).length}',
            be: 'Засталіся заданні дня · ${Need.values.where(game.due).length}',
            zh: '今日剩余任务 · ${Need.values.where(game.due).length}',
          )
        : t('На сегодня все четыре задания готовы!', '今天的四项任务全部完成！');
    return Column(
      key: const ValueKey('round-result'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: CustomPaint(
            painter: const StageLight(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
              child: Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: .65, end: 1),
                    duration: warehouseMotion(context, 460),
                    curve: Curves.easeOutBack,
                    builder: (_, value, child) =>
                        Transform.scale(scale: value, child: child),
                    child: SizedBox.square(
                      dimension: 78,
                      child: ClipOval(child: widget.dragon),
                    ),
                  ),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: warehouseInk,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  if (reward.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      reward.join('   '),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: warehouseJade,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                  if (accuracy case final percent?) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RecordMedal(percent),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            newRecord
                                ? tr(
                                    context,
                                    ru: 'Личный рекорд · $percent%',
                                    en: 'Personal record · $percent%',
                                    be: 'Асабісты рэкорд · $percent%',
                                    zh: '新纪录 · $percent%',
                                  )
                                : tr(
                                    context,
                                    ru: 'Точность · $percent%',
                                    en: 'Accuracy · $percent%',
                                    be: 'Дакладнасць · $percent%',
                                    zh: '准确率 · $percent%',
                                  ),
                            style: const TextStyle(
                              color: warehouseInk,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (gained.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    WonStickers(gained, key: const ValueKey('won-stickers')),
                  ],
                ],
              ),
            ),
          ),
        ),
        if (goal != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              goal,
              key: const ValueKey('next-sticker'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: brass,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 9),
          child: Text(
            note,
            textAlign: TextAlign.center,
            style: const TextStyle(color: ink, fontSize: 15, height: 1.3),
          ),
        ),
        FilledButton.icon(
          key: ValueKey(care ? 'different-game' : 'next-stage'),
          onPressed: () => nextGame(care ? suggestion : id),
          style: FilledButton.styleFrom(
            backgroundColor: warehouseGold,
            foregroundColor: warehouseInk,
            minimumSize: const Size(0, 50),
          ),
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text(
            care
                ? alternative
                : tr(
                    context,
                    ru: 'Продолжить · Уровень $next',
                    en: 'Continue level $next',
                    be: 'Працягнуць · Узровень $next',
                    zh: '继续挑战第 $next 关',
                  ),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
        ),
        TextButton(
          key: ValueKey(care ? 'next-stage' : 'different-game'),
          onPressed: () => nextGame(care ? id : suggestion),
          child: Text(
            care
                ? tr(
                    context,
                    ru: 'Ещё раз · Уровень $next',
                    en: 'Again level $next',
                    be: 'Зноў · Узровень $next',
                    zh: '再玩一局 · 第 $next 关',
                  )
                : alternative,
            style: const TextStyle(color: jade),
            textAlign: TextAlign.center,
          ),
        ),
        TextButton(
          key: const ValueKey('finish-run'),
          onPressed: () => Navigator.pop(context),
          child: Text(
            t('Завершить', '结束游戏'),
            style: const TextStyle(color: ink),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(6),
      backgroundColor: panel,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 470),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColoredBox(
              color: warehouseInk,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 2, 4),
                child: Row(
                  children: [
                    const WarehouseArt.hud(5, width: 42),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            id == widget.id
                                ? widget.title
                                : warehouseGameTitle(context, id),
                            style: const TextStyle(
                              color: ink,
                              fontSize: 19,
                              fontWeight: FontWeight.w900,
                              height: 1.15,
                            ),
                          ),
                          Text(
                            cleared
                                ? tr(
                                    context,
                                    ru: 'Уровень $stage пройден',
                                    en: 'Level $stage passed',
                                    be: 'Узровень $stage прайдзены',
                                    zh: '第 $stage 关已通过',
                                  )
                                : tr(
                                    context,
                                    ru: 'Уровень $stage',
                                    en: 'Level $stage',
                                    be: 'Узровень $stage',
                                    zh: '第 $stage 关',
                                  ),
                            key: const ValueKey('game-stage'),
                            style: const TextStyle(
                              color: warehouseGold,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: t('Закрыть', '关闭'),
                      icon: const Icon(Icons.close_rounded, color: ink),
                    ),
                  ],
                ),
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                key: ValueKey((id, stage, batch, cleared)),
                primary: false,
                padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
                child: cleared
                    ? result()
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (batches > 1)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Semantics(
                                      liveRegion: true,
                                      child: Text(
                                        batchLabel,
                                        style: const TextStyle(
                                          color: warehouseGold,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  for (int i = 1; i <= batches; i++)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 5),
                                      child: Icon(
                                        i < batch
                                            ? Icons.check_circle_rounded
                                            : Icons.inventory_2_rounded,
                                        size: 19,
                                        color: i < batch
                                            ? jade
                                            : i == batch
                                            ? warehouseGold
                                            : Colors.white30,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          board(stage, batch),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
