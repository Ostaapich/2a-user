import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_ui.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';

import '../../../prototypes/korobysh/main.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' show control, tap;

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

  for (final lang in ['ru', 'zh']) {
    for (final (w, h, top, bottom) in [
      (440.0, 956.0, 62.0, 34.0),
      (412.0, 915.0, 24.0, 24.0),
      (390.0, 844.0, 47.0, 34.0),
      (375.0, 812.0, 44.0, 34.0),
      (375.0, 667.0, 20.0, 0.0),
      (360.0, 740.0, 24.0, 24.0),
      (320.0, 568.0, 20.0, 0.0),
    ]) {
      testWidgets('Journey fit $lang ${w.toInt()}x${h.toInt()}', (
        tester,
      ) async {
        tester.platformDispatcher.localesTestValue = [Locale(lang)];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(w, h);
        tester.view.viewPadding = tester.view.padding = FakeViewPadding(
          top: top,
          bottom: bottom,
        );
        addTearDown(tester.view.reset);
        final game = GameProgress();
        final screen = GlobalKey();
        final capture =
            w == 440 &&
            !kIsWeb &&
            Platform.environment.containsKey('PIXSO09_RENDER_DIR');
        await tester.pumpWidget(
          RepaintBoundary(
            key: screen,
            child: WarehouseApp(game: game),
          ),
        );
        if (capture) {
          await tester.runAsync(() async {
            for (final asset in [
              modelPreview('warehouse'),
              WarehouseArt.zoneSheet,
              WarehouseArt.hudSheet,
              const AssetImage('assets/korobysh/professions.png'),
            ]) {
              await precacheImage(asset, screen.currentContext!);
            }
          });
        }
        await tester.pumpAndSettle();
        await tap(tester, 'journey-start');

        final seen = <Lesson>{};
        final problems = <String>{};
        const tolerance = .5;
        final board = find.byType(LessonBoard);
        final scene = find.byType(LiveScene);
        final initialScene = tester.getRect(scene);

        Future<void> check(String id) async {
          final step = game.journey.step;
          seen.add(step);
          expect(tester.takeException(), isNull, reason: id);
          expect(tester.widget<LessonBoard>(board).step, step, reason: id);
          expect(tester.widget<LiveScene>(scene).lesson, step, reason: id);
          final header = tester.getRect(find.byType(LessonHeader));
          final picture = tester.getRect(scene);
          final panel = tester.getRect(board);
          if (picture != initialScene) {
            problems.add('$id scene changed from $initialScene to $picture');
          }
          if (header.top < top - tolerance ||
              panel.bottom > h - bottom + tolerance) {
            problems.add('$id safe area');
          }
          if (picture.height <= 0 ||
              picture.left > tolerance ||
              picture.right < w - tolerance) {
            problems.add('scene ${picture.size} on $w');
          }
          final scroll = find.descendant(
            of: board,
            matching: find.byType(Scrollable),
          );
          final pos = tester.state<ScrollableState>(scroll.first).position;
          if (pos.maxScrollExtent > tolerance || pos.pixels.abs() > tolerance) {
            problems.add('$id scroll ${pos.pixels}/${pos.maxScrollExtent}');
          }
          if (const bool.fromEnvironment('KOROBYSH_FIT_TRACE')) {
            debugPrint(
              'FIT $lang ${w.toInt()} $id ${picture.width.round()} ${picture.height.round()} ${panel.height.round()} ${pos.maxScrollExtent.ceil()} ${pos.pixels.ceil()}',
            );
          }
          if (capture &&
              const {
                'desk',
                'seller',
                'tracking',
                'storage',
                'dispatch',
                'receiving-scan',
                'packing',
                'density',
                'terminal-receipt-0',
                'terminal-same',
                'terminal-queue',
                'terminal-report',
                'defect-compare-size',
                'assembly-track-2',
                'road-delay',
                'road-deliver',
                'weigh',
              }.contains(id)) {
            await savePixsoRender(
              tester,
              screen,
              'fit-$lang-440-${game.journey.way.name}-$id',
            );
          }
        }

        // Include wrong answers. Feedback and extra actions can increase the
        // height of a board even when its initial state fits.
        Future<void> press(Lesson step, String action, String prefix) async {
          expect(game.journey.step, step);
          final button = control('$prefix-$action');
          expect(button.hitTestable(), findsOneWidget, reason: '$step $action');
          final bounds = tester.getRect(board).inflate(tolerance);
          final rect = tester.getRect(button);
          if (!bounds.contains(rect.topLeft) ||
              !bounds.contains(rect.bottomRight)) {
            problems.add('${step.name} clipped $action');
          }
          await tester.tap(button);
          if (step == Lesson.road) {
            // The carrier answers after a short timer.
            await tester.pump(const Duration(seconds: 3));
          }
          await tester.pumpAndSettle();
          final current = game.journey.step;
          await check(current == step ? '${step.name}-$action' : current.name);
        }

        Future<void> play(
          Lesson step,
          String actions, {
          String prefix = 'lesson',
        }) async {
          for (final action in actions.split(' ')) {
            await press(step, action, prefix);
          }
        }

        await check('desk');
        await play(Lesson.desk, 'self');
        await play(
          Lesson.item,
          'confirm black confirm size-42 plus confirm minus confirm',
        );
        await play(Lesson.address, 'omit');
        await play(Lesson.seller, 'pay next');
        await play(Lesson.tracking, 'order recipient next');
        await play(Lesson.request, 'yes');
        await play(
          Lesson.terminal,
          'receipt-1 receipt-0 different same clarify queue scan other other '
          'scan report reported-redirect reported-scan',
          prefix: 'shift',
        );
        await play(Lesson.receiving, 'scan K-170');
        await press(Lesson.receiving, 'NO CODE', 'lesson');
        await play(Lesson.noCode, 'cell-0 cell-2');
        await play(Lesson.photo, 'shot rotate shot');
        await play(
          Lesson.defect,
          'compare-model compare-color compare-size return next',
        );
        await play(Lesson.cart, 'cart-4 cart-5 cart-1 cart-2 cart-3');
        await play(Lesson.storage, 'cell-0 cell-5');
        await play(Lesson.night, 'now sleep next');
        await play(
          Lesson.assembly,
          'track-2 assemble track-0 track-1 assemble',
        );
        await play(Lesson.packing, 'cell-0 cell-2 cell-0 cell-1');
        await play(Lesson.density, 'volume-0 volume-2 volume-1');
        await play(Lesson.dispatch, 'truck-3 truck-0 truck-4 truck-3');
        await play(
          Lesson.road,
          'stop delay history history eta deliver field-0 field-2 field-2 deliver',
          prefix: 'carrier',
        );
        await play(
          Lesson.weigh,
          'zero check pallet a pallet a check a',
          prefix: 'weigh',
        );
        await play(Lesson.home, 'unbox next');
        expect(game.journey.finished, isTrue);

        // The second route exposes the manager's quote and sorting instead of photos.
        await tap(tester, 'lesson-return');
        await tap(tester, 'journey-open');
        await play(Lesson.desk, 'manager');
        await play(Lesson.item, 'black size-44 confirm');
        await play(Lesson.seller, 'next');
        await play(Lesson.tracking, 'other-a other-b next');
        await play(Lesson.request, 'no');
        await play(
          Lesson.terminal,
          'receipt-1 different clarify dock-2 reported-redirect',
          prefix: 'shift',
        );
        await play(Lesson.receiving, 'scan K-064 K-460');
        await play(Lesson.sorting, 'cell-0 cell-6 cell-8 cell-3');
        await play(Lesson.cart, 'cart-10 cart-9 cart-5 cart-1 cart-0');
        await play(Lesson.storage, 'cell-5 cell-4');
        await play(Lesson.night, 'sleep next');
        await play(Lesson.assembly, 'track-1 track-0 track-2 assemble');
        await play(Lesson.packing, 'cell-0 cell-1 cell-2 cell-0');
        await play(Lesson.density, 'volume-0 volume-2');
        await play(Lesson.dispatch, 'truck-1 truck-0 truck-1 truck-5');
        await play(
          Lesson.road,
          'stop delay eta field-0 field-0 field-2 deliver',
          prefix: 'carrier',
        );
        await play(Lesson.weigh, 'a zero a check a', prefix: 'weigh');
        await play(Lesson.home, 'unbox next');
        expect(game.journey.runs, 2);
        expect(
          find.text(lang == 'zh' ? '第2趟已送达' : 'Рейс №2 завершён'),
          findsOneWidget,
        );
        expect(seen, unorderedEquals(Lesson.values));
        expect(problems, isEmpty);
      });
    }
  }
}
