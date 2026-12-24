import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_order_payment.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_refresh_indicator.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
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
      'id': 'order-line-1',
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
  Map<String, dynamic>? fulfillment;
  Completer<Map<String, dynamic>>? pendingFirst;
  FutureOr<Map<String, dynamic>> Function(int page)? historyPage;
  Map<String, dynamic>? detail;
  Map<String, dynamic>? lastPostQuery;
  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    lastPostQuery = queryParameters;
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
    } else if (path.endsWith('/orders') && historyPage != null) {
      body = await historyPage!(queryParameters!['page'] as int);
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
          ...?detail,
          if (existingPayment != null) 'payment': existingPayment,
          if (fulfillment != null) 'fulfillment': fulfillment,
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

class _Picker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => FilePickerResult([
    PlatformFile(
      name: 'proof.pdf',
      size: 4,
      bytes: Uint8List.fromList([37, 80, 68, 70]),
    ),
  ]);
}

Map<String, dynamic> _methodPayment(String method, int id) => {
  'id': id,
  'status': 'pending',
  'method': method,
  'currency': method == 'bank_qr' ? 'RUB' : 'CNY',
  'amount': method == 'bank_qr' ? '8496.00' : '649',
  'amountRub': '8496.00',
  'purpose': 'Заказ IM-7',
  'qrPayload': method == 'bank_qr' ? 'ST00012|Name=Fixture|Sum=849600' : '',
  if (method != 'bank_qr') 'qrImageUrl': '/uploads/agent-brand/$method.png',
};

class _MethodApi extends _Api {
  _MethodApi({String method = 'bank_qr'}) {
    existingPayment = _methodPayment(method, 8);
    detail = {
      'totalRub': '8496.00',
      'paymentMethods': ['bank_qr', 'alipay', 'wechat'],
    };
  }
  bool loseResponse = false;
  bool wrongMethod = false;
  final files = <FormData>[];

  @override
  Future<String> getMediaCacheIdentity() async => 'shop-fixture';

  @override
  Future<Response<T>> getWithProgress<T>(
    String path, {
    Options? options,
    required ProgressCallback onReceiveProgress,
  }) async => Response<T>(
    requestOptions: RequestOptions(path: path),
    statusCode: 200,
    data:
        base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGP4DwQACfsD/fteaysAAAAASUVORK5CYII=',
            )
            as T,
  );

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final request = RequestOptions(path: path);
    if (data is FormData) {
      files.add(data);
      if (!this.fail) {
        orderStatus = 'payment_review';
        existingPayment = {
          ...existingPayment!,
          'receipt': {'id': 55, 'status': 'pending_review'},
        };
      }
    } else {
      calls.add({'path': path, ...data as Map<String, dynamic>});
      if (!this.fail && !wrongMethod) {
        existingPayment = _methodPayment(
          data['method'] as String,
          (existingPayment!['id'] as int) + 1,
        );
      }
    }
    if (this.fail || loseResponse) {
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      );
    }
    return Response<T>(
      requestOptions: request,
      statusCode: 200,
      data: {'payment': existingPayment} as T,
    );
  }
}

Future<void> _decode(WidgetTester tester, String method) async {
  await tester.pump();
  final qr = find.byKey(ValueKey('/uploads/agent-brand/$method.png'));
  expect(qr, findsOneWidget);
  await tester.runAsync(
    () => precacheImage(tester.widget<Image>(qr).image, tester.element(qr)),
  );
  await tester.pumpAndSettle();
}

class _ShopNotifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];

  void publish(String change, String id) {
    state = AsyncData([
      NotificationItem.fromPushData({
        'type': change,
        'shopOrderId': '7',
        'notificationId': id,
        'route': '/shop/orders/7',
      }),
    ]);
  }
}

Future<void> _mount(
  WidgetTester tester,
  _Api api,
  Widget child, {
  bool withCode = true,
  PostRecord? postOverview,
  _ShopNotifications? shopNotifications,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        otcommerceIdentityProvider.overrideWithValue('site:1'),
        if (postOverview != null)
          postOverviewProvider.overrideWithValue(AsyncData(postOverview)),
        otcommerceCartScopeProvider.overrideWith(
          (ref) => withCode ? ref.watch(_scope) : null,
        ),
        if (shopNotifications != null)
          notificationsControllerProvider.overrideWith(() => shopNotifications),
      ],
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
  await tester.pump();
}

Future<GoRouter> _mountOrderRoutes(
  WidgetTester tester,
  _Api api, {
  bool post = false,
  bool wide = false,
  bool zh = false,
  _ShopNotifications? notifications,
}) async {
  Widget screen(BuildContext context, GoRouterState state) =>
      WidePageHeaderScope(
        visible: wide,
        child: Scaffold(
          body: OtcommerceOrdersScreen(
            orderId: int.tryParse(state.pathParameters['id'] ?? ''),
            postDelivery: state.uri.queryParameters['delivery'] == 'post',
          ),
        ),
      );
  final router = GoRouter(
    initialLocation: post ? '/shop/orders?delivery=post' : '/shop/orders',
    routes: [
      GoRoute(
        path: '/shop/orders',
        builder: screen,
        routes: [GoRoute(path: ':id', builder: screen)],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        otcommerceIdentityProvider.overrideWithValue('site:1'),
        otcommerceCartScopeProvider.overrideWithValue((
          identity: 'site:1',
          codeId: 1,
        )),
        postOverviewProvider.overrideWithValue(
          const AsyncData({'hasHistory': true}),
        ),
        notificationsControllerProvider.overrideWith(
          () => notifications ?? _ShopNotifications(),
        ),
      ],
      child: MaterialApp.router(
        locale: zh ? const Locale('zh') : const Locale('ru'),
        supportedLocales: const [Locale('zh'), Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  setUpAll(() async {
    // Chrome's Flutter test host does not serve the app's font assets.
    if (kIsWeb) return;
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
  testWidgets(
    'Cargo orders never offer Post for an agent without Post access',
    (tester) async {
      final api = _Api();
      await _mount(
        tester,
        api,
        const OtcommerceOrdersScreen(),
        postOverview: const {},
      );
      await tester.pumpAndSettle();
      expect(api.queries.single.containsKey('serviceDirection'), isFalse);
      expect(api.queries.single['paymentUi'], 2);
      expect(find.text('IM-1'), findsOneWidget);
      expect(find.byKey(const ValueKey('orders-post')), findsNothing);
      expect(
        find.textContaining(RegExp('post', caseSensitive: false)),
        findsNothing,
      );
    },
  );
  testWidgets(
    'Post orders switch direction on the server and fence late pages',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.reset);
      final delayed = Completer<Map<String, dynamic>>();
      final api = _Api()..pendingFirst = delayed;
      await _mount(
        tester,
        api,
        const OtcommerceOrdersScreen(postDelivery: true),
        postOverview: const {'enabled': true},
      );
      expect(api.queries.single['serviceDirection'], 'post');
      expect(find.byType(StorePageHeading), findsOneWidget);
      expect(find.text('Карго'), findsOneWidget);
      expect(find.text('Post'), findsOneWidget);
      api.pendingFirst = null;
      await tester.tap(find.byKey(const ValueKey('orders-cargo')));
      await tester.pumpAndSettle();
      expect(find.byType(StoreTicket), findsOneWidget);
      expect(api.queries.last.containsKey('serviceDirection'), isFalse);
      expect(api.queries.last['page'], 1);
      expect(find.text('IM-1'), findsOneWidget);
      delayed.complete({
        'items': [
          {...order(17), 'serviceDirection': 'post'},
        ],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.text('IM-17'), findsNothing);
      expect(find.text('IM-1'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('orders-post')));
      await tester.pumpAndSettle();
      expect(api.queries.last['page'], 1);
      expect(api.queries.last['serviceDirection'], 'post');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'both order directions share tickets and open the selected history in Chinese',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 800);
      addTearDown(tester.view.reset);
      final api = _Api()
        ..orderStatus = 'order_review'
        ..detail = {
          'serviceDirection': 'post',
          'postWarehouse': {'address': '仓库 A-01'},
        }
        ..historyPage = (_) => {
          'items': [order(7, status: 'order_review')],
          'hasMore': false,
        };
      await _mountOrderRoutes(tester, api, zh: true);
      expect(api.queries.single.containsKey('serviceDirection'), isFalse);
      final list = tester.widget<ListView>(find.byType(ListView));
      expect(
        list.padding!.resolve(TextDirection.ltr).bottom,
        closeTo(62 + 8.8 + 12, .01),
      );
      final position = tester.getRect(find.byType(StoreTicket));
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(api.queries.last['serviceDirection'], 'post');
      expect(tester.getRect(find.byType(StoreTicket)), position);
      await tester.tap(find.text('IM-7'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OtcommerceOrdersScreen>(find.byType(OtcommerceOrdersScreen))
            .postDelivery,
        isTrue,
      );
      expect(find.text('仓库 A-01'), findsOneWidget);
      expect(find.text('您的订单正在审核'), findsOneWidget);
      expect(find.text('付款'), findsNothing);
      expect(api.calls, isEmpty);
      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byType(StoreTicket)), position);
      expect(api.queries, hasLength(3));
      expect(tester.takeException(), isNull);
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
  for (final post in [false, true]) {
    testWidgets(
      'wide order detail reuses pages and updates the ticket on notification (POST: $post)',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 932);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final notifications = _ShopNotifications();
        final api = _Api()
          ..orderStatus = 'order_review'
          ..detail = {'serviceDirection': post ? 'post' : 'cargo'}
          ..historyPage = (page) => {
            'items': List.generate(
              20,
              (i) => order(i + 1, status: 'order_review'),
            ),
            'hasMore': true,
          };
        final router = await _mountOrderRoutes(
          tester,
          api,
          wide: true,
          post: post,
          notifications: notifications,
        );
        expect(api.queries.single['serviceDirection'], post ? 'post' : null);
        expect(find.text('Заказ IM-7'), findsNothing);
        final list = tester.widget<ListView>(find.byType(ListView));
        expect(list.padding!.resolve(TextDirection.ltr).bottom, 12);
        final position = tester
            .state<ScrollableState>(find.byType(Scrollable).first)
            .position;
        position.jumpTo(400);
        await tester.pumpAndSettle();
        await tester.tap(find.text('IM-7'));
        await tester.pumpAndSettle();
        expect(find.text('Заказ IM-7'), findsOneWidget);
        expect(api.queries.map((q) => q['path']), [
          '/shop/otcommerce/orders',
          '/shop/otcommerce/orders/7',
        ]);
        api.orderStatus = 'paid';
        notifications.publish('store_order_status_changed', 'revision-2');
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();
        expect(position.pixels, 400);
        expect(find.text('IM-7').hitTestable(), findsOneWidget);
        expect(find.text('• Оплачено'), findsOneWidget);
        expect(api.queries, hasLength(3));
        expect(api.queries.last['path'], '/shop/otcommerce/orders/7');
        expect(api.queries.last['paymentUi'], 2);
      },
    );
  }

  testWidgets(
    'history deduplicates page boundaries and refreshes after a failed read',
    (tester) async {
      final api = _Api()
        ..historyPage = (page) => {
          'items': page == 1
              ? List.generate(20, (i) => order(i + 1))
              : [order(20), order(21)],
          'hasMore': page == 1,
        };
      await _mount(tester, api, const OtcommerceOrdersScreen());
      await tester.pumpAndSettle();
      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('IM-20'), findsOneWidget);
      expect(find.text('IM-21'), findsOneWidget);
      expect(api.queries.map((q) => q['page']), [1, 2]);

      position.jumpTo(0);
      await tester.pumpAndSettle();
      api.historyPage = (_) => throw DioException(
        requestOptions: RequestOptions(path: '/shop/otcommerce/orders'),
        type: DioExceptionType.connectionError,
      );
      await tester
          .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
          .onRefresh();
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить заказы'), findsOneWidget);
      expect(find.text('IM-1'), findsOneWidget);
      api.historyPage = (_) => {
        'items': [order(1, status: 'paid')],
        'hasMore': false,
      };
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text('IM-1'), findsOneWidget);
      expect(find.text('• Оплачено'), findsOneWidget);
      expect(find.text('IM-2'), findsNothing);
      expect(api.queries.map((q) => q['page']), [1, 2, 1, 1]);
    },
  );

  for (final post in [false, true]) {
    testWidgets(
      'long order lazily displays the last item and its actions (POST: $post)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final api = _Api()
          ..orderStatus = post ? 'order_review' : 'paid'
          ..detail = {
            'serviceDirection': post ? 'post' : 'cargo',
            'items': List.generate(
              40,
              (i) => {
                'id': 'item-$i',
                'provider': '1688',
                'title': 'Товар $i',
                'quantity': 1,
                'totalRub': '26.25',
                if (i == 39) 'externalUrl': 'https://example.com/39',
              },
            ),
          };
        if (!post) {
          api.fulfillment = {
            'items': [
              {
                'itemId': 'item-39',
                'tracks': ['TEST-39'],
              },
            ],
          };
        }
        await _mount(
          tester,
          api,
          OtcommerceOrdersScreen(orderId: 7, postDelivery: post),
          shopNotifications: _ShopNotifications(),
        );
        await tester.pumpAndSettle();
        expect(find.text('Товар 0'), findsOneWidget);
        expect(find.text('Товар 39', skipOffstage: false), findsNothing);
        await tester.scrollUntilVisible(
          find.text('Товар 39'),
          460,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Открыть на площадке'), findsOneWidget);
        if (!post) expect(find.text('TEST-39'), findsOneWidget);
        expect(api.queries, hasLength(1));
      },
    );
  }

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
            otcommerceFavoritesProvider.overrideWithBuild((_, _) async => []),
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
  test('shop rejects a mismatched method, amount, image or attempt', () {
    final source = _methodPayment('wechat', 7);
    for (final invalid in [
      {'id': 6},
      {'method': 'alipay'},
      {'currency': 'RUB'},
      {'amount': '648.6'},
      {'amountRub': '8495.99'},
      {'qrImageUrl': ''},
      {'qrImageUrl': 'https://example.org/qr.png'},
      {'qrPayload': 'ST00012|Sum=849600'},
    ]) {
      expect(
        () => OtcommerceOrderPayment.fromJson(
          {...source, ...invalid},
          totalRub: '8496.00',
          expectedPaymentId: 7,
          requestedMethod: 'wechat',
        ),
        throwsFormatException,
      );
    }
  });

  testWidgets('no fallback bank attempt when no methods are available', (
    tester,
  ) async {
    final api = _MethodApi()
      ..existingPayment = null
      ..detail = {'paymentMethods': []};
    final router = await _mountOrderRoutes(tester, api);
    router.go('/shop/orders/7');
    await tester.pumpAndSettle();
    expect(find.text('Оплата пока недоступна'), findsOneWidget);
    expect(find.text('Оплатить'), findsNothing);
    expect(api.calls, isEmpty);
  });

  for (final post in [false, true]) {
    testWidgets(
      'shop switches bank to WeChat to Alipay and restores a lost response post=$post',
      (tester) async {
        tester.view.physicalSize = const Size(320, 810);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final api = _MethodApi()..loseResponse = true;
        final router = await _mountOrderRoutes(
          tester,
          api,
          post: post,
          zh: post,
        );
        router.go(post ? '/shop/orders/7?delivery=post' : '/shop/orders/7');
        await tester.pumpAndSettle();
        expect(find.byType(QrImageView), findsOneWidget);
        for (final (method, oldId) in [('wechat', 8), ('alipay', 9)]) {
          final target = find.byKey(ValueKey('order.payment.method.$method'));
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.tap(target);
          await _decode(tester, method);
          expect(api.calls.last, {
            'path': '/shop/otcommerce/orders/7/payment',
            'method': method,
            'currentPaymentId': oldId,
          });
          expect(find.byType(QrImageView), findsNothing);
          expect(find.text('649 ¥'), findsOneWidget);
          expect(find.text('Заказ IM-7'), findsNothing);
          expect(
            find.text(post ? '保存二维码' : 'Сохранить QR-код'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          api.loseResponse = false;
        }
        expect(api.calls.length, 2);
      },
    );
  }

  testWidgets(
    'wrong method response hides the old QR until the order is refreshed',
    (tester) async {
      final api = _MethodApi()..wrongMethod = true;
      await _mount(tester, api, const OtcommerceOrdersScreen(orderId: 7));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('order.payment.method.wechat')),
      );
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Прикрепить чек'), findsNothing);
      expect(find.text('Обновить заказ'), findsOneWidget);
      await tester.tap(find.text('Обновить заказ'));
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsOneWidget);
      expect(api.calls.length, 1);
    },
  );

  testWidgets(
    'WeChat receipt is kept for retry, uses the same payment ID and recovers a lost reply',
    (tester) async {
      FilePicker.platform = _Picker();
      final api = _MethodApi(method: 'wechat')..fail = true;
      await _mount(tester, api, const OtcommerceOrdersScreen(orderId: 7));
      await _decode(tester, 'wechat');
      final attach = find.text('Прикрепить чек');
      await tester.scrollUntilVisible(attach, 180);
      await tester.pumpAndSettle();
      await tester.tap(attach);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Файлы').hitTestable());
      await tester.pumpAndSettle();
      expect(api.files.length, 1);
      expect(find.text('Отправить чек ещё раз'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      api.fail = false;
      api.loseResponse = true;
      await tester.tap(find.text('Отправить чек ещё раз'));
      await tester.pumpAndSettle();
      expect(api.files.length, 2);
      for (final form in api.files) {
        expect(Map.fromEntries(form.fields), {'paymentId': '8'});
        expect(form.files.single.value.filename, 'proof.pdf');
      }
      expect(find.text('Оплата на проверке'), findsOneWidget);
      expect(find.text('Прикрепить чек'), findsNothing);
      expect(find.text('Способ оплаты'), findsNothing);
      expect(find.text('Юани · WeChat'), findsOneWidget);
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
  for (final post in [false, true]) {
    testWidgets('awaiting payment opens frozen QR and purpose (POST: $post)', (
      tester,
    ) async {
      final api = _Api()
        ..detail = {'serviceDirection': post ? 'post' : 'cargo'};
      await _mount(
        tester,
        api,
        OtcommerceOrdersScreen(orderId: 7, postDelivery: post),
      );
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
      expect(api.lastPostQuery, {'paymentUi': 2});
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('store order deep link stays locked until the manager approval', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api()..orderStatus = 'order_review';
    final notifications = _ShopNotifications();
    await _mount(
      tester,
      api,
      const OtcommerceOrdersScreen(orderId: 7),
      withCode: false,
      shopNotifications: notifications,
    );
    await tester.pumpAndSettle();
    expect(find.text('Выберите код клиента'), findsNothing);
    expect(find.text('• На проверке'), findsOneWidget);
    expect(find.text('Ваш заказ на проверке'), findsOneWidget);
    expect(
      find.text('После проверки заказа вы сможете его оплатить.'),
      findsOneWidget,
    );
    expect(find.text('Оплатить'), findsNothing);
    expect(find.text('Прикрепить чек'), findsNothing);
    expect(find.byType(QrImageView), findsNothing);
    expect(api.calls, isEmpty);

    api.orderStatus = 'awaiting_payment';
    notifications.publish('store_order_status_changed', '10');
    await tester.pumpAndSettle();
    expect(find.text('Оплатить'), findsOneWidget);
    expect(find.text('Ваш заказ на проверке'), findsNothing);
    expect(tester.takeException(), isNull);

    api
      ..orderStatus = 'paid'
      ..fulfillment = {
        'status': 'in_transit',
        'items': [
          {
            'itemId': 'order-line-1',
            'tracks': ['AB123'],
          },
        ],
      };
    notifications.publish('store_order_tracks_updated', '11');
    await tester.pumpAndSettle();
    expect(find.text('В пути'), findsOneWidget);
    expect(find.text('AB123'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('orders wait for page layout before prefetching again', (
    tester,
  ) async {
    final second = Completer<Map<String, dynamic>>();
    Map<String, dynamic> page(int number) => {
      'items': List.generate(20, (i) => order((number - 1) * 20 + i + 1)),
      'hasMore': number < 3,
    };
    final api = _Api()
      ..historyPage = (number) => number == 2 ? second.future : page(number);
    await _mount(tester, api, const OtcommerceOrdersScreen());
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    await tester.pump();
    expect(api.queries.map((q) => q['page']), [1, 2]);

    // The next scroll event still sees the end of page one.
    second.complete(page(2));
    await tester.idle();
    position.jumpTo(position.maxScrollExtent - 1);
    await tester.pumpAndSettle();
    expect(position.extentAfter, greaterThan(400));
    expect(api.queries.map((q) => q['page']), [1, 2]);

    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(api.queries.map((q) => q['page']), [1, 2, 3]);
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
