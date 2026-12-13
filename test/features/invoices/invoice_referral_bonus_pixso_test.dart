import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/domain/invoice_item.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoices_screen.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/presentation/invoice_bonus_panel.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';

import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    await initializeDateFormatting('ru');
  });
  tearDown(AppToast.hide);

  test(
    'ставка скидки учитывает сохранённую доставку, объём и версию фотоотчёта',
    () {
      final invoice = _invoice().bonusPricePerKg;
      expect(invoice, 3.8);
      expect(
        _invoice(
          extra: {
            'weight': 40,
            'shippingCost': 200,
            'photoReportCoefficient': 1.25,
          },
        ).bonusPricePerKg,
        4,
      );
      expect(
        _invoice(
          extra: {
            'weight': 40,
            'shippingCost': 200,
            'photoReportCoefficient': 1.25,
            'photoReportPricingVersion': 1,
          },
        ).bonusPricePerKg,
        5,
      );
      expect(
        _invoice(
          extra: {
            'weight': 40,
            'volume': 0.8,
            'clientPricePerKg': 200,
            'clientPriceUnit': 'm3',
            'clientPriceManualOverride': true,
          },
        ).bonusPricePerKg,
        4,
      );
    },
  );

  testWidgets('счёт с бонусами использует свободную высоту над клавиатурой', (
    tester,
  ) async {
    const size = Size(500, 815);
    const keyboard = 296.0;
    await _pumpInvoice(tester, GlobalKey(), _BonusApi(), size: size);
    final title = find.text('Счёт СЧ-2091');
    final top = tester.getTopLeft(title).dy;
    expect(top, inExclusiveRange(0, size.height * .2));
    expect(find.text('Способ оплаты').hitTestable(), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1,50');
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(title).dy, top);
    tester.view.viewInsets = const FakeViewPadding(bottom: keyboard);
    await tester.pumpAndSettle();
    expect(find.text('1,50').hitTestable(), findsOneWidget);
    final pay = find.text('Оплатить');
    expect(pay.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(pay).dy, lessThan(size.height - keyboard));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'пустое поле, предварительная скидка, лимит, отправка и подтверждение',
    (tester) async {
      final key = GlobalKey();
      final api = _BonusApi();
      final sending = Completer<Map<String, dynamic>>();
      api.send = () => sending.future;
      await _pumpInvoice(tester, key, api);

      final apply = find.widgetWithText(FilledButton, 'Применить бонусы');
      expect(tester.widget<FilledButton>(apply).onPressed, isNull);
      expect(find.text('3,50 кг'), findsNWidgets(2));
      await _save(tester, key, '10:129948');

      await tester.enterText(find.byType(TextField), '4,00');
      await tester.pumpAndSettle();
      expect(
        find.text('По этому счёту можно списать не больше 3,50 кг.'),
        findsOneWidget,
      );
      expect(tester.widget<FilledButton>(apply).onPressed, isNull);
      await _save(tester, key, '10:130355');

      await tester.enterText(find.byType(TextField), '1,50');
      await tester.pumpAndSettle();
      expect(
        find.text(r'Предварительная скидка $5,70').hitTestable(),
        findsOneWidget,
      );
      expect(
        tester.getSize(find.byType(InvoiceBonusPanel)),
        const Size(408, 330),
      );
      await _save(tester, key, '10:130151');
      await tester.ensureVisible(apply);
      await tester.tap(apply);
      await tester.tap(apply);
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.writes, [1.5]);
      expect(find.text('Применяем…').hitTestable(), findsOneWidget);
      expect(find.text('Бонусные килограммы').hitTestable(), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Оплатить'))
            .onPressed,
        isNull,
      );
      await _save(tester, key, '10:130561');

      api.item = _invoice(applied: 1.5);
      api.balance = 2;
      sending.complete({'discountUsd': 5.7});
      await tester.pumpAndSettle();

      expect(find.text('Списано').hitTestable(), findsOneWidget);
      expect(find.text('1,50 кг'), findsOneWidget);
      expect(find.text('2,00 кг'), findsOneWidget);
      expect(find.text(r'$5,70'), findsOneWidget);
      expect(find.text(r'$120,70'), findsWidgets);
      expect(find.text('Списано 1,50 бонусных кг'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await _save(tester, key, '10:130764');
      AppToast.hide();
      expect(find.text('История статусов').hitTestable(), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('ошибка оставляет ввод и показывает уведомление', (tester) async {
    final key = GlobalKey();
    final api = _BonusApi()
      ..send = () async => throw _error(DioExceptionType.badResponse, 500);
    await _pumpInvoice(tester, key, api);
    await tester.enterText(find.byType(TextField), '1,50');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Применить бонусы'));
    await tester.pumpAndSettle();
    expect(find.text('Не удалось применить бонусы'), findsOneWidget);
    expect(find.text('1,50'), findsOneWidget);
    expect(api.writes, [1.5]);
    await _save(tester, key, '10:131009');
    AppToast.hide();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'потеря ответа: проверка счёта переживает закрытие и не списывает повторно',
    (tester) async {
      final key = GlobalKey();
      final api = _BonusApi()
        ..send = () async => throw _error(DioExceptionType.receiveTimeout);
      await _pumpInvoice(tester, key, api);
      await tester.enterText(find.byType(TextField), '1,50');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Применить бонусы'));
      await tester.pumpAndSettle();
      expect(find.text('Статус списания пока неизвестен'), findsOneWidget);
      expect(find.text('Оплатить'), findsNothing);
      await _save(tester, key, '10:131729');
      await tester.tapAt(const Offset(230, 70));
      await tester.pumpAndSettle();
      await tester.tap(find.text('СЧ-2091'));
      await tester.pumpAndSettle();
      expect(find.text('Проверить счёт'), findsOneWidget);

      api.readUnavailable = true;
      await tester.tap(find.text('Проверить счёт'));
      await tester.pumpAndSettle();
      expect(find.text('Оплатить'), findsNothing);
      expect(find.text('Проверить счёт'), findsOneWidget);

      api.readUnavailable = false;
      api.balance = 2;
      api.item = _invoice(applied: 1.5);
      await tester.tap(find.text('Проверить счёт'));
      await tester.pumpAndSettle();
      expect(find.text('Статус списания пока неизвестен'), findsNothing);
      expect(find.text('Списано').hitTestable(), findsOneWidget);
      expect(find.text(r'$120,70'), findsWidgets);
      expect(api.writes, [1.5]);
      AppToast.hide();
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _save(WidgetTester tester, GlobalKey key, String frame) =>
    savePixsoRender(tester, key, frame, environmentKey: 'PIXSO20_RENDER_DIR');

InvoiceItem _invoice({
  double applied = 0,
  Map<String, dynamic> extra = const {},
}) => InvoiceItem.fromJson({
  'id': 'pixso-2091',
  'invoiceNumber': 'СЧ-2091',
  'status': 'unpaid',
  'placesCount': 1,
  'weight': 30,
  'volume': 0,
  'clientPricePerKg': 3.8,
  'bonusKgApplied': applied,
  'totalCostRUB': 0,
  'totalCostUSD': applied > 0 ? 120.7 : 126.4,
  ...extra,
});

DioException _error(DioExceptionType type, [int? status]) {
  final options = RequestOptions(
    path: '/client/invoices/pixso-2091/apply-bonus',
  );
  return DioException(
    requestOptions: options,
    type: type,
    response: status == null
        ? null
        : Response(requestOptions: options, statusCode: status),
  );
}

class _BonusApi extends ApiClient {
  InvoiceItem item = _invoice();
  double balance = 3.5;
  bool readUnavailable = false;
  final writes = <double>[];
  Future<Map<String, dynamic>> Function()? send;

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    expect(path, '/client/invoices/pixso-2091/apply-bonus');
    writes.add((data as Map)['bonusKg'] as double);
    final result = await send!.call();
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: <String, dynamic>{'data': result} as T,
    );
  }
}

Future<void> _pumpInvoice(
  WidgetTester tester,
  GlobalKey key,
  _BonusApi api, {
  Size size = const Size(440, 956),
}) async {
  final item = api.item;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_Auth.new),
        referralProvider.overrideWith(
          (_) async => ReferralData(
            referralKgBalance: api.balance,
            referrals: [],
            transactions: [],
          ),
        ),
        invoiceStatusesProvider.overrideWith((_) async => []),
        invoiceByIdProvider.overrideWith(
          (_, _) async => api.readUnavailable ? null : api.item,
        ),
        paymentOperatorStatusProvider.overrideWith(
          (_) => Stream.value(
            const PaymentOperatorStatus(sleeping: false, reachable: true),
          ),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light(),
        builder: (_, child) => RepaintBoundary(key: key, child: child!),
        home: Scaffold(
          backgroundColor: const Color(0xFFF1EFE9),
          body: ClientInvoiceTile(item: item, clientCode: '2A-DEMO'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('СЧ-2091'));
  await tester.pumpAndSettle();
}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isLoggedIn: false, isLoading: false);
}
