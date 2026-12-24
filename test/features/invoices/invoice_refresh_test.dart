import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart'
    show WebSocketService, DeltaEvent;
import 'package:twoalogisticcabineuser/src/app/app.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/delta_sync_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/websocket_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoices_screen.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/bank_qr_payment.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_options.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/client_payment_summary_panel.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/shell/application/shell_branch_provider.dart';

import 'invoice_test_app.dart';

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
  @override
  Future<void> refresh() async {}
}

class _Socket extends WebSocketService {
  _Socket({this.autoReconnect = true}) : super(serverUrl: 'http://localhost');
  final bool autoReconnect;
  final reconnects = StreamController<void>.broadcast();
  @override
  Future<void> reconnectAfterBackground() async {
    if (autoReconnect) reconnects.add(null);
  }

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

class _ExistingBankQr extends Fake
    implements InvoicePaymentOptionsService, BankQrPaymentService {
  int reads = 0;
  final uploads =
      <({int paymentId, String name, String mime, Uint8List bytes})>[];

  @override
  Future<PaymentReceiptUploadResult?> uploadBankQrReceipt({
    required int paymentId,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    uploads.add((
      paymentId: paymentId,
      name: fileName,
      mime: mimeType,
      bytes: bytes,
    ));
    throw TimeoutException('Receipt response lost');
  }

  @override
  Future<InvoicePaymentOptions> fetch(String invoiceId) async {
    reads++;
    return const InvoicePaymentOptions(
      methods: [
        InvoicePaymentMethodOption(
          code: 'bank_qr',
          currency: 'RUB',
          available: true,
        ),
      ],
      activeMethod: 'bank_qr',
      activePayment: InvoicePaymentSelection(
        method: 'bank_qr',
        paymentId: 77,
        currency: 'RUB',
        amount: 8155.63,
        qrPayload: 'ST00012|Name=Test|Sum=815563',
        sumKopecks: 815563,
        canChange: true,
      ),
      canChange: true,
      canResumeActivePayment: true,
      hasResumeDecision: true,
    );
  }
}

class _ReceiptPicker extends FilePicker {
  final result = Completer<FilePickerResult?>();
  int calls = 0;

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
  }) {
    calls++;
    return result.future;
  }
}

class _Api extends ApiClient {
  bool postInvoice = false;
  Map<String, dynamic> details = const {};
  String status = 'paid';
  Completer<void>? hold;
  Completer<void>? holdDetail;
  bool failDetail = false;
  bool covered = false;
  bool get paid => covered || status == 'paid';
  bool get partial => status == 'processing' && !paid;

  final requests = <String>[];
  int count(String path) => requests.where((s) => s == path).length;
  Map<String, dynamic> invoice(int id) => {
    'id': id,
    if (postInvoice) 'serviceDirection': 'post',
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
    if (path == '/invoices/17') await holdDetail?.future;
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
      '/invoices/17' => {
        'data': {...invoice(17), ...details},
      },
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
  _ExistingBankQr? bank,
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
      if (api.postInvoice)
        postOverviewProvider.overrideWith((_) async => {'enabled': true}),
      apiClientProvider.overrideWithValue(api),
      if (bank != null) ...[
        invoicePaymentOptionsServiceProvider.overrideWithValue(bank),
        bankQrPaymentServiceProvider.overrideWithValue(bank),
      ],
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
      child: invoiceTestApp(
        initialId: initialId,
        language: language,
        post: api.postInvoice,
      ),
    ),
  );
  await t.pumpAndSettle();
  return c;
}

Future<(_Api, _ExistingBankQr, _Socket)> _openPayment(
  WidgetTester t,
  String screen, {
  bool reconnect = false,
}) async {
  final post = screen == 'POST QR';
  SharedPreferences.setMockInitialValues({});
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final api = _Api()
    ..status = 'unpaid'
    ..postInvoice = post;
  final bank = _ExistingBankQr();
  final socket = _Socket(autoReconnect: reconnect);
  await _mount(t, api, socket, bank: bank, initialId: post ? '17' : null);
  if (!post) {
    await t.tap(find.text('INV-17'));
    await t.pumpAndSettle();
  }
  expect(find.text('Оплатить'), findsOneWidget);
  if (screen != 'invoice') {
    await t.tap(find.text('Оплатить'));
    await t.pumpAndSettle();
    await t.tap(find.text('Я понял'));
    await t.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
  }
  return (api, bank, socket);
}

void _background(WidgetTester t) {
  final lifecycle = t.binding.handleAppLifecycleStateChanged;
  lifecycle(AppLifecycleState.inactive);
  lifecycle(AppLifecycleState.hidden);
  lifecycle(AppLifecycleState.paused);
}

void _resume(WidgetTester t) {
  final lifecycle = t.binding.handleAppLifecycleStateChanged;
  lifecycle(AppLifecycleState.hidden);
  lifecycle(AppLifecycleState.inactive);
  lifecycle(AppLifecycleState.resumed);
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
  });
  for (final zh in [false, true]) {
    final language = zh ? 'zh' : 'ru';
    for (final post in [true, false]) {
      testWidgets(
        'paid invoice details in $language for ${post ? "POST" : "Cargo"}',
        (t) async {
          const material = {
            'packagingTypeId': 41,
            'packagingNameRu': 'Плёнка',
            'packagingNameZh': '薄膜',
          };
          final api = _Api()
            ..postInvoice = post
            ..details = {
              'tariff': {
                'packagingSurcharges': [
                  {...material, 'amount': 0.16},
                ],
              },
              'packagingUsage': [
                {...material, 'quantity': 2, 'clientUnitCost': 1},
              ],
              'paidAt': '2026-12-02T08:00:00Z',
              'arrivedAt': '2026-12-03T08:00:00Z',
              'arrivalMarket': '柳布利诺',
              'weight': 12.5,
              'volume': 0.125,
              'clientYuanRate': 6.8,
              'clientPricePerKg': 2,
              'clientPricePerKgWithPhoto': 2.5,
              'photoReportCoefficient': 1.25,
              'discount': 1.5,
              'bonusKgApplied': 0.5,
              'linkedBoxes': [
                {
                  'id': 23,
                  'number': 1,
                  'weight': 12.5,
                  'height': 50,
                  'width': 50,
                  'length': 50,
                },
              ],
            };
          await _mount(
            t,
            api,
            _Socket(),
            language: language,
            initialId: post ? '17' : null,
          );
          if (!post) {
            await t.tap(find.text('INV-17'));
            await t.pumpAndSettle();
          }
          for (final text in [
            zh ? '账单 INV-17' : 'Счёт INV-17',
            zh ? '已付款' : 'Оплачен',
            '\$88,15',
            '632,30 ¥',
            '8\u00a0155,63 ₽',
            zh ? '出账日期' : 'Дата выставления',
            zh ? '付款日期' : 'Дата оплаты',
            zh ? '到货日期' : 'Дата прибытия',
            for (var day = 1; day <= 3; day++)
              zh ? '2026年12月$day日' : '0$day дек. 2026',
            if (!post) ...[
              zh ? '到货市场' : 'Рынок прибытия',
              zh ? '柳布利诺' : 'Люблино',
            ],
            zh ? '12,50 公斤' : '12,50 кг',
            zh ? '0,125 立方米' : '0,125 м³',
            zh ? '100,00 公斤/立方米' : '100,00 кг/м³',
            zh ? '12,50 公斤 · 50 × 50 × 50 厘米' : '12,50 кг · 50 × 50 × 50 см',
            zh ? '美元兑人民币汇率' : 'Курс \$/юань',
            zh ? '拍照系数' : 'Коэфф. фото',
            zh ? '包装附加费' : 'Доплата за упаковку',
            zh
                ? '薄膜 +\$0.16/公斤 · 运费中约含 \$2.50'
                : 'Плёнка +\$0.16/кг · в доставке ≈ \$2.50',
            zh ? '薄膜 × 2 件' : 'Плёнка × 2 шт.',
            zh ? '最终费率' : 'Итоговый тариф',
            zh ? '\$2.50/公斤' : '\$2.50/кг',
            zh ? '折扣' : 'Скидка',
            zh ? '奖励公斤' : 'Бонусные кг',
            zh ? '−0.50 公斤' : '−0.50 кг',
          ]) {
            expect(find.text(text), findsWidgets, reason: text);
          }
          if (post) {
            expect(find.text(zh ? '到货市场' : 'Рынок прибытия'), findsNothing);
            expect(find.text(zh ? '柳布利诺' : 'Люблино'), findsNothing);
          }
          final boxTitle = find.text(zh ? '1 号箱' : 'Коробка №1');
          await t.ensureVisible(boxTitle);
          await t.pumpAndSettle();
          await t.tap(boxTitle);
          await t.pumpAndSettle();
          expect(
            find.text(zh ? '50 × 50 × 50 厘米' : '50 × 50 × 50 см'),
            findsOneWidget,
          );
          expect(
            find.text(zh ? '100,00 公斤/立方米' : '100,00 кг/м³'),
            findsNWidgets(2),
          );
          expect(find.text(zh ? '付款' : 'Оплатить'), findsNothing);
          expect(
            find.text(zh ? '关闭' : 'Закрыть').hitTestable(),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
          await t.pumpWidget(const SizedBox.shrink());
        },
      );
    }
    testWidgets('Cargo invoice uses arrival market translation in $language', (
      t,
    ) async {
      final api = _Api()
        ..details = {
          'arrivalMarket': 'Южные ворота (19 км)',
          'arrivalMarketZh': '南门（19公里）',
        };
      await _mount(t, api, _Socket(), language: language);
      await t.tap(find.text('INV-17'));
      await t.pumpAndSettle();
      expect(
        find.text(zh ? '南门（19公里）' : 'Южные ворота (19 км)'),
        findsOneWidget,
      );
      expect(find.text(zh ? 'Южные ворота (19 км)' : '南门（19公里）'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
    });
    testWidgets(
      'unpaid POST invoice in $language retains an accessible payment button',
      (t) async {
        final api = _Api()
          ..postInvoice = true
          ..status = 'unpaid';
        await _mount(t, api, _Socket(), language: language, initialId: '17');
        expect(find.text(zh ? '等待付款' : 'Ожидает оплаты'), findsOneWidget);
        expect(find.text(zh ? '0,00 公斤' : '0,00 кг'), findsOneWidget);
        expect(find.text(zh ? '付款' : 'Оплатить').hitTestable(), findsOneWidget);
        expect(find.bySemanticsLabel(zh ? '付款' : 'Оплатить'), findsWidgets);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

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

  for (final settled in [false, true]) {
    testWidgets(
      'Cargo waits for invoice after native receipt picker, settled=$settled',
      (t) async {
        final picker = _ReceiptPicker();
        FilePicker.platform = picker;
        final (api, bank, _) = await _openPayment(t, 'Cargo QR');
        await t.tap(find.text('Приложить чек').hitTestable());
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        await t.tap(find.text('Файлы'));
        await t.pump();
        await t.pump(const Duration(milliseconds: 400));
        expect(picker.calls, 1);

        final before = api.count('/invoices/17');
        final hold = Completer<void>();
        api.holdDetail = hold;
        _background(t);
        await t.pump(const Duration(seconds: 1));
        _resume(t);
        await t.pump();
        await t.pump();
        expect(api.count('/invoices/17'), before + 1);
        final pdf = Uint8List.fromList([37, 80, 68, 70]);
        picker.result.complete(
          FilePickerResult([
            PlatformFile(name: 'proof.pdf', size: pdf.length, bytes: pdf),
          ]),
        );
        await t.pump();
        await t.pump();
        expect(bank.uploads, isEmpty);
        expect(find.byType(QrImageView), findsNothing);

        api.covered = settled;
        hold.complete();
        await t.pumpAndSettle();
        if (settled) {
          expect(bank.uploads, isEmpty);
          expect(find.text('Оплата больше не требуется'), findsOneWidget);
        } else {
          final sent = bank.uploads.single;
          expect(sent.paymentId, 77);
          expect(sent.name, 'proof.pdf');
          expect(sent.mime, 'application/pdf');
          expect(sent.bytes, orderedEquals(pdf));
          // The server may have accepted this upload. Another foreground GET
          // must never replay it, even if the invoice still looks unpaid.
          await t.pump(const Duration(seconds: 4));
          _background(t);
          await t.pump(const Duration(seconds: 1));
          _resume(t);
          await t.pumpAndSettle();
          expect(api.count('/invoices/17'), before + 2);
          expect(bank.uploads, hasLength(1));
          expect(find.text('proof.pdf'), findsOneWidget);
        }
        expect(picker.calls, 1);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final screen in ['invoice', 'Cargo QR', 'POST QR']) {
    for (final reconnect in [true, false]) {
      testWidgets(
        'resume reconciles a missed settlement with open $screen, reconnect=$reconnect',
        (t) async {
          final qr = screen != 'invoice';
          final post = screen == 'POST QR';
          final (api, bank, _) = await _openPayment(
            t,
            screen,
            reconnect: reconnect,
          );
          // The POST payment route covers the invoice screen completely.
          final ref =
              t.element(find.byType(InvoicesScreen, skipOffstage: false))
                  as WidgetRef;
          final before = api.count('/invoices/17');
          _background(t);
          await t.pump(const Duration(seconds: 30));
          // No socket delta or push for this change. The QR case gets the
          // final balance before the invoice status itself has caught up.
          api.covered = true;
          api.status = qr && !post ? 'processing' : 'paid';
          _resume(t);
          restoreClientConnectionsAfterBackground(ref);
          invalidateClientCoreProviders(ref);
          await t.pump();
          await t.pump(const Duration(seconds: 3));
          await t.pumpAndSettle();
          expect(api.count('/invoices/17'), before + 1);
          if (qr) {
            expect(find.byType(QrImageView), findsNothing);
            expect(find.text('Сохранить QR-код'), findsNothing);
            expect(find.text('Приложить чек'), findsNothing);
            expect(find.text('Изменить способ оплаты'), findsNothing);
            expect(find.text('Оплата больше не требуется'), findsOneWidget);
            expect(bank.reads, 1);
            api.status = 'paid';
            await t.tap(find.text('К счёту'));
            await t.pumpAndSettle();
          }
          expect(find.text('Счёт INV-17'), findsOneWidget);
          expect(find.text('Оплатить'), findsNothing);
          expect(find.text('Оплачен'), findsWidgets);
          await t.pumpWidget(const SizedBox.shrink());
        },
      );
    }
  }

  for (final screen in ['invoice', 'Cargo QR', 'POST QR']) {
    testWidgets(
      'slow and failed resume blocks the old $screen until verified',
      (t) async {
        final qr = screen != 'invoice';
        final (api, bank, _) = await _openPayment(t, screen);
        final lifecycle = t.binding.handleAppLifecycleStateChanged;
        final before = api.count('/invoices/17');
        final lists = api.count('/invoices');
        lifecycle(AppLifecycleState.inactive);
        lifecycle(AppLifecycleState.resumed);
        await t.pumpAndSettle();
        expect(api.count('/invoices/17'), before);
        final hold = Completer<void>();
        api.holdDetail = hold;
        _background(t);
        await t.pump(const Duration(seconds: 1));
        expect(api.count('/invoices/17'), before);
        _resume(t);
        await t.pump();
        await t.pump();
        expect(api.count('/invoices/17'), before + 1);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text('Оплатить').hitTestable(), findsNothing);
        api.failDetail = true;
        hold.complete();
        await t.pumpAndSettle();
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text('Оплатить').hitTestable(), findsNothing);
        expect(find.text('Повторить').hitTestable(), findsOneWidget);
        api.failDetail = false;
        api.status = 'paid';
        await t.tap(find.text('Повторить').hitTestable());
        await t.pumpAndSettle();
        expect(api.count('/invoices/17'), before + 2);
        expect(api.count('/invoices'), lists);
        expect(bank.reads, qr ? 1 : 0);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text('Оплатить'), findsNothing);
        expect(
          find.text(qr ? 'Оплата больше не требуется' : 'Оплачен'),
          findsWidgets,
        );
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  for (final screen in ['Cargo QR', 'POST QR']) {
    testWidgets(
      '$screen resumes the same unpaid transfer but blocks its original amount after partial payment',
      (t) async {
        final (api, bank, socket) = await _openPayment(t, screen);
        final before = api.count('/invoices/17');
        _background(t);
        await t.pump(const Duration(seconds: 1));
        _resume(t);
        await t.pumpAndSettle();
        expect(api.count('/invoices/17'), before + 1);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(bank.reads, 1);

        // A late reconnect reports RUB 8000 credited against RUB 8155.63.
        await t.pump(const Duration(seconds: 3));
        api.status = 'processing';
        socket.reconnects.add(null);
        await t.pump();
        await t.pump(const Duration(seconds: 2));
        await t.pumpAndSettle();
        expect(api.count('/invoices/17'), before + 2);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text('Оплата больше не требуется'), findsNothing);
        expect(find.text('Сохранить QR-код'), findsNothing);
        await t.tap(find.text('К счёту'));
        await t.pumpAndSettle();
        expect(find.text('Доплатить'), findsOneWidget);
        final panel = t.widget<ClientPaymentSummaryPanel>(
          find.byType(ClientPaymentSummaryPanel),
        );
        expect(panel.summary.remainingRub.kopecks, 15563);
        expect(bank.reads, 1);

        // Even if the payment options still return the old RUB 8155.63 QR,
        // it cannot be used to cover a RUB 155.63 balance.
        await t.tap(find.text('Доплатить'));
        await t.pumpAndSettle();
        expect(bank.reads, 2);
        expect(find.byType(QrImageView), findsNothing);
        expect(find.text('Данные оплаты изменились'), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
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
