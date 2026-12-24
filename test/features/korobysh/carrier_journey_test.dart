import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/carrier_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/scene.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  for (final width in [320, 390]) {
    testWidgets('Carrier radio, log and report fit at $width', (tester) async {
      var wins = 0;
      final image = GlobalKey();
      await tester.pumpApp(
        DefaultTextStyle(
          style: const TextStyle(fontFamily: 'Gilroy'),
          child: Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              child: RepaintBoundary(
                key: image,
                child: Container(
                  color: panel,
                  width: width - 26.0,
                  padding: const EdgeInsets.all(10),
                  child: CarrierGame(
                    journey: true,
                    stage: 1,
                    haptics: false,
                    onWin: () => wins++,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Finder target(String name) => find.byKey(ValueKey('carrier-$name'));
      Future<void> act(String id) async {
        final action = target(id);
        final height = tester.getSize(find.byType(CarrierGame)).height;
        expect(height, lessThanOrEqualTo(width == 320 ? 340 : 430), reason: id);
        expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
        await savePixsoRender(tester, image, 'radio-$width-$id');
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      await act('stop');
      await act('rush');
      await act('tea');
      expect(target('tea'), findsNothing);
      await act('delay');
      await act('eta');
      await act('history');
      expect(find.textContaining('Казань.'), findsOneWidget);
      await act('next');
      expect(find.textContaining('Едет, Сахарок'), findsOneWidget);
      await act('next');
      await act('next');
      expect(find.textContaining('туман'), findsOneWidget);
      await tester.drag(target('messages'), const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(find.textContaining('завтра утром'), findsOneWidget);
      await act('previous');
      await act('history');
      await act('deliver');
      expect(wins, 0);
      await act('field-0');
      await act('field-2');
      await act('field-2');
      await act('deliver');
      expect(wins, 1);
    });
  }
}
