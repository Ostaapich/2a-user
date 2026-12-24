import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/game_choices.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/game_run.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_album.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_life_test.dart' show capture, closeGame;
import '../../prototypes/korobysh_test.dart'
    show control, open, setLanguage, tap;

GameProgress _newGame() =>
    GameProgress(clock: () => DateTime.utc(2026, 12, 20, 5));

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb) return;
    const path = String.fromEnvironment('KOROBYSH_TEST_ZH_FONT');
    final file = File(
      path.isEmpty ? '/System/Library/Fonts/STHeiti Medium.ttc' : path,
    );
    if (await file.exists()) {
      final font = FontLoader('PingFang SC');
      font.addFont(file.readAsBytes().then(ByteData.sublistView));
      await font.load();
    }
  });
  test(
    'Requests and recommendations rotate with wins without opening locked games',
    () {
      final game = _newGame();
      expect(recommendedGameId(game), 'match');
      game.advanceStage('match');
      expect(recommendedGameId(game), 'load');
      game.nextDay();
      expect(recommendedGameId(game), 'carrier');
      for (var i = 0; i < 4; i++) {
        final request = nextRequest(game)!;
        expect(game.due(request), isTrue);
        game.complete(request);
      }
      expect(nextRequest(game), isNull);
      expect(game.coins, 60);
      expect(game.buy(Goods.route), isTrue);
      final rotation = <String>{};
      for (var i = 0; i < 6; i++) {
        rotation.add(recommendedGameId(game));
        game.nextDay();
      }
      expect(rotation, {...freeGameIds, 'route'});
    },
  );

  testWidgets(
    'Care win highlights newly earned stickers and continues with a different activity',
    (tester) async {
      final game = _newGame();
      await open(tester, const Size(320, 568), game: game);
      await tap(tester, 'page-companion');
      await capture(tester, 'korobysh-request');
      await tap(tester, 'skill-master');
      await capture(tester, 'korobysh-skills');
      expect(game.skillMode, SkillMode.master);
      await tap(tester, 'need-bath');
      expect(find.text('0 / 8'), findsOneWidget);
      for (int i = 0; i < 8; i++) {
        await tap(tester, 'spot-$i');
      }
      await tap(tester, 'care-finish');
      await tester.pump(const Duration(milliseconds: 750));
      await tester.pumpAndSettle();
      expect(tester.widget<WonStickers>(control('won-stickers')).ids, [15]);
      expect(
        tester.widget<Text>(control('next-sticker')).data,
        contains('10 XP'),
      );
      expect(game.masteredCount, 1);
      expect(game.xp, 10);
      expect(game.coins, 15);
      expect(control('next-stage'), findsOneWidget);
      await capture(tester, 'korobysh-activity-win');
      await tap(tester, 'different-game');
      expect(find.byType(GameRun), findsOneWidget);
      expect(control('bath-dragon'), findsNothing);
      expect(control('round-result'), findsNothing);
      expect(game.stageFor('bath'), 2);
      expect(game.xp, 10);
      expect(game.coins, 15);
      await closeGame(tester);
      final restored = GameProgress.decode(game.encode());
      expect(restored.skillMode, SkillMode.master);
      expect(restored.masteredCount, 1);
    },
  );

  testWidgets(
    'Purchased game records precision by skill without charging again',
    (tester) async {
      final game = _newGame();
      for (int i = 0; i < 2; i++) {
        for (final need in Need.values) {
          game.complete(need);
        }
        game.nextDay();
      }
      expect(game.buy(Goods.scaleGame), isTrue);
      await open(tester, const Size(390, 844), game: game);
      await tap(tester, 'page-companion');
      await tap(tester, 'scaleGame');
      for (final w in [2, 4, 7, 4, 7, 8, 4, 5, 8]) {
        await tap(tester, 'parcel-$w');
        await tester.pump(const Duration(milliseconds: 750));
        await tester.pumpAndSettle();
      }
      final key = scoreKey('scaleGame', SkillMode.beginner);
      expect(game.bestScore(key), 100);
      expect(game.bestScore(scoreKey('scaleGame', SkillMode.master)), isNull);
      expect(game.recordScore(key, 70), isFalse);
      expect(game.coins, 35);
      expect(game.xp, 90);
      expect(game.stageFor('scaleGame'), 2);
      expect(GameProgress.decode(game.encode()).bestScore(key), 100);
      expect(find.text('Личный рекорд · 100%'), findsOneWidget);
      expect(
        find.textContaining('золото на сложности «Опытный»'),
        findsOneWidget,
      );
      await capture(tester, 'korobysh-best-score');
      await tap(tester, 'finish-run');
      expect(find.textContaining('Рекорд 100%'), findsOneWidget);
      await tap(tester, 'skill-master');
      expect(find.textContaining('Рекорд 100%'), findsNothing);
    },
  );

  testWidgets('Reweigh and shift score submissions, not exploration or time', (
    tester,
  ) async {
    final game = _newGame();
    await open(tester, const Size(390, 844), game: game);
    await tap(tester, 'page-companion');
    Future<void> steps(String prefix, String ids) async {
      for (final id in ids.split(' ')) {
        await tap(tester, '$prefix-$id');
      }
    }

    await tap(tester, 'reweigh');
    await steps('weigh', 'a a pallet zero');
    await tester.pump(const Duration(seconds: 10));
    await steps('weigh', 'check a b pallet a b check a check b check check');
    expect(game.bestScore(scoreKey('reweigh', game.skillMode)), 75);
    expect(find.text('Личный рекорд · 75%'), findsOneWidget);
    await tap(tester, 'finish-run');
    expect(find.textContaining('Рекорд 75%'), findsOneWidget);
    await tap(tester, 'shift');
    await steps(
      'shift',
      'receipt-2 receipt-1 different clarify dock-2 reported-redirect',
    );
    await steps(
      'shift',
      'receipt-0 same queue other other scan report reported-scan',
    );
    await steps('shift', 'cell-1 cell-0 cell-2 cell-0 cell-1 cell-0');
    await steps('shift', 'pick-0 pick-0 pick-1 ship-today tomorrow assemble');
    // 5 decisions on the first delivery, 7 at the belt and 7 on the shelf.
    // One wrong receipt and one misplaced parcel make 19/21.
    expect(game.bestScore(scoreKey('shift', game.skillMode)), 90);
    expect(find.text('Личный рекорд · 90%'), findsOneWidget);
    await tap(tester, 'finish-run');
    expect(find.textContaining('Рекорд 90%'), findsOneWidget);
    expect(game.coins, GameProgress.dailyReward);
    expect(game.xp, 10);
  });

  testWidgets('Album returns the selected activity after the sheet is gone', (
    tester,
  ) async {
    final game = _newGame();
    AlbumTarget? choice;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-stickers'),
              onPressed: () async {
                choice = await Navigator.of(context).push<AlbumTarget>(
                  MaterialPageRoute(
                    builder: (_) => JourneyAlbum(game: game, save: () {}),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    Future<void> select(int id) async {
      await tap(tester, 'open-stickers');
      await tap(tester, 'sticker-$id');
      await tap(tester, 'sticker-action');
      expect(find.byType(JourneyAlbum), findsNothing);
      expect(control('sticker-sheet'), findsNothing);
      expect(choice, isNotNull);
    }

    await select(0);
    expect(choice?.practice, Lesson.item);
    await select(5);
    expect(choice?.practice, isNull);
    expect(choice?.gameId, isNull);
    expect(choice?.care, isFalse);
    await select(7);
    expect(choice?.gameId, 'shift');
    await select(6);
    expect(choice?.practice, isNull);
    while (!game.journey.finished) {
      game.journey.advance();
    }
    await select(6);
    expect(choice?.practice, Lesson.address);
    game.journey.learnedInPractice(Lesson.address);
    await select(6);
    expect(choice?.practice, Lesson.noCode);
    for (final lesson in [Lesson.noCode, Lesson.photo, Lesson.defect]) {
      game.journey.learnedInPractice(lesson);
    }
    expect(game.journey.unlocked(Profession.gold), isTrue);
    await tap(tester, 'open-stickers');
    await tap(tester, 'sticker-6');
    expect(control('sticker-action'), findsNothing);
    expect(game.coins, 0);
    expect(game.xp, 0);
  });

  testWidgets(
    'Warehouse opens the activity from the album and resumes the parcel',
    (tester) async {
      final game = _newGame()
        ..beginJourney()
        ..passLesson(Lesson.desk);
      await open(tester, const Size(390, 844), game: game);
      Future<void> follow(int id) async {
        await tap(tester, 'album-link');
        await tap(tester, 'sticker-$id');
        await tap(tester, 'sticker-action');
        expect(control('sticker-sheet'), findsNothing);
        expect(find.byType(JourneyAlbum), findsNothing);
      }

      await follow(7);
      expect(find.byType(GameRun), findsOneWidget);
      expect(tester.widget<GameRun>(find.byType(GameRun)).id, 'shift');
      await closeGame(tester);
      await follow(1);
      expect(control('lesson-cell-5'), findsOneWidget);
      await tap(tester, 'journey-close');
      expect(game.journey.mastered(Lesson.storage), isFalse);
      await follow(5);
      expect(control('lesson-black'), findsOneWidget);
      expect(game.journey.step, Lesson.item);
      await tap(tester, 'journey-close');
      await setLanguage(tester, 'zh');
      await tap(tester, 'album-link');
      await tap(tester, 'series-1');
      await tap(tester, 'sticker-15');
      await tap(tester, 'sticker-action');
      expect(control('need-food'), findsOneWidget);
      await tap(tester, 'skill-experienced');
      await capture(tester, 'korobysh-skills-zh');
      expect(game.coins, 0);
      expect(game.xp, 0);
    },
  );
}
