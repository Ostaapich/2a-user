import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/route_game.dart';

const _routes = {
  20: [20, 21, 22, 23, 18, 13, 12, 11, 6, 1, 2, 3, 4],
  0: [0, 1, 2, 3, 8, 13, 12, 11, 16, 17, 18, 23, 24],
  24: [24, 23, 22, 21, 20, 15, 10, 11, 6, 7, 8, 3, 2, 1, 0],
  4: [4, 9, 14, 19, 18, 17, 12, 7, 6, 5, 10, 15, 20],
};

Finder key(String name) => find.byKey(ValueKey(name));

List<int> itinerary() => _routes.entries
    .singleWhere((e) => key('truck-${e.key}').evaluate().isNotEmpty)
    .value;

Future<void> open(
  WidgetTester tester,
  VoidCallback onWin, {
  int round = 0,
  bool zh = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(zh ? 'zh' : 'ru'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ru'), Locale('zh')],
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: zh ? 450 : 288,
            child: RouteGame(key: ValueKey(round), onWin: onWin),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String target) async {
  await tester.ensureVisible(key(target));
  await tester.pumpAndSettle();
  await tester.tap(key(target));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'One continuous drag, quick swipes, blocked roads and backtracking',
    (tester) async {
      var wins = 0;
      await open(tester, () => wins++);
      for (int i = 0; i < 3 && itinerary().first != 20; i++) {
        await tap(tester, 'next-map');
      }
      Offset center(int n) => tester.getCenter(key('road-$n'));
      final gesture = await tester.startGesture(center(20));
      Future<void> slide(int n) async {
        await gesture.moveTo(center(n));
        await tester.pump(const Duration(milliseconds: 90));
      }

      await slide(23);
      expect(key('truck-23'), findsOneWidget);
      expect(find.text('Осталось ходов  9'), findsOneWidget);
      await slide(18);
      expect(find.text('Посылки  1 / 2'), findsOneWidget);
      await slide(23);
      expect(find.text('Посылки  0 / 2'), findsOneWidget);
      await slide(21);
      await slide(11);
      expect(key('truck-21'), findsOneWidget);
      expect(find.textContaining('Проезд закрыт'), findsOneWidget);
      await slide(21);
      for (final target in [23, 13, 11, 1, 4]) {
        await slide(target);
      }
      await gesture.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(wins, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Vertical van movement owns the drag but other tiles allow scrolling',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 370);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await open(tester, () => fail('No delivery expected'));
      for (int i = 0; i < 3 && itinerary().first != 20; i++) {
        await tap(tester, 'next-map');
      }
      final scroll = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      final first = scroll.pixels;
      await tester.drag(key('road-20'), const Offset(0, -57));
      await tester.pumpAndSettle();
      expect(key('truck-15'), findsOneWidget);
      expect(scroll.pixels, first);
      await tester.drag(key('road-22'), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(scroll.pixels, greaterThan(first));
      expect(key('truck-15'), findsOneWidget);
    },
  );

  testWidgets('All four maps allow one delivery at the exact limit', (
    tester,
  ) async {
    for (final entry in _routes.entries) {
      var wins = 0;
      await open(tester, () => wins++, round: entry.key);
      for (int i = 0; i < 3 && itinerary().first != entry.key; i++) {
        await tap(tester, 'next-map');
      }
      final route = itinerary();
      expect(route, entry.value);
      await tap(tester, 'road-${route.last}');
      expect(key('truck-${entry.key}'), findsOneWidget);
      for (final to in route.skip(1)) {
        await tap(tester, 'road-$to');
        expect(key('truck-$to'), findsOneWidget);
      }
      expect(find.text('Груз доставлен!'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, 'undo');
      await tap(tester, 'road-${route.last}');
      expect(wins, 1);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Dead end, undo, and restart stay playable in Chinese', (
    tester,
  ) async {
    await open(tester, () => fail('No delivery expected'), zh: true);
    final route = itinerary();
    for (int i = 1; i < route.length; i++) {
      await tap(tester, 'road-${route[i % 2]}');
    }
    expect(find.text('步数用完了，请撤销或重新开始。'), findsOneWidget);
    await tap(tester, 'undo');
    expect(find.text('剩余步数  1'), findsOneWidget);
    await tap(tester, 'restart');
    expect(key('truck-${route.first}'), findsOneWidget);
    expect(find.text('剩余步数  ${route.length - 1}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
