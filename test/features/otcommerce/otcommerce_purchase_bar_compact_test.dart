import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_actions.dart';

void main() {
  for (final width in [320.0, 440.0]) {
    for (final scale in [1.0, 1.5]) {
      testWidgets('store action stays reachable at $width / $scale', (
        tester,
      ) async {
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
                    label: 'Выбрать вариант',
                    actionLabel: 'Выбрать вариант и добавить в корзину',
                    onPressed: () => added++,
                    busy: false,
                  ),
                ),
              ),
            ),
          ),
        );
        final cart = find.byKey(const ValueKey('otcommerce-add-to-cart'));
        expect(tester.getSize(cart).width, width - 32);
        expect(tester.getSize(cart).height, greaterThanOrEqualTo(48));
        expect(find.text('Выбрать вариант'), findsOneWidget);
        await tester.tap(cart);
        expect(added, 1);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
