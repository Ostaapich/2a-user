import 'dart:collection';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_pricing.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_cart_view.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_pricing_scope.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';

OtcommerceCartLine _line(
  String id,
  double price, {
  String provider = '1688',
  int quantity = 1,
  bool selected = true,
  bool sku = false,
  bool expired = false,
  double? skuPrice,
  bool unknownSkuPrice = false,
  List<Map<String, dynamic>> tiers = const [],
}) => OtcommerceCartLine.fromJson({
  'id': id,
  'configurationId': sku ? 'sku-$id' : null,
  'quantity': quantity,
  'revision': 1,
  'selected': selected,
  'product': {
    'provider': provider,
    'id': '123${id.length}',
    'title': 'Товар $id',
    'priceCny': price,
    'expired': expired,
    'priceTiers': tiers,
    'configuredItems': sku
        ? [
            {
              'id': 'sku-$id',
              'priceCny': unknownSkuPrice ? null : skuPrice ?? price,
              'quantity': 100,
              'options': <dynamic>[],
            },
          ]
        : <dynamic>[],
  },
});

class _QuoteRow extends MapView<String, dynamic> {
  _QuoteRow(super.map);

  int productReads = 0;

  @override
  dynamic operator [](Object? key) {
    if (key == 'product') productReads++;
    return super[key];
  }
}

class _Api implements ApiClient {
  Map<String, dynamic> quote = {};
  PostRecord overview = {};
  final checkedKeys = <String>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/shop/otcommerce/orders/submission') {
      checkedKeys.add(queryParameters!['idempotencyKey'] as String);
    } else {
      expect(path, '/client/post');
    }
    return Response<T>(
      data:
          (path == '/client/post' ? {'data': overview} : {'order': null}) as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  bool rejectExpiredProduct = false;
  int quoteReads = 0;
  final submitted = <Map<String, dynamic>>[];
  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path.endsWith('/orders')) {
      submitted.add(Map<String, dynamic>.from(data as Map));
      if (rejectExpiredProduct) {
        final request = RequestOptions(path: path);
        throw DioException.badResponse(
          statusCode: 409,
          requestOptions: request,
          response: Response<Map<String, dynamic>>(
            statusCode: 409,
            requestOptions: request,
            data: {'reason': 'product_stale'},
          ),
        );
      }
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.connectionError,
      );
    }
    if (path.endsWith('/quote')) quoteReads++;
    return Response<T>(
      data: quote as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _mount(
  WidgetTester tester,
  List<OtcommerceCartLine> lines, {
  OtcommerceCommissionPolicy policy = const OtcommerceCommissionPolicy(
    mode: 'none',
  ),
  double? rate = 1,
  bool review = false,
  bool pageMode = false,
  bool postDelivery = false,
  _Api? api,
}) async {
  tester.view.physicalSize = const Size(440, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final date = DateTime(2026, 11, 20);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api ?? _Api()),
        postOverviewProvider.overrideWith(
          (ref) => ref.watch(postApiProvider).overview(),
        ),
        otcommerceIdentityProvider.overrideWithValue('test:1'),
        otcommerceCartScopeProvider.overrideWithValue((
          identity: 'test:1',
          codeId: 7,
        )),
        otcommerceCartProvider.overrideWith((ref) async => lines),
        otcommercePricingProvider.overrideWith(
          (ref) async => OtcommercePricingMetadata(
            policy: policy,
            rateMicro: rate == null
                ? null
                : otcommerceScaledAmount(rate.toString(), 6),
            rateDate: date,
          ),
        ),
        currentCnyRateProvider.overrideWith(
          (ref) async =>
              rate == null ? null : CurrentCnyRate(date: date, rubPerCny: rate),
        ),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: OtcommercePricingScope(
            child: review
                ? OtcommerceCheckoutReview(postDelivery: postDelivery)
                : pageMode
                ? OtcommerceCartView(pageMode: true, postDelivery: postDelivery)
                : const SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: OtcommerceCartView(),
                    ),
                  ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const allowed = {'id': 7, 'code': '2A-01'};
  const other = {'id': 8, 'code': '2A-02'};
  const submitKey = ValueKey('otcommerce-submit-order');
  Future<_Api> reviewPost(WidgetTester tester, PostRecord overview) async {
    SharedPreferences.setMockInitialValues({});
    final api = _Api()
      ..quote = {'canSubmit': true, 'quoteToken': 'server-quote'}
      ..overview = overview;
    await _mount(
      tester,
      [_line('one', 100)],
      review: true,
      postDelivery: true,
      api: api,
    );
    return api;
  }

  for (final enabled in [false, true]) {
    testWidgets('Cargo checkout offers Post only when enabled: $enabled', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final api = _Api()
        ..quote = {'canSubmit': true, 'quoteToken': 'server-quote'}
        ..overview = enabled
            ? {
                'enabled': true,
                'codes': [allowed],
              }
            : {};
      await _mount(tester, [_line('one', 100)], review: true, api: api);
      expect(find.byKey(submitKey), findsOneWidget);
      expect(
        find.byType(SwitchListTile),
        enabled ? findsOneWidget : findsNothing,
      );
      if (!enabled) {
        expect(
          find.textContaining(RegExp('post', caseSensitive: false)),
          findsNothing,
        );
      }
      expect(api.submitted, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  for (final data in <PostRecord>[
    {'enabled': false, 'companyEnabled': false, 'setupRequired': true},
    {
      'enabled': true,
      'codes': [other],
    },
    {'enabled': true, 'clientCodes': []},
    {
      'enabled': true,
      'setupRequired': true,
      'codes': [allowed],
    },
    {'enabled': false},
  ]) {
    testWidgets(
      'unavailable POST requires an explicit switch to Cargo: $data',
      (tester) async {
        final api = await reviewPost(tester, data);
        expect(find.byType(SwitchListTile), findsNothing);
        expect(
          find.textContaining(
            data['setupRequired'] == true
                ? 'Доставка Post пока недоступна'
                : 'Для этого кода Post недоступен',
          ),
          findsOneWidget,
        );
        expect(find.text('Вернуться в корзину'), findsOneWidget);
        expect(find.byKey(submitKey), findsNothing);
        await tester.tap(find.text('Выбрать Карго'));
        await tester.pumpAndSettle();
        expect(api.submitted, isEmpty);
        await tester.tap(find.byKey(submitKey));
        await tester.pumpAndSettle();
        expect(api.submitted.single.containsKey('serviceDirection'), isFalse);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final data in <PostRecord>[
    {
      'enabled': true,
      'codes': [allowed],
    },
    {
      'enabled': true,
      'clientCodes': [other, allowed],
    },
    {'enabled': true},
  ]) {
    testWidgets(
      'POST keeps the direction and request key after a lost response: $data',
      (tester) async {
        final api = await reviewPost(tester, data);
        expect(
          tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isTrue,
        );
        await tester.tap(find.byKey(submitKey));
        await tester.pumpAndSettle();
        expect(api.submitted.single['serviceDirection'], 'post');
        expect(api.checkedKeys.single, api.submitted.single['idempotencyKey']);
        api.overview = {'enabled': false};
        ProviderScope.containerOf(
          tester.element(find.byType(OtcommerceCheckoutReview)),
          listen: false,
        ).invalidate(postOverviewProvider);
        await tester.pumpAndSettle();
        expect(find.text('Выбрать Карго'), findsNothing);
        expect(find.text('Проверяем статус заказа 2A POST'), findsOneWidget);
        await tester.tap(find.byKey(submitKey));
        await tester.pumpAndSettle();
        expect(api.submitted, hasLength(2));
        expect(api.submitted.last, api.submitted.first);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'available Poizon snapshot keeps selected SKU price and commission',
    (tester) async {
      await _mount(
        tester,
        [_line('poizon', 999, provider: 'poizon', sku: true, skuPrice: 2487)],
        rate: 10,
        policy: const OtcommerceCommissionPolicy(
          mode: 'flat',
          percentBasisPoints: 500,
        ),
      );
      expect(find.text('24\u00a0870,00 ₽'), findsWidgets);
      expect(find.text('1\u00a0243,50 ₽'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cart-preview-total')),
          matching: find.text('26\u00a0113,50 ₽'),
        ),
        findsOneWidget,
      );
      expect(find.text('9\u00a0990,00 ₽'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'expired Poizon keeps the row and never advertises its old price',
    (tester) async {
      await _mount(tester, [
        _line(
          'poizon',
          999,
          provider: 'poizon',
          sku: true,
          expired: true,
          skuPrice: 2487,
        ),
      ], rate: 10);
      expect(
        find.byKey(const ValueKey('cart-unavailable-poizon')),
        findsOneWidget,
      );
      expect(find.text('24\u00a0870,00 ₽'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cart-preview-total')),
          matching: find.text('Уточняется'),
        ),
        findsOneWidget,
      );
      expect(find.text('9\u00a0990,00 ₽'), findsNothing);
      expect(find.text('0,00 ₽'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  for (final post in [false, true]) {
    testWidgets(
      'mobile cart (POST: $post) builds nearby rows and totals every selected item',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await _mount(
          tester,
          List.generate(40, (i) => _line('$i', 10, sku: true)),
          pageMode: true,
          postDelivery: post,
          rate: 2,
          policy: const OtcommerceCommissionPolicy(
            mode: 'flat',
            percentBasisPoints: 500,
          ),
        );
        // POST rows are shorter. Allow the viewport and Flutter's scroll cache.
        final rows = find.byType(Checkbox, skipOffstage: false);
        expect(rows.evaluate().length, inInclusiveRange(1, 15));
        expect(find.text('Товар 0'), findsOneWidget);
        expect(find.text('Товар 39', skipOffstage: false), findsNothing);

        await tester.scrollUntilVisible(
          find.byKey(const ValueKey('cart-preview-total')),
          600,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Товар 39'), findsOneWidget);
        expect(find.text('840,00 ₽'), findsOneWidget);
        expect(find.text('Оформить заказ'), findsOneWidget);
        expect(rows.evaluate().length, inInclusiveRange(1, 15));
      },
    );
  }

  testWidgets('cart order commission uses selected basket across providers', (
    tester,
  ) async {
    await _mount(
      tester,
      [
        _line('one', 100),
        _line('two', 200, provider: 'taobao'),
        _line('excluded', 1000, selected: false),
      ],
      policy: OtcommerceCommissionPolicy(
        mode: 'tiered',
        basis: 'order_subtotal',
        tiers: [
          OtcommerceCommissionTier(
            minimumKopecks: BigInt.zero,
            basisPoints: 1000,
          ),
          OtcommerceCommissionTier(
            minimumKopecks: BigInt.from(20000),
            basisPoints: 500,
          ),
          OtcommerceCommissionTier(
            minimumKopecks: BigInt.from(100000),
            basisPoints: 100,
          ),
        ],
      ),
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('cart-preview-total')),
    );
    final total = find.descendant(
      of: find.byKey(const ValueKey('cart-preview-total')),
      matching: find.text('315,00 ₽'),
    );
    expect(total, findsOneWidget);
    expect(find.text('300,00 ₽'), findsOneWidget);
    expect(find.text('15,00 ₽'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'cart rounds after converting full line and applies simple quantity tier',
    (tester) async {
      await _mount(tester, [_line('round', .01, quantity: 2)], rate: .5);
      final total = find.descendant(
        of: find.byKey(const ValueKey('cart-preview-total')),
        matching: find.text('0,01 ₽'),
      );
      expect(total, findsOneWidget);
      expect(find.text('0,02 ₽'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await _mount(tester, [
        _line(
          'tier',
          10,
          quantity: 3,
          tiers: [
            {'minQuantity': 3, 'priceCny': 8},
          ],
        ),
      ]);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cart-preview-total')),
          matching: find.text('24,00 ₽'),
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('unknown rate and ambiguous SKU tier never become zero totals', (
    tester,
  ) async {
    await _mount(tester, [_line('rate', 10)], rate: null);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cart-preview-total')),
        matching: find.text('Уточняется'),
      ),
      findsOneWidget,
    );
    expect(find.text('0,00 ₽'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await _mount(tester, [
      _line(
        'sku',
        10,
        quantity: 3,
        sku: true,
        tiers: [
          {'minQuantity': 3, 'priceCny': 8},
        ],
      ),
    ]);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cart-preview-total')),
        matching: find.text('Уточняется'),
      ),
      findsOneWidget,
    );
    expect(find.text('0,00 ₽'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'checkout sends an idempotent application only after explicit confirmation',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = _Api()
        ..quote = {
          'canSubmit': true,
          'quoteToken': 'server-quote',
          'groups': <dynamic>[],
          'issues': <dynamic>[],
          'subtotalRub': '100.00',
          'commissionRub': '5.00',
          'totalRub': '105.00',
        };
      await _mount(tester, [_line('one', 100)], review: true, api: api);
      expect(api.submitted, isEmpty);
      final submit = find.byKey(const ValueKey('otcommerce-submit-order'));
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(api.submitted, hasLength(1));
      expect(api.submitted.single['quoteToken'], 'server-quote');
      expect(api.submitted.single['clientCodeId'], 7);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(api.submitted, hasLength(2));
      expect(
        api.submitted[0]['idempotencyKey'],
        api.submitted[1]['idempotencyKey'],
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'checkout shows authoritative server RUB without converting again',
    (tester) async {
      final row = _QuoteRow({
        'id': 'server',
        'configurationId': null,
        'quantity': 1,
        'revision': 1,
        'selected': true,
        'product': {
          'provider': '1688',
          'id': '123',
          'title': 'Server item',
          'priceCny': 9999,
          'configuredItems': <dynamic>[],
        },
        'pricing': {
          'unitBaseRub': '100.01',
          'baseRub': '100.01',
          'commissionRub': '5.00',
          'totalRub': '105.01',
        },
      });
      final api = _Api()
        ..quote = {
          'canSubmit': false,
          'totalCny': '9999.00',
          'subtotalRub': '100.01',
          'commissionRub': '5.00',
          'totalRub': '105.01',
          'groups': [
            {
              'provider': '1688',
              'items': [row],
              'subtotalCny': '9999.00',
              'subtotalRub': '100.01',
              'commissionRub': '5.00',
              'totalRub': '105.01',
            },
          ],
          'issues': <dynamic>[],
        };
      await _mount(tester, [], rate: 99, review: true, api: api);
      expect(row.productReads, 1);
      tester.view.physicalSize = const Size(400, 932);
      await tester.pumpAndSettle();
      expect(api.quoteReads, 1);
      expect(row.productReads, 1);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('checkout-server-total')),
          matching: find.text('105,01 ₽'),
        ),
        findsOneWidget,
      );
      expect(find.text('100,01 ₽'), findsWidgets);
      expect(find.text('5,00 ₽'), findsWidgets);
      expect(find.textContaining('CNY'), findsNothing);
      expect(find.text('Оплатить'), findsNothing);
      expect(
        find.byKey(const ValueKey('otcommerce-submit-order')),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'new expiry at submission refreshes the quote without retrying the order',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final api = _Api()
        ..rejectExpiredProduct = true
        ..quote = {
          'canSubmit': true,
          'quoteToken': 'server-quote',
          'groups': <dynamic>[],
          'issues': <dynamic>[],
          'subtotalRub': '20.00',
          'commissionRub': '0.00',
          'totalRub': '20.00',
        };
      await _mount(tester, [_line('one', 20)], review: true, api: api);
      const submit = ValueKey('otcommerce-submit-order');
      api.quote = {
        'canSubmit': false,
        'issues': [
          {'lineId': 'one', 'reason': 'product_stale'},
        ],
        'groups': [
          {
            'provider': '1688',
            'items': [
              {
                'id': 'one',
                'quantity': 1,
                'revision': 1,
                'product': {
                  'provider': '1688',
                  'id': '123',
                  'title': 'Товар one',
                },
              },
            ],
          },
        ],
      };
      await tester.tap(find.byKey(submit));
      await tester.pumpAndSettle();
      expect(api.submitted, hasLength(1));
      expect(api.quoteReads, 2);
      expect(find.text('Товар недоступен'), findsOneWidget);
      expect(find.byKey(submit), findsNothing);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
