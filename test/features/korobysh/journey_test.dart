import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_album.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_ui.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/warehouse_save.dart';
import '../../../prototypes/korobysh/main.dart';
import '../../helpers/pixso_render.dart';
import '../../prototypes/korobysh_test.dart' show control, open, tap;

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
  test(
    'Stories restore at each fork. Duplicate callbacks and practice give no coins',
    () {
      var game = GameProgress()..serverRewards = true;
      for (final way in PurchaseWay.values) {
        game.journey.restart();
        game.journey.way = way;
        game.journey.missingCode = way == PurchaseWay.self;
        game.journey.requested = way != PurchaseWay.shop;
        final seen = <Lesson>{};
        while (!game.journey.finished) {
          final step = game.journey.step;
          expect(seen.add(step), isTrue);
          game.passLesson(step);
          final next = game.journey.step;
          game.passLesson(step);
          game = GameProgress.decode(game.encode())..serverRewards = true;
          expect(game.journey.step, next);
          expect(game.journey.way, way);
        }
        expect(seen.contains(Lesson.noCode), way == PurchaseWay.self);
        expect(seen.contains(Lesson.address), way == PurchaseWay.self);
        expect(seen.contains(Lesson.sorting), way == PurchaseWay.shop);
        expect(seen.contains(Lesson.defect), way != PurchaseWay.shop);
        game.passLesson(Lesson.finish);
        expect(game.coins, 0);
        expect(game.pendingRewards, isFalse);
        expect(game.xp, 20);
      }
      expect(game.journey.runs, 3);
      expect(Profession.values.where(game.journey.unlocked), hasLength(7));
    },
  );
  test('Shop clothing replaces an album outfit on purchase and toggle', () {
    final game = GameProgress()
      ..complete(Need.food)
      ..complete(Need.fun)
      ..complete(Need.bath)
      ..passLesson(Lesson.desk)
      ..passLesson(Lesson.item);
    game.journey.outfit = Profession.buyer;
    expect(game.buy(Goods.glasses), isTrue);
    expect(game.journey.outfit, isNull);
    expect(game.uses(Goods.glasses), isTrue);
    game.journey.outfit = Profession.buyer;
    game.toggle(Goods.glasses);
    expect(game.journey.outfit, isNull);
    expect(game.uses(Goods.glasses), isFalse);
    game.journey.outfit = Profession.buyer;
    game.toggle(Goods.glasses);
    expect(game.journey.outfit, isNull);
    expect(game.uses(Goods.glasses), isTrue);
  });
  test('Old, damaged and different code saves are isolated', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final old = jsonDecode(GameProgress().encode()) as Map<String, dynamic>
      ..remove('journey');
    final first = WarehouseSave(prefs, 'agent.user.1');
    await first.save(jsonEncode(old));
    final game = await first.restore();
    expect(game.journey.invite, isTrue);
    game.passLesson(Lesson.desk);
    game.passLesson(Lesson.item);
    game.journey.outfit = Profession.buyer;
    final damaged = jsonDecode(game.encode()) as Map<String, dynamic>
      ..['coins'] = '?';
    await first.save(jsonEncode(damaged));
    final recovered = await first.restore();
    expect(recovered.journey.outfit, Profession.buyer);
    expect(recovered.journey.step, Lesson.seller);
    expect(
      (await WarehouseSave(prefs, 'agent.user.2').restore()).journey.invite,
      isTrue,
    );
    final invalid = GameProgress.decode(
      jsonEncode({
        ...old,
        'journey': {'step': 'missing', 'outfit': 'gold'},
      }),
    );
    expect(invalid.journey.step, Lesson.desk);
    expect(invalid.journey.outfit, isNull);
  });

  testWidgets(
    'Skip, resume, retry, map and outfits persist without changing daily tasks',
    (tester) async {
      final game = GameProgress();
      late String saved;
      await open(
        tester,
        const Size(390, 844),
        game: game,
        save: (data) async {
          saved = data;
        },
      );
      await tap(tester, 'journey-skip');
      expect(GameProgress.decode(saved).journey.invite, isFalse);
      await tap(tester, 'journey-open');
      await tap(tester, 'lesson-manager');
      await tap(tester, 'lesson-confirm');
      expect(game.journey.step, Lesson.item);
      await tap(tester, 'lesson-black');
      await tap(tester, 'lesson-size-42');
      await tap(tester, 'lesson-confirm');
      await tap(tester, 'journey-map');
      await tap(tester, 'practice-item');
      await tap(tester, 'lesson-black');
      await tap(tester, 'lesson-size-44');
      await tap(tester, 'lesson-confirm');
      await tap(tester, 'lesson-return');
      expect(GameProgress.decode(saved).journey.step, Lesson.seller);
      await tap(tester, 'album-link');
      await tap(tester, 'outfit-gold');
      expect(game.journey.outfit, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'outfit-buyer');
      expect(GameProgress.decode(saved).journey.outfit, Profession.buyer);
      await tap(tester, 'outfit-buyer');
      expect(GameProgress.decode(saved).journey.outfit, isNull);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, 'journey-open');
      expect(
        tester.widget<LiveScene>(find.byType(LiveScene)).lesson,
        Lesson.seller,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(control('journey-open'), findsOneWidget);
      expect(game.xp, 0);
    },
  );

  testWidgets(
    'Scan, correct the owner and drag parcels without advancing the story',
    (tester) async {
      final game = GameProgress();
      await open(tester, const Size(390, 844), game: game);
      final before = game.journey.encode();
      await tap(tester, 'tab-receiving');
      await tap(tester, 'drill-receiving');
      await tester.drag(control('lesson-scan'), const Offset(125, 0));
      await tester.pumpAndSettle();
      await tap(tester, 'lesson-K-170');
      expect(control('lesson-again'), findsNothing);
      await tap(tester, 'lesson-K-107');
      await tap(tester, 'lesson-again');
      expect(control('lesson-scan'), findsOneWidget);
      await tap(tester, 'journey-close');
      await tap(tester, 'tab-sorting');
      await tap(tester, 'drill-sorting');
      for (final index in [2, 4, 8]) {
        final cargo = control('rack-cargo');
        final target = control('lesson-cell-$index');
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        final drag = await tester.startGesture(tester.getCenter(cargo));
        await drag.moveTo(tester.getCenter(target));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
      }
      await tap(tester, 'lesson-again');
      await tap(tester, 'lesson-cell-6');
      await tap(tester, 'lesson-cell-8');
      await tap(tester, 'lesson-cell-3');
      await tap(tester, 'lesson-return');
      await tap(tester, 'tab-storage');
      await tap(tester, 'drill-storage');
      await tap(tester, 'lesson-cell-5');
      await tap(tester, 'lesson-again');
      await tap(tester, 'lesson-cell-5');
      expect(control('lesson-return'), findsNothing);
      await tap(tester, 'lesson-cell-4');
      await tap(tester, 'lesson-return');
      final saved = GameProgress.decode(game.encode()).journey;
      expect(saved.encode()..remove('practised'), before);
      expect(saved.invite, isTrue);
      for (final step in [Lesson.sorting, Lesson.receiving, Lesson.storage]) {
        expect(saved.mastered(step), isTrue);
      }
      expect(game.xp, 0);
      expect(game.coins, 0);
    },
  );

  testWidgets('A rack hint applies only to the current crate', (tester) async {
    final game = GameProgress()..skillMode = SkillMode.master;
    game.journey
      ..step = Lesson.noCode
      ..missingCode = true
      ..dismissed = true;
    await open(tester, const Size(320, 568), game: game);
    await tap(tester, 'journey-open');
    LiveScene scene() => tester.widget<LiveScene>(find.byType(LiveScene));
    expect(scene().rackHint, isFalse);
    await tap(tester, 'lesson-cell-0');
    expect(scene().rackHint, isTrue);
    await tap(tester, 'lesson-cell-2');
    expect(game.journey.step, Lesson.sorting);
    expect(scene().rackHint, isFalse);
    await tap(tester, 'lesson-cell-1');
    expect(scene().rackHint, isTrue);
    await tap(tester, 'lesson-cell-2');
    expect(scene().sortingRound, 1);
    expect(scene().rackHint, isFalse);
  });

  testWidgets('Third cart layout can be solved, wrong load can be reset', (
    tester,
  ) async {
    final game = GameProgress();
    game.journey
      ..step = Lesson.cart
      ..dismissed = true
      ..runs = 2;
    await open(tester, const Size(320, 568), game: game);
    await tap(tester, 'journey-open');
    for (final i in [4, 1, 5, 6, 7, 11]) {
      await tap(tester, 'lesson-cart-$i');
    }
    expect(game.journey.step, Lesson.storage);
    await tap(tester, 'journey-close');
    game.journey.step = Lesson.dispatch;
    await tap(tester, 'journey-open');
    await tap(tester, 'lesson-truck-3');
    await tap(tester, 'truck-reset');
    for (final i in [0, 3, 4]) {
      await tap(tester, 'lesson-truck-$i');
    }
    expect(game.journey.step, Lesson.road);
  });

  for (final (width, height, scale) in [
    (320.0, 568.0, 1.4),
    (440.0, 956.0, 1.0),
    (1024.0, 768.0, 1.0),
  ]) {
    for (final language in ['ru', 'zh']) {
      testWidgets('Sticker details fit the album $language $width', (
        tester,
      ) async {
        final bottom = width == 440 ? 34.0 : 0.0;
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, height);
        tester.view.padding = FakeViewPadding(
          top: width == 440 ? 62 : 0,
          bottom: bottom,
        );
        addTearDown(tester.view.reset);
        tester.platformDispatcher.localesTestValue = [Locale(language)];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final screen = GlobalKey();
        final game = GameProgress()
          ..passLesson(Lesson.desk)
          ..passLesson(Lesson.item);
        await tester.pumpWidget(
          RepaintBoundary(
            key: screen,
            child: WarehouseApp(game: game),
          ),
        );
        await tester.runAsync(
          () => precacheImage(
            const AssetImage('assets/korobysh/professions.png'),
            screen.currentContext!,
          ),
        );
        await tester.pumpAndSettle();
        await tap(tester, 'album-link');
        for (final role in [Profession.buyer, Profession.gold]) {
          await tap(tester, 'sticker-${role.index}');
          final sheet = control('sticker-sheet');
          final close = control('sticker-close');
          final expectedWidth = width.clamp(0, 630);
          expect(tester.getSize(sheet).width, expectedWidth);
          expect(tester.getCenter(sheet).dx, closeTo(width / 2, 0.1));
          expect(tester.getSize(close).width, expectedWidth - 40);
          expect(
            tester.getBottomLeft(close).dy,
            lessThanOrEqualTo(height - bottom),
          );
          await savePixsoRender(
            tester,
            screen,
            'sticker-$language-${width.toInt()}-${role.name}',
          );
          await tap(tester, 'sticker-close');
          expect(sheet, findsNothing);
        }
      });
    }
  }

  for (final (language, width, height, scale) in [
    ('ru', 320, 568, 1.3),
    ('zh', 320, 568, 1.2),
    ('ru', 390, 844, 1.0),
    ('ru', 1024, 768, 1.0),
  ]) {
    testWidgets('Lesson layouts and album $language $width', (tester) async {
      tester.platformDispatcher.localesTestValue = [Locale(language)];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), height.toDouble());
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final screen = GlobalKey();
      final game = GameProgress();
      Future<void> shot(String id) =>
          savePixsoRender(tester, screen, 'journey-$language-$width-$id');
      await tester.pumpWidget(
        RepaintBoundary(
          key: screen,
          child: WarehouseApp(game: game),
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
      await shot('welcome');
      await tap(tester, 'journey-start');
      expect(
        find.text(language == 'ru' ? 'Моя первая посылка' : '我的第一个包裹'),
        findsOneWidget,
      );
      for (final step in Lesson.values) {
        game.journey.step = step;
        tester.element(find.byType(WarehouseGame)).markNeedsBuild();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: step.name);
        expect(tester.widget<LessonBoard>(find.byType(LessonBoard)).step, step);
        if (width == 390 ||
            [
              Lesson.desk,
              Lesson.photo,
              Lesson.cart,
              Lesson.road,
            ].contains(step)) {
          await shot(step.name);
        }
      }
      game.journey.restore({
        'runs': 5,
        'done': Lesson.values.map((e) => e.name).toList(),
        'step': 'finish',
      });
      await tap(tester, 'lesson-album');
      final items = journeyStickers(
        tester.element(find.byType(JourneyAlbum)),
        game,
      );
      expect(items, hasLength(80));
      expect(items.where((e) => e.earned).length, greaterThan(20));
      await shot('album');
    });
  }
}
