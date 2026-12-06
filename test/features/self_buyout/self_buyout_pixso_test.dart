import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_create_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_qr_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_screen.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_ui.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_verification_sheet.dart';

import '../../helpers/pixso_render.dart';

final _statuses = [
  'new',
  'awaiting_payment',
  'payment_review',
  'in_progress',
  'completed',
  'cancelled',
];
const _availability = SelfBuyoutAvailability(
  available: true,
  clientCnyRubRate: 12.9,
  minCny: 500,
  rateDate: '2026-11-26',
);

SelfBuyoutRequest _request(String status, int index) => SelfBuyoutRequest(
  id: index,
  requestNumber: 'SB-DEMO-00$index',
  status: status,
  clientCodeId: 1,
  requestedCnyAmount: 100 + (index - 1) * 40,
  paymentRubAmount: 1240 + (index - 1) * 496,
  clientCnyRubRate: 12.4,
  amountEnteredIn: 'cny',
  createdAt: DateTime(2026, 11, 26, 12),
);

class _Service extends SelfBuyoutService {
  _Service({this.qr = 'ST00012|Name=Test|Sum=645000|Purpose=SelfBuyout'})
    : super(ApiClient());

  final String qr;
  bool fail = false;
  int starts = 0;
  Completer<SelfBuyoutPaymentInfo>? pending;
  bool existingPayment = false;
  SelfBuyoutAvailability availability = _availability;
  Object? availabilityError;

  SelfBuyoutPaymentInfo get payment => SelfBuyoutPaymentInfo(
    paymentId: 18,
    status: 'pending',
    amountRub: 6450,
    sumKopecks: 645000,
    purpose: 'Оплата услуг выкупа · SB-DEMO-007 · 500 RMB',
    qrPayload: qr,
  );

  @override
  Future<SelfBuyoutAvailability> getAvailability() async {
    if (availabilityError case final error?) throw error;
    return availability;
  }

  @override
  Future<List<SelfBuyoutRequest>> getRequests() async => [
    for (final (index, status) in _statuses.indexed)
      _request(status, index + 1),
  ];

  @override
  Future<SelfBuyoutDetail> getDetail(int requestId) async => SelfBuyoutDetail(
    request: _request(_statuses[requestId - 1], requestId),
    payment: requestId > 1 || existingPayment ? payment : null,
  );

  @override
  Future<SelfBuyoutPaymentInfo> startBankQr(int requestId) async {
    starts++;
    if (fail) throw StateError('Temporary fixture failure');
    return pending == null ? payment : await pending!.future;
  }
}

Future<GlobalKey> _pump(
  WidgetTester tester, {
  required _Service service,
  required Widget child,
  Size size = const Size(440, 956),
  Locale locale = const Locale('ru'),
  bool dark = false,
  bool sleeping = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        selfBuyoutServiceProvider.overrideWithValue(service),
        activeClientCodeProvider.overrideWithValue('2A-DEMO'),
        activeClientCodeIdProvider.overrideWithValue(1),
        paymentOperatorStatusProvider.overrideWith(
          (ref) => Stream.value(
            PaymentOperatorStatus(sleeping: sleeping, reachable: true),
          ),
        ),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark
              ? AppTheme.darkWithColors(BrandColors.defaultColors)
              : AppTheme.light(),
          locale: locale,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('ru'), Locale('zh')],
          home: Scaffold(body: child),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

Widget _launcher(Widget sheet) => Builder(
  builder: (context) => TextButton(
    onPressed: () => showSelfBuyoutSheet<void>(context, (_) => sheet),
    child: const Text('Открыть'),
  ),
);

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) =>
    savePixsoRender(tester, key, name, environmentKey: 'PIXSO18_RENDER_DIR');

void main() {
  if (!kIsWeb) setUpAll(loadPixsoFonts);

  for (final (reason, language, title, text) in [
    (
      'exchange_approval_required',
      'ru',
      'Доступ к обмену закрыт',
      '60 дней после отправки',
    ),
    ('exchange_approval_required', 'zh', '兑换权限已关闭', '最近 60 天内'),
    ('exchange_inactivity_blocked', 'zh', '兑换权限已关闭', '14 个自然日'),
    ('client_disabled', 'ru', 'Доступ к обмену закрыт', 'Менеджер ограничил'),
    (
      'agent_disabled',
      'ru',
      'Самовыкуп недоступен',
      'отключён для вашего агента',
    ),
    ('missing_requisite:rcBIC', 'zh', '自助代购不可用', '收款信息'),
  ]) {
    testWidgets(
      'exchange denial $reason in $language keeps request history readable',
      (tester) async {
        final service = _Service()
          ..availability = SelfBuyoutAvailability(
            available: false,
            reason: reason,
            exchangeAccessManaged: const {
              'exchange_approval_required',
              'client_disabled',
            }.contains(reason),
          );
        await _pump(
          tester,
          service: service,
          locale: Locale(language),
          size: Size(language == 'ru' ? 360 : 900, 956),
          child: const SelfBuyoutScreen(),
        );

        expect(find.text(title), findsOneWidget);
        expect(find.textContaining(text), findsOneWidget);
        expect(find.text('SB-DEMO-001'), findsOneWidget);
        expect(
          find.text(language == 'ru' ? 'Создать заявку' : '创建申请'),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'availability retry restores creation and keeps request history',
    (tester) async {
      final service = _Service()
        ..availabilityError = StateError('Internal availability failure');
      await _pump(tester, service: service, child: const SelfBuyoutScreen());

      expect(find.text('Не удалось проверить доступность'), findsOneWidget);
      expect(
        find.textContaining('Internal availability failure'),
        findsNothing,
      );
      expect(find.text('SB-DEMO-001'), findsOneWidget);
      expect(find.text('Создать заявку'), findsNothing);

      service.availabilityError = null;
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text('Создать заявку'), findsOneWidget);
      expect(find.text('Не удалось проверить доступность'), findsNothing);
      expect(find.text('SB-DEMO-001'), findsOneWidget);
    },
  );

  testWidgets('request list adapts to the available width beside navigation', (
    tester,
  ) async {
    await _pump(
      tester,
      service: _Service(),
      size: const Size(1440, 900),
      child: Builder(
        builder: (context) {
          final wide = AppLayout.useSideNavigation(context);
          return Padding(
            padding: EdgeInsets.only(
              left: wide ? AppLayout.sideNavWidth(context) : 0,
            ),
            child: WidePageHeaderScope(
              visible: wide,
              child: const SelfBuyoutScreen(),
            ),
          );
        },
      ),
    );
    final first = find.text('SB-DEMO-001');
    final second = find.text('SB-DEMO-002');
    final firstCard = find.ancestor(of: first, matching: find.byType(InkWell));
    final secondCard = find.ancestor(
      of: second,
      matching: find.byType(InkWell),
    );
    final heading = find.text('Самовыкуп');
    final create = find.widgetWithText(FilledButton, 'Создать заявку');
    for (final width in [1440.0, 834.0]) {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpAndSettle();
      final firstTop = tester.getTopLeft(firstCard);
      final secondTop = tester.getTopLeft(secondCard);
      expect(firstTop.dy, secondTop.dy);
      expect(firstTop.dx, lessThan(secondTop.dx));
      expect(tester.getSize(create).width, 236);
      expect(heading, findsNothing);
    }

    tester.view.physicalSize = const Size(768, 900);
    await tester.pumpAndSettle();
    final firstTop = tester.getTopLeft(firstCard);
    final secondTop = tester.getTopLeft(secondCard);
    expect(firstTop.dx, secondTop.dx);
    expect(firstTop.dy, lessThan(secondTop.dy));
    expect(heading, findsNothing);

    tester.view.physicalSize = const Size(440, 956);
    await tester.pumpAndSettle();
    expect(heading, findsOneWidget);
    await tester.tap(find.text('Требуют действия'));
    await tester.pumpAndSettle();
    expect(first, findsOneWidget);
    expect(second, findsOneWidget);
    expect(find.text('SB-DEMO-005'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('440 px list, filter, details and cancel confirmation', (
    tester,
  ) async {
    final key = await _pump(
      tester,
      service: _Service(),
      child: const SelfBuyoutScreen(),
    );
    expect(tester.getTopLeft(find.text('Самовыкуп')).dy, closeTo(69, 1));
    await _capture(tester, key, '4:41960');
    final seamFinder = find.byType(CargoPerforation).first;
    final seam = tester.getRect(seamFinder);
    final ink = CargoDesign(tester.element(seamFinder));
    final pixels = await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      try {
        final data = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!;
        int pixel(double x, double y) =>
            data.getUint32((y.toInt() * image.width + x.toInt()) * 4);
        return [
          pixel(seam.left, seam.center.dy),
          pixel(seam.right - 1, seam.center.dy),
          pixel(seam.left, seam.top - 2),
          pixel(seam.right - 1, seam.top - 2),
        ];
      } finally {
        image.dispose();
      }
    });
    final backdrop = (ink.background.toARGB32() << 8 & 0xffffffff) | 0xff;
    expect(pixels!.take(2), everyElement(backdrop));
    expect(pixels.skip(2), everyElement(isNot(backdrop)));

    await tester.tap(find.text('Требуют действия'));
    await tester.pumpAndSettle();
    expect(find.text('SB-DEMO-003'), findsNothing);
    await tester.tap(find.text('SB-DEMO-002'));
    await tester.pumpAndSettle();
    expect(find.text('Подтверждение перевода'), findsOneWidget);
    await _capture(tester, key, '10:105911');
    await tester.tap(find.text('Отменить заявку'));
    await tester.pumpAndSettle();
    final cancel = find.widgetWithText(OutlinedButton, 'Отменить заявку');
    final keep = find.widgetWithText(OutlinedButton, 'Оставить заявку');
    expect(tester.getTopLeft(keep).dy - tester.getBottomLeft(cancel).dy, 8);
    await _capture(tester, key, '10:107581');
    await tester.tap(keep);
    await tester.pumpAndSettle();
    expect(find.text('SB-DEMO-002'), findsOneWidget);
  });

  testWidgets('440 px form has both units and links 500 ¥ to 6 450 ₽', (
    tester,
  ) async {
    final key = await _pump(
      tester,
      service: _Service(),
      child: _launcher(
        const SelfBuyoutCreateSheet(availability: _availability),
      ),
    );
    await tester.tap(find.text('Открыть'));
    await tester.pumpAndSettle();
    expect(find.text('0,00 ¥'), findsOneWidget);
    expect(find.text('0,00 ₽'), findsOneWidget);
    expect(find.textContaining('Код клиента ·'), findsNothing);
    await _capture(tester, key, '10:100641');
    final cny = find.byType(TextField).first;
    final rub = find.byType(TextField).last;
    await tester.enterText(cny, '1');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(rub).controller!.text, '13,00');
    await tester.enterText(cny, '300');
    await tester.pumpAndSettle();
    expect(find.text('Введите не менее 500 ¥.'), findsOneWidget);
    await _capture(tester, key, '10:101459');
    await tester.enterText(cny, '500');
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(rub).controller!.text, '6450,00');
    await tester.ensureVisible(find.text('Приложить QR или реквизиты'));
    await tester.tap(find.text('Приложить QR или реквизиты'));
    await tester.pumpAndSettle();
    expect(find.text('Выбрать из фото'), findsOneWidget);
    expect(find.text('Выбрать из файлов'), findsOneWidget);
    await _capture(tester, key, '10:101677');
    await tester.tapAt(const Offset(220, 20));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(cny).controller!.text, '500');
    expect(tester.takeException(), isNull);
  });

  for (final (language, decimalMark) in [('ru', ','), ('zh', '.')]) {
    testWidgets('самовыкуп округляет RUB вверх и CNY вниз ($language)', (
      tester,
    ) async {
      await _pump(
        tester,
        service: _Service(),
        locale: Locale(language),
        child: _launcher(
          const SelfBuyoutCreateSheet(
            availability: SelfBuyoutAvailability(
              available: true,
              clientCnyRubRate: 12.90002,
              minCny: 500,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      final cny = find.byType(TextField).first;
      final rub = find.byType(TextField).last;
      await tester.enterText(cny, '500${decimalMark}99');
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(rub).controller!.text,
        '6451${decimalMark}00',
      );
      await tester.enterText(rub, '6450${decimalMark}01');
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(cny).controller!.text, '500');
    });
  }

  testWidgets(
    'Chinese verification stays scrollable above the keyboard at 320 px',
    (tester) async {
      final key = await _pump(
        tester,
        service: _Service(),
        size: const Size(320, 568),
        locale: const Locale('zh'),
        child: _launcher(
          const SelfBuyoutVerificationSheet(
            verification: SelfBuyoutVerification(required: true),
          ),
        ),
      );
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      final telegram = find.byType(TextFormField).last;
      await tester.ensureVisible(telegram);
      await tester.tap(telegram);
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      await tester.pumpAndSettle();
      expect(find.text('提交审核').hitTestable(), findsOneWidget);
      expect(tester.getBottomLeft(find.text('提交审核')).dy, lessThan(328));
      expect(tester.takeException(), isNull);
      await _capture(tester, key, 'verification-zh-keyboard-320');
    },
  );

  testWidgets(
    'QR preparation disables payment actions until the request resolves',
    (tester) async {
      final service = _Service();
      final pending = Completer<SelfBuyoutPaymentInfo>();
      service.pending = pending;
      final key = await _pump(
        tester,
        service: service,
        child: _launcher(
          const SelfBuyoutQrSheet(requestId: 2, requestNumber: 'SB-DEMO-007'),
        ),
      );
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      final loading = find.widgetWithText(FilledButton, 'Подготовка QR…');
      expect(tester.widget<FilledButton>(loading).onPressed, isNull);
      expect(find.byType(QrImageView), findsNothing);
      await _capture(tester, key, '10:102840');
      pending.complete(service.payment);
      await tester.pumpAndSettle();
      expect(find.text('Я понял'), findsOneWidget);
    },
  );

  for (final (status, title, action) in [
    ('required', 'Нужна проверка', 'Пройти проверку'),
    ('pending', 'Данные на проверке', 'Понятно'),
    ('rejected', 'Проверка не пройдена', 'Отправить повторно'),
  ]) {
    testWidgets('access gate $status follows the server response', (
      tester,
    ) async {
      final service = _Service()
        ..availability = SelfBuyoutAvailability(
          available: false,
          reason: 'verification_$status',
          verification: SelfBuyoutVerification(
            required: true,
            status: status,
            canSubmit: status != 'pending',
          ),
        );
      await _pump(tester, service: service, child: const SelfBuyoutScreen());
      await tester.tap(find.text('Создать заявку'));
      await tester.pumpAndSettle();
      expect(find.text(title), findsWidgets);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(
        find.text('Проверка для самовыкупа'),
        status == 'pending' ? findsNothing : findsOneWidget,
      );
      expect(find.text('Новая заявка'), findsNothing);
    });
  }

  testWidgets('access sheet rebuilds after its source screen is removed', (
    tester,
  ) async {
    final showSource = ValueNotifier(true);
    addTearDown(showSource.dispose);
    final service = _Service()
      ..availability = const SelfBuyoutAvailability(
        available: false,
        reason: 'verification_required',
        verification: SelfBuyoutVerification(
          required: true,
          status: 'required',
          canSubmit: true,
        ),
      );
    await _pump(
      tester,
      service: service,
      child: ValueListenableBuilder<bool>(
        valueListenable: showSource,
        builder: (_, visible, _) =>
            visible ? const SelfBuyoutScreen() : const SizedBox.shrink(),
      ),
    );
    await tester.tap(find.text('Создать заявку'));
    await tester.pumpAndSettle();
    expect(find.text('Пройти проверку'), findsOneWidget);

    showSource.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(SelfBuyoutScreen, skipOffstage: false), findsNothing);

    final sheet = tester.element(find.byType(SelfBuyoutSheet));
    sheet.visitAncestorElements((ancestor) {
      if (ancestor.widget is! Builder) return true;
      ancestor.markNeedsBuild();
      return false;
    });
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Пройти проверку'), findsOneWidget);
  });

  for (final (name, sleeping, existing, qr, fail, dark) in [
    ('10:102168', false, false, 'test-qr', false, false),
    ('10:104580', false, false, 'test-qr', false, true),
    ('10:103012', false, false, 'test-qr', true, false),
    ('10:103226', true, true, 'test-qr', false, false),
    ('operators-hid-qr', true, true, '', false, false),
    ('10:103434', true, false, '', false, false),
    ('10:103635', false, false, '', false, false),
  ]) {
    testWidgets('QR state $name', (tester) async {
      final service = _Service(qr: qr)
        ..fail = fail
        ..existingPayment = existing;
      final key = await _pump(
        tester,
        service: service,
        sleeping: sleeping,
        dark: dark,
        child: _launcher(
          SelfBuyoutQrSheet(
            requestId: 2,
            requestNumber: 'SB-DEMO-007',
            hasExistingPayment: existing,
          ),
        ),
      );
      await tester.tap(find.text('Открыть'));
      await tester.pumpAndSettle();
      final acknowledgement = find.text('Я понял');
      if (acknowledgement.evaluate().isNotEmpty) {
        await _capture(tester, key, '$name-rules');
        await tester.tap(acknowledgement);
        await tester.pumpAndSettle();
      }
      final showsQr = qr.isNotEmpty && !fail && (!sleeping || existing);
      expect(find.byType(QrImageView), showsQr ? findsOneWidget : findsNothing);
      expect(service.starts, sleeping ? 0 : 1);
      expect(
        find.text('Приложить чек'),
        !fail && (!sleeping || existing) ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Ошибка QR'),
        !sleeping && qr.isEmpty ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
      await _capture(tester, key, name);
      if (fail) {
        service.fail = false;
        await tester.tap(find.text('Повторить'));
        await tester.pumpAndSettle();
        expect(find.text('Я понял'), findsOneWidget);
        expect(service.starts, 2);
      }
    });
  }
}
