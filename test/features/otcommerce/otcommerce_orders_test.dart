import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_orders_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_orders_screen.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_store_design.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import '../../helpers/pixso_render.dart';

typedef _ScopeValue = ({String identity, int codeId});

class _Scope extends Notifier<_ScopeValue?> {
  @override
  _ScopeValue? build() => (identity: 'site:1', codeId: 1);
  void select(int code) => state = (identity: 'site:$code', codeId: code);
}

final _scope = NotifierProvider<_Scope, _ScopeValue?>(_Scope.new);

class _Enabled extends Notifier<bool> {
  @override
  bool build() => true;
  void disable() => state = false;
}

final _enabled = NotifierProvider<_Enabled, bool>(_Enabled.new);

Map<String, dynamic> order(int id, {String status = 'awaiting_payment'}) => {
  'id': id,
  'number': 'IM-$id',
  'status': status,
  'createdAt': '2026-11-21T10:00:00Z',
  'clientCode': {'id': 1, 'code': '2A-01'},
  'totalRub': '1050.00',
  'totalCny': '105.00',
  'commissionRub': '50.00',
  'items': [
    {
      'provider': '1688',
      'title': 'Портативная электростанция Pecron E600',
      'quantity': 2,
      'totalRub': '1050.00',
      'options': [
        {'name': 'Модель', 'value': 'E600 LFP'},
        {'name': 'Цвет', 'value': 'Серый'},
      ],
    },
  ],
};

class _Api implements ApiClient {
  final calls = <Map<String, dynamic>>[];
  final queries = <Map<String, dynamic>>[];
  bool fail = false;
  String? failReason;
  bool submissionInHistory = false;
  String orderStatus = 'awaiting_payment';
  Map<String, dynamic>? existingPayment;
  Completer<Map<String, dynamic>>? pendingFirst;
  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    calls.add({'path': path, ...?data as Map<String, dynamic>?});
    if (failReason != null) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: 409,
          data: {'reason': failReason},
        ),
      );
    }
    if (fail) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.connectionError,
      );
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'order': order(7),
                'payment': {
                  'id': 8,
                  'status': 'pending',
                  'amountRub': '1050.00',
                  'purpose': 'Выкуп товара Taobao 105 CNY',
                  'qrPayload': 'ST00012|Name=Fixture|Sum=105000',
                  'receipt': null,
                },
              }
              as T,
    );
  }

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    queries.add({'path': path, ...?queryParameters});
    if (path.endsWith('/file')) {
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        headers: Headers.fromMap({
          'content-type': ['application/pdf'],
        }),
        data: <int>[1, 2, 3] as T,
      );
    }
    final Map<String, dynamic> body;
    if (path.endsWith('/orders/submission')) {
      body = {
        'order': submissionInHistory ? {'id': 7} : null,
      };
    } else if (path.endsWith('/orders')) {
      body = pendingFirst != null && queryParameters?['clientCodeId'] == 1
          ? await pendingFirst!.future
          : {
              'items': [order(queryParameters?['clientCodeId'] as int? ?? 1)],
              'hasMore': false,
            };
    } else {
      body = {
        'order': {
          ...order(7, status: orderStatus),
          if (existingPayment != null) 'payment': existingPayment,
        },
      };
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: body as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _mount(WidgetTester tester, _Api api, Widget child) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        otcommerceIdentityProvider.overrideWithValue('site:1'),
        otcommerceCartScopeProvider.overrideWith((ref) => ref.watch(_scope)),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
  await tester.pump();
}

void main() {
  setUpAll(() async {
    await loadKeyboardAcceptanceFonts();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test(
    'lost submit response reuses persistent key and success clears intention',
    () async {
      final transport = _Api()..fail = true;
      final api = OtcommerceOrdersApi(transport);
      Future<Map<String, dynamic>> submit() => api.submit(
        owner: 'site:1',
        codeId: 1,
        quoteToken: 'quote',
        cartRevision: [
          {'id': 'a', 'revision': 1, 'quantity': 2},
        ],
      );
      await expectLater(submit(), throwsA(isA<DioException>()));
      final key = transport.calls.single['idempotencyKey'];
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getKeys(), isNotEmpty);
      transport.fail = false;
      expect(
        (await OtcommerceOrdersApi(transport).submit(
          owner: 'site:1',
          codeId: 1,
          quoteToken: 'a-new-preview-token',
          cartRevision: [
            {'id': 'a', 'revision': 1, 'quantity': 2},
          ],
        ))['id'],
        7,
      );
      expect(transport.calls.last['quoteToken'], 'quote');
      expect(transport.calls.last['idempotencyKey'], key);
      expect(preferences.getKeys(), isEmpty);
    },
  );
  test(
    'a restarted client checks the lost response without resubmitting',
    () async {
      final transport = _Api()..fail = true;
      await expectLater(
        OtcommerceOrdersApi(transport).submit(
          owner: 'site:1',
          codeId: 1,
          quoteToken: 'quote',
          cartRevision: [
            {'id': 'a', 'revision': 1, 'quantity': 2},
          ],
        ),
        throwsA(isA<DioException>()),
      );
      final restarted = OtcommerceOrdersApi(transport);
      final other = await restarted.checkPending(
        owner: 'site:2',
        codeId: 1,
        isCurrent: () => true,
      );
      expect(other.confirmed, isEmpty);
      expect(transport.queries, isEmpty);

      final waiting = await restarted.checkPending(
        owner: 'site:1',
        codeId: 1,
        isCurrent: () => true,
      );
      expect(waiting.pending, isTrue);
      expect(waiting.confirmed, isEmpty);
      transport.submissionInHistory = true;
      final recovered = await restarted.checkPending(
        owner: 'site:1',
        codeId: 1,
        isCurrent: () => true,
      );
      expect(recovered.pending, isFalse);
      expect(recovered.confirmed.values, [7]);
      expect(transport.calls, hasLength(1));
      expect(
        transport.queries.last['idempotencyKey'],
        transport.calls.single['idempotencyKey'],
      );
      await restarted.acknowledgePending(recovered.confirmed.keys.single);
      final acknowledged = await restarted.checkPending(
        owner: 'site:1',
        codeId: 1,
        isCurrent: () => true,
      );
      expect(acknowledged.confirmed, isEmpty);
    },
  );
  test(
    'different account, code or cart revision is a separate intention',
    () async {
      final transport = _Api()..fail = true;
      final api = OtcommerceOrdersApi(transport);
      for (final scope in [
        ('site:1', 1, 1),
        ('site:2', 1, 1),
        ('site:1', 2, 1),
        ('site:1', 1, 2),
      ]) {
        await expectLater(
          api.submit(
            owner: scope.$1,
            codeId: scope.$2,
            quoteToken: 'quote',
            cartRevision: [
              {'id': 'a', 'revision': scope.$3, 'quantity': 1},
            ],
          ),
          throwsA(isA<DioException>()),
        );
      }
      expect(
        transport.calls.map((v) => v['idempotencyKey']).toSet(),
        hasLength(4),
      );
    },
  );
  test(
    'explicit stale quote discards old financial intention before a new confirmation',
    () async {
      final transport = _Api()..failReason = 'quote_expired';
      final api = OtcommerceOrdersApi(transport);
      await expectLater(
        api.submit(
          owner: 'site:1',
          codeId: 1,
          quoteToken: 'old',
          cartRevision: [
            {'id': 'a', 'revision': 1, 'quantity': 2},
          ],
        ),
        throwsA(isA<DioException>()),
      );
      final key = transport.calls.last['idempotencyKey'];
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      transport.failReason = null;
      await api.submit(
        owner: 'site:1',
        codeId: 1,
        quoteToken: 'fresh',
        cartRevision: [
          {'id': 'a', 'revision': 1, 'quantity': 2},
        ],
      );
      expect(transport.calls.last['idempotencyKey'], isNot(key));
      expect(transport.calls.last['quoteToken'], 'fresh');
    },
  );
  test('scope change during intent preparation prevents sending', () async {
    final transport = _Api();
    await expectLater(
      OtcommerceOrdersApi(transport).submit(
        owner: 'site:1',
        codeId: 1,
        quoteToken: 'quote',
        cartRevision: [],
        isCurrent: () => false,
      ),
      throwsStateError,
    );
    expect(transport.calls, isEmpty);
  });
  test('receipt file API cannot fetch an unrelated private resource', () async {
    final transport = _Api();
    await expectLater(
      OtcommerceOrdersApi(transport).receiptFile(7, '/api/client/private/file'),
      throwsFormatException,
    );
    expect(transport.queries, isEmpty);
  });
  test(
    'owned receipt file uses authenticated API path and preserves MIME',
    () async {
      final transport = _Api();
      final file = await OtcommerceOrdersApi(
        transport,
      ).receiptFile(7, '/api/shop/otcommerce/orders/7/receipts/8/file');
      expect(file.extension, 'pdf');
      expect(file.bytes, [1, 2, 3]);
      expect(
        transport.queries.single['path'],
        '/shop/otcommerce/orders/7/receipts/8/file',
      );
      await expectLater(
        OtcommerceOrdersApi(transport).receiptFile(
          7,
          '/api/shop/otcommerce/orders/7/receipts/../../private/file',
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'OT catalogue availability is additive and does not enable legacy exports',
    () {
      final value = MarketplaceAvailability.fromJson({
        'available': false,
        'platforms': <dynamic>[],
        'otcommerce': {
          'available': true,
          'providers': [
            {'provider': '1688', 'available': true},
            {'provider': 'poizon', 'available': false},
          ],
        },
      });
      expect(value.otcommerceAvailable, isTrue);
      expect(value.otcommerceProviders, {'1688'});
      expect(value.hasBrowsablePlatform, isFalse);
      expect(
        MarketplaceAvailability.fromJson({
          'available': true,
          'platforms': [],
        }).otcommerceAvailable,
        isFalse,
      );
    },
  );
  testWidgets('disabled catalogue gate leaves history action accessible', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shopAvailabilityProvider.overrideWith(
            (ref) async => MarketplaceAvailability.unavailable,
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(body: OtcommerceAccessGate(child: Text('CATALOGUE'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('CATALOGUE'), findsNothing);
    expect(find.text('Мои заказы'), findsOneWidget);
  });
  testWidgets('catalogue gate enables only the available OT provider', (
    tester,
  ) async {
    final availability = MarketplaceAvailability.fromJson({
      'available': false,
      'platforms': <dynamic>[],
      'otcommerce': {
        'available': true,
        'providers': [
          {'provider': '1688', 'available': true},
          {'provider': 'poizon', 'available': false},
        ],
      },
    });
    Future<void> gate(String provider) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            shopAvailabilityProvider.overrideWith((ref) async => availability),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: OtcommerceAccessGate(
                provider: provider,
                child: const Text('CATALOGUE'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await gate('1688');
    expect(find.text('CATALOGUE'), findsOneWidget);
    await gate('poizon');
    expect(find.text('CATALOGUE'), findsNothing);
    expect(find.text('Мои заказы'), findsOneWidget);
  });
  testWidgets('order history ignores late response after owner scope changes', (
    tester,
  ) async {
    final api = _Api()..pendingFirst = Completer<Map<String, dynamic>>();
    await _mount(tester, api, const OtcommerceOrdersScreen());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(OtcommerceOrdersScreen)),
    );
    container.read(_scope.notifier).select(2);
    await tester.pumpAndSettle();
    expect(find.text('IM-2'), findsOneWidget);
    api.pendingFirst!.complete({
      'items': [order(999)],
      'hasMore': false,
    });
    await tester.pumpAndSettle();
    expect(find.text('IM-999'), findsNothing);
    expect(find.text('IM-2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final width in [320.0, 440.0]) {
    testWidgets('order details layout fits $width', (tester) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(_Api()),
            otcommerceIdentityProvider.overrideWithValue('site:1'),
            otcommerceCartScopeProvider.overrideWithValue((
              identity: 'site:1',
              codeId: 1,
            )),
          ],
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Gilroy'),
            home: RepaintBoundary(
              key: boundary,
              child: const Scaffold(
                backgroundColor: Color(0xFFF5F5F7),
                body: OtcommerceOrdersScreen(orderId: 7),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Портативная электростанция Pecron E600'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final image =
            await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage();
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(
          '/tmp/2a-im-order-${width.toInt()}.png',
        ).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    });
  }
  testWidgets(
    'disabling the store closes its cached catalogue and rejects global reopen',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(_Api()),
            otcommerceIdentityProvider.overrideWithValue('site:1'),
            otcommerceCartScopeProvider.overrideWithValue((
              identity: 'site:1',
              codeId: 1,
            )),
            otcommerceFavoritesProvider.overrideWith((ref) async => []),
            shopAvailabilityProvider.overrideWith(
              (ref) async => MarketplaceAvailability(
                available: false,
                reason: null,
                platforms: const [],
                otcommerceAvailable: ref.watch(_enabled),
                otcommerceProviders: const {'1688'},
              ),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: OtcommerceAccessGate(child: OtcommerceShopScreen()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OtcommerceAccessGate)),
      );
      container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceCategorySheet), findsOneWidget);
      container.read(_enabled.notifier).disable();
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceCategorySheet), findsNothing);
      expect(find.text('Магазин недоступен'), findsOneWidget);
      container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceCategorySheet), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('paid order does not offer a second payment', (tester) async {
    await _mount(
      tester,
      _Api()..orderStatus = 'paid',
      const OtcommerceOrdersScreen(orderId: 7),
    );
    await tester.pumpAndSettle();
    expect(find.text('Оплата подтверждена'), findsOneWidget);
    expect(find.text('Оплатить'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('awaiting payment opens frozen QR and purpose', (tester) async {
    final api = _Api();
    await _mount(tester, api, const OtcommerceOrdersScreen(orderId: 7));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Оплатить'));
    await tester.tap(find.text('Оплатить'));
    await tester.pumpAndSettle();
    expect(find.text('Выкуп товара Taobao 105 CNY'), findsOneWidget);
    expect(find.text('Скопировать назначение'), findsNothing);
    expect(find.text('Прикрепить чек'), findsOneWidget);
    final code = find.text('2A-01');
    final amount = find.text('1\u00a0050,00 ₽').first;
    expect(tester.widget<Text>(code).textAlign, TextAlign.end);
    expect(tester.getRect(code).right, tester.getRect(amount).right);
    expect(api.calls.single['path'], '/shop/otcommerce/orders/7/payment');
    expect(tester.takeException(), isNull);
  });

  testWidgets('order status and amount end at the right inset of the ticket', (
    tester,
  ) async {
    await _mount(tester, _Api(), const OtcommerceOrdersScreen());
    await tester.pumpAndSettle();
    final right = tester.getRect(find.byType(StoreTicket)).right - 12;
    final status = find.text('• Ожидает оплаты');
    final amount = find.text('1\u00a0050,00 ₽');
    expect(tester.widget<Text>(status).textAlign, TextAlign.end);
    expect(tester.getRect(status).right, right);
    expect(tester.getRect(amount).right, right);
  });

  for (final (status, receiptStatus, heading, canUpload) in [
    ('awaiting_payment', 'rejected', 'Чек отклонён', true),
    ('payment_review', 'pending_review', 'Оплата на проверке', false),
    ('paid', 'approved', 'Оплата подтверждена', false),
    ('cancelled', 'rejected', 'Заказ отменён', false),
  ]) {
    testWidgets('order $status / $receiptStatus displays its payment state', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      final api = _Api()
        ..orderStatus = status
        ..existingPayment = {
          'amountRub': '1050.00',
          'purpose': 'Заказ IM-7 · 2A-01',
          'qrPayload': 'ST00012|Name=Fixture|Sum=105000',
          'receipt': {
            'status': receiptStatus,
            'fileUrl': 'https://example.com/receipt.pdf',
          },
        };
      await _mount(
        tester,
        api,
        RepaintBoundary(
          key: boundary,
          child: const OtcommerceOrdersScreen(orderId: 7),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(heading), findsOneWidget);
      expect(find.text('Оплатить'), findsNothing);
      expect(
        find.byType(QrImageView),
        canUpload ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Прикрепить чек'),
        canUpload ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
      expect(api.calls, isEmpty);
      await savePixsoRender(
        tester,
        boundary,
        'order-$receiptStatus-$status',
        environmentKey: 'STORE_ORDER_RENDER_DIR',
      );
    });
  }
}
