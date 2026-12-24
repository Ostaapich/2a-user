import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/carrier_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/shift_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/weighing_game.dart';

import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' show control, open, tap;

void main() {
  setUpAll(loadPixsoFonts);

  testWidgets(
    'A first parcel with photos and a replay without photos share one welcome reward',
    (tester) async {
      const phone = Size(390, 844);
      var game = GameProgress();
      late String saved;

      Future<void> launch() async {
        await open(
          tester,
          phone,
          game: game,
          save: (value) async {
            saved = value;
          },
        );
        expect(find.byType(WarehouseGame), findsOneWidget);
      }

      void at(Lesson step) {
        expect(game.journey.step, step);
        expect(tester.widget<LiveScene>(find.byType(LiveScene)).lesson, step);
      }

      Future<void> press(String keys, {String prefix = 'lesson'}) async {
        for (final id in keys.split(' ')) {
          final key = '$prefix-$id';
          expect(control(key), findsOneWidget, reason: game.journey.step.name);
          await tap(tester, key);
        }
      }

      Future<void> receive({bool replay = false}) async {
        at(Lesson.terminal);
        expect(find.byType(DeliveryLesson), findsOneWidget);
        await press(
          replay
              ? 'receipt-1 different clarify dock-2 reported-redirect'
              : 'receipt-0 same queue other other scan report reported-scan',
          prefix: 'shift',
        );
        at(Lesson.receiving);
        await press('scan');
      }

      Future<void> ship({required bool replay}) async {
        at(Lesson.storage);
        await press(replay ? 'cell-4' : 'cell-5');
        at(Lesson.night);
        await press('now');
        at(Lesson.night);
        await press('sleep next');
        at(Lesson.assembly);
        await press(replay ? 'track-1 assemble' : 'track-2 assemble');
        at(Lesson.assembly);
        if (replay) {
          await press('track-0 track-2 assemble');
        } else {
          await press('track-0 assemble');
        }
        expect(game.journey.extra, replay ? ParcelExtra.tea : ParcelExtra.none);
        at(Lesson.packing);
        await press(replay ? 'cell-1 cell-2 cell-0' : 'cell-2 cell-0 cell-1');
        at(Lesson.density);
        await press(replay ? 'volume-2' : 'volume-1');
        at(Lesson.dispatch);
        await press(
          replay ? 'truck-0 truck-1 truck-5' : 'truck-0 truck-4 truck-3',
        );
        at(Lesson.road);
        expect(find.byType(CarrierGame), findsOneWidget);
        await press(
          replay
              ? 'stop delay eta field-0 field-0 field-2 deliver'
              : 'stop delay eta field-0 field-2 field-2 deliver',
          prefix: 'carrier',
        );
        at(Lesson.weigh);
        expect(find.byType(WeighingGame), findsOneWidget);
        await press(replay ? 'a zero' : 'a pallet', prefix: 'weigh');
        await press('a check a', prefix: 'weigh');
        at(Lesson.home);
        await press('unbox');
        expect(
          find.textContaining(replay ? '1,9 кг · 16 л' : '1,4 кг · 12 л'),
          findsOneWidget,
        );
        expect(
          find.textContaining(
            replay ? 'Нам прислали не ту пару' : 'Замена подошла',
          ),
          findsOneWidget,
        );
        expect(game.xp, replay ? 20 : 0);
        await press('next');
        at(Lesson.finish);
        expect(game.journey.runs, replay ? 2 : 1);
        expect(game.xp, 20);
        expect(game.coins, 0);
        expect(game.due(Need.fun), isTrue);
        for (final id in ['shift', 'carrier', 'reweigh']) {
          expect(game.stageFor(id), 1, reason: id);
        }
        await press('return');
        expect(tester.widget<LiveScene>(find.byType(LiveScene)).lesson, isNull);
        final persisted = GameProgress.decode(saved);
        expect(persisted.journey.finished, isTrue);
        expect(persisted.xp, 20);
      }

      await launch();
      await tap(tester, 'journey-start');
      at(Lesson.desk);
      await press('self white confirm');
      at(Lesson.item);
      await press('black size-42 confirm omit next next yes');
      await receive();
      await tap(tester, 'lesson-NO CODE');
      at(Lesson.noCode);
      await press('cell-2');
      at(Lesson.photo);

      // Restore through the same local save callback the warehouse uses.
      await tester.pumpWidget(const SizedBox.shrink());
      game = GameProgress.decode(saved);
      await launch();
      expect(control('journey-start'), findsNothing);
      await tap(tester, 'journey-open');
      at(Lesson.photo);
      await press('shot rotate');
      expect(find.text('EU 39'), findsOneWidget);
      await press('shot compare-model');
      at(Lesson.defect);
      await press('compare-color compare-size return next');
      at(Lesson.cart);
      await press('cart-4 cart-5 cart-1 cart-2 cart-3');
      await ship(replay: false);

      await tap(tester, 'journey-open');
      at(Lesson.desk);
      await press('shop black size-44 confirm next next no');
      await receive(replay: true);
      await press('K-460');
      at(Lesson.sorting);
      await press('cell-6 cell-8 cell-3');
      at(Lesson.cart);
      await press('cart-10 cart-9 cart-5 cart-1 cart-0');
      await ship(replay: true);
      expect(game.journey.unlocked(Profession.gold), isTrue);
    },
  );
}
