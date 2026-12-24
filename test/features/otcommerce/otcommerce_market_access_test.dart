import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_post_delivery.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';

class _Api implements ApiClient {
  final categoryReads = <String>[];
  final searchReads = <String>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final provider = queryParameters!['provider'] as String;
    final Map<String, dynamic> data;
    if (path.endsWith('/categories')) {
      categoryReads.add(provider);
      data = {
        'version': 'a' * 64,
        'partial': false,
        'categories': [
          {'id': '1', 'provider': provider, 'name': 'group-$provider'},
        ],
      };
    } else if (path.endsWith('/search')) {
      searchReads.add(provider);
      // Include a stale result from a provider the agent no longer allows.
      data = {
        'items': [
          for (final code in ['1688', 'taobao', 'poizon'])
            {
              'id': '123',
              'provider': code,
              'title': 'item-$code',
              'priceCny': 12,
              'quantity': 5,
            },
        ],
        'hasMore': false,
        'partial': false,
      };
    } else {
      throw StateError(path);
    }
    return Response<T>(
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
      data: data as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected API call');
}

class _Markets extends Notifier<Set<String>> {
  @override
  Set<String> build() => {'taobao'};
  void select(Set<String> codes) => state = codes;
}

final _markets = NotifierProvider<_Markets, Set<String>>(_Markets.new);

Future<ProviderContainer> _open(
  WidgetTester tester,
  _Api api, {
  required bool post,
}) async {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        otcommerceIdentityProvider.overrideWithValue('test:1'),
        otcommerceCartScopeProvider.overrideWithValue((
          identity: 'test:1',
          codeId: 1,
        )),
        otcommerceFavoritesProvider.overrideWithBuild((_, _) async => []),
        otcommercePostDeliveryProvider.overrideWithValue(false),
        otcommercePricingProvider.overrideWithValue(const AsyncLoading()),
        currentCnyRateProvider.overrideWithValue(const AsyncData(null)),
        shopAvailabilityProvider.overrideWith((ref) {
          final codes = ref.watch(_markets);
          return MarketplaceAvailability(
            available: false,
            reason: null,
            platforms: const [],
            otcommerceAvailable: codes.isNotEmpty,
            otcommerceProviders: codes,
          );
        }),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: OtcommerceAccessGate(
            child: OtcommerceShopScreen(postDelivery: post),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(OtcommerceAccessGate)),
  );
}

void _onlyTaobao(String prefix) {
  expect(find.byKey(ValueKey('$prefix-provider-taobao')), findsOneWidget);
  expect(find.byKey(ValueKey('$prefix-provider-alibaba1688')), findsNothing);
  expect(find.byKey(ValueKey('$prefix-provider-poizon')), findsNothing);
}

void main() {
  for (final post in [false, true]) {
    testWidgets(
      'only granted tabs, cards, filters and categories (post=$post)',
      (tester) async {
        final api = _Api();
        final scope = await _open(tester, api, post: post);
        _onlyTaobao('store');
        expect(api.categoryReads, ['taobao']);
        expect(find.text('item-taobao'), findsOneWidget);
        expect(find.text('item-1688'), findsNothing);
        expect(find.text('item-poizon'), findsNothing);
        scope.read(catalogRequestsFor(post).notifier).open();
        await tester.pumpAndSettle();
        _onlyTaobao('category');
        expect(find.text('group-taobao'), findsOneWidget);
        Navigator.of(
          tester.element(find.byType(OtcommerceCategorySheet)),
        ).pop();
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'рюкзак');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
        _onlyTaobao('store');
        await tester.tap(find.byTooltip('Фильтры'));
        await tester.pumpAndSettle();
        _onlyTaobao('filter');
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'changed access discards merged results and closes the previous category sheet',
    (tester) async {
      final api = _Api();
      final scope = await _open(tester, api, post: false);
      scope.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      _onlyTaobao('category');
      scope.read(_markets.notifier).select({'poizon'});
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceCategorySheet), findsNothing);
      expect(find.text('item-taobao'), findsNothing);
      expect(find.text('item-poizon'), findsOneWidget);
      expect(find.byKey(const ValueKey('store-provider-taobao')), findsNothing);
      expect(api.searchReads, ['all', 'all']);
      expect(api.categoryReads, ['taobao', 'poizon']);
      scope.read(_markets.notifier).select({});
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceShopScreen), findsNothing);
      expect(find.text('Мои заказы'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
