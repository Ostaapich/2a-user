import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_method_drafts.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/domain/invoice_item.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoices_screen.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_options.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/invoice_payment_method_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/cargo_payment_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';

import '../../helpers/pixso_render.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 1,
    userDomain: 'agent.test',
  );
  void switchOwner({
    int id = 2,
    String? domain = 'agent.test',
    bool loggedIn = true,
  }) => state = AuthState(
    isLoggedIn: loggedIn,
    isLoading: false,
    clientId: id,
    userDomain: domain,
  );
}

class _Code extends Notifier<String?> {
  @override
  String? build() => 'TEST';
  void select(String? value) => state = value;
}

final _code = NotifierProvider<_Code, String?>(_Code.new);

class _Api extends ApiClient {
  String? lastPath;
  Map<String, dynamic>? lastQuery;
  dynamic lastData;
  bool locked = false;
  bool supportsWeChat = false;
  int selections = 0;
  Duration? selectionDelay;
  int fetches = 0;
  bool failSelection = false;
  String? unavailable;
  String? activeMethod;
  double? totalUsd;
  Completer<Response<dynamic>>? pendingSelection;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    lastPath = path;
    lastQuery = queryParameters;
    fetches++;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'data': {
                  'methods': [
                    for (final method in [
                      'bank_qr',
                      'usdt_trc20',
                      'alipay',
                      if (supportsWeChat) 'wechat',
                      'manager',
                    ])
                      {
                        'code': method,
                        'currency': isCnyQrMethod(method) ? 'CNY' : 'RUB',
                        'available': method != unavailable,
                      },
                  ],
                  'activeMethod': locked ? 'alipay' : activeMethod,
                  if (totalUsd != null) 'totalUsd': totalUsd,
                  'canChange': !locked,
                  'lockedReason': locked ? 'payment_review' : null,
                },
              }
              as T,
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    selections++;
    lastPath = path;
    lastQuery = queryParameters;
    lastData = data;
    if (selectionDelay case final delay?) await Future<void>.delayed(delay);
    if (pendingSelection != null) {
      return await pendingSelection!.future as Response<T>;
    }
    if (failSelection) {
      locked = true;
      throw StateError('locked concurrently');
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'data': {
                  'method': data['method'],
                  'paymentId': 77,
                  'currency': data['method'] == 'wechat' ? 'CNY' : 'USDT',
                  'amount': '123.45',
                  'qrImageUrl': data['method'] == 'wechat'
                      ? '/uploads/agent-brand/wechat.png'
                      : '/uploads/qr.png',
                  'walletAddress': 'TWallet',
                  'network': 'TRC20',
                  'canChange': true,
                },
              }
              as T,
    );
  }
}

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Api api, {
  Locale locale = const Locale('ru'),
  String invoiceId = '12',
  AppInterfaceStyle? postStyle,
  GlobalKey? capture,
  ValueChanged<InvoicePaymentSelection?>? onResult,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authProvider.overrideWith(_Auth.new),
        activeClientCodeProvider.overrideWith((ref) => ref.watch(_code)),
        invoicePaymentOptionsServiceProvider.overrideWithValue(
          InvoicePaymentOptionsService(api),
        ),
      ],
      child: MaterialApp(
        locale: locale,
        theme: postStyle == null
            ? null
            : ThemeData(extensions: [AppInterfaceTheme(postStyle)]),
        builder: capture == null
            ? null
            : (context, child) => RepaintBoundary(
                key: capture,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    padding: MediaQuery.sizeOf(context).width >= 760
                        ? EdgeInsets.zero
                        : const EdgeInsets.only(top: 26),
                  ),
                  child: child!,
                ),
              ),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final result = postStyle == null
                    ? await showModalBottomSheet<InvoicePaymentSelection>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) =>
                            InvoicePaymentMethodSheet(invoiceId: invoiceId),
                      )
                    : await Navigator.of(context).push<InvoicePaymentSelection>(
                        MaterialPageRoute(
                          builder: (_) => InvoicePaymentMethodSheet(
                            invoiceId: invoiceId,
                            postDelivery: true,
                            invoiceNumber: 'POST-0248',
                            amountUsd: r'$20,00',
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
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(InvoicePaymentMethodSheet)),
  );
}

Finder _paymentMethod(String code) =>
    find.byKey(ValueKey('invoice.payment.method.$code'));

final _paymentMethods = find.byWidgetPredicate((widget) {
  final key = widget.key;
  return key is ValueKey<String> &&
      key.value.startsWith('invoice.payment.method.');
});

Future<void> _pay(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('invoice.payment.submit')));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'only a changeable invoice with an actionable server gift opens the wheel',
    () {
      InvoicePaymentOptions options({
        bool canChange = true,
        bool active = false,
        String state = 'available',
      }) => InvoicePaymentOptions.fromJson({
        'canChange': canChange,
        if (active) 'activePayment': {'method': 'bank_qr', 'paymentId': 33},
        'paymentGift': {
          'state': state,
          'kind': 'insurance',
          'id': 'insurance',
          'value': 3500,
          'options': [
            {'kind': 'bonus_kg', 'id': 'kg', 'value': 5},
          ],
        },
      });
      expect(options().actionableGift?.canDraw, isTrue);
      expect(options(canChange: false).actionableGift, isNull);
      expect(options(active: true).actionableGift, isNull);
      expect(options(state: 'reserved').actionableGift, isNull);
      expect(
        options(state: 'needs_amount').actionableGift?.needsInsuranceAmount,
        isTrue,
      );
      expect(
        InvoicePaymentOptions.fromJson({'canChange': true}).actionableGift,
        isNull,
      );
    },
  );

  Map<String, dynamic> resumePayload({
    bool? receiptOnly,
    bool available = false,
    bool canResume = false,
    bool canChange = true,
    String? lockedReason,
    String activeMethod = 'usdt_trc20',
    bool pending = true,
  }) => {
    'methods': [
      {'code': 'usdt_trc20', 'currency': 'USDT', 'available': available},
      {'code': 'alipay', 'currency': 'CNY', 'available': true},
    ],
    'activeMethod': activeMethod,
    'canChange': canChange,
    'canResumeActivePayment': canResume,
    'lockedReason': lockedReason,
    'activePayment': {
      'method': 'usdt_trc20',
      'paymentId': 9,
      'currency': 'USDT',
      'amount': '100.00',
      'canChange': pending,
      'qrImageUrl': '/uploads/old-qr.png',
      'walletAddress': 'OLD-WALLET',
      if (receiptOnly != null) 'receiptOnly': receiptOnly,
    },
  };

  test(
    'legacy unavailable manual payment resumes only for receipt submission',
    () {
      final legacy = InvoicePaymentOptions.fromJson(resumePayload());
      expect(legacy.resumablePayment()?.paymentId, 9);
      expect(legacy.resumablePayment()?.receiptOnly, true);
      expect(legacy.resumablePayment(draftMethod: 'alipay'), isNull);
    },
  );
  test(
    'new server receipt-only permit is honored without enabling a new payment',
    () {
      final current = InvoicePaymentOptions.fromJson(
        resumePayload(receiptOnly: true, canResume: true),
      );
      expect(current.resumablePayment()?.receiptOnly, true);
      expect(current.methods.first.available, false);
    },
  );
  test(
    'explicit new refusal and lock/status/method mismatches never resume',
    () {
      for (final payload in [
        resumePayload(receiptOnly: false),
        resumePayload(receiptOnly: true, canResume: false),
        resumePayload(canChange: false),
        resumePayload(lockedReason: 'payment_in_review'),
        resumePayload(activeMethod: 'alipay'),
        resumePayload(pending: false),
      ]) {
        expect(
          InvoicePaymentOptions.fromJson(payload).resumablePayment(),
          isNull,
        );
      }
    },
  );

  test(
    'foreign invoice method persists and review/paid cannot reopen payment',
    () {
      for (final method in ['usdt_trc20', 'alipay', 'wechat']) {
        for (final status in [
          'unpaid',
          'processing',
          'payment_review',
          'paid',
          'cancelled',
        ]) {
          final item = InvoiceItem.fromJson({
            'id': 12,
            'invoiceNumber': 'INV-12',
            'status': status,
            'paymentMethod': method,
            'paymentProvider': 'manual',
          });
          expect(item.paymentMethod, method);
          expect(item.paymentProvider, 'manual');
          expect(
            canOpenInvoicePayment(item),
            status == 'unpaid' || status == 'processing',
          );
        }
      }
    },
  );

  test('service preserves invoice scope and foreign decimal amount', () async {
    final api = _Api();
    final service = InvoicePaymentOptionsService(api);
    final options = await service.fetch('12');
    expect(api.lastPath, '/client/invoices/12/payment-options');
    expect(api.lastQuery, {'paymentUi': 2});
    expect(options.methods.length, 4);
    final selection = await service.select('12', 'usdt_trc20');
    expect(api.lastPath, '/client/invoices/12/payment-method');
    expect(api.lastQuery, {'paymentUi': 2});
    expect(api.lastData, {'method': 'usdt_trc20'});
    expect(selection.amount, 123.45);
    expect(selection.paymentId, 77);
    expect(selection.currency, 'USDT');
  });

  test(
    'Alipay selection preserves the whole-yuan amount supplied by server',
    () {
      final selection = InvoicePaymentSelection.fromJson({
        'method': 'alipay',
        'paymentId': 77,
        'currency': 'CNY',
        'amount': '124.00',
        'qrImageUrl': '/uploads/alipay.png',
        'cnyRounding': 'whole_yuan_ceil_v1',
      });
      expect(selection.amount, 124);
      expect(selection.currency, 'CNY');
      expect(selection.paymentId, 77);
      final legacy = InvoicePaymentSelection.fromJson({
        'method': 'alipay',
        'paymentId': 78,
        'currency': 'CNY',
        'amount': '123.45',
        'qrImageUrl': '/uploads/legacy-alipay.png',
        'receiptOnly': true,
      });
      expect(legacy.amount, 123.45);
      expect(legacy.receiptOnly, isTrue);
    },
  );

  test('WeChat resumes only its own confirmed attempt in CNY', () {
    final attempt = {
      'method': 'wechat',
      'paymentId': 77,
      'currency': 'CNY',
      'amount': '649',
      'canChange': true,
      'qrImageUrl': '/uploads/agent-brand/wechat.png',
    };
    final options = InvoicePaymentOptions.fromJson({
      'activeMethod': 'wechat',
      'methods': [
        for (final code in ['alipay', 'wechat'])
          {'code': code, 'currency': 'CNY', 'available': true},
      ],
      'canChange': true,
      'canResumeActivePayment': true,
      'activePayment': attempt,
    });
    expect(options.resumablePayment()?.qrImageUrl, attempt['qrImageUrl']);
    expect(options.resumablePayment()?.amount, 649);
    expect(options.resumablePayment(draftMethod: 'alipay'), isNull);
    for (final invalid in [
      {'currency': 'RUB'},
      {'paymentId': 0},
      {'qrImageUrl': ''},
      {'amount': 'NaN'},
    ]) {
      expect(
        () => InvoicePaymentSelection.fromJson({...attempt, ...invalid}),
        throwsFormatException,
      );
    }
  });

  for (final post in [false, true]) {
    testWidgets(
      'WeChat gets its own selection and QR on compact screens post=$post',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 590);
        addTearDown(tester.view.reset);
        final api = _Api()..supportsWeChat = true;
        InvoicePaymentSelection? result;
        await _pump(
          tester,
          api,
          locale: post ? const Locale('zh') : const Locale('ru'),
          postStyle: post ? AppInterfaceStyle.bubble : null,
          onResult: (value) => result = value,
        );
        expect(_paymentMethods, findsNWidgets(5));
        final wechat = _paymentMethod('wechat');
        await tester.ensureVisible(wechat);
        await tester.pumpAndSettle();
        await tester.tap(wechat);
        await tester.pumpAndSettle();
        expect(tester.widget<Semantics>(wechat).properties.selected, isTrue);
        expect(
          tester
              .widget<Semantics>(_paymentMethod('alipay'))
              .properties
              .selected,
          isFalse,
        );
        await _pay(tester);
        expect(api.lastData, {'method': 'wechat'});
        expect(result?.method, 'wechat');
        expect(result?.qrImageUrl, '/uploads/agent-brand/wechat.png');
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('foreign payment rejects missing credentials and invalid amount', () {
    for (final value in [null, 'NaN', '0', '-1']) {
      expect(
        () => InvoicePaymentSelection.fromJson({
          'method': 'usdt_trc20',
          'amount': value,
        }),
        throwsFormatException,
      );
    }
  });

  testWidgets('review locks all choices without selection requests', (
    tester,
  ) async {
    final api = _Api()..locked = true;
    await _pump(tester, api);
    expect(_paymentMethods, findsNothing);
    expect(find.textContaining('Пока чек на проверке'), findsOneWidget);
    expect(api.selections, 0);
    expect(find.textContaining('Отозвать'), findsNothing);
  });

  testWidgets('four choices submit selected code and no legacy creation', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    expect(find.byType(CargoPaymentSheet), findsOneWidget);
    expect(
      find.byKey(const ValueKey('invoice.payment.submit')),
      findsOneWidget,
    );
    expect(_paymentMethods, findsNWidgets(4));
    await tester.tap(_paymentMethod('usdt_trc20'));
    await tester.pumpAndSettle();
    expect(api.selections, 0);
    expect(
      tester
          .widget<Semantics>(_paymentMethod('usdt_trc20'))
          .properties
          .selected,
      isTrue,
    );
    await _pay(tester);
    expect(api.lastPath, '/client/invoices/12/payment-method');
    expect(api.lastData, {'method': 'usdt_trc20'});
    expect(api.selections, 1);
  });

  group('POST payment page', () {
    setUpAll(loadPixsoFonts);
    for (final (style, width, frame) in [
      (AppInterfaceStyle.strict, 1440.0, 205644),
      (AppInterfaceStyle.strict, 834.0, 209243),
      (AppInterfaceStyle.bubble, 1440.0, 212880),
      (AppInterfaceStyle.bubble, 834.0, 216479),
    ]) {
      testWidgets('$style, $width - wide POST selects and submits one method', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, width >= 1120 ? 900 : 1112);
        addTearDown(tester.view.reset);
        final capture = GlobalKey();
        final api = _Api()
          ..activeMethod = 'bank_qr'
          ..totalUsd = 16.13;
        await _pump(tester, api, postStyle: style, capture: capture);
        expect(find.text('Показать QR-код'), findsOneWidget);
        expect(find.text(r'$16,13'), findsOneWidget);
        expect(_paymentMethods, findsNWidgets(4));
        await savePixsoRender(
          tester,
          capture,
          frame.toString(),
          environmentKey: 'POST_WIDE_RENDER_DIR',
        );
        await tester.tap(_paymentMethod('usdt_trc20'));
        await tester.pumpAndSettle();
        expect(api.selections, 0);
        await _pay(tester);
        expect(api.lastData, {'method': 'usdt_trc20'});
        expect(api.selections, 1);
        expect(tester.takeException(), isNull);
      });
    }

    for (final style in AppInterfaceStyle.values) {
      testWidgets(
        'uses server amount and submits only the chosen method once $style',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.reset);
          final capture = GlobalKey();
          final api = _Api()
            ..activeMethod = 'bank_qr'
            ..selectionDelay = const Duration(milliseconds: 100)
            ..totalUsd = 16.13;
          InvoicePaymentSelection? result;
          await _pump(
            tester,
            api,
            postStyle: style,
            capture: capture,
            onResult: (value) => result = value,
          );
          expect(find.byType(PostPage), findsOneWidget);
          expect(find.byType(CargoPaymentSheet), findsNothing);
          expect(find.text('Счёт № POST-0248'), findsOneWidget);
          expect(find.text(r'$16,13'), findsOneWidget);
          expect(find.text(r'$20,00'), findsNothing);
          expect(_paymentMethods, findsNWidgets(4));
          for (final (method, strict, bubble) in [
            ('bank_qr', 213244, 224371),
            ('alipay', 213318, 224448),
            ('manager', 213466, 224602),
            ('usdt_trc20', 213392, 224525),
          ]) {
            if (method != 'bank_qr') {
              await tester.tap(_paymentMethod(method));
              await tester.pumpAndSettle();
            }
            expect(
              tester
                  .widget<Semantics>(_paymentMethod(method))
                  .properties
                  .selected,
              isTrue,
            );
            expect(api.selections, 0);
            final id = style == AppInterfaceStyle.bubble ? bubble : strict;
            await savePixsoRender(
              tester,
              capture,
              '34:$id',
              environmentKey: 'POST_PAY_RENDER_DIR',
            );
          }
          final submit = find.byKey(const ValueKey('invoice.payment.submit'));
          await tester.tap(submit);
          await tester.tap(submit);
          await tester.pumpAndSettle();
          expect(api.lastPath, '/client/invoices/12/payment-method');
          expect(api.lastData, {'method': 'usdt_trc20'});
          expect(api.selections, 1);
          expect(result?.method, 'usdt_trc20');
          expect(find.byType(PostPage), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'Chinese compact screen respects unavailable and locked methods',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 530);
        addTearDown(tester.view.reset);
        final api = _Api()..unavailable = 'alipay';
        await _pump(
          tester,
          api,
          locale: const Locale('zh'),
          postStyle: AppInterfaceStyle.bubble,
        );
        expect(find.text('暂不可用'), findsOneWidget);
        await tester.tap(_paymentMethod('alipay'));
        await _pay(tester);
        expect(api.selections, 0);
        await tester.ensureVisible(_paymentMethod('manager'));
        await tester.pumpAndSettle();
        await tester.tap(_paymentMethod('manager'));
        await tester.pumpAndSettle();
        api.failSelection = true;
        await _pay(tester);
        expect(api.selections, 1);
        expect(_paymentMethods, findsNothing);
        expect(find.textContaining('凭证审核期间'), findsOneWidget);
        await _pay(tester);
        expect(api.selections, 1);
        await tester.tap(find.byTooltip('返回'));
        await tester.pumpAndSettle();
        expect(find.byType(PostPage), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });

  testWidgets('concurrent review refreshes lock after failed switch', (
    tester,
  ) async {
    final api = _Api()..failSelection = true;
    await _pump(tester, api);
    await tester.tap(_paymentMethod('usdt_trc20'));
    await tester.pumpAndSettle();
    await _pay(tester);
    expect(_paymentMethods, findsNothing);
    expect(find.textContaining('Пока чек на проверке'), findsOneWidget);
    expect(api.selections, 1);
  });

  testWidgets('choice survives close and reopen without creating a payment', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('invoice.payment.submit')),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(_paymentMethod('usdt_trc20'));
    await tester.pumpAndSettle();
    expect(api.selections, 0);
    Navigator.of(tester.element(find.byType(InvoicePaymentMethodSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final tile = tester.widget<Semantics>(_paymentMethod('usdt_trc20'));
    expect(tile.properties.selected, isTrue);
    expect(
      find.descendant(
        of: _paymentMethod('usdt_trc20'),
        matching: find.byType(CargoPaymentRadio),
      ),
      findsOneWidget,
    );
    expect(api.selections, 0);
    await _pay(tester);
    expect(api.selections, 1);
  });

  for (final change in ['client', 'agent', 'code', 'logout']) {
    testWidgets('draft does not cross $change and stale sheet cannot pay', (
      tester,
    ) async {
      final api = _Api();
      final container = await _pump(tester, api);
      await tester.tap(_paymentMethod('usdt_trc20'));
      await tester.pumpAndSettle();
      final oldDrafts = container.read(invoicePaymentMethodDraftsProvider);
      switch (change) {
        case 'client':
          (container.read(authProvider.notifier) as _Auth).switchOwner();
        case 'agent':
          (container.read(authProvider.notifier) as _Auth).switchOwner(
            id: 1,
            domain: 'other.test',
          );
        case 'code':
          container.read(_code.notifier).select('OTHER');
        case 'logout':
          (container.read(authProvider.notifier) as _Auth).switchOwner(
            id: 1,
            loggedIn: false,
          );
      }
      await tester.pumpAndSettle();
      final newDrafts = container.read(invoicePaymentMethodDraftsProvider);
      expect(identical(oldDrafts, newDrafts), isFalse);
      expect(newDrafts.selected('12'), isNull);
      expect(find.textContaining('Выбранный клиент изменился'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const ValueKey('invoice.payment.submit')),
            )
            .onPressed,
        isNull,
      );
      expect(api.selections, 0);
    });
  }

  testWidgets('unavailable saved choice is discarded on reopen', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    await tester.tap(_paymentMethod('usdt_trc20'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(InvoicePaymentMethodSheet))).pop();
    await tester.pumpAndSettle();
    api.unavailable = 'usdt_trc20';
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Semantics>(_paymentMethod('usdt_trc20'))
          .properties
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.byKey(const ValueKey('invoice.payment.submit')),
          )
          .onPressed,
      isNull,
    );
    expect(api.selections, 0);
  });

  testWidgets('foreign card label states rubles and starts only on Pay', (
    tester,
  ) async {
    final api = _Api();
    await _pump(tester, api);
    final title = find.text('Картой нероссийского банка');
    expect(title, findsOneWidget);
    await tester.ensureVisible(title);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(api.selections, 0);
    await _pay(tester);
    expect(api.lastData, {'method': 'manager'});
    expect(api.selections, 1);
    expect(find.byType(InvoicePaymentMethodSheet), findsNothing);
  });

  testWidgets(
    'same owner code refresh disables payment while unknown and restores exact draft',
    (tester) async {
      final api = _Api();
      final container = await _pump(tester, api);
      await tester.tap(_paymentMethod('usdt_trc20'));
      await tester.pumpAndSettle();
      Navigator.of(
        tester.element(find.byType(InvoicePaymentMethodSheet)),
      ).pop();
      await tester.pumpAndSettle();
      container.read(_code.notifier).select(null);
      await tester.pump();
      expect(
        container.read(invoicePaymentMethodDraftsProvider).enabled,
        isFalse,
      );
      expect(
        container.read(invoicePaymentMethodDraftsProvider).selected('12'),
        isNull,
      );
      container.read(_code.notifier).select('TEST');
      await tester.pump();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Semantics>(_paymentMethod('usdt_trc20'))
            .properties
            .selected,
        isTrue,
      );
      expect(api.selections, 0);
    },
  );

  for (final loggedIn in [true, false]) {
    testWidgets(
      'nullable restored domain ${loggedIn ? 'allows valid authenticated Pay' : 'does not enable logged-out Pay'}',
      (tester) async {
        final api = _Api();
        final container = await _pump(tester, api);
        Navigator.of(
          tester.element(find.byType(InvoicePaymentMethodSheet)),
        ).pop();
        await tester.pumpAndSettle();
        (container.read(authProvider.notifier) as _Auth).switchOwner(
          id: 1,
          domain: null,
          loggedIn: loggedIn,
        );
        await tester.pump();
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();
        final tile = tester.widget<Semantics>(_paymentMethod('usdt_trc20'));
        if (loggedIn) {
          expect(tile.properties.enabled, isTrue);
          await tester.tap(_paymentMethod('usdt_trc20'));
          await tester.pumpAndSettle();
          expect(api.selections, 0);
          await _pay(tester);
          expect(api.selections, 1);
          expect(api.lastData, {'method': 'usdt_trc20'});
          expect(find.byType(InvoicePaymentMethodSheet), findsNothing);
        } else {
          expect(tile.properties.enabled, isFalse);
          expect(
            tester
                .widget<FilledButton>(
                  find.byKey(const ValueKey('invoice.payment.submit')),
                )
                .onPressed,
            isNull,
          );
          expect(api.selections, 0);
        }
      },
    );
  }

  testWidgets('latest valid draft wins over an older server method on reopen', (
    tester,
  ) async {
    final api = _Api()..activeMethod = 'alipay';
    await _pump(tester, api);
    expect(
      tester.widget<Semantics>(_paymentMethod('alipay')).properties.selected,
      isTrue,
    );
    await tester.tap(_paymentMethod('usdt_trc20'));
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(InvoicePaymentMethodSheet))).pop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Semantics>(_paymentMethod('usdt_trc20'))
          .properties
          .selected,
      isTrue,
    );
    expect(
      tester.widget<Semantics>(_paymentMethod('alipay')).properties.selected,
      isFalse,
    );
    expect(api.selections, 0);
  });

  for (final failed in [false, true]) {
    testWidgets(
      'account change ignores pending payment ${failed ? 'failure' : 'success'} without refetching',
      (tester) async {
        final api = _Api()..pendingSelection = Completer<Response<dynamic>>();
        final container = await _pump(tester, api);
        await tester.tap(_paymentMethod('usdt_trc20'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('invoice.payment.submit')));
        await tester.pump();
        expect(api.selections, 1);
        (container.read(authProvider.notifier) as _Auth).switchOwner();
        await tester.pump();
        if (failed) {
          api.pendingSelection!.completeError(StateError('offline'));
        } else {
          api.pendingSelection!.complete(
            Response(
              requestOptions: RequestOptions(path: '/fake'),
              data: {
                'data': {'method': 'manager', 'canChange': true},
              },
            ),
          );
        }
        await tester.pumpAndSettle();
        expect(find.byType(InvoicePaymentMethodSheet), findsOneWidget);
        expect(
          find.textContaining('Выбранный клиент изменился'),
          findsOneWidget,
        );
        expect(api.fetches, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('invoice drafts remain isolated and bounded without payment data', () {
    final drafts = InvoicePaymentMethodDrafts(enabled: true);
    drafts.select('12', 'alipay');
    expect(drafts.selected('13'), isNull);
    for (var i = 0; i < 129; i++) {
      drafts.select('invoice-$i', 'bank_qr');
    }
    expect(drafts.selected('12'), isNull);
    expect(drafts.selected('invoice-128'), 'bank_qr');
  });

  for (final locale in [const Locale('ru'), const Locale('zh')]) {
    for (final width in [280.0, 320.0, 390.0, 600.0]) {
      testWidgets('choices fit $width ${locale.languageCode} with large text', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(tester, _Api(), locale: locale);
        await tester.ensureVisible(_paymentMethod('manager'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final close = find.byKey(const ValueKey('invoice.payment.submit'));
        expect(tester.getBottomRight(close).dy, lessThanOrEqualTo(640));
        expect(tester.getTopLeft(close).dy, greaterThan(0));
      });
    }
  }
}
