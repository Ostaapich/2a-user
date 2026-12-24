import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_ui.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import '../../helpers/pixso_render.dart';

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

  testWidgets('Finishing a lesson survives turning off animation mid-move', (
    tester,
  ) async {
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final passed = <Lesson>[];
    for (final (step, actions) in [
      (Lesson.photo, ['lesson-shot', 'lesson-shot', 'lesson-shot']),
      (
        Lesson.cart,
        [
          for (int cell in [4, 5, 1, 2, 3]) 'lesson-cart-$cell',
        ],
      ),
      (
        Lesson.dispatch,
        [
          for (int cell in [0, 4, 3]) 'lesson-truck-$cell',
        ],
      ),
    ]) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: false);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: LessonBoard(
              key: ValueKey(step),
              step: step,
              game: GameProgress(),
              practice: false,
              saveError: false,
              onPass: () => passed.add(step),
              onClose: () {},
              onAlbum: () {},
              replay: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final action in actions) {
        final target = find.byKey(ValueKey(action));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.pumpAndSettle();
    }
    expect(passed, [Lesson.photo, Lesson.cart, Lesson.dispatch]);
  });

  for (final (lang, width, scale, still) in [
    ('ru', 390, 1.0, false),
    ('ru', 320, 1.3, true),
    ('zh', 320, 1.3, false),
  ]) {
    testWidgets('Floor games respond to swipes, undo and drag $lang $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(
        width.toDouble(),
        width == 320 ? 344 : 540,
      );
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final screen = GlobalKey();
      final passed = <Lesson>[];
      Finder key(String id) => find.byKey(ValueKey(id));
      Future<void> shot(String id) =>
          savePixsoRender(tester, screen, 'floor-$lang-$width-$id');
      Future<void> tap(String id) async {
        await tester.ensureVisible(key(id));
        await tester.pumpAndSettle();
        await tester.tap(key(id));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: id);
      }

      Future<void> mount(Lesson step) async {
        final game = GameProgress();
        game.journey.step = step;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(lang),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData(
              scaffoldBackgroundColor: const Color(0xffe9f3ee),
              fontFamily: 'Gilroy',
              fontFamilyFallback: const ['PingFang SC'],
            ),
            home: RepaintBoundary(
              key: screen,
              child: Scaffold(
                body: LessonBoard(
                  key: ValueKey(step),
                  step: step,
                  game: game,
                  practice: false,
                  saveError: false,
                  onPass: () => passed.add(step),
                  onClose: () {},
                  onAlbum: () {},
                  replay: () {},
                ),
              ),
            ),
          ),
        );
        await tester.runAsync(() async {
          await precacheImage(WarehouseArt.zoneSheet, screen.currentContext!);
          await precacheImage(
            const AssetImage('assets/korobysh/professions.png'),
            screen.currentContext!,
          );
        });
        await tester.pumpAndSettle();
        await shot(step.name);
      }

      await mount(Lesson.photo);
      await tap('lesson-shot');
      await tester.ensureVisible(key('lesson-viewfinder'));
      await tester.pumpAndSettle();
      await tester.drag(key('lesson-viewfinder'), const Offset(-230, 0));
      await tester.pumpAndSettle();
      expect(find.text('EU 39'), findsOneWidget);
      await shot('tag');
      await tap('lesson-shot');
      await tap('lesson-shot');
      expect(passed, [Lesson.photo]);
      await mount(Lesson.cart);
      await tap('lesson-cart-9');
      await tap('cart-reset');
      await tester.ensureVisible(key('lesson-cart-field'));
      await tester.pumpAndSettle();
      final pan = await tester.startGesture(
        tester.getCenter(key('lesson-cart-8')),
      );
      await pan.moveBy(const Offset(0, -20));
      await tester.pump();
      for (final i in [4, 5, 1, 2, 3]) {
        await pan.moveTo(tester.getCenter(key('lesson-cart-$i')));
        await tester.pumpAndSettle();
        if (i == 2) await shot('turn');
      }
      await pan.up();
      await tester.pumpAndSettle();
      expect(passed, [Lesson.photo, Lesson.cart]);
      await mount(Lesson.dispatch);
      await tap('truck-turn');
      await tap('lesson-truck-0');
      expect(key('loaded-0'), findsNothing);
      await tap('truck-turn');
      await tap('lesson-truck-0');
      await tap('lesson-truck-5');
      expect(key('loaded-1'), findsNothing);
      // Two taps can reach the enabled button before the next frame.
      await tester.ensureVisible(key('truck-undo'));
      await tester.pumpAndSettle();
      await tester.tap(key('truck-undo'));
      await tester.tap(key('truck-undo'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(key('loaded-0'), findsNothing);
      await tester.ensureVisible(key('truck-cargo'));
      await tester.pumpAndSettle();
      Future<void> load(int i) async {
        final pan = await tester.startGesture(
          tester.getCenter(key('truck-cargo')),
        );
        await pan.moveTo(tester.getCenter(key('lesson-truck-$i')));
        await tester.pumpAndSettle();
        await pan.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await load(1);
      expect(key('loaded-0'), findsOneWidget);
      await load(5);
      await shot('loaded');
      await load(0);
      expect(passed, [Lesson.photo, Lesson.cart, Lesson.dispatch]);
    });
  }
}
