import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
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
    if (path.isEmpty) return;
    final font = FontLoader('PingFang SC');
    font.addFont(File(path).readAsBytes().then(ByteData.sublistView));
    await font.load();
  });
  for (final (language, width, scale, reduced) in [
    ('ru', 390.0, 1.0, false),
    ('ru', 320.0, 1.4, false),
    ('zh', 320.0, 1.25, true),
  ]) {
    testWidgets('Pack, adjust crate and pull seal $language $width', (
      tester,
    ) async {
      final screen = GlobalKey();
      final game = GameProgress();
      tester.platformDispatcher.localesTestValue = [Locale(language)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: reduced);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 844);
      addTearDown(tester.view.reset);

      Future<void> start(Lesson step) async {
        game.journey
          ..dismissed = true
          ..step = step;
        await tester.pumpWidget(
          RepaintBoundary(
            key: screen,
            child: WarehouseApp(key: ValueKey(step), game: game),
          ),
        );
        await tester.runAsync(() async {
          for (final image in [
            modelPreview('warehouse'),
            WarehouseArt.zoneSheet,
            WarehouseArt.hudSheet,
            const AssetImage('assets/korobysh/professions.png'),
          ]) {
            await precacheImage(image, screen.currentContext!);
          }
        });
        await tester.pumpAndSettle();
        await tap(tester, 'journey-open');
      }

      Future<void> shot(String name) => savePixsoRender(
        tester,
        screen,
        'packing-$language-${width.toInt()}-$name',
      );
      await start(Lesson.packing);
      await shot('belt');
      await tap(tester, 'lesson-cell-1');
      expect(game.journey.step, Lesson.packing);
      expect(
        find.text(
          language == 'ru' ? 'Толстовке хватит мягкой защиты.' : '卫衣只需要软包装。',
        ),
        findsOneWidget,
      );
      final freight = control('lesson-freight');
      Future<void> drag(int slot) async {
        final target = control('lesson-cell-$slot');
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        final gesture = await tester.startGesture(tester.getCenter(freight));
        await gesture.moveTo(tester.getCenter(target));
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await drag(2);
      expect(
        find.text(language == 'ru' ? 'Фарфоровая чашка' : '瓷杯'),
        findsOneWidget,
      );
      await shot('cup');
      await drag(0);
      await shot('motor');
      await drag(1);
      expect(game.journey.step, Lesson.density);
      await tap(tester, 'journey-close');
      await tap(tester, 'journey-open');
      await tap(tester, 'lesson-volume-0');
      expect(game.journey.step, Lesson.density);
      await shot('small');
      await tap(tester, 'lesson-volume-2');
      await shot('large');
      if (!reduced) {
        final correct = control('lesson-volume-1');
        await tester.tap(correct);
        await tester.pump();
        await tester.tap(correct);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(control('journey-close'));
        await tester.pumpAndSettle();
        expect(game.journey.step, Lesson.density);
        await tap(tester, 'journey-open');
      }
      final wall = control('lesson-wall');
      await tester.ensureVisible(wall);
      await tester.pumpAndSettle();
      final bounds = tester.getRect(wall);
      final move = await tester.startGesture(
        bounds.centerRight - Offset(bounds.width * .15, 0),
      );
      await move.moveBy(Offset(-bounds.width * .12, 0));
      await tester.pump();
      await move.moveTo(bounds.center);
      await tester.pump();
      await move.up();
      await tester.pumpAndSettle();
      expect(game.journey.step, Lesson.dispatch);

      await start(Lesson.home);
      final seal = control('lesson-unbox');
      await tester.ensureVisible(seal);
      await tester.pumpAndSettle();
      await shot('home');
      await tester.drag(seal, const Offset(-90, 0));
      await tester.pumpAndSettle();
      expect(seal, findsOneWidget);
      final r = tester.getRect(seal);
      await tester.dragFrom(
        r.centerLeft + const Offset(58, 0),
        Offset(r.width * .6, 0),
      );
      await tester.pumpAndSettle();
      expect(seal, findsNothing);
      expect(control('lesson-next'), findsOneWidget);
      expect(game.xp, 0);
      expect(game.coins, 0);
    });
  }
}
