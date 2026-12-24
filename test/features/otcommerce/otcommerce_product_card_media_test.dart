import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_media.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_store_widgets.dart';

void main() {
  testWidgets(
    'only multi-photo cards page horizontally and still open on tap',
    (tester) async {
      tester.view.devicePixelRatio = 2;
      tester.view.physicalSize = const Size(780, 1688);
      addTearDown(tester.view.reset);
      var opened = 0, favorites = 0;
      Future<void> show(List<String> urls) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  height: 310,
                  child: OtcommerceProductCard(
                    product: OtcommerceProduct(
                      provider: OtcommerceMarketplace.taobao,
                      id: '42',
                      title: 'Товар',
                      originalTitle: '商品',
                      imageUrls: urls,
                      priceCny: 10,
                      quantity: 2,
                      fakeQuantity: false,
                      expired: false,
                      minOrderQuantity: 1,
                      configuredItems: const [],
                    ),
                    favorite: false,
                    onOpen: () => opened++,
                    onFavorite: () => favorites++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      const first = 'https://example.invalid/one.jpg',
          second = 'https://example.invalid/two.jpg';
      final photo = find.byType(OtcommerceProductImage);
      await show([]);
      expect(find.byType(PageView), findsNothing);
      expect(tester.widget<OtcommerceProductImage>(photo).url, isNull);
      await show([first]);
      expect(find.byType(PageView), findsNothing);
      final single = tester.widget<OtcommerceProductImage>(photo);
      expect(single.url, first);
      expect(single.fit, BoxFit.cover);
      expect(tester.getSize(photo).width, 180);
      expect(single.cacheWidth, (tester.getSize(photo).width * 2).round());
      await tester.tap(photo);
      expect(opened, 1);
      await tester.tap(find.byType(IconButton).first);
      expect(favorites, 1);
      await show([first, second]);
      expect(find.byType(PageView), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-175, 0));
      await tester.pumpAndSettle();
      expect(tester.widget<OtcommerceProductImage>(photo).url, second);
      expect(tester.widget<OtcommerceProductImage>(photo).fit, BoxFit.cover);
      await tester.tap(photo);
      expect(opened, 2);
      await show([first]);
      expect(tester.widget<OtcommerceProductImage>(photo).url, first);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
