import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/freight_games.dart';

Finder key(String name) => find.byKey(ValueKey(name));

Future<void> open(
  WidgetTester tester, {
  required bool crane,
  required VoidCallback win,
  bool zh = false,
  double width = 288,
  bool reduced = false,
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
            child: SingleChildScrollView(
              child: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: FreightGame(crane: crane, onWin: win),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> tap(WidgetTester tester, String id) async {
  await tester.ensureVisible(key(id));
  await tester.tap(key(id));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> transfer(WidgetTester tester, int weight, String area) async {
  final tile = key('parcel-$weight');
  final before = tester.getCenter(tile);
  await tester.drag(tile, tester.getCenter(key(area)) - before);
  await tester.pumpAndSettle();
  expect(find.descendant(of: key(area), matching: tile), findsOneWidget);
}

void main() {
  testWidgets(
    'Crane miss, interrupted hold and three consecutive accurate releases',
    (tester) async {
      int wins = 0;
      await open(tester, crane: true, win: () => wins++);
      final stage = key('crane-stage');
      await tap(tester, 'crane-stage');
      expect(find.textContaining('Груз вернули'), findsOneWidget);
      final cancelled = await tester.startGesture(tester.getCenter(stage));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await cancelled.cancel();
      await tester.pumpAndSettle();
      expect(find.text('0 / 3'), findsOneWidget);
      for (final hold in [700, 620, 545]) {
        final hand = await tester.startGesture(tester.getCenter(stage));
        await tester.pump();
        await tester.pump(Duration(milliseconds: hold));
        await hand.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      expect(wins, 1);
      await tap(tester, 'crane-stage');
      expect(wins, 1);
    },
  );

  testWidgets('Accessible crane positioning in Chinese with motion disabled', (
    tester,
  ) async {
    int wins = 0;
    await open(
      tester,
      crane: true,
      win: () => wins++,
      reduced: true,
      zh: true,
      width: 450,
    );
    expect(find.text('向右移动'), findsOneWidget);
    for (final step in [1, -1, 1]) {
      for (int i = 0; i < 4; i++) {
        await tap(tester, 'nudge-$step');
      }
      expect(find.text('可以放下'), findsOneWidget);
      await tap(tester, 'lower');
    }
    expect(wins, 1);
  });

  testWidgets('Manual crane follows a drag to the target', (tester) async {
    await open(tester, crane: true, win: () => fail('Should still be playing'));
    await tap(tester, 'assist');
    final center = tester.getCenter(key('crane-stage'));
    await tester.dragFrom(center - const Offset(90, 0), const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(find.text('1 / 3'), findsOneWidget);
  });

  testWidgets(
    'Scales allow correcting overweight and three exact combinations',
    (tester) async {
      var wins = 0;
      await open(tester, crane: false, win: () => wins++);
      await transfer(tester, 8, 'tray');
      await transfer(tester, 7, 'tray');
      expect(find.text('Уберите 2 кг'), findsOneWidget);
      await transfer(tester, 7, 'stock');
      expect(find.text('Добавьте 5 кг'), findsOneWidget);
      await transfer(tester, 5, 'tray');
      expect(find.text('Вес совпал'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pumpAndSettle();
      expect(find.text('0 кг / 19 кг'), findsOneWidget);
      for (final w in [3, 4, 5, 7]) {
        await tap(tester, 'parcel-$w');
      }
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('0 кг / 17 кг'), findsOneWidget);
      for (final w in [2, 7, 8]) {
        await tap(tester, 'parcel-$w');
      }
      await tester.pump(const Duration(seconds: 1));
      expect(wins, 1);
      await tap(tester, 'parcel-7');
      expect(wins, 1);
    },
  );

  testWidgets('Scales accept alternate solutions by tap in Chinese', (
    tester,
  ) async {
    int wins = 0;
    await open(
      tester,
      crane: false,
      win: () => wins++,
      zh: true,
      width: 450,
      reduced: true,
    );
    for (final w in [2, 4, 7]) {
      await tap(tester, 'parcel-$w');
    }
    expect(find.text('0 千克 / 19 千克'), findsOneWidget);
    for (final w in [4, 7, 8]) {
      await tap(tester, 'parcel-$w');
    }
    expect(find.text('0 千克 / 17 千克'), findsOneWidget);
    for (final w in [4, 5, 8]) {
      await tap(tester, 'parcel-$w');
    }
    expect(wins, 1);
  });

  testWidgets('Disposing during an exact weighing discards the pending order', (
    tester,
  ) async {
    await open(tester, crane: false, win: () => fail('Disposed'));
    await tap(tester, 'parcel-8');
    await tap(tester, 'parcel-5');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
