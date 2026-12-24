import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/shift_game.dart';

Finder _target(String id) => find.byKey(ValueKey('shift-$id'));

Future<void> _open(
  WidgetTester tester, {
  required int stage,
  required VoidCallback win,
  bool zh = false,
  ScrollController? controller,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(zh ? 'zh' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            textScaler: TextScaler.linear(zh ? 1.8 : 1.15),
            disableAnimations: zh,
          ),
          child: SizedBox(
            height: controller == null ? null : 320,
            child: SingleChildScrollView(
              controller: controller,
              child: SizedBox(
                width: 248,
                child: ShiftGame(stage: stage, photoFirst: true, onWin: win),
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

void main() {
  testWidgets('Do not combine client bins or release fresh photos early', (
    tester,
  ) async {
    var wins = 0;
    await _open(tester, stage: 1, win: () => wins++);
    expect(find.text('Фотоотчёт готов сегодня'), findsOneWidget);
    await _tap(tester, 'cell-1');
    expect(find.text('1/5'), findsOneWidget);
    final parcel = tester.getCenter(_target('parcel'));
    await tester.dragFrom(parcel, tester.getCenter(_target('cell-0')) - parcel);
    await tester.pumpAndSettle();
    for (final i in [2, 0, 1, 0]) {
      await _tap(tester, 'cell-$i');
    }
    expect(find.textContaining('#302'), findsNothing);
    expect(find.textContaining('#304'), findsNothing);
    await _tap(tester, 'ship-today');
    expect(find.textContaining('Кто-то остался на полке'), findsOneWidget);
    await tester.ensureVisible(_target('pick-1'));
    await tester.drag(_target('pick-1'), const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(find.text('В сборку сегодня · 1'), findsOneWidget);
    await _tap(tester, 'pick-0');
    await _tap(tester, 'pick-2');
    await _tap(tester, 'ship-today');
    expect(find.textContaining('С фото вернулась сегодня'), findsOneWidget);
    expect(find.textContaining('Сегодня только приняли'), findsOneWidget);
    expect(find.text('23:59'), findsNothing);
    await tester.ensureVisible(_target('pick-2'));
    await tester.drag(_target('pick-2'), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(find.textContaining('С фото вернулась сегодня'), findsOneWidget);
    expect(find.textContaining('Сегодня только приняли'), findsNothing);
    await _tap(tester, 'pick-0');
    await _tap(tester, 'ship-today');
    expect(find.text('В ячейке · #301 · #305'), findsOneWidget);
    await _tap(tester, 'assemble');
    expect(find.text('23:59'), findsOneWidget);
    await _tap(tester, 'tomorrow');
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text('2 декабря'), findsOneWidget);
    await _tap(tester, 'assemble');
    expect(_target('assemble'), findsNothing);
    expect(wins, 0);
  });

  testWidgets('Yesterday’s photo can go today, not just one eligible parcel', (
    tester,
  ) async {
    var wins = 0;
    await _open(tester, stage: 3, win: () => wins++, zh: true);
    for (final i in [2, 1, 2, 0, 2, 1, 2]) {
      await _tap(tester, 'cell-$i');
    }
    expect(find.textContaining('昨天已完成拍照报告'), findsOneWidget);
    await _tap(tester, 'pick-1');
    await _tap(tester, 'ship-today');
    expect(_target('tomorrow'), findsNothing);
    await _tap(tester, 'pick-3');
    await _tap(tester, 'ship-today');
    expect(find.text('已加入打包单 · 2'), findsOneWidget);
    await tester.ensureVisible(find.text('23:59'));
    await tester.drag(find.text('23:59'), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(find.text('00:00'), findsOneWidget);
    await _tap(tester, 'assemble');
    expect(_target('assemble'), findsNothing);
    expect(wins, 0);
  });

  testWidgets('A short viewport starts the next job at its heading', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _open(tester, stage: 2, win: () {}, zh: true, controller: controller);
    for (final i in [1, 0, 1, 2, 1, 0]) {
      await _tap(tester, 'cell-$i');
    }
    await _tap(tester, 'pick-0');
    await _tap(tester, 'ship-today');
    await _tap(tester, 'tomorrow');
    await tester.ensureVisible(_target('assemble'));
    expect(controller.offset, greaterThan(0));
    await _tap(tester, 'assemble');
    expect(controller.offset, 0);
  });
}
