import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/shift_game.dart';

import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  for (final lang in ['ru', 'zh']) {
    testWidgets('Courier follows the waybill across replays in $lang', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 568);
      addTearDown(tester.view.reset);
      final receipts = <int>{};
      final docks = <int>{};
      final turns = <int>{};
      final photos = <bool>{};
      final decisions = <bool>{};
      final replies = <bool>{};

      Finder action(String id) => find.byKey(ValueKey('shift-$id'));
      int matchingSlot(String id, String value) => [
        for (var i = 0; i < 3; i++)
          if (find
              .descendant(of: action('$id-$i'), matching: find.text(value))
              .evaluate()
              .isNotEmpty)
            i,
      ].single;
      Future<void> tap(String id) async {
        expect(
          tester.getSize(find.byType(DeliveryLesson)).height,
          lessThanOrEqualTo(388),
          reason: id,
        );
        expect(action(id).hitTestable(), findsOneWidget, reason: id);
        await tester.tap(action(id));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      for (var variant = 0; variant < 12; variant++) {
        final parcel = JourneyParcel(variant);
        final wrong = parcel.misrouted;
        final address = lang == 'ru'
            ? 'Чайная, ${parcel.house} · ворота ${parcel.gate}'
            : '茶叶路${parcel.house}号 · ${parcel.gate}号门';
        var wins = 0;
        await tester.pumpWidget(
          WidgetsApp(
            color: const Color(0xffffffff),
            locale: Locale(lang),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: const [GlobalWidgetsLocalizations.delegate],
            builder: (_, _) => DefaultTextStyle(
              style: const TextStyle(fontFamily: 'Gilroy'),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: DeliveryLesson(
                  stage: variant + 1,
                  parcel: parcel,
                  onWin: () => wins++,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(parcel.track), findsNWidgets(2));
        final slip = matchingSlot('receipt', parcel.track);
        receipts.add(slip);
        await tap('receipt-${(slip + 1) % 3}');
        expect(matchingSlot('receipt', parcel.track), slip);
        await tap('receipt-$slip');
        expect(find.text(address), findsNWidgets(wrong ? 1 : 2));
        photos.add(tester.getCenter(action('same')).dx < 160);
        await tap(wrong ? 'same' : 'different');
        await tap(wrong ? 'different' : 'same');
        decisions.add(tester.getCenter(action('queue')).dx < 160);
        await tap(wrong ? 'queue' : 'clarify');
        await tap(wrong ? 'clarify' : 'queue');
        if (wrong) {
          final dock = matchingSlot('dock', address);
          docks.add(dock);
          await tap('dock-${(dock + 1) % 3}');
          await tap('dock-$dock');
          expect(
            find.text(lang == 'ru' ? 'Ждём сканирования' : '等待扫码'),
            findsOneWidget,
          );
        } else {
          for (var turn = 0; turn < 5; turn++) {
            expect(find.text(parcel.track), findsWidgets);
            if (find.text(parcel.track).evaluate().length == 2) {
              turns.add(turn);
              await tap('other');
              await tap('scan');
              break;
            }
            await tap('other');
          }
          await tap('report');
        }
        expect(find.text(parcel.track), findsOneWidget);
        replies.add(
          tester.getCenter(action('reported-scan')).dy <
              tester.getCenter(action('reported-redirect')).dy,
        );
        await tap(wrong ? 'reported-scan' : 'reported-redirect');
        expect(wins, 0);
        await tap(wrong ? 'reported-redirect' : 'reported-scan');
        expect(wins, 1);
      }
      expect(receipts, {0, 1, 2});
      expect(docks, {0, 1, 2});
      expect(turns, {0, 1, 2, 3, 4});
      for (final orders in [photos, decisions, replies]) {
        expect(orders, {true, false});
      }
    });
  }
}
