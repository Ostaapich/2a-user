import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart'
    show WebSocketService, DeltaEvent;
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/delta_sync_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/websocket_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/client_payment_summary_panel.dart';
import 'package:twoalogisticcabineuser/src/features/shell/application/shell_branch_provider.dart';

import 'invoice_test_app.dart';

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
  @override
  Future<void> refresh() async {}
}

class _Socket extends WebSocketService {
  _Socket() : super(serverUrl: 'http://localhost');
  final reconnects = StreamController<void>.broadcast();
  @override
  Stream<void> get reconnected => reconnects.stream;
  final events = StreamController<DeltaEvent>.broadcast();
  @override
  Stream<DeltaEvent> get deltas => events.stream;
  @override
  void dispose() {
    unawaited(reconnects.close());
    unawaited(events.close());
    super.dispose();
  }
}

class _Api extends ApiClient {
  String status = 'paid';
  Completer<void>? hold;
  bool failDetail = false;
  bool covered = false;
  bool get paid => covered || status == 'paid';
  bool get partial => status == 'processing' && !paid;

  final requests = <String>[];
  int count(String path) => requests.where((s) => s == path).length;
  Map<String, dynamic> invoice(int id) => {
    'id': id,
    'invoiceNumber': 'INV-$id',
    'clientCode': {'code': 'TEST'},
    'status': status,
    'createdAt': '2026-12-01T08:00:00Z',
    'placesCount': 1,
    'totalCostUSD': 88.15,
    'totalCostCNY': 632.30,
    'totalCostRUB': 8155.63,
    'paymentSummary': {
      'state': paid
          ? 'paid'
          : partial
          ? 'partial'
          : 'unpaid',
      'requiredRub': '8155.63',
      'creditedRub': paid
          ? '8155.63'
          : partial
          ? '8000.00'
          : '0.00',
      'remainingRub': paid
          ? '0.00'
          : partial
          ? '155.63'
          : '8155.63',
      'overpaidRub': '0.00',
    },
  };
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    requests.add(path);
    if (path == '/invoices/72') await hold?.future;
    if (failDetail && path == '/invoices/17') {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.connectionError,
      );
    }
    final body = switch (path) {
      '/invoices' => {
        'data': [
          for (int i = 17; i < 67; i++)
            {...invoice(i), 'projection': 'client_list'},
        ],
        'total': 50,
        'hasMore': false,
      },
      '/invoices/17' => {'data': invoice(17)},
      '/invoices/72' => {'data': invoice(72)},
      '/statuses' => {'data': []},
      '/carriers/shipments' => {'shipments': []},
      '/client/referral' => {
        'data': {'referralKgBalance': 0},
      },
      '/client/payments/operator-status' => {
        'sleeping': false,
        'reachable': true,
      },
      _ => throw StateError('Unexpected GET $path'),
    };
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: body as T,
    );
  }
}

Future<ProviderContainer> _mount(
  WidgetTester t,
  _Api api,
  _Socket socket, {
  String? initialId,
  String language = 'ru',
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(language == 'zh' ? 320 : 440, 900);
  addTearDown(t.view.reset);
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      authProvider.overrideWith(InvoiceTestAuth.new),
      notificationsControllerProvider.overrideWith(_Notifications.new),
      activeClientCodeProvider.overrideWithValue('TEST'),
      apiClientProvider.overrideWithValue(api),
      webSocketServiceProvider.overrideWithValue(socket),
      staleDataCacheEnabledProvider.overrideWithValue(false),
    ],
  );
  addTearDown(socket.dispose);
  addTearDown(c.dispose);
  c.listen(deltaSyncProvider, (_, _) {});
  final branch = c.read(activeShellBranchIndexProvider.notifier);
  t.binding.addPostFrameCallback(
    (_) => branch.setIndex(ShellBranchIndex.invoices),
  );
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: invoiceTestApp(initialId: initialId, language: language),
    ),
  );
  await t.pumpAndSettle();
  return c;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
  });
  testWidgets(
    'narrow Chinese paid invoice can be closed without payment reads',
    (t) async {
      final api = _Api();
      await _mount(t, api, _Socket(), language: 'zh');
      await t.tap(find.text('INV-17'));
      await t.pumpAndSettle();
      expect(find.text('账单 INV-17'), findsOneWidget);
      expect(find.text('付款'), findsNothing);
      await t.tap(find.text('关闭'));
      await t.pumpAndSettle();
      expect(find.text('账单 INV-17'), findsNothing);
      expect(api.count('/client/payments/operator-status'), 0);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'first frame shares directory reads, real return refreshes and a paid sheet stays idle',
    (t) async {
      final api = _Api();
      final socket = _Socket();
      final c = await _mount(t, api, socket);
      expect(api.count('/invoices'), 1);
      expect(api.count('/statuses'), 1);
      expect(api.count('/client/referral'), 0);
      expect(api.count('/invoices/17'), 0);
      final branch = c.read(activeShellBranchIndexProvider.notifier);
      branch.setIndex(ShellBranchIndex.home);
      await t.pump();
      branch.setIndex(ShellBranchIndex.invoices);
      await t.pumpAndSettle();
      expect(api.count('/invoices'), 2);
      expect(api.count('/statuses'), 2);
      expect(find.text('INV-17'), findsOneWidget);
      await t.tap(find.text('INV-17'));
      await t.pumpAndSettle();
      expect(find.text('Счёт INV-17'), findsOneWidget);
      expect(find.text('\$88,15'), findsWidgets);
      expect(find.text('Оплатить'), findsNothing);
      await t.pump(const Duration(minutes: 2));
      expect(api.count('/invoices/17'), 1);
      expect(api.count('/client/referral'), 0);
      expect(api.count('/client/payments/operator-status'), 0);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'partial invoice retries only the failed detail read and respects full coverage',
    (t) async {
      final api = _Api()..status = 'processing';
      final socket = _Socket();
      await _mount(t, api, socket);
      await t.tap(find.text('INV-17'));
      await t.pumpAndSettle();
      expect(find.text('Доплатить'), findsOneWidget);
      final panel = t.widget<ClientPaymentSummaryPanel>(
        find.byType(ClientPaymentSummaryPanel),
      );
      expect(panel.summary.creditedRub.kopecks, 800000);
      expect(panel.summary.remainingRub.kopecks, 15563);
      expect(api.count('/client/payments/operator-status'), 1);
      await t.pump(const Duration(minutes: 1));
      expect(api.count('/client/payments/operator-status'), 2);

      api.failDetail = true;
      socket.reconnects.add(null);
      await t.pump();
      await t.pump(const Duration(seconds: 2));
      await t.pumpAndSettle();
      expect(find.text('Не удалось загрузить детали счёта.'), findsOneWidget);
      expect(find.text('Доплатить'), findsNothing);
      final lists = api.count('/invoices');
      // The client payment projection may be ahead of the invoice status.
      api.failDetail = false;
      api.covered = true;
      await t.tap(find.text('Повторить'));
      await t.pumpAndSettle();
      expect(api.count('/invoices/17'), 3);
      expect(api.count('/invoices'), lists);
      expect(find.text('Счёт INV-17'), findsOneWidget);
      expect(find.text('Доплатить'), findsNothing);
      expect(find.text('Оплатить'), findsNothing);
      await t.pump(const Duration(minutes: 1));
      expect(api.count('/client/payments/operator-status'), 2);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'returning to invoices does not reuse a payable detail after settlement',
    (t) async {
      final api = _Api()..status = 'unpaid';
      final c = await _mount(t, api, _Socket());
      await t.tap(find.text('INV-17'));
      await t.pumpAndSettle();
      expect(find.text('Оплатить'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      final branch = c.read(activeShellBranchIndexProvider.notifier);
      branch.setIndex(ShellBranchIndex.home);
      await t.pump();
      api.status = 'paid';
      branch.setIndex(ShellBranchIndex.invoices);
      await t.pumpAndSettle();
      expect(api.count('/invoices/17'), 1);
      await t.tap(find.text('INV-17'));
      await t.pumpAndSettle();
      expect(find.text('Счёт INV-17'), findsOneWidget);
      expect(find.text('Оплатить'), findsNothing);
      expect(api.count('/invoices/17'), 2);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'slow deep link outside the first page shares its read with the sheet',
    (t) async {
      final gate = Completer<void>();
      final api = _Api()..hold = gate;
      await _mount(t, api, _Socket(), initialId: '72');
      expect(api.count('/invoices/72'), 1);
      await t.pump(const Duration(seconds: 2));
      gate.complete();
      await t.pump();
      await t.pumpAndSettle();
      expect(find.text('Счёт INV-72'), findsOneWidget);
      expect(api.count('/invoices/72'), 1);
      await t.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final reconnect in [false, true]) {
    testWidgets(
      'paid status reaches the open invoice via ${reconnect ? "reconnect" : "notification"}',
      (t) async {
        final api = _Api()..status = 'unpaid';
        final socket = _Socket();
        await _mount(t, api, socket);
        await t.tap(find.text('INV-17'));
        await t.pumpAndSettle();
        expect(find.text('Оплатить'), findsOneWidget);
        expect(api.count('/client/payments/operator-status'), 1);
        expect(api.count('/invoices/17'), 1);
        final lists = api.count('/invoices');
        api.status = 'paid';
        if (reconnect) {
          socket.reconnects.add(null);
        } else {
          for (int i = 0; i < 2; i++) {
            socket.events.add(
              DeltaEvent(
                type: 'notifications',
                action: 'created',
                id: '17',
                timestamp: DateTime.utc(2026),
              ),
            );
          }
        }
        await t.pump();
        await t.pump(Duration(milliseconds: reconnect ? 2000 : 500));
        await t.pumpAndSettle();
        expect(api.count('/invoices/17'), 2);
        expect(api.count('/invoices'), lists + 1);
        expect(find.text('Счёт INV-17'), findsOneWidget);
        expect(find.text('Оплатить'), findsNothing);
        expect(find.text('Оплачен'), findsWidgets);
        await t.pump(const Duration(minutes: 2));
        expect(api.count('/client/payments/operator-status'), 1);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
