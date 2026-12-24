import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/carrier_avatar.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/game_run.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';

import '../helpers/pixso_render.dart';
import 'korobysh_test.dart' show open, tap, control, setLanguage;

Future<void> capture(WidgetTester tester, String file) async {
  final boundary = find
      .ancestor(
        of: find.byType(MaterialApp),
        matching: find.byType(RepaintBoundary),
      )
      .first;
  await savePixsoRender(
    tester,
    tester.widget(boundary).key! as GlobalKey,
    file,
  );
}

Future<void> closeGame(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.close_rounded).last);
  await tester.pumpAndSettle();
  expect(find.byType(GameRun), findsNothing);
}

Future<void> tapTwiceInPlace(WidgetTester tester, Finder target) async {
  // The first tap changes the route. A second finger tap lands at the same
  // coordinates even when the original control is no longer interactive.
  final point = tester.getCenter(target);
  await tester.tap(target);
  await tester.tapAt(point);
}

void main() {
  setUpAll(loadPixsoFonts);
  testWidgets(
    'Fast taps open one game and one close returns to the companion',
    (tester) async {
      await open(tester, const Size(390, 844));
      await tap(tester, 'page-companion');
      await tester.ensureVisible(control('need-fun'));
      await tester.pumpAndSettle();
      await tapTwiceInPlace(tester, control('need-fun'));
      await tester.pumpAndSettle();
      expect(find.byType(GameRun, skipOffstage: false), findsOneWidget);
      await closeGame(tester);
      expect(control('need-fun'), findsOneWidget);
    },
  );

  testWidgets('Two close taps during the same frame leave the warehouse open', (
    tester,
  ) async {
    await open(tester, const Size(390, 844));
    await tap(tester, 'page-companion');
    await tap(tester, 'need-fun');
    await tapTwiceInPlace(tester, find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(GameRun), findsNothing);
    expect(control('need-fun'), findsOneWidget);
  });

  testWidgets(
    'Phone. Verify carrier clues, correct a report, continue and share one fun reward with the shift and the scales',
    (tester) async {
      final game = GameProgress();
      await open(tester, const Size(390, 844), game: game);
      await tap(tester, 'page-companion');
      await tester.ensureVisible(control('shift'));
      await tester.pumpAndSettle();
      await capture(tester, 'life-menu');
      await tap(tester, 'carrier');
      await capture(tester, 'carrier-open');
      await tester.tap(control('carrier-stop'));
      await tester.tap(control('carrier-stop'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Чэнь печатает…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();
      expect(find.textContaining('Казань.'), findsOneWidget);
      await tester.tap(control('carrier-delay'));
      await tester.pump(const Duration(milliseconds: 710));
      expect(find.text('Чэнь печатает…'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.textContaining('туман'), findsOneWidget);
      await tap(tester, 'carrier-eta');
      await tap(tester, 'carrier-history');
      expect(find.textContaining('Казань.'), findsOneWidget);
      await tap(tester, 'carrier-history');
      await tap(tester, 'carrier-deliver');
      expect(game.coins, 0);
      expect(find.textContaining('Сверьтесь'), findsOneWidget);
      await tap(tester, 'carrier-field-0');
      await tap(tester, 'carrier-field-2');
      await tap(tester, 'carrier-field-2');
      await capture(tester, 'carrier-report');
      await tap(tester, 'carrier-deliver');
      expect(control('round-result'), findsOneWidget);
      expect(game.stageFor('carrier'), 2);
      expect(game.coins, GameProgress.dailyReward);
      await tap(tester, 'next-stage');
      expect(control('carrier-stop'), findsOneWidget);
      await closeGame(tester);
      await tap(tester, 'reweigh');
      await capture(tester, 'weight-moscow');
      for (final k in 'a b pallet a b check a check b check'.split(' ')) {
        await tap(tester, 'weigh-$k');
      }
      await capture(tester, 'weight-home');
      await tap(tester, 'weigh-check');
      expect(control('round-result'), findsOneWidget);
      await tap(tester, 'finish-run');
      await tap(tester, 'shift');
      await capture(tester, 'shift-receive');
      await tap(tester, 'shift-receipt-1');
      await capture(tester, 'shift-photo');
      for (final k
          in 'different clarify dock-2 reported-redirect receipt-0 same queue'
              .split(' ')) {
        await tap(tester, 'shift-$k');
      }
      await capture(tester, 'shift-belt');
      for (final k in 'other other scan report reported-scan'.split(' ')) {
        await tap(tester, 'shift-$k');
      }
      await capture(tester, 'shift-sorting');
      for (final i in [0, 2, 0, 1, 0]) {
        await tap(tester, 'shift-cell-$i');
      }
      await tap(tester, 'shift-pick-1');
      await capture(tester, 'shift-slips');
      await tap(tester, 'shift-ship-today');
      await capture(tester, 'shift-today');
      await tap(tester, 'shift-tomorrow');
      await tap(tester, 'shift-assemble');
      expect(control('round-result'), findsOneWidget);
      final restored = GameProgress.decode(game.encode());
      for (final id in ['shift', 'carrier', 'reweigh']) {
        expect(restored.stageFor(id), 2);
      }
      expect(restored.coins, GameProgress.dailyReward);
    },
  );
  testWidgets(
    'Too many pings, a tea break, retry, timer cancellation and ZH on a small phone',
    (tester) async {
      final game = GameProgress();
      await open(tester, const Size(320, 568), game: game);
      await tap(tester, 'page-companion');
      await tap(tester, 'carrier');
      int patience() => tester
          .widget<CarrierAvatar>(
            find.descendant(
              of: find.byType(GameRun),
              matching: find.byType(CarrierAvatar),
            ),
          )
          .patience;
      await tap(tester, 'carrier-rush');
      expect(patience(), 3);
      expect(find.textContaining('Едет, Сахарок'), findsOneWidget);
      await tap(tester, 'carrier-rush');
      expect(patience(), 2);
      await tap(tester, 'carrier-rush');
      expect(patience(), 1);
      expect(find.text('Едет.'), findsOneWidget);
      await tap(tester, 'carrier-tea');
      expect(patience(), 3);
      expect(control('carrier-tea'), findsNothing);
      for (int i = 0; i < 3; i++) {
        await tap(tester, 'carrier-rush');
      }
      expect(patience(), 0);
      await capture(tester, 'carrier-angry');
      await tap(tester, 'carrier-retry');
      expect(patience(), 4);
      await setLanguage(tester, 'zh');
      expect(find.text('陈师傅'), findsOneWidget);
      await tester.ensureVisible(control('carrier-stop'));
      await tester.tap(control('carrier-stop'));
      await tester.pump();
      await closeGame(tester);
      await tester.pump(const Duration(seconds: 3));
      expect(game.coins, 0);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Only the active scene runs, and closing a game resumes it', (
    tester,
  ) async {
    await open(tester, const Size(390, 844));
    bool warehousePaused() => tester
        .widget<LiveScene>(find.byType(LiveScene, skipOffstage: false))
        .paused;
    bool portraitPaused() =>
        tester.widget<DragonPortrait>(find.byType(DragonPortrait)).paused;
    expect(warehousePaused(), isFalse);
    await tap(tester, 'page-companion');
    expect(warehousePaused(), isTrue);
    expect(portraitPaused(), isFalse);
    await tap(tester, 'shift');
    await closeGame(tester);
    expect(portraitPaused(), isFalse);
    await tap(tester, 'page-warehouse');
    expect(warehousePaused(), isFalse);
    await tap(tester, 'tab-receiving');
    await tap(tester, 'drill-receiving');
    expect(warehousePaused(), isFalse);
    expect(
      tester.widget<LiveScene>(find.byType(LiveScene)).lesson,
      Lesson.receiving,
    );
    await tap(tester, 'journey-close');
    expect(warehousePaused(), isFalse);
  });

  testWidgets('Each zone offers only its own drills and scoped map', (
    tester,
  ) async {
    final game = GameProgress();
    await open(tester, const Size(375, 812), game: game);
    final saved = game.journey.encode();
    final seen = <Lesson>{};
    for (final (zone, steps) in [
      ('receiving', [Lesson.receiving, Lesson.tracking, Lesson.noCode]),
      ('sorting', [Lesson.sorting, Lesson.cart]),
      ('storage', [Lesson.storage, Lesson.night, Lesson.assembly]),
      ('photo', [Lesson.photo, Lesson.request]),
      ('packing', [Lesson.packing, Lesson.density]),
      ('dispatch', [Lesson.dispatch, Lesson.road, Lesson.weigh]),
      ('returns', [Lesson.defect]),
      ('gate', [Lesson.terminal]),
    ]) {
      await tap(tester, 'tab-$zone');
      expect(control('journey-open'), findsNothing);
      expect(control('play-shift'), findsNothing);
      for (final l in Lesson.values) {
        expect(
          control('drill-${l.name}'),
          steps.contains(l) ? findsOneWidget : findsNothing,
          reason: zone,
        );
      }
      for (final l in steps) {
        expect(seen.add(l), isTrue);
        await tap(tester, 'drill-${l.name}');
        expect(tester.widget<LiveScene>(find.byType(LiveScene)).lesson, l);
        await tap(tester, 'journey-map');
        for (final candidate in Lesson.values) {
          expect(
            control('practice-${candidate.name}'),
            steps.contains(candidate) ? findsOneWidget : findsNothing,
          );
        }
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tap(tester, 'journey-close');
        expect(game.journey.encode(), saved);
      }
    }
    await tap(tester, 'page-warehouse');
    expect(control('journey-start'), findsOneWidget);
  });
}
