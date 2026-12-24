import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/extra_games.dart';

Finder keyed(String id) => find.byKey(ValueKey(id));

Future<void> setup(
  WidgetTester tester,
  bool dispatcher,
  VoidCallback finish, {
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
            child: ExtraGame(dispatcher: dispatcher, onWin: finish),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

IconData? symbol(WidgetTester tester, Finder cell) => tester
    .widget<Icon>(find.descendant(of: cell, matching: find.byType(Icon)).first)
    .icon;

void main() {
  testWidgets(
    'Remember faces, then match all six pairs by swiping and tapping',
    (tester) async {
      int wins = 0;
      await setup(tester, false, () => wins++);
      final byIcon = <IconData?, List<int>>{};
      for (int i = 0; i < 12; i++) {
        final cell = keyed('card-$i');
        if (i.isEven) {
          await tester.drag(cell, const Offset(42, 0));
        } else {
          await tester.tap(cell);
        }
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        (byIcon[symbol(tester, cell)] ??= []).add(i);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
      }
      expect(byIcon.length, 6);
      for (final pair in byIcon.values) {
        expect(pair.length, 2);
        if (symbol(tester, keyed('card-${pair.first}')) !=
            Icons.inventory_2_outlined) {
          continue;
        }
        for (final i in pair) {
          await tester.tap(keyed('card-$i'));
          await tester.pumpAndSettle();
        }
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(wins, 1);
      expect(find.text('Пары  6 / 6'), findsOneWidget);
      await tester.tap(keyed('card-0'));
      await tester.pumpAndSettle();
      expect(wins, 1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Swipes and accessible taps sort parcels, a miss never advances the queue',
    (tester) async {
      var wins = 0;
      await setup(tester, true, () => wins++, zh: true);
      final item = keyed('dispatch-parcel');
      const icons = [
        Icons.headphones_outlined,
        Icons.watch_outlined,
        Icons.camera_alt_outlined,
      ];
      for (int i = 0; i < 10; i++) {
        final index = icons.indexOf(symbol(tester, item)!);
        expect(index, inInclusiveRange(0, 2));
        if (i == 1) {
          await tester.tap(keyed('gate-${(index + 1) % 3}'));
          await tester.pump(const Duration(milliseconds: 350));
          await tester.pumpAndSettle();
          expect(find.text('得分  5'), findsOneWidget);
          expect(find.text('已发货  1 / 10'), findsOneWidget);
        }
        final gate = keyed('gate-$index');
        if (i.isEven) {
          await tester.dragFrom(
            tester.getCenter(item),
            tester.getCenter(gate) - tester.getCenter(item),
          );
        } else {
          await tester.tap(gate);
        }
        await tester.pump(const Duration(milliseconds: 360));
        await tester.pumpAndSettle();
        expect(find.text('已发货  ${i + 1} / 10'), findsOneWidget);
      }
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('得分  130'), findsOneWidget);
      expect(wins, 1);
      await tester.tap(keyed('gate-0'));
      await tester.pumpAndSettle();
      expect(wins, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
