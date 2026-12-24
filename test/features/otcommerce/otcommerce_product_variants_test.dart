import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_media.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_variants.dart';

Map<String, dynamic> _option(String property, String value) => {
  'propertyId': property,
  'valueId': value,
  'name': property == 'color' ? 'Цвет' : 'Размер',
  'value': value,
};
OtcommerceProduct _product() => OtcommerceProduct.fromJson({
  'provider': '1688',
  'id': '123',
  'title': 'Кроссовки',
  'priceCny': 30,
  'configuredItems': [
    {
      'id': 'red-s',
      'priceCny': 40,
      'quantity': 4,
      'options': [_option('color', 'Red'), _option('size', 'S')],
    },
    {
      'id': 'blue-m',
      'priceCny': 50,
      'quantity': 0,
      'options': [_option('color', 'Blue'), _option('size', 'M')],
    },
  ],
});

void main() {
  testWidgets('Tmall options keep long captions readable at 320 dp', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const label = 'Стилус второго поколения для планшета Pro 12.7';
    final product = OtcommerceProduct.fromJson({
      'provider': 'taobao',
      'id': '123',
      'title': 'Стилус',
      'isTmall': true,
      'configuredItems': [
        for (final name in [label, 'Зарядное устройство'])
          {
            'id': name,
            'priceCny': 45,
            'options': [
              {
                ..._option('color', name),
                'imageUrl': 'https://example.org/pen.jpg',
              },
            ],
          },
      ],
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              textScaler: TextScaler.linear(1.3),
            ),
            child: OtcommerceVariantPicker(
              product: product,
              initialSelection: const {},
              initialQuantity: 1,
              imageBuilder: (_, _) => const ColoredBox(color: Colors.blue),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Tmall'), findsOneWidget);
    final option = find.byKey(const ValueKey('variant-choice-color-$label'));
    final title = find.text(label);
    final bounds = tester.getRect(option);
    final text = tester.getRect(title);
    expect(text.top - bounds.top, greaterThanOrEqualTo(8));
    expect(bounds.bottom - text.bottom, greaterThanOrEqualTo(8));
    expect(tester.widget<Text>(title).maxLines, isNull);
    await tester.ensureVisible(title);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.done_rounded), findsOneWidget);
    expect(
      find.byKey(const ValueKey('variant-confirm')).hitTestable(),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'zoom uses a separate image from the density-sized variant preview',
    (tester) async {
      tester.view.physicalSize = const Size(880, 1912);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final product = OtcommerceProduct.fromJson({
        'provider': '1688',
        'id': '456',
        'title': 'Модель',
        'attributes': [
          {
            ..._option('color', 'Red'),
            'imageUrl': 'https://example.org/red.jpg',
          },
        ],
        'configuredItems': [
          {
            'id': 'red',
            'priceCny': 10,
            'options': [_option('color', 'Red')],
          },
        ],
      });
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: OtcommerceVariantPicker(
                product: product,
                initialSelection: const {},
                initialQuantity: 1,
              ),
            ),
          ),
        ),
      );
      final previews = tester.widgetList<OtcommerceProductImage>(
        find.byType(OtcommerceProductImage),
      );
      expect(previews.map((image) => image.cacheWidth), [134, 134]);
      await tester.tap(find.byKey(const ValueKey('variant-zoom-color-Red')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final full = tester.widget<OtcommerceProductImage>(
        find.descendant(
          of: find.byType(PhotoViewerScreen),
          matching: find.byType(OtcommerceProductImage),
        ),
      );
      expect(full.url, 'https://example.org/red.jpg');
      expect(full.cacheWidth, isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'picker updates stock and price for a new snapshot of the same product',
    (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> show(int stock, int price) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtcommerceVariantPicker(
              product: OtcommerceProduct.fromJson({
                'provider': '1688',
                'id': '123',
                'title': 'Кроссовки',
                'configuredItems': [
                  {
                    'id': 'red',
                    'priceCny': price,
                    'quantity': stock,
                    'options': [_option('color', 'Red')],
                  },
                ],
              }),
              initialSelection: const {},
              initialQuantity: 1,
            ),
          ),
        ),
      );
      FilledButton confirm() =>
          tester.widget(find.byKey(const ValueKey('variant-confirm')));
      await show(4, 30);
      expect(find.text('¥ 30.00'), findsOneWidget);
      expect(confirm().onPressed, isNotNull);
      await show(0, 45);
      expect(find.text('¥ 45.00'), findsOneWidget);
      expect(confirm().onPressed, isNull);
    },
  );

  testWidgets('quantity still changes the applicable price tier', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OtcommerceVariantPicker(
            product: OtcommerceProduct.fromJson({
              'provider': '1688',
              'id': '456',
              'priceCny': 12,
              'configuredItems': [],
              'priceTiers': [
                {'minQuantity': 3, 'priceCny': 10},
              ],
            }),
            initialSelection: const {},
            initialQuantity: 2,
          ),
        ),
      ),
    );
    expect(find.text('¥ 12.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Увеличить количество'));
    await tester.pump();
    expect(find.text('¥ 10.00'), findsOneWidget);
  });

  testWidgets(
    'model cards show their own variant prices and request the tapped model',
    (tester) async {
      OtcommerceOption? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: OtcommerceProductModels(
                product: _product(),
                selection: const {},
                onOpen: (option) => selected = option,
              ),
            ),
          ),
        ),
      );
      expect(find.text('¥ 40.00'), findsOneWidget);
      expect(find.text('¥ 50.00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('product-model-color-Blue')));
      expect(selected?.propertyId, 'color');
      expect(selected?.valueId, 'Blue');
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'native picker resolves exact SKU, clears incompatible options and enforces known stock',
    (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      OtcommerceVariantSelection? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result =
                    await showBlurredModalBottomSheet<
                      OtcommerceVariantSelection
                    >(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => OtcommerceVariantPicker(
                        product: _product(),
                        initialSelection: const {'color': 'Red'},
                        initialQuantity: 1,
                      ),
                    ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      FilledButton done() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Готово'),
      );
      expect(done().onPressed, isNull);
      expect(find.text('От ¥ 40.00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('variant-choice-size-S')));
      await tester.pump();
      expect(done().onPressed, isNotNull);
      expect(find.text('¥ 40.00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('variant-choice-color-Blue')));
      await tester.pump();
      expect(done().onPressed, isNull);
      expect(find.text('От ¥ 50.00'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('variant-choice-size-M')));
      await tester.pump();
      expect(done().onPressed, isNull);
      expect(find.text('Доступно: 0 шт.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('variant-choice-color-Red')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('variant-choice-size-S')));
      await tester.pump();
      await tester.tap(find.byTooltip('Увеличить количество'));
      await tester.pump();
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();
      expect(result?.options, {'color': 'Red', 'size': 'S'});
      expect(result?.quantity, 2);
      expect(
        resolveOtcommerceSku(_product().configuredItems, result!.options)?.id,
        'red-s',
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'photo models use rows and selection returns the matching image',
    (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final product = OtcommerceProduct.fromJson({
        'provider': 'poizon',
        'id': '456',
        'title': 'Модели',
        'priceCny': 10,
        'attributes': [
          for (var i = 0; i < 4; i++)
            {
              ..._option('color', '$i'),
              'imageUrl': 'https://example.com/$i.jpg',
              'isConfigurator': true,
            },
        ],
        'configuredItems': [
          for (var i = 0; i < 4; i++)
            {
              'id': 'sku-$i',
              'priceCny': 10 + i,
              'quantity': 10,
              'options': [_option('color', '$i')],
            },
        ],
      });
      OtcommerceVariantSelection? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => result =
                    await showBlurredModalBottomSheet<
                      OtcommerceVariantSelection
                    >(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => OtcommerceVariantPicker(
                        product: product,
                        initialSelection: const {},
                        initialQuantity: 1,
                        imageBuilder: (_, _) =>
                            const ColoredBox(color: Colors.orange),
                      ),
                    ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      Finder choice(int index) =>
          find.byKey(ValueKey('variant-choice-color-$index'));
      expect(tester.getTopLeft(choice(0)).dx, tester.getTopLeft(choice(2)).dx);
      expect(
        tester.getTopLeft(choice(3)).dy,
        greaterThan(tester.getTopLeft(choice(0)).dy),
      );
      expect(tester.getSize(choice(0)).width, closeTo(408, 1));
      await tester.ensureVisible(choice(2));
      await tester.pumpAndSettle();
      await tester.tap(choice(2));
      await tester.pump();
      await tester.tap(find.text('Готово'));
      await tester.pumpAndSettle();
      expect(result?.imageUrl, 'https://example.com/2.jpg');
      expect(result?.options, {'color': '2'});
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
