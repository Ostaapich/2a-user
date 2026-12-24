import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_input_decoration.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/more/presentation/more_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/data/client_partner_program_provider.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_screen.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';

class _MenuAuth extends AuthNotifier {
  _MenuAuth({required this.signedIn, required this.is2a});
  final bool is2a;

  final bool signedIn;

  @override
  AuthState build() => AuthState(
    isLoggedIn: signedIn,
    isLoading: false,
    clientId: signedIn ? 41 : null,
    userDomain: 'synthetic.test',
    clientData: {'agentId': is2a ? 1 : 2},
  );
}

class _MenuApi implements ApiClient {
  int tokenReads = 0;
  @override
  String get activeBaseUrl => 'https://synthetic.test/api';
  @override
  Future<String?> getToken() async {
    tokenReads++;
    return 'synthetic-token';
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No network expected');
}

const _destinations = <String, List<String>>{
  '/payment-chat': ['Чат по оплатам', 'оплатить', '账单'],
  '/support': ['Поддержка', 'менеджеру', '客服'],
  '/self-buyout': ['Самовыкуп', 'самостоятельный выкуп', '自助采购'],
  '/purchase-blanks': ['Выкуп по бланку', 'бланки', '采购单'],
  '/shop': ['Магазин', 'заказы магазина', '商城订单'],
  '/sp-finance': ['Совместные покупки', 'закупки совместные', '团购'],
  '/search-nocode': ['Товары без кода', 'потерянный трек', '未认领'],
  '/tariffs': ['Тарифы', 'тарифах', '运费'],
  '/calculator': ['Калькулятор доставки', 'сборки расчёт', '计算器'],
  '/training': ['Обучение', 'инструкции', '使用说明'],
  '/profile': ['Профиль', 'личные данные', '个人资料'],
  '/referral': ['Реферальная программа', 'пригласить друга', '邀请好友'],
  '/partner-program': ['Партнёрская программа', 'комиссию', '合作伙伴'],
  '/news': ['Новости', 'объявления', '新闻'],
  '/rules': ['Правила', 'оферта', '条款'],
};
Future<GoRouter> _pumpMenu(
  WidgetTester tester,
  TargetPlatform platform,
  double width, {
  bool services = true,
  bool is2a = false,
  bool signedIn = true,
  bool showSelfBuyoutScreen = false,
  Locale? locale,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, width == 320 ? 640 : 844);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: TextButton(
            onPressed: () => showBlurredModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const MoreSheet(screenTranslationEnabled: false),
            ),
            child: const Text('Open menu'),
          ),
        ),
      ),
      for (final route in _destinations.keys)
        GoRoute(
          path: route,
          builder: (context, state) => Scaffold(
            body: showSelfBuyoutScreen && route == '/self-buyout'
                ? const SelfBuyoutScreen()
                : Text('Destination ${state.uri.path}'),
          ),
        ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(_MenuApi()),
        authProvider.overrideWith(
          () => _MenuAuth(signedIn: signedIn, is2a: is2a),
        ),
        activeClientCodeProvider.overrideWithValue(null),
        clientProfileProvider.overrideWithValue(const AsyncData(null)),
        shopAvailabilityProvider.overrideWithValue(
          services
              ? const AsyncData(
                  MarketplaceAvailability(
                    available: true,
                    reason: null,
                    platforms: [],
                    otcommerceAvailable: true,
                  ),
                )
              : is2a
              ? const AsyncData(
                  MarketplaceAvailability(
                    available: false,
                    reason: 'disabled',
                    platforms: [],
                  ),
                )
              : const AsyncLoading(),
        ),
        selfBuyoutAvailabilityProvider.overrideWithValue(
          AsyncData(
            SelfBuyoutAvailability(
              available: services,
              reason: services ? null : 'agent_disabled',
              firstExchangeActive: false,
              showFirstExchangeOnboarding: false,
              requiresAlipayExperienceAnswer: false,
            ),
          ),
        ),
        if (showSelfBuyoutScreen) ...[
          selfBuyoutRequestsProvider.overrideWith((_) async => []),
          paymentOperatorStatusProvider.overrideWith(
            (_) => Stream.value(
              const PaymentOperatorStatus(sleeping: false, reachable: true),
            ),
          ),
        ],
        clientPartnerProgramProvider.overrideWithValue(
          AsyncData(
            ClientPartnerProgramData.fromJson({
              'active': services,
              'partner': {'code': 'FAKE'},
            }),
          ),
        ),
      ],
      child: MaterialApp.router(
        theme: ThemeData(fontFamily: 'Gilroy', platform: platform),
        routerConfig: router,
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => AppKeyboardDismissRegion(child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

Future<void> _finish(WidgetTester tester, GoRouter router) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  router.dispose();
  tester.view.resetPhysicalSize();
  tester.view.resetDevicePixelRatio();
  tester.view.resetViewInsets();
}

void main() {
  if (!kIsWeb) setUpAll(loadKeyboardAcceptanceFonts);
  for (final (language, title, query, reason, support, create) in [
    (
      'ru',
      'Самовыкуп',
      null,
      'Самовыкуп отключён для вашего агента.',
      'Написать в поддержку',
      'Создать заявку',
    ),
    ('zh', '自助采购', 'alipay', '您的代理当前未开通自助代购。', '联系在线客服', '创建申请'),
  ]) {
    testWidgets(
      'an account with closed self-buyout can open the reason and support in $language',
      (tester) async {
        final router = await _pumpMenu(
          tester,
          TargetPlatform.iOS,
          320,
          services: false,
          showSelfBuyoutScreen: true,
          locale: Locale(language),
        );
        await tester.tap(find.text('Open menu'));
        await tester.pumpAndSettle();
        if (query != null) {
          final search = find.descendant(
            of: find.byKey(const ValueKey('more-menu-search')),
            matching: find.byType(TextField),
          );
          await tester.enterText(search, query);
          await tester.pumpAndSettle();
        }
        final item = find.text(title);
        await tester.ensureVisible(item);
        await tester.tap(item);
        await tester.pumpAndSettle();

        expect(find.byType(SelfBuyoutScreen), findsOneWidget);
        expect(find.text(reason), findsOneWidget);
        expect(find.text(create), findsNothing);
        expect(find.byType(MoreSheet), findsNothing);
        await tester.ensureVisible(find.text(support));
        await tester.tap(find.text(support));
        await tester.pumpAndSettle();
        expect(find.text('Destination /support'), findsOneWidget);
        await _finish(tester, router);
      },
    );
  }

  testWidgets('unavailable store toast is localized and announced in Chinese', (
    tester,
  ) async {
    final router = await _pumpMenu(
      tester,
      TargetPlatform.iOS,
      320,
      services: false,
      is2a: true,
      locale: const Locale('zh'),
    );
    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();
    final store = find.text('商城');
    await tester.ensureVisible(store);
    await tester.tap(store);
    await tester.pumpAndSettle();
    final toast = find.text('商城暂不可用');
    expect(toast, findsOneWidget);
    expect(
      find.ancestor(
        of: toast,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      ),
      findsWidgets,
    );
    expect(find.byType(MoreSheet), findsOneWidget);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/');
    AppToast.hide();
    await _finish(tester, router);
  });
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final width in [320.0, 390.0]) {
      testWidgets(
        'actual menu each destination has RU ZH aliases and correct navigation ${platform.name} $width',
        (tester) async {
          final router = await _pumpMenu(tester, platform, width);
          for (final entry in _destinations.entries) {
            for (final query in entry.value.skip(1)) {
              router.go('/');
              await tester.pumpAndSettle();
              await tester.tap(find.text('Open menu'));
              await tester.pumpAndSettle();
              final search = find.descendant(
                of: find.byKey(const ValueKey('more-menu-search')),
                matching: find.byType(TextField),
              );
              await tester.enterText(search, query);
              await tester.pumpAndSettle();
              final item = find.text(entry.value.first);
              expect(item, findsOneWidget, reason: '$query => ${entry.key}');
              await tester.ensureVisible(item);
              await tester.tap(item);
              if (entry.key == '/shop') {
                await tester.pump();
                expect(
                  find.byKey(const ValueKey('shop.mode.transition')),
                  findsOneWidget,
                );
              }
              await tester.pumpAndSettle();
              expect(
                router.routerDelegate.currentConfiguration.last.matchedLocation,
                entry.key,
              );
              expect(find.text('Destination ${entry.key}'), findsOneWidget);
            }
          }
          expect(tester.takeException(), isNull);
          await _finish(tester, router);
        },
      );
    }
    testWidgets(
      'unavailable services stay searchable without navigation and IME preserves search ${platform.name}',
      (tester) async {
        final router = await _pumpMenu(
          tester,
          platform,
          320,
          services: false,
          signedIn: false,
        );
        await tester.tap(find.text('Open menu'));
        await tester.pumpAndSettle();
        final search = find.descendant(
          of: find.byKey(const ValueKey('more-menu-search')),
          matching: find.byType(TextField),
        );
        await tester.enterText(search, '商城订单');
        await tester.pumpAndSettle();
        expect(find.text('Магазин'), findsNothing);
        for (final (query, title, toast) in [
          ('alipay', 'Самовыкуп', 'Самовыкуп временно недоступен'),
          (
            'комиссию',
            'Партнёрская программа',
            'Партнёрская программа временно недоступна',
          ),
          if (!kIsWeb) ('屏幕翻译', 'Переводчик', 'Переводчик временно недоступен'),

          (
            '邀请好友',
            'Реферальная программа',
            'Реферальная программа временно недоступна',
          ),
        ]) {
          await tester.enterText(search, query);
          await tester.pumpAndSettle();
          final item = find.text(title);
          expect(item, findsOneWidget);
          await tester.ensureVisible(item);
          await tester.tap(item);
          await tester.pumpAndSettle();
          expect(find.text(toast), findsOneWidget);
          expect(find.byType(MoreSheet), findsOneWidget);
          expect(router.routerDelegate.currentConfiguration.uri.path, '/');
          AppToast.hide();
          await tester.pump();
        }
        for (final query in [
          if (kIsWeb) '屏幕翻译',
          '汽配',
          'Диагностика сети',
          'Сообщить о проблеме',
          '网络诊断',
          '反馈问题',
        ]) {
          await tester.enterText(search, query);
          await tester.pumpAndSettle();
          for (final title in [
            'Самовыкуп',
            'Гараж',
            'Партнёрская программа',
            'Переводчик',
          ]) {
            expect(find.text(title), findsNothing);
          }
        }
        await tester.enterText(search, 'расчет');
        await tester.pumpAndSettle();
        tester.view.viewInsets = const FakeViewPadding(bottom: 280);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final editor = find.descendant(
          of: search,
          matching: find.byType(EditableText),
        );
        expectFocusedCaretAboveIme(tester, editor, keyboardTop: 360);
        expect(
          find.ancestor(
            of: search,
            matching: find.byType(AppOutlinedInputFrame),
          ),
          findsOneWidget,
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pump();
        expect(tester.widget<EditableText>(editor).focusNode.hasFocus, isFalse);
        expect(tester.widget<TextField>(search).controller!.text, 'расчет');
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Очистить поиск'));
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(search).controller!.text, isEmpty);
        expect(find.text('Калькулятор доставки'), findsOneWidget);
        expect(find.text('Профиль'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await _finish(tester, router);
      },
    );
  }
}
