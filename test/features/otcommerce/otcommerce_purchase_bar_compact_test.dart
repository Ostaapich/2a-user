import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_actions.dart';

void main() {
  for (final width in [320.0, 440.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets(
        'purchase panel stays two rows with reachable actions at $width / $scale',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 740);
          addTearDown(tester.view.reset);
          var added = 0;
          await tester.pumpWidget(
            MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: OtcommerceProductPurchaseBar(
                      priceCny: 100,
                      startingPriceCny: null,
                      quantity: 120,
                      label: 'В корзину',
                      onPressed: () => added++,
                      busy: false,
                      added: false,
                      hasCartScope: true,
                      selectionLabel:
                          'Очень длинное название выбранной модели и размера',
                      stock: 1000000,
                      minimum: 10,
                    ),
                  ),
                ),
              ),
            ),
          );
          final selector = find.byKey(
            const ValueKey('product-purchase-surface'),
          );
          final cart = find.byKey(const ValueKey('otcommerce-add-to-cart'));
          final surface = find.byKey(
            const ValueKey('product-purchase-surface'),
          );
          expect(
            tester.getSize(surface).height,
            lessThanOrEqualTo(scale == 1 ? 80 : 100),
          );
          expect(tester.getSize(cart).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(selector).height, greaterThanOrEqualTo(48));
          expect(
            find.text('Очень длинное название выбранной модели и размера'),
            findsNothing,
          );
          expect(find.text(' · 120 шт.'), findsNothing);
          final details = find.byKey(const ValueKey('purchase-stock-minimum'));
          expect(
            tester.widget<Text>(details).data,
            'Доступно: 1000000 шт. · от 10 шт.',
          );
          expect(tester.widget<Text>(details).maxLines, 1);
          expect(
            find.descendant(of: surface, matching: find.byType(TextButton)),
            findsNothing,
          );
          await tester.tap(cart);
          expect(added, 1);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
