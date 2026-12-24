import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_actions.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_reviews.dart';

class _ReviewsApi implements ApiClient {
  _ReviewsApi({
    this.forbid = false,
    this.available = true,
    this.items = const [],
  });
  final List<Map<String, dynamic>> items;
  final bool forbid, available;
  final calls = <({String path, Map<String, dynamic>? query})>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    calls.add((path: path, query: queryParameters));
    if (forbid) {
      throw StateError('Known zero reviews must not request supplier reviews');
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'available': available,
                'items': items,
                'hasMore': false,
                'total': available ? items.length : null,
                'partial': false,
              }
              as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  Future<void> reviews(
    WidgetTester tester,
    _ReviewsApi api, {
    int? count,
    OtcommerceProduct? product,
  }) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          otcommerceIdentityProvider.overrideWithValue('test:metadata-owner'),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: OtcommerceProductReviews(
              request: (
                provider: OtcommerceMarketplace.alibaba1688,
                itemId: '931166645360',
                language: 'ru',
              ),
              product: product,
              compact: true,
              knownReviewCount: count,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'confirmed empty reviews hide the section without a supplier call',
    (tester) async {
      final api = _ReviewsApi(forbid: true);
      await reviews(tester, api, count: 0);
      expect(api.calls, isEmpty);
      expect(find.text('Отзывы покупателей'), findsNothing);
      expect(find.text('Пока нет отзывов'), findsNothing);
      expect(find.text('Повторить загрузку'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('unknown review count loads the real reviews operation', (
    tester,
  ) async {
    final api = _ReviewsApi();
    await reviews(tester, api);
    expect(api.calls, hasLength(1));
    expect(api.calls.single.path, '/shop/otcommerce/product-content');
    expect(api.calls.single.query, {
      'provider': '1688',
      'itemId': '931166645360',
      'language': 'ru',
      'section': 'reviews',
      'page': 1,
    });
    expect(find.text('Отзывы покупателей'), findsNothing);
    expect(find.text('Пока нет отзывов'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'unavailable review operation remains unavailable rather than empty',
    (tester) async {
      final api = _ReviewsApi(available: false);
      await reviews(tester, api);
      expect(api.calls, hasLength(1));
      expect(find.text('Пока недоступны'), findsOneWidget);
      expect(find.text('Пока нет отзывов'), findsNothing);
    },
  );

  testWidgets(
    'review sheet shows only the matching configuration, public video and neutral reply',
    (tester) async {
      final api = _ReviewsApi(
        items: [
          {
            'id': 'r1',
            'text': 'Good',
            'configurationId': 'selected-opaque',
            'answers': [
              {'text': 'Thanks', 'isOperator': true},
            ],
            'videoUrls': [
              'http://example.org/wrong.mp4',
              'https://example.org/real.mp4',
              'https://localhost/movie.mp4',
            ],
          },
          {'id': 'r2', 'text': 'Second', 'configurationId': 'unrecognized-id'},
        ],
      );
      final product = OtcommerceProduct.fromJson({
        'provider': '1688',
        'id': '931166645360',
        'configuredItems': [
          {
            'id': 'another',
            'options': [
              {'name': 'Цвет', 'value': 'Белый'},
            ],
          },
          {
            'id': 'selected-opaque',
            'options': [
              {'name': 'Цвет', 'value': 'Чёрный'},
            ],
          },
        ],
      });
      tester.view.physicalSize = const Size(320, 675);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await reviews(tester, api, product: product);
      await tester.tap(find.text('Отзывы покупателей'));
      await tester.pumpAndSettle();
      expect(find.text('Цвет: Чёрный'), findsOneWidget);
      expect(find.text('Цвет: Белый'), findsNothing);
      expect(find.textContaining('unrecognized-id'), findsNothing);
      expect(find.text('Ответ продавца'), findsNothing);
      expect(find.text('Ответ'), findsOneWidget);
      expect(find.text('Видео из отзыва'), findsOneWidget);
      expect(find.text('Second'), findsOneWidget);
      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.text('Видео из отзыва'), findsNothing);
      expect(api.calls, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );

  for (final period in <int?>[30, null]) {
    testWidgets('sales counts describe transactions with period $period', (
      tester,
    ) async {
      final product = OtcommerceProduct.fromJson({
        'id': '123',
        'provider': '1688',
        'title': 'Item',
        'salesCount': 450,
        if (period != null) 'salesPeriodDays': period,
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: OtcommerceProductSales(product: product)),
        ),
      );
      expect(
        find.text(period == 30 ? 'Продаж за 30 дней: 450' : 'Продаж: 450'),
        findsOneWidget,
      );
      expect(find.textContaining('человек'), findsNothing);
      expect(find.textContaining('купили'), findsNothing);
      if (period == null) expect(find.textContaining('30 дней'), findsNothing);
    });
  }
  testWidgets('unknown sales count omits sales UI and does not invent zero', (
    tester,
  ) async {
    final product = OtcommerceProduct.fromJson({
      'id': '123',
      'provider': 'poizon',
      'title': 'Item',
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: OtcommerceProductSales(product: product)),
      ),
    );
    expect(find.byType(Text), findsNothing);
  });
}
