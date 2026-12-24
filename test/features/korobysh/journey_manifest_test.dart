import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_ui.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  test('Training completes missing branches without altering the parcel', () {
    var game = GameProgress();
    expect(game.journey.learnedInPractice(Lesson.noCode), isTrue);
    expect(game.journey.learnedInPractice(Lesson.noCode), isFalse);
    expect(game.journey.learnedInPractice(Lesson.finish), isFalse);
    game = GameProgress.decode(game.encode());
    expect(game.journey.invite, isTrue);
    expect(game.journey.started, isFalse);
    game.beginJourney();
    game.journey.requested = true;
    while (!game.journey.finished) {
      if (game.journey.step == Lesson.packing) game.journey.skipHelping();
      game.passLesson(game.journey.step);
    }
    expect(game.journey.unlocked(Profession.gold), isFalse);
    expect(game.journey.mastered(Lesson.packing), isFalse);
    expect(game.journey.mastered(Lesson.noCode), isTrue);
    for (final step in [Lesson.packing, Lesson.address, Lesson.sorting]) {
      expect(game.journey.learnedInPractice(step), isTrue);
    }
    game = GameProgress.decode(game.encode());
    expect(game.journey.unlocked(Profession.gold), isTrue);
    expect(game.journey.finished, isTrue);
    expect(game.journey.runs, 1);
    expect(game.journey.requested, isTrue);
    expect(game.journey.missingCode, isFalse);
    expect(game.xp, 20);
    expect(game.coins, 0);
  });

  for (final (lang, title, chapter) in [
    ('ru', 'Продолжить · Заказ без сюрпризов', 'Первая покупка'),
    ('zh', '继续 · 核对订单', '第一次购物'),
  ]) {
    testWidgets('Journey shortcut restores the next task · $lang', (
      tester,
    ) async {
      setPhone(tester);
      final game = GameProgress()
        ..beginJourney()
        ..passLesson(Lesson.desk);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(lang),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru'), Locale('zh')],
          home: Scaffold(
            body: RouteLink(
              game: GameProgress.decode(game.encode()),
              open: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      expect(find.textContaining(chapter), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  test('Older waybills retain required tea and clear it on a new trip', () {
    final route = Journey()..restore({'variant': 1, 'step': 'density'});
    expect(route.extra, ParcelExtra.tea);
    route.restart();
    expect(route.extra, ParcelExtra.none);
    route.restore({'variant': 0, 'step': 'density'});
    expect(route.extra, ParcelExtra.none);
    route.restore({'variant': 1, 'step': 'assembly'});
    expect(route.extra, ParcelExtra.none);
  });

  test('Photo reveals mistakes, but never changes a seller’s contents', () {
    final outcomes = <(bool, int)>{};
    for (var i = 0; i < 8; i++) {
      final parcel = JourneyParcel.practice(i);
      outcomes.add((parcel.practiceRequested, parcel.mismatches.length));
      expect(parcel.wrongAtHome(requested: true), isFalse);
      expect(
        parcel.wrongAtHome(requested: false),
        parcel.mismatches.isNotEmpty,
      );
    }
    for (final requested in [true, false]) {
      for (final mistakes in [0, 1, 2]) {
        expect(outcomes, contains((requested, mistakes)));
      }
    }
  });

  testWidgets('Matching photos pass once with no exchange on double tap', (
    tester,
  ) async {
    setPhone(tester);
    var wins = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LessonBoard(
            step: Lesson.defect,
            practice: true,
            replayIndex: 2,
            game: GameProgress(),
            onPass: () => fail('Practice changed the story'),
            onPracticePassed: () => wins++,
            practiceAward: 'Открытка дня получена',
            replay: () {},
            onClose: () {},
            onAlbum: () {},
            saveError: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final match = find.byKey(const ValueKey('lesson-match'));
    await tester.tap(match);
    await tester.tap(match);
    await tester.pumpAndSettle();
    expect(wins, 1);
    expect(find.text('Открытка дня получена'), findsOneWidget);
    expect(find.byKey(const ValueKey('lesson-again')), findsOneWidget);
  });

  for (final (extra, variant, kg, litres) in const [
    (ParcelExtra.none, 0, '1,4', 12),
    (ParcelExtra.backpack, 0, '2,2', 20),
    (ParcelExtra.tea, 1, '1,9', 16),
  ]) {
    testWidgets('The same parcel survives a restart · ${extra.name}', (
      tester,
    ) async {
      setPhone(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      var game = GameProgress();
      game.journey
        ..step = Lesson.assembly
        ..runs = variant;
      final parcel = JourneyParcel(variant, extra: extra);
      var opened = 0;
      Future<void> show() => mount(tester, game, opened: () => opened++);
      Future<void> press(String id) => tap(tester, 'lesson-$id');
      await show();
      await press('track-0');
      if (extra != ParcelExtra.none) await press('track-${extra.index}');
      expect(find.textContaining('$kg кг · $litres л'), findsOneWidget);
      await press('assemble');
      game = GameProgress.decode(game.encode());
      expect(game.journey.extra, extra);
      await show();
      await press('skip-packing');
      expect(game.journey.mastered(Lesson.packing), isFalse);
      await show();
      expect(find.textContaining('$kg кг, $litres л'), findsOneWidget);
      await press('volume-${parcel.boxSizes.indexOf(litres)}');
      expect(game.journey.step, Lesson.dispatch);
      game.journey.step = Lesson.weigh;
      await show();
      expect(find.text(parcel.code), findsOneWidget);
      expect(find.text('$kg кг'), findsOneWidget);
      expect(find.byKey(const ValueKey('weigh-b')), findsNothing);
      await tap(tester, 'weigh-a');
      await tap(tester, variant == 0 ? 'weigh-pallet' : 'weigh-zero');
      if (extra == ParcelExtra.tea) {
        await tap(tester, 'weigh-check');
        expect(find.text('Верни коробку на весы.'), findsOneWidget);
      }
      for (final id in ['a', 'check', 'a']) {
        await tap(tester, 'weigh-$id');
      }
      expect(game.journey.step, Lesson.home);
      await show();
      await press('unbox');
      expect(opened, 1);
      expect(find.textContaining('$kg кг · $litres л'), findsOneWidget);
      expect(find.textContaining('Кроссовки'), findsOneWidget);
      expect(
        find.textContaining('рюкзак'),
        extra == ParcelExtra.backpack ? findsOneWidget : findsNothing,
      );
      expect(
        find.textContaining('чай'),
        extra == ParcelExtra.tea ? findsOneWidget : findsNothing,
      );
      await press('next');
      await show();
      expect(
        find.textContaining('Рюкзак остался на полке'),
        extra == ParcelExtra.none ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('The unselected tea is still on the shelf at the end', (
    tester,
  ) async {
    setPhone(tester);
    final game = GameProgress();
    game.journey
      ..step = Lesson.finish
      ..runs = 2;
    await mount(tester, game);
    expect(find.textContaining('Чай остался на полке'), findsOneWidget);
    expect(find.text('Рейс №2 завершён'), findsOneWidget);
  });

  for (final skill in [SkillMode.experienced, SkillMode.master]) {
    testWidgets('Cart pick-ups and guided truck · ${skill.name}', (
      tester,
    ) async {
      setPhone(tester);
      final game = GameProgress()..skillMode = skill;
      game.journey.step = Lesson.cart;
      await mount(tester, game);
      await tap(tester, 'cart-hint');
      for (final cell in [4, 0, 4, 5, 9, 10, 11, 7, 3]) {
        await tap(tester, 'lesson-cart-$cell');
      }
      expect(game.journey.step, Lesson.storage);
      game.journey.step = Lesson.dispatch;
      await mount(tester, game);
      await tap(tester, 'truck-hint');
      final cells = skill == SkillMode.master ? [0, 2, 4, 3, 6] : [0, 3, 4, 6];
      for (final cell in cells) {
        await tap(tester, 'lesson-truck-$cell');
      }
      expect(game.journey.step, Lesson.road);
    });
  }
}

void setPhone(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 568);
  addTearDown(tester.view.reset);
}

Future<void> mount(
  WidgetTester tester,
  GameProgress game, {
  VoidCallback? opened,
}) async {
  final step = game.journey.step;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: LessonBoard(
          key: ValueKey(step),
          step: step,
          practice: false,
          game: game,
          onPass: () => game.passLesson(step),
          replay: () {},
          onClose: () {},
          onAlbum: () {},
          saveError: false,
          onParcelOpened: opened,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String id) async {
  final target = find.byKey(ValueKey(id));
  expect(target.hitTestable(), findsOneWidget, reason: id);
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}
