import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_badges.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_album.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_progress.dart';

void main() {
  const raw = {
    'clientCodeId': 1,
    'shippedGrams': 49999,
    'shipments': 4,
    'tracks': 20,
    'received': 15,
    'photos': 2,
  };
  FreightProgress parse(Object? body) =>
      FreightProgress.fromJson(body, clientCodeId: 1);

  test('Strict scope and exact thresholds for all five sets', () {
    for (final key in raw.keys) {
      expect(() => parse({...raw}..remove(key)), throwsFormatException);
      for (final v in [null, '1', -1, 1.5, true]) {
        expect(() => parse({...raw, key: v}), throwsFormatException);
      }
    }
    expect(() => parse({...raw, 'clientCodeId': 2}), throwsFormatException);
    final a = parse(raw);
    final b = parse({...raw, 'shippedGrams': 50000});
    expect(a.unlocked(FreightSeries.weight), 3);
    expect(b.unlocked(FreightSeries.weight), 4);
    expect(b.earned, a.earned + 1);
    expect(FreightProgress.total, 50);
    expect(
      parse({for (final key in raw.keys) key: 0, 'clientCodeId': 1}).earned,
      0,
    );
    expect(
      parse({
        for (final key in raw.keys) key: 1000000,
        'clientCodeId': 1,
      }).earned,
      50,
    );
  });
  for (final zh in [false, true]) {
    testWidgets('Expandable album 320x568 x1.3, zh=$zh', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          locale: Locale(zh ? 'zh' : 'ru'),
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: FreightAlbum(progress: parse(raw)),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(zh ? '还差 1 克' : 'Ещё 1 г'), findsOneWidget);
      expect(
        find.text(zh ? '49.999 公斤 / 50 公斤' : '49,999 кг / 50 кг'),
        findsOneWidget,
      );
      for (final s in FreightSeries.values) {
        final button = find.byKey(ValueKey('series-${s.name}'));
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        final title = s.badges.last.title(tester.element(button));
        expect(find.text(title), findsOneWidget);
        await tester.ensureVisible(find.text(title));
        await tester.pumpAndSettle();
        expect(find.text(title).hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  }
}
