import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/bank_qr_payment.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_options.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/bank_qr_payment_screen.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/payment_qr_timing_warning.dart';
import '../../helpers/pixso_render.dart';

class _Files extends FilePicker {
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
  }) async {
    calls++;
    return FilePickerResult([
      PlatformFile(
        name: 'receipt-$calls.pdf',
        size: 4,
        bytes: Uint8List.fromList([37, 80, 68, 70]),
      ),
    ]);
  }
}

class _Media extends ApiClient {
  @override
  Future<Response<T>> getWithProgress<T>(
    String path, {
    Options? options,
    required ProgressCallback onReceiveProgress,
  }) => get<T>(path);
  @override
  Future<String?> getToken() async => null;
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => Response<T>(
    requestOptions: RequestOptions(path: path),
    statusCode: 200,
    data:
        base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGP4DwQACfsD/fteaysAAAAASUVORK5CYII=',
            )
            as T,
  );
}

class _Bank extends Fake implements BankQrPaymentService {
  final sent = <(int, String)>[];
  bool lost = false;
  int starts = 0;
  @override
  Future<BankQrPaymentResult?> startBankQrPayment(String invoiceId) async {
    starts++;
    throw StateError('No new payment was expected');
  }

  @override
  Future<PaymentReceiptUploadResult?> uploadBankQrReceipt({
    required int paymentId,
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
  }) async {
    sent.add((paymentId, fileName));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (lost) throw StateError('lost response');
    return PaymentReceiptUploadResult(
      receiptId: 11,
      paymentId: paymentId,
      invoiceStatus: 'payment_review',
    );
  }
}

const _rub = InvoicePaymentSelection(
  method: 'bank_qr',
  paymentId: 77,
  currency: 'RUB',
  amount: 1490,
  qrPayload: 'ST00012|Name=Test|Sum=149000',
  sumKopecks: 149000,
  canChange: true,
);

class _Options extends Fake implements InvoicePaymentOptionsService {
  bool checking = false;
  bool offline = false;
  int reads = 0;
  @override
  Future<InvoicePaymentOptions> fetch(String invoiceId) async {
    reads++;
    if (offline) throw StateError('offline');
    return InvoicePaymentOptions(
      methods: const [
        InvoicePaymentMethodOption(
          code: 'bank_qr',
          currency: 'RUB',
          available: true,
        ),
      ],
      activeMethod: 'bank_qr',
      activePayment: _rub,
      canChange: !checking,
      lockedReason: checking ? 'payment_in_review' : null,
      canResumeActivePayment: !checking,
      hasResumeDecision: true,
    );
  }
}

Future<GlobalKey> _open(
  WidgetTester tester,
  _Bank bank, {
  _Options? options,
  AppInterfaceStyle style = AppInterfaceStyle.strict,
  bool zh = false,
  double width = 390,
  InvoicePaymentSelection? selection = _rub,
  bool sleeping = false,
  ValueChanged<bool?>? onResult,
}) async {
  SharedPreferences.setMockInitialValues({});
  FilePicker.platform = _Files();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(
    width,
    width >= 1120
        ? 900
        : width >= 760
        ? 1112
        : 844,
  );
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(_Media()),
        bankQrPaymentServiceProvider.overrideWithValue(bank),
        invoicePaymentOptionsServiceProvider.overrideWithValue(
          options ?? _Options(),
        ),
        paymentOperatorStatusProvider.overrideWith(
          (_) => Stream.value(
            PaymentOperatorStatus(sleeping: sleeping, reachable: true),
          ),
        ),
      ],
      child: MaterialApp(
        theme: ThemeData(extensions: [AppInterfaceTheme(style)]),
        locale: Locale(zh ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => RepaintBoundary(
          key: key,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: width >= 760
                  ? EdgeInsets.zero
                  : const EdgeInsets.only(top: 26),
            ),
            child: child!,
          ),
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final result = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (page) => BankQrPaymentSheet(
                      invoiceId: '12',
                      invoiceNumber: 'POST-0248',
                      postDelivery: true,
                      selection: selection,
                      onChangeMethod: selection?.canChange == true
                          ? () => Navigator.of(page).pop(false)
                          : null,
                    ),
                  ),
                );
                onResult?.call(result);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  if (selection?.qrImageUrl != null && selection?.receiptOnly != true) {
    final image = find.byType(Image).first;
    expect(image, findsOneWidget);
    if (kIsWeb) {
      // Chrome decodes on its own event loop. The animated loading indicator
      // is allowed to keep ticking while a user changes the payment method.
      await tester.pump(const Duration(milliseconds: 100));
    } else {
      await tester.runAsync(
        () => precacheImage(
          tester.widget<Image>(image).image,
          tester.element(image),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить QR'), findsNothing);
    }
  } else {
    await tester.pumpAndSettle();
  }
  if (selection?.method == 'bank_qr' && !selection!.receiptOnly) {
    await tester.tap(find.text(zh ? '我明白了' : 'Я понял'));
    await tester.pumpAndSettle();
  }
  return key;
}

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (kIsWeb) return;
    await loadPixsoFonts();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });

  for (final (style, width, frame) in [
    (AppInterfaceStyle.strict, 1440.0, 205779),
    (AppInterfaceStyle.strict, 834.0, 209378),
    (AppInterfaceStyle.bubble, 1440.0, 213015),
    (AppInterfaceStyle.bubble, 834.0, 216614),
  ]) {
    testWidgets(
      '$style, $width - wide POST uploads a PDF only after confirmation',
      (tester) async {
        final bank = _Bank();
        final key = await _open(tester, bank, style: style, width: width);
        expect(find.byType(PaymentRecipientWarning), findsOneWidget);
        expect(find.textContaining('490 ₽'), findsOneWidget);
        expect(find.byType(QrImageView), findsOneWidget);
        final receipt = find.byKey(const ValueKey('post.payment.receipt'));
        final rect = tester.getRect(receipt);
        expect(rect.left, closeTo(width >= 1120 ? 903 : 110, 1));
        // Flutter's web test harness uses Ahem. Only the VM screenshot
        // harness loads the Gilroy fonts used to measure the Pixso baseline.
        if (!kIsWeb) {
          expect(rect.top, closeTo(width >= 1120 ? 290 : 627, 1));
        }
        final qrRect = tester.getRect(find.byType(QrImageView));
        if (width >= 1120) {
          expect(rect.left, greaterThan(qrRect.right));
        } else {
          expect(rect.top, greaterThan(qrRect.bottom));
        }
        expect(receipt.hitTestable(), findsOneWidget);
        await savePixsoRender(
          tester,
          key,
          frame.toString(),
          environmentKey: 'POST_WIDE_RENDER_DIR',
        );
        final qr = find.byType(QrImageView);
        final initialSize = tester.getRect(qr).width;
        await tester.tap(qr);
        await tester.pumpAndSettle();
        expect(tester.getRect(qr).width, greaterThan(initialSize));
        await tester.tap(qr);
        await tester.pumpAndSettle();
        await _tap(tester, 'Прикрепить чек');
        await _tap(tester, 'Файлы');
        expect(bank.sent, isEmpty);
        expect(find.text('receipt-1.pdf'), findsOneWidget);
        await _tap(tester, 'Отправить чек');
        expect(bank.sent, [(77, 'receipt-1.pdf')]);
        expect(bank.starts, 0);
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final style in AppInterfaceStyle.values) {
    testWidgets(
      'POST $style previews, replaces and sends the selected PDF only once',
      (tester) async {
        final bank = _Bank();
        bool? result;
        final key = await _open(
          tester,
          bank,
          style: style,
          onResult: (value) => result = value,
        );
        Future<void> render(int strict, int bubble) => savePixsoRender(
          tester,
          key,
          '34:${style == AppInterfaceStyle.strict ? strict : bubble}',
          environmentKey: 'POST_QR_RENDER_DIR',
        );
        expect(find.byType(PaymentRecipientWarning), findsOneWidget);
        expect(find.byType(QrImageView), findsOneWidget);
        expect(find.textContaining('490 ₽'), findsOneWidget);
        await render(213540, 224679);
        await _tap(tester, 'Приложить чек');
        expect(find.text('Галерея'), findsOneWidget);
        await render(213722, 224870);
        await _tap(tester, 'Отмена');
        expect(bank.sent, isEmpty);
        await _tap(tester, 'Приложить чек');
        await _tap(tester, 'Файлы');
        expect(find.text('receipt-1.pdf'), findsOneWidget);
        expect(bank.sent, isEmpty);
        await render(214012, 225169);
        await _tap(tester, 'Заменить чек');
        await _tap(tester, 'Файлы');
        expect(find.text('receipt-2.pdf'), findsOneWidget);
        expect(bank.sent, isEmpty);
        await tester.tap(find.text('Отправить чек'));
        await tester.tap(find.text('Отправить чек'));
        await tester.pumpAndSettle();
        expect(bank.sent, [(77, 'receipt-2.pdf')]);
        expect(bank.starts, 0);
        expect(result, true);
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final accepted in [false, true]) {
    testWidgets(
      'POST lost response verifies status before retry, accepted=$accepted',
      (tester) async {
        final bank = _Bank()..lost = true;
        final options = _Options()..offline = true;
        await _open(tester, bank, options: options);
        await _tap(tester, 'Приложить чек');
        await _tap(tester, 'Файлы');
        await _tap(tester, 'Отправить чек');
        expect(options.reads, 1);
        expect(bank.sent, hasLength(1));
        expect(find.text('Повторить отправку'), findsNothing);
        options.offline = false;
        options.checking = accepted;
        await _tap(tester, 'Проверить статус');
        expect(options.reads, 2);
        expect(bank.sent, hasLength(1));
        if (!accepted) {
          bank.lost = false;
          await _tap(tester, 'Повторить отправку');
          expect(bank.sent, [(77, 'receipt-1.pdf'), (77, 'receipt-1.pdf')]);
        }
        expect(find.byType(BankQrPaymentSheet), findsNothing);
        await tester.pump(const Duration(seconds: 4));
      },
    );
  }

  testWidgets('POST respects operator rest before starting a transfer', (
    tester,
  ) async {
    final bank = _Bank();
    await _open(tester, bank, selection: null, sleeping: true);
    expect(bank.starts, 0);
    expect(find.text('Операторы оплаты сейчас отдыхают'), findsOneWidget);
    expect(find.text('Приложить чек'), findsNothing);
  });

  testWidgets('POST receipt only hides all previous transfer data', (
    tester,
  ) async {
    final bank = _Bank();
    await _open(
      tester,
      bank,
      zh: true,
      width: 320,
      sleeping: true,
      selection: const InvoicePaymentSelection(
        method: 'usdt_trc20',
        paymentId: 77,
        receiptOnly: true,
        amount: 16.13,
        currency: 'USDT',
        walletAddress: 'TTest',
        qrImageUrl: '/uploads/qr.png',
      ),
    );
    expect(find.text('TTest'), findsNothing);
    expect(find.text('保存二维码'), findsNothing);
    expect(find.text('附加付款凭证'), findsOneWidget);
    expect(bank.starts, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('POST WeChat uses a dedicated CNY QR and title', (tester) async {
    final bank = _Bank();
    await _open(
      tester,
      bank,
      zh: true,
      width: 320,
      selection: const InvoicePaymentSelection(
        method: 'wechat',
        paymentId: 79,
        currency: 'CNY',
        amount: 649,
        qrImageUrl: '/uploads/agent-brand/wechat.png',
        canChange: true,
      ),
    );
    expect(bank.starts, 0);
    expect(find.text('微信支付'), findsOneWidget);
    expect(find.text('请使用微信扫描二维码。'), findsOneWidget);
    expect(find.text('支付宝支付'), findsNothing);
    expect(find.text('保存二维码'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final isAlipay in [false, true]) {
    testWidgets('POST reuses authenticated QR, isAlipay=$isAlipay', (
      tester,
    ) async {
      final bank = _Bank();
      final key = await _open(
        tester,
        bank,
        width: isAlipay ? 390 : 320,
        style: AppInterfaceStyle.bubble,
        selection: InvoicePaymentSelection(
          method: isAlipay ? 'alipay' : 'usdt_trc20',
          paymentId: 77,
          currency: isAlipay ? 'CNY' : 'USDT',
          amount: isAlipay ? 120.16 : 16.123456,
          network: isAlipay ? null : 'TRC20',
          walletAddress: isAlipay ? null : 'TTestAddress',
          qrImageUrl: '/uploads/qr.png',
          canChange: true,
        ),
      );
      expect(bank.starts, 0);
      expect(
        find.text(isAlipay ? '¥120,16' : '16,123456 USDT'),
        findsOneWidget,
      );
      expect(
        find.text('TTestAddress'),
        isAlipay ? findsNothing : findsOneWidget,
      );
      expect(find.text('Сохранить QR-код'), findsOneWidget);
      await savePixsoRender(
        tester,
        key,
        isAlipay ? '34:224740' : '34:224801',
        environmentKey: 'POST_QR_RENDER_DIR',
      );
      await _tap(tester, 'Изменить способ оплаты');
      expect(find.byType(BankQrPaymentSheet), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
