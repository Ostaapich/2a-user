import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/care_games.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/food.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/scene.dart';
import '../helpers/pixso_render.dart';

void main() {
  final screen = GlobalKey();
  setUpAll(() async {
    await loadPixsoFonts();
    // The headless Flutter test engine has no system fallback for Chinese.
    final cjk = File('/System/Library/Fonts/STHeiti Medium.ttc');
    if (Platform.isMacOS && cjk.existsSync()) {
      final face = FontLoader('CareTestCJK');
      face.addFont(cjk.readAsBytes().then(ByteData.sublistView));
      await face.load();
    }
  });
  int wins = 0;
  Finder control(String name) => find.byKey(ValueKey(name));

  void expectStageContrast(Color foreground, double minimum) {
    for (final surface in const [Color(0xfffff6e5), Color(0xffd6e6e2)]) {
      final ratio =
          (surface.computeLuminance() + .05) /
          (Color.alphaBlend(foreground, surface).computeLuminance() + .05);
      expect(
        ratio,
        greaterThanOrEqualTo(minimum),
        reason: '$foreground on $surface',
      );
    }
  }

  Future<void> open(
    WidgetTester tester,
    CareTask task, {
    bool premium = false,
    bool zh = false,
    bool reduced = false,
    bool scrolling = false,
    FoodId? selected,
  }) async {
    wins = 0;
    final dragon = MemoryImage(
      File('prototypes/korobysh/dragon.png').readAsBytesSync(),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        locale: Locale(zh ? 'zh' : 'ru'),
        theme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: 'Gilroy',
          fontFamilyFallback: const ['CareTestCJK'],
        ),
        home: Material(
          color: panel,
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.only(bottom: scrolling ? 620 : 0),
              child: RepaintBoundary(
                key: screen,
                child: SizedBox(
                  width: zh ? 450 : 288,
                  child: MediaQuery(
                    data: MediaQueryData(
                      disableAnimations: reduced,
                      textScaler: TextScaler.linear(zh ? 1.4 : 1),
                    ),
                    child: CareGame(
                      task: task,
                      dragon: Image(image: dragon),
                      onWin: () => wins++,
                      premiumFood: premium,
                      food: selected,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.runAsync(() => precacheImage(dragon, screen.currentContext!));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await savePixsoRender(
      tester,
      screen,
      'care-${task.name}-${zh ? "zh" : "ru"}',
    );
  }

  Future<void> tap(WidgetTester tester, String id) async {
    if (control(id).hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(control(id));
    }
    await tester.pumpAndSettle();
    await tester.tap(control(id));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Future<void> swipe(WidgetTester tester, Offset from, Offset to) async {
    final viewport = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(viewport.maxScrollExtent, greaterThan(0));
    final initialScroll = viewport.pixels;
    await tester.timedDragFrom(
      from,
      to - from,
      const Duration(milliseconds: 360),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 650));
    expect(viewport.pixels, initialScroll);
    expect(tester.takeException(), isNull);
  }

  testWidgets(
    'Deliver all three dishes by dragging, including a rejected drop',
    (tester) async {
      await open(tester, CareTask.feed, scrolling: true, premium: true);
      final menu = ['fish', 'rice', 'mango'];
      double x(String name) => tester.getCenter(control('order-$name')).dx;
      menu.sort((a, b) => x(a).compareTo(x(b)));
      Future<void> serve(String item) => swipe(
        tester,
        tester.getCenter(control('food-$item')),
        tester.getCenter(control('feed-dragon')),
      );
      await serve(menu[1]);
      expect(find.text('0 / 3'), findsOneWidget);
      for (final (i, dish) in menu.indexed) {
        await serve(dish);
        expect(find.text('${i + 1} / 3'), findsOneWidget);
        expect(wins, i == 2 ? 1 : 0);
      }
    },
  );

  testWidgets('Scrub all spots and rinse by swiping inside a scrolling sheet', (
    tester,
  ) async {
    await open(tester, CareTask.wash, scrolling: true);
    for (var i = 0; i < 5; i++) {
      final p = tester.getCenter(control('spot-$i'));
      final d = i.isEven ? const Offset(0, 28) : const Offset(28, 0);
      await swipe(tester, p - d, p + d);
    }
    expect(find.text('5 / 5'), findsOneWidget);
    final center = tester.getCenter(control('bath-dragon'));
    await swipe(tester, center, center + const Offset(0, 50));
    expect(wins, 0);
    await swipe(
      tester,
      center - const Offset(0, 80),
      center + const Offset(0, 80),
    );
    expect(wins, 1);
  });

  testWidgets('The food gallery paints all 12 treats and three basic meals', (
    tester,
  ) async {
    expect(FoodId.values, hasLength(12));
    expect(FoodId.values.first, FoodId.mango);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: screen,
            child: ColoredBox(
              color: panel,
              child: SizedBox(
                width: 500,
                child: Wrap(
                  children: [
                    for (final id in FoodId.values)
                      SizedBox.square(
                        dimension: 100,
                        child: FoodPicture(item: id),
                      ),
                    for (final id in Staple.values)
                      SizedBox.square(
                        dimension: 100,
                        child: StaplePicture(item: id),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FoodPicture), findsNWidgets(12));
    expect(tester.takeException(), isNull);
    await savePixsoRender(tester, screen, 'care-catalogue');
  });

  testWidgets('The equipped dessert is served instead of the default option', (
    tester,
  ) async {
    await open(
      tester,
      CareTask.feed,
      selected: FoodId.dragonFruit,
      premium: true,
    );
    expect(control('food-mango'), findsNothing);
    expect(control('food-dragonFruit'), findsOneWidget);
    final dishes = ['rice', 'fish', 'dragonFruit'];
    double x(String name) => tester.getCenter(control('order-$name')).dx;
    dishes.sort((a, b) => x(a).compareTo(x(b)));
    expect(dishes.last, 'dragonFruit');
    for (final id in dishes) {
      await tap(tester, 'food-$id');
    }
    await tap(tester, 'care-finish');
    expect(wins, 1);
  });

  for (final zh in [true, false]) {
    testWidgets(
      'Build an ordered lunch, correct an error and serve once. Premium = $zh',
      (tester) async {
        await open(tester, CareTask.feed, premium: zh, zh: zh);
        final menu = ['fish', 'rice', if (zh) 'mango' else 'eggs'];
        double x(String name) => tester.getCenter(control('order-$name')).dx;
        menu.sort((a, b) => x(a).compareTo(x(b)));
        if (zh) expect(menu.last, 'mango');
        expect(control('food-mango'), zh ? findsOneWidget : findsNothing);
        expect(control('care-finish'), findsNothing);
        await tap(tester, 'food-${menu[1]}');
        expect(find.text('0 / 3'), findsOneWidget);
        for (final food in menu) {
          await tap(tester, 'food-$food');
        }
        expect(find.text('3 / 3'), findsOneWidget);
        expect(wins, 0);
        await tester.tap(control('care-finish'));
        await tester.tap(control('care-finish'));
        await tester.pumpAndSettle();
        expect(wins, 1);
      },
    );
    testWidgets('Wash by touch and swipe, rinse once. Reduced motion = $zh', (
      tester,
    ) async {
      await open(tester, CareTask.wash, zh: zh, reduced: zh);
      expect(control('care-finish'), findsNothing);
      final start = tester.getCenter(control('spot-0'));
      final end = tester.getCenter(control('spot-1'));
      await tester.timedDragFrom(
        start,
        end - start,
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / 5'), findsOneWidget);
      for (var i = 2; i < 5; i++) {
        await tap(tester, 'spot-$i');
      }
      expect(wins, 0);
      await tap(tester, 'care-finish');
      expect(wins, 1);
    });
    testWidgets(
      'Recycle using taps and drag, retry a wrong bin. Chinese = $zh',
      (tester) async {
        await open(
          tester,
          CareTask.clean,
          zh: zh,
          reduced: zh,
          scrolling: true,
        );
        final bins = {
          'box': 'paper',
          'envelope': 'paper',
          'wrap': 'plastic',
          'bottle': 'plastic',
          'clip': 'metal',
          'can': 'metal',
        };
        for (var i = 0; i < 6; i++) {
          final item = bins.keys.singleWhere(
            (name) => control('waste-$name').evaluate().isNotEmpty,
          );
          final bin = bins.remove(item)!;
          final card = control('waste-$item');
          final label = tester.widget<Text>(
            find.descendant(of: card, matching: find.byType(Text)),
          );
          expectStageContrast(label.style!.color!, 4.5);
          final icons = tester.widgetList<Icon>(
            find.descendant(of: card, matching: find.byType(Icon)),
          );
          expect(icons, hasLength(2));
          for (final icon in icons) {
            expectStageContrast(icon.color!, 3);
          }
          if (item == 'box' && !zh) {
            await savePixsoRender(tester, screen, 'care-clean-box-ru');
          }
          if (i == 0 && zh) {
            await tap(tester, bin == 'paper' ? 'bin-metal' : 'bin-paper');
            expect(find.text('0 / 6'), findsOneWidget);
          }
          if (!zh || i.isEven) {
            final from = tester.getCenter(control('waste-$item'));
            final to = tester.getCenter(control('bin-$bin'));
            await swipe(tester, from, to);
          } else {
            await tap(tester, 'bin-$bin');
          }
          expect(find.text('${i + 1} / 6'), findsOneWidget);
          expect(wins, i == 5 ? 1 : 0);
        }
        final check = tester.widget<Icon>(
          find.byIcon(Icons.check_circle_outline_rounded),
        );
        expectStageContrast(check.color!, 3);
      },
    );
  }
  testWidgets('Closing an unfinished animation does not pay a reward', (
    tester,
  ) async {
    await open(tester, CareTask.wash);
    for (var i = 0; i < 5; i++) {
      await tap(tester, 'spot-$i');
    }
    await tester.tap(control('care-finish'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    expect(wins, 0);
    expect(tester.takeException(), isNull);
  });
}
