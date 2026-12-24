import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/puzzle_games.dart';

Finder key(String name) => find.byKey(ValueKey(name));

Future<void> open(
  WidgetTester tester, {
  required bool loading,
  required VoidCallback win,
  bool zh = false,
  double width = 288,
  bool reduced = false,
  bool accessible = false,
  double? height,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(zh ? 'zh' : 'ru'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ru'), Locale('zh')],
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            height: height,
            child: SingleChildScrollView(
              child: MediaQuery(
                data: MediaQueryData(
                  disableAnimations: reduced,
                  accessibleNavigation: accessible,
                ),
                child: PuzzleGame(loadingBay: loading, onWin: win),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String name) async {
  await tester.ensureVisible(key(name));
  await tester.tap(key(name));
  await tester.pump();
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 16; i++) {
    await tester.pump(const Duration(milliseconds: 240));
  }
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets(
    'Rapid loading commands respect the edges and the falling cargo',
    (tester) async {
      await open(tester, loading: true, win: () {}, accessible: true);
      await tester.tap(key('left'));
      await tester.tap(key('left'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(key('landing-30'), findsOneWidget);
      await tester.tap(key('drop'));
      await tester.tap(key('turn'));
      await settle(tester);
      expect(find.text('Грузы  8'), findsOneWidget);
      expect(key('landing-26'), findsOneWidget);
      expect(key('landing-32'), findsNothing);
    },
  );

  testWidgets('Rotate freight and clear five rows with seven loads', (
    tester,
  ) async {
    var wins = 0;
    await open(tester, loading: true, win: () => wins++);
    expect(find.text('Грузы  9'), findsOneWidget);
    expect(key('drop'), findsNothing);
    await tap(tester, 'controls');
    for (final (x, rotate) in [
      (0, false),
      (3, true),
      (0, false),
      (1, false),
      (3, true),
      (0, true),
      (3, false),
    ]) {
      if (rotate) await tap(tester, 'turn');
      await tap(tester, 'cell-$x');
      await tap(tester, 'drop');
      await tap(tester, 'drop');
      await settle(tester);
    }
    expect(wins, 1);
    expect(find.text('Ряды  5 / 5'), findsOneWidget);
    await tap(tester, 'drop');
    await settle(tester);
    expect(wins, 1);
  });

  testWidgets('Crowd the bay in ZH, lose and restart', (tester) async {
    await open(
      tester,
      loading: true,
      win: () => fail('Unexpected win'),
      zh: true,
      width: 450,
      reduced: true,
      accessible: true,
    );
    for (final x in [0, 0, 0, 2, 2, 4, 1, 4, 0]) {
      await tap(tester, 'cell-$x');
      await tap(tester, 'drop');
      await settle(tester);
    }
    expect(find.text('再来一次'), findsOneWidget);
    await tap(tester, 'retry');
    expect(find.text('货物  9'), findsOneWidget);
    await tap(tester, 'left');
    await tap(tester, 'right');
    await tap(tester, 'drop');
    await settle(tester);
    expect(find.text('货物  8'), findsOneWidget);
  });

  testWidgets('Swipe one tile vertically inside a scrollable sheet', (
    tester,
  ) async {
    await open(tester, loading: false, win: () {}, height: 335);
    final scroll = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(scroll.maxScrollExtent, greaterThan(0));
    await tester.drag(key('cell-7'), const Offset(0, -49));
    await settle(tester);
    expect(scroll.pixels, 0);
    expect(find.text('Ходы  9'), findsOneWidget);
    expect(find.text('Очки  0 / 240'), findsNothing);
    await tester.drag(
      find.byType(LinearProgressIndicator),
      const Offset(0, -100),
    );
    await tester.pumpAndSettle();
    expect(scroll.pixels, greaterThan(0));
  });

  testWidgets('An outward swipe cannot wrap onto a different row', (
    tester,
  ) async {
    await open(tester, loading: false, win: () {}, zh: true);
    await tester.drag(key('cell-5'), const Offset(50, 0));
    await settle(tester);
    expect(find.text('步数  10'), findsOneWidget);
    await tester.drag(key('cell-5'), const Offset(-80, 0));
    await settle(tester);
    expect(find.text('步数  9'), findsOneWidget);
  });

  testWidgets(
    'Drag a load, rotate the next one by touch, swipe down to clear a row',
    (tester) async {
      await open(tester, loading: true, win: () {}, height: 340);
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable))
          .position;
      expect(scroll.maxScrollExtent, greaterThan(0));
      expect(key('freight-1'), findsOneWidget);
      expect(key('landing-31'), findsOneWidget);
      final drag = await tester.startGesture(tester.getCenter(key('cell-1')));
      await drag.moveBy(const Offset(-48, 0));
      await tester.pump();
      expect(key('freight-0'), findsOneWidget);
      expect(key('landing-30'), findsOneWidget);
      expect(key('landing-33'), findsNothing);
      await drag.up();
      await tester.pump();
      expect(find.text('Грузы  9'), findsOneWidget);
      await tester.drag(key('cell-0'), const Offset(0, 85));
      await settle(tester);
      expect(key('freight-8'), findsOneWidget);
      await tester.tap(key('cell-2'));
      await tester.pump();
      expect(key('freight-8'), findsNothing);
      expect(key('freight-4'), findsOneWidget);
      await tester.drag(key('cell-3'), const Offset(48, 0));
      await tester.pump();
      expect(key('landing-35'), findsOneWidget);
      await tester.drag(key('cell-4'), const Offset(0, 120));
      await settle(tester);
      expect(find.text('Ряды  1 / 5'), findsOneWidget);
      expect(find.text('Грузы  7'), findsOneWidget);
      expect(scroll.pixels, 0);
    },
  );

  testWidgets('Cancelling a drag restores the original landing preview', (
    tester,
  ) async {
    await open(tester, loading: true, win: () {}, zh: true, reduced: true);
    final drag = await tester.startGesture(tester.getCenter(key('cell-1')));
    await drag.moveBy(const Offset(97, 0));
    await tester.pump();
    expect(key('freight-5'), findsOneWidget);
    await drag.cancel();
    await settle(tester);
    expect(key('freight-5'), findsNothing);
    expect(key('landing-31'), findsOneWidget);
    expect(find.text('货物  9'), findsOneWidget);
  });

  testWidgets('Only adjacent taps spend a move. Hints reach 240 points.', (
    tester,
  ) async {
    var wins = 0;
    await open(tester, loading: false, win: () => wins++);
    await tap(tester, 'cell-0');
    await tap(tester, 'cell-35');
    expect(find.text('Ходы  10'), findsOneWidget);
    for (var i = 0; i < 8 && wins == 0; i++) {
      await tap(tester, 'hint');
      final marked = <int>[];
      for (int index = 0; index < 36; index++) {
        final semantics = tester.widgetList<Semantics>(
          find.ancestor(
            of: key('cell-$index'),
            matching: find.byType(Semantics),
          ),
        );
        if (semantics.any((e) => e.properties.selected == true)) {
          marked.add(index);
        }
      }
      expect(marked, hasLength(2));
      for (final index in marked) {
        await tap(tester, 'cell-$index');
      }
      await settle(tester);
    }
    expect(wins, 1);
    await tap(tester, 'cell-0');
    await tap(tester, 'cell-1');
    await settle(tester);
    expect(wins, 1);
  });

  testWidgets('Leaving during a swap cancels settlement', (tester) async {
    await open(tester, loading: false, win: () => fail('Disposed'), zh: true);
    expect(find.text('提示'), findsOneWidget);
    await tap(tester, 'cell-1');
    await tap(tester, 'cell-7');
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
