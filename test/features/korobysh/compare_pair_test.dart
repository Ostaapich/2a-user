import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import '../../../prototypes/korobysh/main.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' show tap, control;

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (!kIsWeb) {
      const path = String.fromEnvironment('KOROBYSH_TEST_ZH_FONT');
      if (path.isNotEmpty) {
        final font = FontLoader('PingFang SC');
        font.addFont(File(path).readAsBytes().then(ByteData.sublistView));
        await font.load();
      }
    }
  });

  for (final (width, lang) in [(320, 'ru'), (390, 'ru'), (320, 'zh')]) {
    final prefix = lang == 'ru' ? 'return-$width' : 'return-$lang-$width';
    testWidgets(
      'Return requires two distinct mismatches and seller agreement $lang $width',
      (tester) async {
        tester.platformDispatcher.localesTestValue = [Locale(lang)];
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(
          width.toDouble(),
          width == 320 ? 568 : 844,
        );
        tester.platformDispatcher.textScaleFactorTestValue = width == 320
            ? 1.3
            : 1;
        tester.platformDispatcher.accessibilityFeaturesTestValue =
            FakeAccessibilityFeatures(disableAnimations: width == 320);
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
        );
        final screen = GlobalKey();
        final game = GameProgress();
        game.journey
          ..step = Lesson.defect
          ..dismissed = true
          ..requested = true;
        await tester.pumpWidget(
          RepaintBoundary(
            key: screen,
            child: WarehouseApp(game: game),
          ),
        );
        await tester.runAsync(() async {
          for (final asset in [
            const AssetImage('assets/korobysh/warehouse.png'),
            const AssetImage('assets/korobysh/professions.png'),
          ]) {
            await precacheImage(asset, screen.currentContext!);
          }
        });
        await tester.pumpAndSettle();
        await tap(tester, 'journey-open');
        Map<String, Object> visualOrder() =>
            tester
                    .widget<LiveScene>(find.byType(LiveScene))
                    .visualState['workshop']!
                as Map<String, Object>;
        expect(visualOrder()['white'], isTrue);
        expect(visualOrder()['size'], 39);
        await savePixsoRender(tester, screen, '$prefix-start');
        await tap(tester, 'lesson-compare-model');
        await tap(tester, 'lesson-compare-size');
        await tap(tester, 'lesson-compare-size');
        expect(control('lesson-return'), findsNothing);
        final color = control('lesson-compare-color');
        await tester.ensureVisible(color);
        await tester.pumpAndSettle();
        await tester.drag(color, const Offset(82, 0));
        await tester.pumpAndSettle();
        expect(game.journey.step, Lesson.defect);
        expect(control('lesson-return').hitTestable(), findsOneWidget);
        await tester.pumpAndSettle();
        await savePixsoRender(tester, screen, '$prefix-report');
        await tap(tester, 'lesson-return');
        expect(find.text('EU 39'), findsNothing);
        expect(find.text('EU 42'), findsNWidgets(2));
        expect(visualOrder()['white'], isFalse);
        expect(visualOrder()['size'], 42);
        await savePixsoRender(tester, screen, '$prefix-swap');
        await tap(tester, 'lesson-next');
        expect(game.journey.step, Lesson.cart);
        expect(
          tester.widget<LiveScene>(find.byType(LiveScene)).replacementArrived,
          isFalse,
        );
        expect(game.coins, 0);
      },
    );
  }
}
