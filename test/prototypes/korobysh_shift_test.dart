import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/shift_game.dart';

Finder _target(String id) => find.byKey(ValueKey('shift-$id'));

Future<void> _open(
  WidgetTester tester,
  VoidCallback win, {
  bool photoFirst = false,
  int stage = 1,
  bool zh = false,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(zh ? 'zh' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(scale),
            disableAnimations: scale > 1,
          ),
          child: SingleChildScrollView(
            child: SizedBox(
              width: 248,
              child: ShiftGame(
                stage: stage,
                onWin: win,
                photoFirst: photoFirst,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, String id) async {
  final item = _target(id);
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> _sequence(WidgetTester tester, String keys) async {
  for (final id in keys.split(' ')) {
    await _tap(tester, id);
  }
}

void main() {
  testWidgets(
    'Incorrect courier delivery, a real queue and client bins must all be resolved before winning',
    (tester) async {
      var wins = 0;
      await _open(tester, () => wins++);
      await _tap(tester, 'receipt-2');
      expect(find.textContaining('другая коробка'), findsOneWidget);
      await _tap(tester, 'receipt-1');
      expect(find.text('Чайная, 12 · ворота 2'), findsOneWidget);
      expect(find.text('Чайная, 13 · ворота 2'), findsOneWidget);
      await _tap(tester, 'same');
      expect(_target('clarify'), findsNothing);
      await _sequence(tester, 'different queue');
      expect(_target('dock-2'), findsNothing);
      await _sequence(tester, 'clarify dock-0');
      expect(_target('reported-redirect'), findsNothing);
      await _sequence(tester, 'dock-2 reported-scan');
      expect(find.textContaining('Сканирования ещё не было'), findsOneWidget);
      await _sequence(tester, 'reported-redirect receipt-0');
      expect(find.text('Чайная, 12 · ворота 2'), findsNWidgets(2));
      await _sequence(tester, 'different same clarify');
      expect(_target('barcode'), findsNothing);
      await _sequence(tester, 'queue scan');
      expect(find.textContaining('На ленте · 1/3'), findsOneWidget);
      await tester.fling(_target('barcode'), const Offset(-95, 0), 600);
      await tester.pumpAndSettle();
      expect(find.textContaining('На ленте · 2/3'), findsOneWidget);
      await _sequence(tester, 'other other');
      expect(find.textContaining('На ленте · 3/3'), findsOneWidget);
      await tester.drag(_target('barcode'), const Offset(95, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('· Принято'), findsOneWidget);
      await _sequence(tester, 'report reported-redirect');
      expect(_target('parcel'), findsNothing);
      await _tap(tester, 'reported-scan');
      expect(wins, 0);
      expect(find.text('Приняли сегодня'), findsOneWidget);
      await _sequence(
        tester,
        'cell-0 cell-2 cell-0 cell-1 cell-0 pick-1 ship-today',
      );
      expect(find.text('23:59'), findsOneWidget);
      await _tap(tester, 'assemble');
      expect(wins, 0);
      await _sequence(tester, 'tomorrow assemble assemble');
      expect(wins, 1);
    },
  );

  testWidgets(
    'Photo entrance in Chinese, order flipped on level two, neighbouring gate of the same building',
    (tester) async {
      var wins = 0;
      await _open(
        tester,
        () => wins++,
        photoFirst: true,
        stage: 2,
        zh: true,
        scale: 1.8,
      );
      expect(find.text('今天已完成拍照报告'), findsOneWidget);
      await _sequence(
        tester,
        'cell-1 cell-0 cell-1 cell-2 cell-1 cell-0 pick-0 ship-today tomorrow assemble',
      );
      expect(wins, 0);
      await _sequence(
        tester,
        'receipt-2 same queue other other scan report reported-scan',
      );
      await _tap(tester, 'receipt-0');
      expect(find.text('茶叶路23号 · 3号门'), findsOneWidget);
      expect(find.text('茶叶路23号 · 4号门'), findsOneWidget);
      await _sequence(
        tester,
        'different clarify dock-0 reported-redirect reported-redirect',
      );
      expect(wins, 1);
      await _open(
        tester,
        () => wins++,
        photoFirst: true,
        stage: 3,
        zh: true,
        scale: 1.8,
      );
      expect(find.text('1/7'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
