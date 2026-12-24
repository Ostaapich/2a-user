import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';

import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart'
    show control, open, setLanguage, tap;

void main() {
  setUpAll(loadPixsoFonts);

  testWidgets(
    'Intake replays vary labels and slots, with one answer per round',
    (tester) async {
      final game = GameProgress();
      await open(tester, const Size(320, 568), game: game);
      final tracks = <String>{}, codes = <String>{};
      final trackingSlots = <int>{}, codeSlots = <int>{};
      int? previousOwnerSlot;
      final bins = <Lesson, Set<int>>{Lesson.noCode: {}, Lesson.storage: {}};
      Finder key(String id) => control('lesson-$id');
      String textOf(Finder target) => tester
          .widget<Text>(
            find.descendant(of: target, matching: find.byType(Text)),
          )
          .data!;
      Future<void> press(String id) async {
        await tester.tap(key(id));
        await tester.pumpAndSettle();
      }

      Future<void> show(Lesson step) async {
        if (key('return').evaluate().isNotEmpty) {
          await tap(tester, 'lesson-return');
        }
        final zone = switch (step) {
          Lesson.sorting => 'sorting',
          Lesson.storage => 'storage',
          _ => 'receiving',
        };
        await tap(tester, 'tab-$zone');
        await tap(tester, 'drill-${step.name}');
      }

      for (var i = 0; i < 7; i++) {
        final parcel = JourneyParcel(i);
        await setLanguage(tester, i.isEven ? 'ru' : 'zh');

        await show(Lesson.tracking);
        final decoys = parcel.compareTracks
            ? ['other-a', 'other-b']
            : ['order', 'recipient'];
        if (parcel.compareTracks) {
          expect(find.textContaining(parcel.track), findsNWidgets(2));
          expect({
            ...decoys.map((id) => textOf(key(id))),
            parcel.track,
          }, hasLength(3));
        } else {
          expect(textOf(key('order')), '№ ${parcel.order}');
          expect(textOf(key('recipient')), parcel.code);
        }
        expect(textOf(key('next')), parcel.track);
        tracks.add(textOf(key('next')));
        final fields = [...decoys, 'next'];
        int trackSlot() => fields
            .where(
              (id) =>
                  tester.getTopLeft(key(id)).dy <
                  tester.getTopLeft(key('next')).dy,
            )
            .length;
        final slot = trackSlot();
        trackingSlots.add(slot);
        for (final id in decoys) {
          await press(id);
          expect(key('again'), findsNothing);
          expect(trackSlot(), slot);
        }
        await tester.drag(key('next'), const Offset(110, 0));
        await tester.pumpAndSettle();
        expect(key('again'), findsOneWidget);

        await show(Lesson.receiving);
        expect(textOf(key('scan')), parcel.track);
        final missing = find.text('—').evaluate().isNotEmpty;
        expect(missing, i == 2 || i == 6);
        await press('scan');
        final correct = missing ? 'NO CODE' : parcel.code;
        final ownerSlot = tester.getCenter(key(correct)).dx.round();
        expect(ownerSlot, isNot(previousOwnerSlot));
        codeSlots.add(ownerSlot);
        previousOwnerSlot = ownerSlot;
        final buttons = tester
            .widgetList<Widget>(
              find.byWidgetPredicate((w) => w.key is ValueKey<String>),
            )
            .map((w) => w.key)
            .whereType<ValueKey<String>>()
            .map((k) => k.value)
            .where((id) => id.startsWith('lesson-K-') || id == 'lesson-NO CODE')
            .toSet();
        expect(buttons, hasLength(3));
        for (final wrong in buttons.where((id) => id != 'lesson-$correct')) {
          await tester.tap(find.byKey(ValueKey(wrong)));
          await tester.pumpAndSettle();
          expect(key('again'), findsNothing);
        }
        await press(correct);
        expect(key('again'), findsOneWidget);

        for (final step in bins.keys) {
          await show(step);
          final tag = textOf(find.byKey(const ValueKey('rack-cargo')));
          expect(tag, step == Lesson.noCode ? parcel.track : parcel.code);
          if (step == Lesson.storage) codes.add(tag);
          final cells = List.generate(
            step == Lesson.noCode ? 3 : 6,
            (index) => textOf(key('cell-$index')),
          );
          expect(cells.toSet(), hasLength(cells.length));
          final target = cells.indexOf(tag);
          expect(target, isNonNegative);
          bins[step]!.add(target);
          await press('cell-${(target + 1) % cells.length}');
          expect(key('again'), findsNothing);
          await press('cell-$target');
          expect(key('again'), findsOneWidget);
        }

        await show(Lesson.sorting);
        for (final row in parcel.sortingRows) {
          expect(find.text(i.isEven ? 'Ряд $row' : '第$row排'), findsOneWidget);
          await press('cell-${row - 1}');
        }
        expect(key('again'), findsOneWidget);
      }
      expect(tracks, hasLength(7));
      expect(codes, hasLength(7));
      expect(trackingSlots, hasLength(3));
      expect(codeSlots, hasLength(3));
      expect(bins[Lesson.noCode], hasLength(3));
      expect(bins[Lesson.storage], hasLength(6));
      expect(game.coins, 0);
      expect(game.journey.step, Lesson.desk);
    },
  );
}
