import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_ui.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';

import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart'
    show control, open, setLanguage, tap;

GameProgress _atXp(int xp) {
  final state = jsonDecode(GameProgress().encode()) as Map;
  state['xp'] = xp;
  return GameProgress.decode(jsonEncode(state));
}

void main() {
  setUpAll(loadPixsoFonts);

  test('Every code has a single reachable slot, including leading zeroes', () {
    for (final rack in StorageRack.values) {
      final positions = <int>{};
      for (var variant = 0; variant < 648; variant++) {
        final parcel = JourneyParcel.practice(variant, rack: rack);
        final labels = parcel.storageLabels;
        expect(labels, hasLength(rack.count));
        expect(labels.toSet(), hasLength(rack.count));
        expect(labels, everyElement(matches(RegExp(r'^[0-9]{3}$'))));
        expect(labels[parcel.storageIndex], parcel.code.substring(2));
        positions.add(parcel.storageIndex);
      }
      expect(positions, hasLength(rack.count));
    }
  });

  for (final (xp, before, after) in [(190, 6, 9), (890, 9, 12)]) {
    test('Growing from $before to $after slots keeps the current delivery', () {
      final game = _atXp(xp)..beginJourney();
      while (game.journey.step != Lesson.storage) {
        game.passLesson(game.journey.step);
      }
      final parcel = JourneyParcel.forGame(game);
      expect(parcel.storageLabels, hasLength(before));
      game.passLesson(Lesson.storage);
      game.complete(Need.food);
      final resumed = GameProgress.decode(game.encode())..beginJourney();
      expect(resumed.journey.step, Lesson.night);
      final drill = JourneyParcel.forGame(
        resumed,
        practiceIndex: resumed.beginPractice(Lesson.storage),
      );
      expect(drill.storageLabels, hasLength(after));
      for (final step in [Lesson.night, Lesson.assembly]) {
        final current = JourneyParcel.forGame(resumed);
        expect(current.storageLabels, parcel.storageLabels);
        expect(current.storageIndex, parcel.storageIndex);
        resumed.passLesson(step);
      }
      while (!resumed.journey.finished) {
        resumed.passLesson(resumed.journey.step);
      }
      resumed.beginJourney();
      expect(JourneyParcel.forGame(resumed).storageLabels, hasLength(after));
    });
  }

  test('Parcels already stored in a legacy save stay on the original rack', () {
    final data = jsonDecode(_atXp(3000).encode()) as Map;
    data['journey']['step'] = 'assembly';
    final game = GameProgress.decode(jsonEncode(data))..beginJourney();
    final parcel = JourneyParcel.forGame(game);
    expect(parcel.storageLabels, const JourneyParcel(0).storageLabels);
    expect(
      JourneyParcel.forGame(game, practiceIndex: 0).storageLabels,
      hasLength(12),
    );
  });

  for (final (level, count, size) in [
    (1, 6, const Size(390, 844)),
    (3, 9, const Size(440, 956)),
    (10, 12, const Size(320, 568)),
  ]) {
    for (final lang in ['ru', 'zh']) {
      testWidgets('Storage $lang · $count slots at level $level', (
        tester,
      ) async {
        final game = _atXp((level - 1) * 100)
          ..beginJourney()
          ..skillMode = SkillMode.master;
        game.journey.step = Lesson.storage;
        final parcel = JourneyParcel.forGame(game);
        final padding = FakeViewPadding(
          top: size.width == 320 ? 20 : 47,
          bottom: size.width == 320 ? 0 : 34,
        );
        tester.view.viewPadding = tester.view.padding = padding;
        addTearDown(tester.view.reset);
        await open(tester, size, game: game);
        if (lang == 'zh') await setLanguage(tester, lang);
        await tap(tester, 'journey-open');
        Map<String, Object> scene() =>
            tester
                    .widget<LiveScene>(find.byType(LiveScene))
                    .visualState['workshop']!
                as Map<String, Object>;
        expect(
          find.text(lang == 'ru' ? 'Ячеек · $count' : '货位 · $count'),
          findsOneWidget,
        );
        expect(scene()['cells'], parcel.storageLabels);
        expect(scene(), isNot(contains('cell')));
        void checkSlots() {
          final panel = tester.getRect(find.byType(LessonBoard)).inflate(.5);
          for (var i = 0; i < count; i++) {
            final button = control('lesson-cell-$i');
            expect(button.hitTestable(), findsOneWidget);
            expect(
              find.descendant(
                of: button,
                matching: find.text('K-${parcel.storageLabels[i]}'),
              ),
              findsOneWidget,
            );
            final rect = tester.getRect(button);
            expect(rect.height, greaterThanOrEqualTo(44));
            expect(
              panel.contains(rect.bottomRight),
              isTrue,
              reason: '$rect outside $panel',
            );
          }
          expect(control('lesson-cell-$count'), findsNothing);
        }

        checkSlots();
        await tester.tap(control('lesson-cell-0'));
        await tester.pumpAndSettle();
        checkSlots();
        expect(scene()['cell'], parcel.storageIndex);
        final target = control('lesson-cell-${parcel.storageIndex}');
        if (lang == 'zh') {
          await tester.dragFrom(
            tester.getCenter(control('rack-cargo')),
            tester.getCenter(target) - tester.getCenter(control('rack-cargo')),
          );
        } else {
          await tester.tap(target);
        }
        await tester.pumpAndSettle();
        expect(game.journey.step, Lesson.night);
        expect(scene()['cells'], parcel.storageLabels);
        expect(scene()['cell'], parcel.storageIndex);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
