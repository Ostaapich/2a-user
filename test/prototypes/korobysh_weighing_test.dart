import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/weighing_game.dart';

Finder key(String id) => find.byKey(ValueKey('weigh-$id'));

Future<void> open(
  WidgetTester tester,
  int stage,
  VoidCallback win, {
  bool zh = false,
  bool reduced = false,
  double width = 320,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(),
      locale: Locale(zh ? 'zh' : 'ru'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('ru'), Locale('zh')],
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: SingleChildScrollView(
              child: MediaQuery(
                data: MediaQueryData(
                  disableAnimations: reduced,
                  textScaler: TextScaler.linear(scale),
                ),
                child: WeighingGame(stage: stage, onWin: win),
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

Future<void> tap(WidgetTester tester, String ids) async {
  for (final id in ids.split(' ')) {
    await tester.ensureVisible(key(id));
    await tester.tap(key(id));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: id);
  }
}

Future<void> drag(WidgetTester tester, String id, String target) async {
  await tester.drag(
    key(id),
    tester.getCenter(key(target)) - tester.getCenter(key(id)),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

String weight(WidgetTester tester) => tester.widget<Text>(key('reading')).data!;

void main() {
  testWidgets(
    'Pallet: inspect Moscow scales, check the manifest, then record each box at home',
    (tester) async {
      int wins = 0;
      await open(tester, 1, () => wins++);
      expect(weight(tester), '22,5 кг');
      expect(find.text('20 кг'), findsOneWidget);
      await tap(tester, 'check');
      expect(find.textContaining('Вес не сходится'), findsOneWidget);
      await tap(tester, 'pallet');
      expect(find.textContaining('Сначала сними'), findsOneWidget);
      expect(weight(tester), '22,5 кг');
      await tap(tester, 'zero');
      expect(weight(tester), '22,5 кг');
      await drag(tester, 'a', 'rack');
      expect(weight(tester), '13,9 кг');
      await drag(tester, 'b', 'rack');
      expect(weight(tester), '2,5 кг');
      await drag(tester, 'pallet', 'rack');
      expect(weight(tester), '0 кг');
      await drag(tester, 'b', 'scale');
      await drag(tester, 'a', 'scale');
      expect(weight(tester), '20 кг');
      await tap(tester, 'check');
      expect(weight(tester), '0 кг');
      await tap(tester, 'check');
      expect(wins, 0);
      await drag(tester, 'a', 'scale');
      await tap(tester, 'b');
      expect(weight(tester), '8,6 кг');
      await tap(tester, 'check');
      expect(key('a'), findsNothing);
      await tap(tester, 'b check');
      expect(find.textContaining('8,6 кг + 11,4 кг = 20 кг'), findsOneWidget);
      expect(wins, 0);
      await tester.tap(key('check'));
      await tester.tap(key('check'));
      await tester.pumpAndSettle();
      await tap(tester, 'check');
      expect(wins, 1);
    },
  );

  testWidgets(
    'Empty scales require zeroing, occupied scales cannot be zeroed',
    (tester) async {
      int wins = 0;
      await open(tester, 2, () => wins++, width: 248);
      await tap(tester, 'a b');
      expect(weight(tester), '0,8 кг');
      await tap(tester, 'a b check');
      expect(wins, 0);
      expect(find.textContaining('Вес не сходится'), findsOneWidget);
      await tap(tester, 'a b zero');
      expect(weight(tester), '0 кг');
      await tap(tester, 'b a check b check a check check');
      expect(wins, 1);
    },
  );

  testWidgets(
    'Unlisted parcel, snow and combined inspections, reduced motion and large Chinese text',
    (tester) async {
      int wins = 0;
      final paths = {
        3: 'stranger',
        4: 'a b snow b a',
        5: 'a b pallet zero a b',
        6: 'stranger a b pallet a b',
        7: 'a b snow zero a b',
        8: 'stranger a b snow zero b a',
        9: 'a b pallet a b',
      };
      for (final entry in paths.entries) {
        await open(
          tester,
          entry.key,
          () => wins++,
          zh: true,
          reduced: true,
          width: 248,
          scale: 1.4,
        );
        expect(find.text('仓库'), findsOneWidget);
        await tap(tester, entry.value);
        expect(find.text('回家复称'), findsOneWidget, reason: 'stage ${entry.key}');
        await tap(tester, 'check a check b check check');
        expect(wins, entry.key - 2);
      }
    },
  );

  testWidgets(
    'A missed drop preserves the parcel, stage change resets the inspection',
    (tester) async {
      int wins = 0;
      await open(tester, 1, () => wins++, width: 450);
      await tester.drag(key('a'), const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(weight(tester), '22,5 кг');
      await tap(tester, 'a b');
      await open(tester, 3, () => wins++, width: 450);
      expect(key('stranger'), findsOneWidget);
      expect(key('pallet'), findsNothing);
      expect(wins, 0);
    },
  );
}
