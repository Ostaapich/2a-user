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
    testWidgets('Choose variants and bundle available items $language $width', (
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
        'order-$language-${width.toInt()}-$name',
      );
      Future<void> press(String id) => tap(tester, 'lesson-$id');
      await start(Lesson.item);
      await press('plus');
      await press('confirm');
      expect(game.journey.step, Lesson.item);
      await tester.drag(control('lesson-shoe'), const Offset(85, 0));
      await tester.pumpAndSettle();
      await press('confirm');
      expect(game.journey.step, Lesson.item);
      await press('size-42');
      await press('confirm');
      expect(game.journey.step, Lesson.item);
      await shot('error');
      await press('minus');
      await shot('order');
      await press('confirm');
      expect(game.journey.step, Lesson.seller);
      await start(Lesson.assembly);
      await press('track-2');
      await press('assemble');
      expect(game.journey.step, Lesson.assembly);
      final box = control('lesson-box');
      Future<void> move(int id) async {
        await tester.ensureVisible(box);
        await tester.pumpAndSettle();
        final item = control('lesson-track-$id');
        final drag = await tester.startGesture(tester.getCenter(item));
        await drag.moveTo(tester.getCenter(box));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
      }

      await move(1);
      await press('assemble');
      expect(game.journey.step, Lesson.assembly);
      await move(0);
      await shot('bundle');
      await press('track-1');
      await move(2);
      await shot('locked');
      expect(
        find.text(
          language == 'ru'
              ? 'Чай приняли сегодня. Добавить можно завтра.'
              : '茶叶今天才入库，明天可寄。',
        ),
        findsOneWidget,
      );
      await press('assemble');
      expect(game.journey.step, Lesson.packing);
      expect(game.coins, 0);
    });
  }
}
