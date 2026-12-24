import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';

import '../../../prototypes/korobysh/main.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' as warehouse;

void main() {
  setUpAll(loadPixsoFonts);
  for (final lang in ['ru', 'zh']) {
    testWidgets('Replay layouts stay solvable on mobile ($lang)', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: lang == 'zh');
      addTearDown(tester.view.reset);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final ru = lang == 'ru';
      tester.platformDispatcher.localesTestValue = [Locale(lang)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      late GameProgress game;
      late Lesson current;
      Future<void> start(
        Lesson step,
        int variation, {
        ParcelExtra extra = ParcelExtra.none,
      }) async {
        current = step;
        game = GameProgress();
        game.journey
          ..step = step
          ..extra = extra
          ..dismissed = true
          ..runs = variation;
        await tester.pumpWidget(
          KeyedSubtree(
            key: ValueKey((step, variation)),
            child: WarehouseApp(game: game),
          ),
        );
        await tester.pumpAndSettle();
        await warehouse.tap(tester, 'journey-open');
      }

      Finder key(String id) => find.byKey(ValueKey(id));
      Future<void> tap(String id) async {
        expect(game.journey.step, current, reason: id);
        expect(key(id).hitTestable(), findsOneWidget, reason: id);
        await tester.tap(key(id));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: id);
      }

      // Each route must still take five moves even when the axes flip.
      const paths = [
        [4, 5, 1, 2, 3],
        [10, 9, 5, 1, 0],
        [1, 5, 6, 7, 11],
        [7, 6, 10, 9, 8],
        [9, 10, 6, 2, 3],
        [10, 6, 5, 4, 0],
        [4, 5, 9, 10, 11],
        [2, 1, 5, 9, 8],
        [9, 5, 6, 7, 3],
        [7, 6, 2, 1, 0],
        [1, 2, 6, 10, 11],
        [2, 6, 5, 4, 8],
      ];
      for (final (index, path) in paths.indexed) {
        await start(Lesson.cart, index);
        await tap('lesson-cart-${path.first}');
        await tap('cart-reset');
        for (final i in path) {
          await tap('lesson-cart-$i');
        }
        expect(game.journey.step, Lesson.storage, reason: 'cart $index');
      }

      final goods = ru
          ? {
              'Толстовка': 'Мешок',
              'Фарфоровая чашка': 'Коробка',
              'Мотор · 45 кг': 'Обрешётка',
            }
          : {'卫衣': '编织袋', '瓷杯': '内衬纸箱', '电机 · 45公斤': '木架'};
      final sequences = <String>{};
      for (int index = 0; index < 6; index++) {
        await start(Lesson.packing, index);
        final sequence = <int>[];
        for (int round = 0; round < 3; round++) {
          final product = goods.keys.singleWhere(
            (k) => find.text(k).evaluate().isNotEmpty,
          );
          final slot = [0, 1, 2].singleWhere(
            (i) => find
                .descendant(
                  of: key('lesson-cell-$i'),
                  matching: find.text(goods[product]!),
                )
                .evaluate()
                .isNotEmpty,
          );
          sequence.add(slot);
          await tap('lesson-cell-${(slot + 1) % 3}');
          expect(find.text(product), findsOneWidget);
          await tap('lesson-cell-$slot');
        }
        expect(game.journey.step, Lesson.density, reason: 'packing $index');
        sequences.add(sequence.join());
      }
      expect(sequences, hasLength(6));

      const orders = [
        (ParcelExtra.none, 14, 12, [8, 12, 20]),
        (ParcelExtra.backpack, 22, 20, [12, 20, 24]),
        (ParcelExtra.tea, 19, 16, [8, 12, 16]),
      ];
      for (final (index, (extra, tenths, litres, sizes)) in orders.indexed) {
        await start(Lesson.density, index, extra: extra);
        final label = ru ? '$litres л' : '$litres 升';
        final slot = [0, 1, 2].singleWhere(
          (i) => find
              .descendant(
                of: key('lesson-volume-$i'),
                matching: find.text(label),
              )
              .evaluate()
              .isNotEmpty,
        );
        final wrong = (slot + 1) % 3;
        await tap('lesson-volume-$wrong');
        Finder densityFor(int volume) {
          final density = (tenths * 100 / volume).round();
          return find.text(ru ? '$density кг/м³' : '$density kg/m³');
        }

        expect(
          sizes[wrong] < litres
              ? find.text(ru ? 'Не помещается' : '放不下')
              : densityFor(sizes[wrong]),
          findsOneWidget,
        );
        final button = key('lesson-volume-$slot');
        expect(button.hitTestable(), findsOneWidget);
        await tester.tap(button);
        await tester.pump();
        // With reduced motion the truck opens without an intermediate frame.
        if (game.journey.step == Lesson.density) {
          expect(densityFor(litres), findsOneWidget);
        }
        await tester.pumpAndSettle();
        expect(game.journey.step, Lesson.dispatch, reason: 'density $index');
      }

      const loads = [
        [0, 4, 3],
        [0, 1, 5],
        [0, 3, 4],
        [0, 4, 6],
        [0, 4, 2],
        [0, 2, 4],
        [0, 3, 4, 6],
        [1, 2, 6, 0],
        [0, 1, 4, 5],
        [0, 4, 5, 2],
        [3, 4, 6, 0],
        [0, 4, 5, 6],
      ];
      for (final (index, placements) in loads.indexed) {
        await start(Lesson.dispatch, index);
        if (index == 1) {
          await tap('lesson-truck-1');
          expect(key('loaded-0'), findsNothing);
        }
        if (index == 7) await tap('truck-turn');
        await tap('lesson-truck-${placements.first}');
        await tap('truck-undo');
        await tap('truck-reset');
        if (index == 7) await tap('truck-turn');
        for (final i in placements) {
          await tap('lesson-truck-$i');
        }
        expect(game.journey.step, Lesson.road, reason: 'dispatch $index');
      }
    });
  }
}
