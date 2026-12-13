import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_input_decoration.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_gift.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/invoice_payment_options.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/invoice_gift_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/payments/presentation/invoice_gift_visuals.dart';

import '../../helpers/pixso_render.dart';

const _options = [
  InvoiceGiftOption(id: 'bonus-5', kind: InvoiceGiftKind.bonusKg, value: 5),
  InvoiceGiftOption(
    id: 'discount-10',
    kind: InvoiceGiftKind.discount,
    value: 0.1,
  ),
  InvoiceGiftOption(id: 'bonus-1', kind: InvoiceGiftKind.bonusKg, value: 1),
  InvoiceGiftOption(id: 'bonus-10', kind: InvoiceGiftKind.bonusKg, value: 10),
  InvoiceGiftOption(
    id: 'discount-20',
    kind: InvoiceGiftKind.discount,
    value: 0.2,
  ),
  InvoiceGiftOption(
    id: 'insurance',
    kind: InvoiceGiftKind.insurance,
    value: 3500,
  ),
];
const _available = InvoicePaymentGift(state: 'available', options: _options);
const _reserved = InvoicePaymentGift(
  state: 'reserved',
  options: _options,
  prize: InvoiceGiftOption(
    id: 'bonus-5',
    kind: InvoiceGiftKind.bonusKg,
    value: 5,
  ),
);
final _needsAmount = InvoicePaymentGift(
  state: 'needs_amount',
  options: _options,
  prize: _options.last,
);
const _primary = ValueKey('invoice.gift.primary');

Future<void> _saveRender(
  WidgetTester tester,
  GlobalKey capture,
  String frame,
) async {
  if (kIsWeb) return;
  await savePixsoRender(
    tester,
    capture,
    frame,
    environmentKey: 'GIFT_PIXSO_RENDER_DIR',
  );
}

Future<void> _open(
  WidgetTester tester, {
  required GlobalKey capture,
  Locale locale = const Locale('ru'),
  bool dark = false,
  AppInterfaceStyle style = AppInterfaceStyle.strict,
  bool reduceMotion = false,
  bool paymentPaused = false,
  ValueChanged<bool?>? onClosed,
  Size size = const Size(390, 844),
  InvoicePaymentGift gift = _available,
  required Future<({InvoicePaymentGift gift, double totalUsd})> Function(
    String action, {
    double? amountCny,
  })
  onAction,
  required Future<InvoicePaymentOptions> Function() reload,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final sheet = InvoiceGiftSheet(
    paymentPaused: paymentPaused,
    invoiceNumber: 'СЧ-402',
    initialGift: gift,
    initialTotalUsd: 150.4,
    updateGift: onAction,
    reload: reload,
  );
  final brand = BrandColors.fromHex(null, null, themePreset: 6);
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('ru'), Locale('zh')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: dark
          ? AppTheme.darkWithColors(brand, style: style)
          : AppTheme.lightWithColors(brand, style: style),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: RepaintBoundary(key: capture, child: child!),
      ),
      home: Scaffold(
        backgroundColor: dark
            ? const Color(0xff171725)
            : const Color(0xffeaf0f8),
        body: Align(
          alignment: Alignment.bottomCenter,
          child: onClosed == null ? sheet : const SizedBox.shrink(),
        ),
      ),
    ),
  );
  if (onClosed != null) {
    showBlurredModalBottomSheet<bool>(
      context: tester.element(find.byType(Scaffold)),
      isScrollControlled: true,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      mobileBorderRadius: InvoiceGiftSheet.radius,
      mobileTopClearance: 14,
      builder: (_) => sheet,
    ).then(onClosed);
    await tester.pumpAndSettle();
  }
  // Only VM screenshot tests need to wait for every raster asset. The web
  // test binding delivers image frames as the widget test pumps.
  if (kIsWeb) {
    await tester.pumpAndSettle();
    return;
  }
  await tester.runAsync(() async {
    final context = tester.element(find.byType(InvoiceGiftSheet));
    final font = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await font.load();
    await Future.wait([
      for (final asset in [
        'wheel_rim.png',
        'wheel_medallion.png',
        'wheel_gift.png',
        'wheel_pointer.png',
        'gift_light.png',
        'gift_dark.png',
      ])
        precacheImage(AssetImage('$giftAssetRoot$asset'), context),
    ]);
  });
  await tester.pumpAndSettle();
}

void main() {
  test('legacy responses remain valid and unrecognized gifts are ignored', () {
    expect(InvoicePaymentOptions.fromJson({}).paymentGift, isNull);
    expect(
      InvoicePaymentGift.fromJson({
        'state': 'available',
        'options': [null, {}],
      }),
      isNull,
    );
  });

  testWidgets(
    'the sheet presents the server winner and handles an unknown response',
    (tester) async {
      if (!kIsWeb) await loadPixsoFonts();
      final capture = GlobalKey();
      var draws = 0;
      await _open(
        tester,
        capture: capture,
        onAction: (action, {amountCny}) async {
          expect(action, 'draw');
          draws++;
          throw StateError('connection ended after the durable draw');
        },
        reload: () async => const InvoicePaymentOptions(
          methods: [],
          canChange: true,
          paymentGift: _reserved,
          totalUsd: 150.4,
        ),
      );
      expect(find.text('Карусель подарков'), findsOneWidget);
      expect(find.text('Крутить карусель'), findsOneWidget);
      await _saveRender(tester, capture, '34:206376');
      await tester.tap(find.byKey(_primary));
      await tester.pumpAndSettle();
      expect(draws, 1);
      expect(find.text('+5 бонусных кг'), findsOneWidget);
      expect(find.text('Подарок закреплён за счётом'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _saveRender(tester, capture, '34:206656');
    },
  );

  testWidgets('terms stay reachable in dark Chinese on a compact screen', (
    tester,
  ) async {
    final capture = GlobalKey();
    await _open(
      tester,
      capture: capture,
      size: const Size(320, 740),
      locale: const Locale('zh'),
      dark: true,
      onAction: (action, {amountCny}) async =>
          (gift: _reserved, totalUsd: 150.4),
      reload: () async =>
          const InvoicePaymentOptions(methods: [], canChange: true),
    );
    expect(find.text('礼物转盘'), findsOneWidget);
    expect(find.text('转动转盘').hitTestable(), findsOneWidget);
    await _saveRender(tester, capture, '34:207342');
    await tester.tap(find.text('活动规则'));
    await tester.pumpAndSettle();
    expect(find.textContaining('最高 3500 元'), findsOneWidget);
    expect(find.text('返回转盘'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Escape on the focused wheel closes without drawing a gift', (
    tester,
  ) async {
    final actions = <String>[];
    final closed = <bool?>[];
    await _open(
      tester,
      capture: GlobalKey(),
      size: const Size(1280, 840),
      paymentPaused: true,
      onClosed: closed.add,
      onAction: (action, {amountCny}) async {
        actions.add(action);
        return (gift: _reserved, totalUsd: 150.4);
      },
      reload: () async => throw StateError('No reload expected'),
    );
    final button = find.byKey(_primary);
    final focus = Focus.of(tester.element(find.text('Крутить карусель')));
    focus.requestFocus();
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(button, findsNothing);
    expect(actions, isEmpty);
    expect(closed, [null]);
  });

  testWidgets('a pending draw stays visible until the server responds', (
    tester,
  ) async {
    final pending = Completer<({InvoicePaymentGift gift, double totalUsd})>();
    final actions = <String>[];
    final closed = <bool?>[];
    await _open(
      tester,
      capture: GlobalKey(),
      paymentPaused: true,
      onClosed: closed.add,
      onAction: (action, {amountCny}) {
        actions.add(action);
        return pending.future;
      },
      reload: () async => throw StateError('No reload expected'),
    );
    await tester.tap(find.byKey(_primary));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1250));
    final wheel = tester.widget<InvoiceGiftWheel>(
      find.byType(InvoiceGiftWheel),
    );
    final angle = wheel.angle.value;
    await tester.pump(const Duration(milliseconds: 100));
    expect(wheel.angle.value, greaterThan(angle));
    expect(wheel.landingAngle, isNull);
    expect(closed, isEmpty);
    pending.complete((gift: _reserved, totalUsd: 150.4));
    await tester.pumpAndSettle();
    expect(actions, ['draw']);
    expect(find.text('+5 бонусных кг'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(closed, [null]);
  });

  testWidgets('paused payments allow one real draw and return to the invoice', (
    tester,
  ) async {
    final actions = <String>[];
    final closed = <bool?>[];
    await _open(
      tester,
      capture: GlobalKey(),
      paymentPaused: true,
      onClosed: closed.add,
      onAction: (action, {amountCny}) async {
        actions.add(action);
        return (gift: _reserved, totalUsd: 150.4);
      },
      reload: () async => throw StateError('No reload expected'),
    );
    expect(find.text('Перейти к оплате'), findsNothing);
    await tester.tap(find.text('Условия акции'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Оплата временно недоступна'), findsOneWidget);
    expect(
      find.textContaining('Бесплатная страховка до 3500\u00a0¥'),
      findsOneWidget,
    );
    expect(find.textContaining('+1 бонусный кг'), findsOneWidget);
    expect(find.textContaining('выбору способа оплаты'), findsNothing);
    await tester.tap(find.byKey(_primary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_primary));
    await tester.tap(find.byKey(_primary));
    await tester.pumpAndSettle();
    expect(actions, ['draw']);
    expect(find.text('+5 бонусных кг'), findsOneWidget);
    expect(find.text('Перейти к оплате'), findsNothing);
    await tester.tap(find.text('Вернуться к счёту'));
    await tester.pumpAndSettle();
    expect(closed, [false]);
  });

  testWidgets('paused payments do not offer payment on a failed draw', (
    tester,
  ) async {
    final closed = <bool?>[];
    var checks = 0;
    await _open(
      tester,
      capture: GlobalKey(),
      paymentPaused: true,
      locale: const Locale('zh'),
      dark: true,
      size: const Size(320, 640),
      onClosed: closed.add,
      onAction: (action, {amountCny}) async =>
          throw StateError('Lost response'),
      reload: () async {
        checks++;
        throw StateError('Disconnected');
      },
    );
    await tester.tap(find.byKey(_primary));
    await tester.pumpAndSettle();
    expect(checks, 1);
    expect(find.text('暂时无法付款'), findsOneWidget);
    expect(find.text('前往付款'), findsNothing);
    expect(find.textContaining('继续付款'), findsNothing);
    await tester.tap(find.text('返回账单'));
    await tester.pumpAndSettle();
    expect(closed, [false]);
  });

  testWidgets(
    'wheel slows into the server sector and holds before revealing it',
    (tester) async {
      await _open(
        tester,
        capture: GlobalKey(),
        onAction: (action, {amountCny}) async =>
            (gift: _needsAmount, totalUsd: 150.4),
        reload: () async => throw StateError('No reload expected'),
      );
      await tester.tap(find.byKey(_primary));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1120));
      await tester.pump();
      final angle = tester
          .widget<InvoiceGiftWheel>(find.byType(InvoiceGiftWheel))
          .angle;
      final start = angle.value;
      await tester.pump(const Duration(milliseconds: 1600));
      final middle = angle.value;
      await tester.pump(const Duration(milliseconds: 1600));
      expect(angle.value, greaterThan(middle));
      expect(angle.value - middle, lessThan(middle - start));
      await tester.pump(const Duration(milliseconds: 200));
      final stop = angle.value;
      final winnerIndex = _options.indexOf(_needsAmount.prize!);
      final turns = stop / (2 * math.pi) + winnerIndex / _options.length;
      expect(turns, closeTo(turns.round(), .00001));
      await tester.pump(const Duration(milliseconds: 250));
      expect(angle.value, stop);
      expect(find.byType(InvoiceGiftWheel), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Бесплатная страховка до 3500\u00a0¥'), findsOneWidget);
    },
  );

  testWidgets('reduced motion reveals the confirmed result immediately', (
    tester,
  ) async {
    await _open(
      tester,
      capture: GlobalKey(),
      reduceMotion: true,
      onAction: (action, {amountCny}) async =>
          (gift: _reserved, totalUsd: 150.4),
      reload: () async => throw StateError('No reload expected'),
    );
    await tester.tap(find.byKey(_primary));
    await tester.pump();
    await tester.pump();
    expect(find.text('+5 бонусных кг'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  for (final style in AppInterfaceStyle.values) {
    for (final size in const [
      Size(320, 568),
      Size(390, 844),
      Size(500, 815),
      Size(1440, 900),
    ]) {
      testWidgets('insurance fits the visible sheet in $style at $size', (
        tester,
      ) async {
        await loadPixsoFonts();
        final dark = size.width == 500 || size.width == 320;
        final capture = GlobalKey();
        await _open(
          tester,
          capture: capture,
          gift: _needsAmount,
          size: size,
          dark: dark,
          style: style,
          onClosed: (_) {},
          onAction: (action, {amountCny}) async =>
              throw StateError('No write expected'),
          reload: () async => throw StateError('No reload expected'),
        );
        final field = tester.widget<TextField>(find.byType(TextField));
        expect(find.byType(CargoDeclaredValueField), findsOneWidget);
        expect(find.text('Объявленная стоимость, ¥'), findsOneWidget);
        expect(find.text('Покрытие до 3500 ¥'), findsOneWidget);
        expect(field.decoration?.hintText, '0,00');
        expect(
          field.decoration?.fillColor,
          dark ? const Color(0xff302d41) : const Color(0xfff3f6fc),
        );
        expect(field.keyboardType.decimal, isTrue);
        final body = find
            .descendant(
              of: find.byType(InvoiceGiftSheet),
              matching: find.byType(Scrollable),
            )
            .first;
        expect(tester.state<ScrollableState>(body).position.maxScrollExtent, 0);
        expect(find.byType(TextField).hitTestable(), findsOneWidget);
        expect(find.byKey(_primary).hitTestable(), findsOneWidget);
        expect(
          find.text('Продолжить без страховки').hitTestable(),
          findsOneWidget,
        );
        await _saveRender(
          tester,
          capture,
          'insurance-${style.name}-${size.width.toInt()}',
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets(
    'compact insurance keeps actions above the keyboard and retains the amount on failure',
    (tester) async {
      final capture = GlobalKey();
      await _open(
        tester,
        capture: capture,
        size: const Size(360, 640),
        gift: _needsAmount,
        dark: true,
        style: AppInterfaceStyle.bubble,
        onClosed: (_) {},
        onAction: (action, {amountCny}) async =>
            throw StateError('Lost response'),
        reload: () async => InvoicePaymentOptions(
          methods: const [],
          canChange: true,
          paymentGift: _needsAmount,
        ),
      );
      final field = find.byType(TextField);
      await tester.enterText(field, '1200,50');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(
        tester.getBottomRight(find.text('Продолжить без страховки')).dy,
        lessThanOrEqualTo(360),
      );
      expect(find.byKey(_primary).hitTestable(), findsOneWidget);
      await tester.tap(find.byKey(_primary));
      await tester.pumpAndSettle();
      expect(
        find.text('Сумму не удалось сохранить. Проверьте и повторите.'),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(field).controller!.text, '1200,50');
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      expect(field.hitTestable(), findsOneWidget);
      await _saveRender(tester, capture, 'insurance-keyboard');
      expect(tester.takeException(), isNull);
    },
  );

  for (final paused in [true, false]) {
    testWidgets('saving insurance respects paymentPaused=$paused', (
      tester,
    ) async {
      final closed = <bool?>[];
      final updates = <(String, double?)>[];
      final insurance = _options.last;
      await _open(
        tester,
        capture: GlobalKey(),
        paymentPaused: paused,
        onClosed: closed.add,
        gift: _needsAmount,
        onAction: (action, {amountCny}) async {
          updates.add((action, amountCny));
          return (
            gift: InvoicePaymentGift(
              state: 'reserved',
              options: _options,
              prize: insurance,
              insuranceAmountCny: amountCny,
            ),
            totalUsd: 150.4,
          );
        },
        reload: () async => throw StateError('No reload expected'),
      );
      expect(
        find.text(paused ? 'Сохранить сумму' : 'Перейти к оплате'),
        findsOneWidget,
      );
      if (paused) {
        expect(find.text('Перейти к оплате'), findsNothing);
        expect(find.text('Продолжить без страховки'), findsNothing);
      }
      await tester.tap(find.byKey(_primary));
      await tester.pumpAndSettle();
      expect(updates, isEmpty);
      await tester.ensureVisible(find.byType(TextField));
      await tester.enterText(find.byType(TextField), '123,45');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_primary));
      await tester.pumpAndSettle();
      expect(updates, [('insurance', 123.45)]);
      expect(closed, [!paused]);
      expect(tester.takeException(), isNull);
    });
  }
}
