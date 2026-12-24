import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/zones.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_save.dart';
import '../../../prototypes/korobysh/main.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' show control, tap;

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb || !Platform.isMacOS) return;
    final file = File('/System/Library/Fonts/STHeiti Medium.ttc');
    if (file.existsSync()) {
      final font = FontLoader('PingFang SC');
      font.addFont(file.readAsBytes().then(ByteData.sublistView));
      await font.load();
    }
  });

  test(
    'Weekly postcard set survives a missed week, midnight and an old save',
    () {
      var now = DateTime.utc(2026, 12, 14, 15, 59);
      final old = jsonDecode(GameProgress(clock: () => now).encode()) as Map;
      old.remove('life');
      var game = GameProgress.decode(jsonEncode(old), clock: () => now);
      expect(game.skillMode, SkillMode.beginner);
      expect(game.todayJob, Lesson.noCode);
      final start = game.day;
      now = now.add(const Duration(minutes: 1));
      expect(game.todayJob, Lesson.defect);
      expect(game.collectCard(Lesson.noCode, start), isTrue);
      expect(game.jobComplete, isFalse);
      for (final step in weeklyJobs.skip(1)) {
        expect(game.todayJob, step);
        expect(game.collectCard(step, game.day), isTrue);
        expect(game.collectCard(step, game.day), isFalse);
        expect(game.jobComplete, isTrue);
        now = now.add(const Duration(days: 1));
      }
      now = now.add(const Duration(days: 7));
      game = GameProgress.decode(game.encode(), clock: () => now);
      expect(game.todayJob, Lesson.noCode);
      expect(game.lastCard(Lesson.noCode), start);
      expect(game.jobComplete, isFalse);
      expect(game.collectCard(Lesson.road, game.day), isFalse);
      expect(game.collectCard(Lesson.noCode, game.day), isTrue);
      expect(game.collectCard(Lesson.noCode, start), isFalse);
      expect(game.coins, 0);
      expect(game.xp, 0);
    },
  );

  test(
    'Local repair preserves taste, progression and cards without new claims',
    () async {
      final game = GameProgress()
        ..complete(Need.fun)
        ..buy(Goods.mango)
        ..complete(Need.food);
      game.skillMode = SkillMode.master;
      game.markMastered('food');
      game.collectCard(game.todayJob, game.day);
      game.recordScore('master.shift', 97);
      final data = jsonDecode(game.encode()) as Map;
      data['kg'] = 'broken';
      SharedPreferences.setMockInitialValues({
        'warehouse.game.v1.local': jsonEncode(data),
      });
      final saved = await WarehouseSave(
        await SharedPreferences.getInstance(),
        'local',
      ).restore();
      expect(saved.favouriteDessert, Goods.mango);
      expect(saved.skillMode, SkillMode.master);
      expect(saved.jobComplete, isTrue);
      expect(saved.bestScore('master.shift'), 97);
      expect(saved.masteredCount, 1);
      expect(saved.pendingRewards, isFalse);
      expect(saved.coins, game.coins);
    },
  );

  test(
    'Arrival reacts once per owner, excludes old events and stores no tracking code',
    () {
      final now = DateTime.utc(2026, 12, 19, 6);
      final tracks = demoTracks(now);
      final stamp = latestArrival(tracks, 1)!;
      expect(latestArrival(tracks, 2), isNull);
      final game = GameProgress(clock: () => now);
      expect(
        game.receiveArrival(stamp.subtract(const Duration(days: 2))),
        isFalse,
      );
      expect(game.receiveArrival(stamp), isTrue);
      expect(
        GameProgress.decode(
          game.encode(),
          clock: () => now,
        ).receiveArrival(stamp),
        isFalse,
      );
      expect(game.encode(), isNot(contains('KR-10')));
      expect(game.enterWarehouse(), 0);
      game.nextDay();
      expect(game.enterWarehouse(), 1);
      expect(game.enterWarehouse(), 0);
      expect(game.coins, 0);
      expect(game.xp, 0);
    },
  );

  for (final lang in ['ru', 'zh']) {
    testWidgets(
      'A real daily drill, map, card and resume at a different desk ($lang)',
      (tester) async {
        final screen = GlobalKey();
        final w = lang == 'ru' ? 390 : 320;
        tester.platformDispatcher.localesTestValue = [Locale(lang)];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = w == 390
            ? const Size(390, 844)
            : const Size(320, 568);
        addTearDown(tester.view.reset);
        final game = GameProgress(clock: () => DateTime.utc(2026, 12, 17, 12))
          ..beginJourney()
          ..passLesson(Lesson.desk)
          ..complete(Need.fun)
          ..buy(Goods.mango)
          ..complete(Need.food)
          ..enterWarehouse()
          ..nextDay()
          ..nextDay();
        final step = game.journey.step;
        final coins = game.coins;
        final xp = game.xp;
        final variant = game.journey.variant;
        String? saved;
        await tester.pumpWidget(
          RepaintBoundary(
            key: screen,
            child: WarehouseApp(
              images: (id) => AssetImage('assets/korobysh/$id.png'),
              game: game,
              save: (s) async {
                saved = s;
              },
            ),
          ),
        );
        await tester.runAsync(() async {
          for (final image in [
            WarehouseArt.zoneSheet,
            WarehouseArt.hudSheet,
            const AssetImage('assets/korobysh/warehouse.png'),
            const AssetImage('assets/korobysh/professions.png'),
          ]) {
            await precacheImage(image, screen.currentContext!);
          }
        });
        await tester.pumpAndSettle();
        await savePixsoRender(tester, screen, 'welcome-$lang-$w');
        expect(
          find.textContaining(lang == 'ru' ? 'манго' : '芒果'),
          findsOneWidget,
        );
        await tap(tester, 'shift-today');
        LiveScene scene() => tester.widget<LiveScene>(find.byType(LiveScene));
        expect(scene().lesson, Lesson.sorting);
        final rows = JourneyParcel.practice(scene().practiceIndex).sortingRows;
        await tap(tester, 'lesson-cell-${rows.first - 1}');
        await tap(tester, 'journey-map');
        expect(
          find.text(lang == 'ru' ? 'Дневник склада' : '仓库日记'),
          findsOneWidget,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(scene().sortingRound, 1);
        for (final row in rows.skip(1)) {
          await tap(tester, 'lesson-cell-${row - 1}');
        }
        await savePixsoRender(tester, screen, 'daily-card-$lang-$w');
        final restored = GameProgress.decode(saved!, clock: game.clock);
        expect(restored.jobComplete, isTrue);
        expect(restored.journey.step, step);
        expect(restored.journey.variant, variant);
        expect(restored.coins, coins);
        expect(restored.xp, xp);
        await tap(tester, 'lesson-return');
        await tap(tester, 'town-journal');
        await savePixsoRender(tester, screen, 'journal-$lang-$w');
        expect(find.textContaining('1/7'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, 'tab-storage');
        expect(control('journey-open').hitTestable(), findsOneWidget);
        await tap(tester, 'journey-open');
        expect(scene().lesson, step);
        expect(scene().practice, isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
