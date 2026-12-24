import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_product_content_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_read_cache.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product_details.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_content.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_supplement.dart';

class _Api implements ApiClient {
  _Api({this.withImages = true});
  final bool withImages;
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
            if (withImages) 'imageUrls': ['https://example.org/1.jpg'],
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
  testWidgets('specifications follow changed article, locale and product', (
    tester,
  ) async {
    OtcommerceProduct product(String brand) => OtcommerceProduct.fromJson({
      'id': '345',
      'provider': '1688',
      'brandName': brand,
    });
    Future<void> show(OtcommerceProduct item, String article, String lang) =>
        tester.pumpWidget(
          MaterialApp(
            home: Localizations(
              locale: Locale(lang),
              delegates: const [DefaultWidgetsLocalizations.delegate],
              child: Scaffold(
                body: OtcommerceProductContent(product: item, article: article),
              ),
            ),
          ),
        );
    final initial = product('Brand A');
    await show(initial, 'A1', 'ru');
    expect(find.byTooltip('Скопировать артикул'), findsOneWidget);
    await show(initial, 'A2', 'ru');
    expect(find.text('Артикул: A1'), findsNothing);
    expect(find.text('Артикул: A2'), findsOneWidget);
    await show(initial, 'A2', 'zh');
    expect(find.text('货号：A2'), findsOneWidget);
    await show(product('Brand B'), 'A2', 'zh');
    expect(find.text('Brand A'), findsNothing);
    expect(find.text('Brand B'), findsOneWidget);
  });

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
    await tester.tap(find.text('Смотреть товары продавца'));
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
  testWidgets(
    'closing a product releases both sections and reuses cached reads',
    (tester) async {
      final source = _Api(withImages: false);
      final cache = OtcommerceReadCache();
      final container = ProviderContainer(
        overrides: [
          otcommerceProductContentApiProvider.overrideWithValue(
            OtcommerceProductContentApi(source, cache),
          ),
        ],
      );
      addTearDown(cache.dispose);
      addTearDown(container.dispose);
      final navigator = GlobalKey<NavigatorState>();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(navigatorKey: navigator, home: const Scaffold()),
        ),
      );
      const request = (
        provider: OtcommerceMarketplace.poizon,
        itemId: '123',
        language: 'ru',
      );
      final overview = otcommerceProductOverviewProvider(request);
      final description = otcommerceProductDescriptionProvider(request);
      final product = OtcommerceProduct.fromJson({
        'provider': 'poizon',
        'id': '123',
      });
      for (var visit = 0; visit < 3; visit++) {
        final closed = navigator.currentState!.push<void>(
          MaterialPageRoute(
            builder: (_) => Scaffold(
              body: SingleChildScrollView(
                child: OtcommerceProductSupplement(product: product),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Complete description'), findsOneWidget);
        expect(container.read(overview.exists), isTrue);
        expect(container.read(description.exists), isTrue);
        expect(source.calls, hasLength(2));
        navigator.currentState!.pop();
        await tester.pumpAndSettle();
        await closed;
        await tester.pump();
        expect(container.read(overview.exists), isFalse);
        expect(container.read(description.exists), isFalse);
        expect(cache.entryCount, 2);
      }
    },
  );

  test(
    'seller keeps the overview until the last reader leaves and respects expiry',
    () async {
      final source = _Api();
      var now = DateTime.utc(2026);
      final cache = OtcommerceReadCache(now: () => now);
      final container = ProviderContainer(
        overrides: [
          otcommerceProductContentApiProvider.overrideWithValue(
            OtcommerceProductContentApi(source, cache),
          ),
        ],
      );
      addTearDown(cache.dispose);
      addTearDown(container.dispose);
      final overview = otcommerceProductOverviewProvider((
        provider: OtcommerceMarketplace.taobao,
        itemId: '456',
        language: 'zh',
      ));
      final product = container.listen(overview, (_, _) {});
      final seller = container.listen(overview, (_, _) {});
      final data = await container.read(overview.future);
      product.close();
      await container.pump();
      expect(container.read(overview.exists), isTrue);
      expect(await container.read(overview.future), same(data));
      seller.close();
      await container.pump();
      expect(container.read(overview.exists), isFalse);
      now = now.add(const Duration(minutes: 3));
      final next = container.listen(overview, (_, _) {});
      await container.read(overview.future);
      expect(source.calls, hasLength(2));
      expect(source.calls.last['language'], 'zh');
      next.close();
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
      final toggle = find.byKey(
        const ValueKey('product-expand-specifications'),
      );
      expect(tester.widget(toggle), isA<OutlinedButton>());
      expect(tester.getSize(toggle).height, greaterThanOrEqualTo(44));
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Property 7'), findsOneWidget);
      expect(find.text('Свернуть характеристики'), findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Property 7'), findsNothing);
      expect(find.text('Показать все характеристики'), findsOneWidget);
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
      expect(find.byTooltip('Скопировать артикул'), findsOneWidget);
      expect(find.text('Артикул: A-123'), findsOneWidget);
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
    'ordered description blocks preserve text and ignore unsafe media',
    (tester) async {
      final content = OtcommerceProductDescription.fromJson({
        'available': true,
        'text': 'flattened text',
        'blocks': [
          {'type': 'text', 'text': 'First'},
          {'type': 'image', 'url': 'javascript:alert(1)'},
          {'type': 'image', 'url': 'https://example.org/one.jpg'},
          {'type': 'text', 'text': 'Last'},
          {'type': 'image', 'url': 'https://private@example.org/secret'},
        ],
      });
      expect(content.blocks, hasLength(3));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtcommerceProductContent(
              product: OtcommerceProduct.fromJson({
                'provider': '1688',
                'id': '1',
              }),
              descriptionText: content.text,
              descriptionBlocks: content.blocks,
              descriptionImageBuilder: (_, url) => Text(url),
            ),
          ),
        ),
      );
      final image = find.text('https://example.org/one.jpg');
      expect(
        tester.getCenter(image).dy,
        greaterThan(tester.getCenter(find.text('First')).dy),
      );
      expect(
        tester.getCenter(image).dy,
        lessThan(tester.getCenter(find.text('Last')).dy),
      );
      expect(find.text(content.text), findsNothing);
    },
  );

  for (final zh in [false, true]) {
    testWidgets(
      'size guide, verified category link, one POST seller action (zh: $zh)',
      (tester) async {
        final product = OtcommerceProduct.fromJson({
          'provider': '1688',
          'id': '12',
          'vendorId': 'v-x',
          if (!zh) 'vendorName': 'Vendor',
          'article': 'SKU-10',
          'attributes': [
            {'name': '货号', 'value': 'SKU-10'},
            {'name': '品牌', 'value': 'other/其他'},
          ],
          'configuredItems': [
            {
              'id': 'c1',
              'options': [
                {'name': zh ? '尺码' : 'Размер', 'value': 'L'},
              ],
            },
          ],
        });
        final request = (
          provider: product.provider,
          itemId: product.id,
          language: zh ? 'zh' : 'ru',
        );
        final categoryName = zh
            ? '适合户外运动和日常旅行的长款夹克'
            : 'Очень длинное название категории товара';
        var selected = '';
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final router = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: Localizations.override(
                  context: context,
                  locale: Locale(request.language),
                  child: MediaQuery.withClampedTextScaling(
                    minScaleFactor: 1.3,
                    maxScaleFactor: 1.3,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          OtcommerceSizeChartButton(product: product),
                          OtcommerceProductSupplement(
                            product: product,
                            postDelivery: true,
                            onCategory: (id, name) => selected = '$id/$name',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            GoRoute(
              name: 'otcommerce-seller',
              path: '/seller/:provider/:itemId',
              builder: (context, state) => Text(state.uri.toString()),
            ),
          ],
        );
        addTearDown(router.dispose);
        int reads = 0;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              otcommerceProductOverviewProvider(request).overrideWith(
                (ref) async => OtcommerceProductOverview.fromJson({
                  'available': true,
                  'vendor': {'id': 'v-x', if (!zh) 'name': 'Vendor'},
                  'categoryPath': [
                    {'name': 'Top', 'id': 'internal'},
                    {'name': categoryName, 'id': '567'},
                  ],
                }),
              ),
              otcommerceProductDescriptionProvider(request).overrideWith((
                ref,
              ) async {
                reads++;
                return const OtcommerceProductDescription(
                  available: true,
                  text: 'Final description',
                  sizeChartImageUrls: ['https://example.org/size.jpg'],
                );
              }),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();
        expect(reads, 1);
        expect(
          find.byTooltip(zh ? '复制货号' : 'Скопировать артикул'),
          findsOneWidget,
        );
        expect(find.textContaining('SKU-10'), findsOneWidget);
        expect(
          find.byType(OtcommerceVendorCard),
          zh ? findsNothing : findsOneWidget,
        );
        expect(find.text('other/其他'), findsNothing);
        expect(find.textContaining('v-x'), findsNothing);
        expect(
          find.descendant(
            of: find.byType(OtcommerceSizeChartButton),
            matching: find.text(zh ? '尺码表' : 'Таблица размеров'),
          ),
          findsOneWidget,
        );
        expect(
          find.ancestor(
            of: find.text('Top'),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
          findsNothing,
        );
        final category = find.widgetWithText(OutlinedButton, categoryName);
        expect(tester.getSize(category).height, greaterThanOrEqualTo(44));
        expect(tester.getRect(category).right, lessThanOrEqualTo(320));
        await tester.ensureVisible(category);
        await tester.tap(find.text(categoryName));
        expect(selected, '567/$categoryName');
        final seller = find.text(zh ? '查看商家的商品' : 'Смотреть товары продавца');
        await tester.ensureVisible(seller);
        await tester.pumpAndSettle();
        await tester.tap(seller);
        await tester.pumpAndSettle();
        expect(find.text('/seller/1688/12?delivery=post'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('Poizon recognises placeholders even with a numeric vendor ID', () {
    OtcommerceProduct item(String name) => OtcommerceProduct.fromJson({
      'provider': 'poizon',
      'id': '12',
      'vendorId': '42',
      'vendorName': name,
    });
    for (final name in ['pz-Dewu', 'pz-得物', 'Poizon Китай']) {
      expect(item(name).hasMeaningfulSeller, isFalse);
    }
    expect(item('Nike').hasMeaningfulSeller, isTrue);
  });

  testWidgets('generic Poizon seller and absent size chart stay hidden', (
    tester,
  ) async {
    final product = OtcommerceProduct.fromJson({
      'provider': 'poizon',
      'id': '12',
      'vendorId': 'Poizon',
      'vendorName': 'Poizon',
      'configuredItems': [
        {
          'id': 'a',
          'options': [
            {'name': 'Size', 'value': '42'},
          ],
        },
      ],
    });
    final request = (
      provider: product.provider,
      itemId: product.id,
      language: 'ru',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          otcommerceProductOverviewProvider(request).overrideWith(
            (ref) async => const OtcommerceProductOverview(
              available: true,
              vendor: OtcommerceVendor(id: 'Poizon', name: 'Poizon'),
            ),
          ),
          otcommerceProductDescriptionProvider(request).overrideWith(
            (ref) async => const OtcommerceProductDescription(available: true),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                OtcommerceSizeChartButton(product: product),
                OtcommerceProductSupplement(product: product),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(OtcommerceVendorCard), findsNothing);
    expect(find.text('Таблица размеров'), findsNothing);
  });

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
