import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/shift_game.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  for (final width in [320, 390, 440]) {
    testWidgets('Delivery fits at $width even on retries and accepts swipes', (
      tester,
    ) async {
      var changes = 0;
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
                  color: warehousePaper,
                  width: width.toDouble(),
                  padding: const EdgeInsets.all(12),
                  child: DeliveryLesson(
                    stage: 1,
                    onStepChanged: () => changes++,
                    onWin: () => wins++,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() async {
        for (final sheet in [
          WarehouseArt.zoneSheet,
          const AssetImage('assets/korobysh/professions.png'),
        ]) {
          await precacheImage(sheet, image.currentContext!);
        }
      });
      await tester.pumpAndSettle();

      Finder target(String name) => find.byKey(ValueKey('shift-$name'));
      Future<void> act(String id, int step, {double? swipe}) async {
        final action = target(id);
        final height = tester.getSize(find.byType(DeliveryLesson)).height;
        expect(height, lessThanOrEqualTo(400), reason: id);
        expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
        if (swipe == null) {
          await savePixsoRender(tester, image, 'delivery-$width-$id');
          await tester.tap(action);
        } else {
          await tester.drag(action, Offset(swipe, 0));
        }
        await tester.pumpAndSettle();
        expect(changes, step, reason: id);
        expect(tester.takeException(), isNull);
      }

      expect(find.bySemanticsLabel(RegExp('Шаг 1 из 5')), findsOneWidget);
      await act('receipt-2', 0);
      await act('receipt-0', 1);
      await act('different', 1);
      await act('same', 2);
      await act('clarify', 2);
      await act('queue', 3);
      await act('scan', 3);
      await act('barcode', 3, swipe: -95);
      await act('other', 3);
      await act('barcode', 4, swipe: 95);
      await act('report', 5);
      expect(find.bySemanticsLabel(RegExp('Шаг 5 из 5')), findsOneWidget);
      await act('reported-redirect', 5);
      expect(wins, 0);
      await act('reported-scan', 5);
      await act('reported-scan', 5);
      expect(wins, 1);
    });
  }
}
