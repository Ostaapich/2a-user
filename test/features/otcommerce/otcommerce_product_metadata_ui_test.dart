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
  _ReviewsApi({this.forbid = false, this.available = true});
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
                'items': <dynamic>[],
                'hasMore': false,
                'total': available ? 0 : null,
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
    'known zero review count shows empty summary without supplier API call',
    (tester) async {
      final api = _ReviewsApi(forbid: true);
      await reviews(tester, api, count: 0);
      expect(api.calls, isEmpty);
      expect(find.text('Пока нет отзывов'), findsOneWidget);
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
    expect(find.text('Пока нет отзывов'), findsOneWidget);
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
