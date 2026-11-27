import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_variants.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_price_filter.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_quantity_editor.dart';

OtcommerceProduct _product() => OtcommerceProduct.fromJson({
  'provider': '1688',
  'id': '123',
  'title': 'Варианты',
  'priceCny': 10,
  'configuredItems': [
    for (final color in ['Red', 'Blue'])
      {
        'id': 'sku-$color',
        'priceCny': color == 'Red' ? 10 : 20,
        'quantity': 10,
        'options': [
          {
            'propertyId': 'color',
            'valueId': color,
            'name': 'Цвет',
            'value': color,
            'imageUrl': 'https://example.com/$color.jpg',
          },
        ],
      },
  ],
});

void main() {
  testWidgets(
    'option expansion opens fullscreen without selecting and preserves quantity on return',
    (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      OtcommerceVariantSelection? result;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async => result =
                      await showBlurredModalBottomSheet<
                        OtcommerceVariantSelection
                      >(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => OtcommerceVariantPicker(
                          product: _product(),
                          initialSelection: const {'color': 'Red'},
                          initialQuantity: 2,
                          imageBuilder: (_, _) =>
                              const ColoredBox(color: Colors.orange),
                        ),
                      ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(find.text('Выберите значение в каждом разделе'), findsNothing);
      final zoom = find.byKey(const ValueKey('variant-zoom-color-Blue'));
      final choice = find.byKey(const ValueKey('variant-choice-color-Blue'));
      expect(tester.getTopLeft(zoom).dx, lessThan(tester.getCenter(choice).dx));
      expect(tester.getTopLeft(zoom).dy, lessThan(tester.getCenter(choice).dy));
      await tester.tap(zoom);
      await tester.pumpAndSettle();
      expect(find.byType(PhotoViewerScreen), findsOneWidget);
      expect(find.byTooltip('Закрыть просмотр'), findsOneWidget);
      expect(find.text('2 / 2'), findsOneWidget);
      expect(result, isNull);
      await tester.tap(find.byTooltip('Закрыть просмотр'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(
              find.byKey(const ValueKey('variant-quantity-edit')),
            )
            .child,
        isA<Text>(),
      );
      expect(find.text('2'), findsOneWidget);
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();
      expect(result?.options, {'color': 'Red'});
      expect(result?.quantity, 2);
      expect(result?.imageUrl, 'https://example.com/Red.jpg');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'purchase confirmation is an accessible cart icon with no visible cart wording',
    (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtcommerceVariantPicker(
              product: _product(),
              initialSelection: const {'color': 'Red'},
              initialQuantity: 1,
              purchaseIntent: true,
              imageBuilder: (_, _) => const ColoredBox(color: Colors.orange),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.shopping_cart_outlined), findsOneWidget);
      expect(find.byTooltip('В корзину'), findsOneWidget);
      expect(find.text('В корзину'), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsNothing);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const ValueKey('variant-confirm')))
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('catalog and filter sheets have no close crosses', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OtcommerceCategorySheet(
            provider: OtcommerceMarketplace.alibaba1688,
            categories: const [],
            loadCategories: () async => [],
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: OtcommercePriceFilter())),
    );
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('quantity modal remains dismissible without a close cross', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showOtcommerceQuantityEditor(context, quantity: 1),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('quantity-editor-input')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
