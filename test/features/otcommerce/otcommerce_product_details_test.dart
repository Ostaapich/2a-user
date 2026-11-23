import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_product_content_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_read_cache.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product_details.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_content.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_supplement.dart';

class _Api implements ApiClient {
  final calls = <Map<String, dynamic>>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    calls.add({'path': path, ...queryParameters!});
    final data = queryParameters['section'] == 'reviews'
        ? {
            'available': true,
            'items': [
              {
                'id': 'r${queryParameters['page']}',
                'author': 'Test buyer',
                'originalText': 'Original review',
              },
            ],
            'hasMore': false,
            'total': 1,
            'partial': false,
          }
        : {
            'available': true,
            'text': 'Complete description',
            'imageUrls': ['https://example.org/1.jpg'],
            'partial': false,
          };
    return Response<T>(
      data: data as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('seller scores retain only actual finite five-point values', () {
    final valid = OtcommerceVendor.fromJson({
      'id': 'seller',
      'scores': {'item': 4.8, 'service': 4.6, 'delivery': 5},
    });
    expect(valid.itemScore, 4.8);
    expect(valid.serviceScore, 4.6);
    expect(valid.deliveryScore, 5);
    for (final score in [null, 0, -1, 6, double.nan, double.infinity, '4.8']) {
      final vendor = OtcommerceVendor.fromJson({
        'scores': {'item': score, 'service': score, 'delivery': score},
      });
      expect(vendor.itemScore, isNull);
      expect(vendor.serviceScore, isNull);
      expect(vendor.deliveryScore, isNull);
    }
  });
  testWidgets('seller card labels actual scores and keeps one shop action', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: OtcommerceVendorCard(
              vendor: OtcommerceVendor.fromJson({
                'id': 'seller',
                'name': 'Проверяемый магазин',
                'scores': {'item': 4.8, 'service': 4.6, 'delivery': 0},
              }),
              onOpen: () => opened++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Оценки продавца'), findsOneWidget);
    expect(find.text('Качество товаров'), findsOneWidget);
    expect(find.text('4,8/5'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Align &&
            widget.widthFactor != null &&
            (widget.widthFactor! - .8).abs() < .0001,
      ),
      findsOneWidget,
    );
    expect(find.text('Сервис'), findsOneWidget);
    expect(find.text('4,6/5'), findsOneWidget);
    expect(find.textContaining('Отправка'), findsNothing);
    expect(find.byType(InkWell), findsOneWidget);
    await tester.tap(find.text('Проверяемый магазин'));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('unknown seller ratings leave no empty ratings block', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OtcommerceVendorCard(
            vendor: OtcommerceVendor.fromJson({
              'id': 'seller',
              'name': 'Магазин без оценок',
              'scores': {'item': 0, 'service': 8, 'delivery': null},
            }),
            onOpen: () {},
          ),
        ),
      ),
    );
    expect(find.text('Оценки продавца'), findsNothing);
    expect(find.textContaining('/5'), findsNothing);
    expect(find.text('Магазин без оценок'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
    'reviews retain original text, real ratings/photos and seller answers',
    () {
      final page = OtcommerceReviewsPage.fromJson({
        'available': true,
        'total': 1,
        'hasMore': false,
        'items': [
          {
            'id': 'review-1',
            'author': 'Buyer',
            'text': '',
            'originalText': '真实评价',
            'rating': 4.5,
            'createdAt': '2026-11-19T10:00:00Z',
            'imageUrls': [
              'javascript:alert(1)',
              'https://example.org/photo.jpg',
              'https://user:pass@example.org/a.jpg',
            ],
            'answers': [
              {
                'author': 'Seller',
                'originalText': '谢谢',
                'imageUrls': [],
                'isOperator': true,
              },
            ],
          },
        ],
      });
      expect(page.items.single.text, '真实评价');
      expect(page.items.single.rating, 4.5);
      expect(page.items.single.imageUrls, ['https://example.org/photo.jpg']);
      expect(page.items.single.answers.single.text, '谢谢');
      expect(
        OtcommerceReview.fromJson({'rating': 0, 'text': 'Text'}).rating,
        isNull,
      );
    },
  );
  test(
    'all description images retained including verified size chart without HTML',
    () {
      final images = List.generate(15, (i) => 'https://example.org/$i.jpg');
      final data = OtcommerceProductDescription.fromJson({
        'available': true,
        'text': 'Details',
        'imageUrls': images,
        'sizeChartImageUrls': [images.last],
      });
      expect(data.imageUrls, hasLength(15));
      expect(data.sizeChartImageUrls, [images.last]);
      final empty = OtcommerceProductDescription.fromJson({
        'available': false,
        'text': '',
        'imageUrls': [],
      });
      expect(empty.available, isFalse);
    },
  );
  test(
    'content API paginates server reviews and reuses owner cache by section',
    () async {
      final source = _Api(),
          api = OtcommerceProductContentApi(_Api(), OtcommerceReadCache());
      final cached = OtcommerceProductContentApi(source, OtcommerceReadCache());
      const request = (
        provider: OtcommerceMarketplace.poizon,
        itemId: '123',
        language: 'ru',
      );
      await cached.description(request);
      await cached.description(request);
      await cached.reviews(request, page: 1);
      await cached.reviews(request, page: 2);
      expect(source.calls, hasLength(3));
      expect(source.calls.last['page'], 2);
      expect(
        source.calls.every(
          (call) => call['provider'] == 'poizon' && call['itemId'] == '123',
        ),
        isTrue,
      );
      final parsed = await api.description(request);
      expect(parsed.text, 'Complete description');
    },
  );
  testWidgets(
    'six specification rows and description expand without losing values',
    (tester) async {
      final product = OtcommerceProduct.fromJson({
        'provider': 'poizon',
        'id': '123',
        'attributes': [
          for (var i = 0; i < 8; i++)
            {
              'propertyId': 'p$i',
              'valueId': 'v$i',
              'name': 'Property $i',
              'value': 'Value $i',
              'isConfigurator': false,
            },
        ],
      });
      final description = List.filled(
        40,
        'Complete description sentence.',
      ).join(' ');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OtcommerceProductContent(
                product: product,
                descriptionText: description,
                descriptionImageUrls: const [],
              ),
            ),
          ),
        ),
      );
      expect(find.text('Property 7'), findsNothing);
      await tester.ensureVisible(
        find.byKey(const ValueKey('product-expand-specifications')),
      );
      await tester.tap(
        find.byKey(const ValueKey('product-expand-specifications')),
      );
      await tester.pump();
      expect(find.text('Property 7'), findsOneWidget);
      expect(tester.widget<Text>(find.text(description)).maxLines, isNull);
      expect(
        find.byKey(const ValueKey('product-expand-description')),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'description retains raw text-image order without image gaps or slider',
    (tester) async {
      final product = OtcommerceProduct.fromJson({
        'provider': '1688',
        'id': '123',
        'brandName': 'Actual brand',
        'descriptionHtml':
            '<p>Before</p><img src="https://example.org/one.jpg"><img src="https://example.org/two.jpg"><p>After</p><script>secret_script()</script><img src="javascript:alert(1)">',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OtcommerceProductContent(
                product: product,
                article: 'A-123',
                descriptionImageBuilder: (context, url) => SizedBox(
                  height: url.endsWith('one.jpg') ? 100 : 160,
                  width: double.infinity,
                ),
              ),
            ),
          ),
        ),
      );
      expect(find.text('Бренд'), findsOneWidget);
      expect(find.text('Actual brand'), findsOneWidget);
      expect(find.text('Артикул'), findsOneWidget);
      expect(find.text('A-123'), findsOneWidget);
      final first = find.byKey(const ValueKey('description-image-1'));
      final second = find.byKey(const ValueKey('description-image-2'));
      expect(tester.getBottomLeft(first).dy, tester.getTopLeft(second).dy);
      expect(
        tester.getTopLeft(find.text('Before')).dy,
        lessThan(tester.getTopLeft(first).dy),
      );
      expect(
        tester.getTopLeft(find.text('After')).dy,
        greaterThan(tester.getBottomLeft(second).dy),
      );
      expect(find.byType(PageView), findsNothing);
      expect(find.textContaining('secret_script'), findsNothing);
      expect(find.textContaining('Нажмите на фото'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'normalized description keeps all images in a continuous vertical list',
    (tester) async {
      final product = OtcommerceProduct.fromJson({
        'provider': 'poizon',
        'id': '123',
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: OtcommerceProductContent(
                product: product,
                descriptionText: 'API description',
                descriptionImageUrls: const [
                  'https://example.org/1.jpg',
                  'https://example.org/2.jpg',
                ],
                descriptionImageBuilder: (_, _) =>
                    const SizedBox(height: 80, width: double.infinity),
              ),
            ),
          ),
        ),
      );
      final first = find.byKey(const ValueKey('description-image-1'));
      final second = find.byKey(const ValueKey('description-image-2'));
      expect(tester.getBottomLeft(first).dy, tester.getTopLeft(second).dy);
      expect(find.byType(PageView), findsNothing);
      expect(find.text('API description'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
