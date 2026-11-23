import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_content.dart';

import '../../helpers/keyboard_acceptance.dart';

void main() {
  setUpAll(loadKeyboardAcceptanceFonts);

  test('empty translations retain original labels and configurator flag', () {
    final option = OtcommerceOption.fromJson({
      'propertyId': 'size-id',
      'valueId': 'value-id',
      'name': '  ',
      'value': '',
      'originalName': '尺码',
      'originalValue': '42',
      'isConfigurator': true,
    });
    expect(option.name, '尺码');
    expect(option.value, '42');
    expect(option.isConfigurator, isTrue);
  });

  for (final width in [320.0, 440.0]) {
    testWidgets(
      'real Poizon specs omit SKU choices and merge duplicate season at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 560);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        // Sanitized real OTCommerce product: public text/attributes, no network images.
        final data =
            jsonDecode(
                  File(
                    'test/features/otcommerce/fixtures/poizon_product_10012823545.json',
                  ).readAsStringSync(),
                )
                as Map<String, dynamic>;
        final product = OtcommerceProduct.fromJson(data);
        final boundary = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundary,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(fontFamily: 'Gilroy'),
              home: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(20),
                  child: OtcommerceProductContent(product: product),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Характеристики'), findsOneWidget);
        expect(find.text('Сезон'), findsOneWidget);
        expect(find.text('Универсальный'), findsOneWidget);
        expect(find.text('Материал'), findsOneWidget);
        expect(find.text('Ткань'), findsOneWidget);
        expect(find.text('Season'), findsNothing);
        expect(find.text('Цвет'), findsNothing);
        expect(find.text('Белый'), findsNothing);
        expect(find.text('季節'), findsNothing);
        expect(tester.takeException(), isNull);
        const directory = String.fromEnvironment('OTCOMMERCE_PREVIEW_DIR');
        if (directory.isNotEmpty) {
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(directory).create(recursive: true);
            await File(
              '$directory/poizon-specifications-${width.toInt()}.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'legacy SKU attributes are not repeated and unnamed metadata stays hidden',
    (tester) async {
      final product = OtcommerceProduct.fromJson({
        'provider': 'poizon',
        'id': '123',
        'attributes': [
          {
            'propertyId': 'color',
            'valueId': 'white',
            'name': 'Цвет',
            'value': 'Белый',
          },
          {
            'propertyId': 'technical-123',
            'valueId': 'hash',
            'name': '',
            'value': '',
          },
        ],
        'configuredItems': [
          {
            'id': 'sku-1',
            'options': [
              {
                'propertyId': 'color',
                'valueId': 'white',
                'name': 'Цвет',
                'value': 'Белый',
              },
            ],
          },
        ],
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: OtcommerceProductContent(product: product)),
        ),
      );
      expect(find.text('Характеристики'), findsNothing);
      expect(find.text('Цвет'), findsNothing);
      expect(find.text('technical-123'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
