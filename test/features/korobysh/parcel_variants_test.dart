import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_save.dart';

import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' show control, open, tap;

void main() {
  setUpAll(loadPixsoFonts);
  test('Waybills have unambiguous labels and three distinct destinations', () {
    final codes = <String>{}, tracks = <String>{}, orders = <String>{};
    final rows = <int>{};
    for (int i = 0; i < 648; i++) {
      final box = JourneyParcel(i);
      expect(codes.add(box.code), isTrue);
      expect(box.code.substring(2).split('').toSet(), hasLength(3));
      expect(tracks.add(box.track), isTrue);
      expect(orders.add(box.order), isTrue);
      expect(box.track, matches(RegExp(r'^SF \d{3} \d{4}$')));
      expect({box.track, ...box.nearbyTracks}, hasLength(3));
      expect(box.sortingRows.toSet(), hasLength(3));
      expect(box.sortingRows, everyElement(inInclusiveRange(1, 9)));
      expect(box.sortingRows.last, box.row);
      rows.add(box.row);
      expect(box.sentSize != box.shoeSize, box.wrongSize);
      expect(box.sentModel != box.model, box.wrongModel);
      expect(box.claimLabels[box.claimIndex], box.track);
      expect(box.storageLabels[box.storageIndex], box.code.substring(2));
      expect(box.storageLabels.toSet(), hasLength(6));
      expect(box.claimLabels.toSet(), hasLength(3));
      expect(box.wrongAtHome(requested: true), isFalse);
      expect(box.wrongAtHome(requested: false), box.mismatches.isNotEmpty);
    }
    expect(rows, hasLength(9));
  });

  test(
    'Older saves and profile scopes keep practice apart from other levels',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final save = WarehouseSave(prefs, 'first');
      final old = jsonDecode(GameProgress().encode()) as Map<String, dynamic>;
      old['levels'] = {'shift': 7};
      await save.save(jsonEncode(old));
      final game = await save.restore();
      final before = game.journey.encode();
      for (final step in [Lesson.tracking, Lesson.dispatch, Lesson.storage]) {
        expect(game.beginPractice(step), 0);
        expect(game.beginPractice(step), 1);
      }
      await save.save(game.encode());
      final again = await save.restore();
      expect(again.beginPractice(Lesson.dispatch), 2);
      expect(again.beginPractice(Lesson.receiving), 0);
      expect(again.beginPractice(Lesson.storage), 2);
      expect(again.stageFor('shift'), 7);
      expect(again.journey.encode(), before);
      expect(again.coins, 0);
      expect(again.xp, 0);
      expect(
        (await WarehouseSave(
          prefs,
          'second',
        ).restore()).beginPractice(Lesson.dispatch),
        0,
      );
    },
  );

  test(
    'A new story skips practised waybills and a saved one keeps its parcel',
    () {
      final game = GameProgress()..beginJourney();
      expect(game.journey.variant, 0);
      while (!game.journey.finished) {
        game.passLesson(game.journey.step);
      }
      expect(game.beginPractice(Lesson.tracking), 1);
      game.beginJourney();
      expect(game.journey.variant, 2);
      game.passLesson(Lesson.desk);
      expect(game.beginPractice(Lesson.item), 3);
      final resumed = GameProgress.decode(game.encode())..beginJourney();
      expect(resumed.journey.variant, 2);
      expect(resumed.journey.step, Lesson.item);
      expect(resumed.journey.runs, 1);
      expect(resumed.xp, 20);
      expect(resumed.coins, 0);
    },
  );

  testWidgets('Replay, map and relaunch reserve new jobs, even on early exit', (
    tester,
  ) async {
    late String saved;
    var game = GameProgress();
    Future<void> launch() => open(
      tester,
      const Size(390, 844),
      game: game,
      save: (s) async {
        saved = s;
      },
    );
    Future<void> press(String id) => tap(tester, id);
    await launch();
    await press('tab-receiving');
    await press('drill-tracking');
    expect(find.text(const JourneyParcel(0).track), findsOneWidget);
    await press('lesson-next');
    await press('lesson-again');
    expect(find.text(const JourneyParcel(1).track), findsOneWidget);
    await press('journey-map');
    await press('practice-receiving');
    expect(find.text(const JourneyParcel(0).track), findsOneWidget);
    await press('journey-map');
    await press('practice-tracking');
    expect(find.text(const JourneyParcel(2).track), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    game = GameProgress.decode(saved);
    await launch();
    await press('tab-receiving');
    await press('drill-tracking');
    expect(find.text(const JourneyParcel(3).track), findsOneWidget);
    await press('journey-close');
    await press('tab-dispatch');
    await press('drill-dispatch');
    expect(find.text('×3'), findsOneWidget);
    await press('lesson-truck-0');
    await press('truck-reset');
    expect(find.text('×3'), findsOneWidget);
    await press('journey-close');
    await press('drill-dispatch');
    expect(find.text('×2'), findsOneWidget);
    expect(game.journey.started, isFalse);
    expect(game.xp, 0);
  });

  testWidgets(
    'Status, date and photo decide the answers on repeated attempts',
    (tester) async {
      final game = GameProgress();
      await open(tester, const Size(320, 568), game: game);
      Future<void> press(String id) async {
        final button = control(id);
        expect(button.hitTestable(), findsOneWidget, reason: id);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      for (final (zone, task, first, second) in [
        ('photo', 'request', 'yes', 'staff'),
        ('storage', 'night', 'sleep', 'now'),
      ]) {
        await tap(tester, 'tab-$zone');
        await tap(tester, 'drill-$task');
        for (var i = 0; i < 6; i++) {
          if (i != 0) await press('lesson-again');
          await press('lesson-${i.isEven ? second : first}');
          expect(control('lesson-again'), findsNothing);
          await press('lesson-${i.isEven ? first : second}');
        }
        await press('lesson-return');
      }
      await tap(tester, 'tab-returns');
      await tap(tester, 'drill-defect');
      for (var i = 0; i < 6; i++) {
        final p = JourneyParcel(i);
        if (i != 0) await press('lesson-again');
        final matching = [
          'color',
          'size',
          'model',
        ].firstWhere((id) => !p.mismatches.contains(id));
        await press('lesson-compare-$matching');
        await press('lesson-match');
        if (p.mismatches.isEmpty) {
          expect(control('lesson-again'), findsOneWidget);
          continue;
        }
        expect(control('lesson-again'), findsNothing);
        for (final id in p.mismatches) {
          expect(control('lesson-return'), findsNothing);
          await press('lesson-compare-$id');
        }
        await press('lesson-return');
        for (final id in p.mismatches) {
          final corrected = switch (id) {
            'size' => 'EU ${p.shoeSize}',
            'model' => 'Модель ${p.model}',
            _ => 'Чёрные',
          };
          expect(find.text(corrected), findsNWidgets(2));
        }
        await press('lesson-next');
      }
      await press('lesson-return');
      expect(game.xp, 0);
      expect(game.coins, 0);
    },
  );
}
