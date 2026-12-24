import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:twoalogisticcabineuser/src/features/screen_translation/presentation/screen_translation_section.dart';
import 'package:flutter/material.dart';
import '../../helpers/pixso_render.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/desktop_side_nav.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/update_service.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/garage/application/garage_providers.dart';
import 'package:twoalogisticcabineuser/src/features/more/domain/menu_search.dart';
import 'package:twoalogisticcabineuser/src/features/more/presentation/more_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/data/client_partner_program_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';

class _MenuAuth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 41,
    userDomain: 'synthetic.test',
  );

  void switchClient(int id) => state = state.copyWith(clientId: id);
}

class _MenuApi implements ApiClient {
  int tokenReads = 0;
  int translationAccessReads = 0;
  Future<bool>? pendingTranslationAccess;
  String? translationDeniedReason;
  @override
  String get activeBaseUrl => 'https://synthetic.test/api';
  @override
  Future<String?> getToken() async {
    tokenReads++;
    return 'synthetic-token';
  }

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/screen-translate/session') {
      throw StateError('Unexpected network request: $path');
    }
    translationAccessReads++;
    final pending = pendingTranslationAccess;
    final allowed = pending == null ? true : await pending;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'available': allowed,
                if (!allowed && translationDeniedReason != null)
                  'reason': translationDeniedReason,
              }
              as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('No network expected');
}

class _MenuCodes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: [], activeCode: null);
}

class _MenuNotifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => const [];
}

void main() {
  testWidgets('help entries open their destinations directly from More', (
    tester,
  ) async {
    if (!kIsWeb) await tester.runAsync(loadPixsoFonts);
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) =>
                    const MoreSheet(screenTranslationEnabled: false),
              ),
              child: const Text('Open menu'),
            ),
          ),
        ),
        GoRoute(
          path: '/training',
          builder: (context, state) => Scaffold(
            body: Text(state.uri.queryParameters['lesson'] ?? 'Catalog'),
          ),
        ),
        for (final path in ['/rules', '/news'])
          GoRoute(
            path: path,
            builder: (context, state) => Scaffold(body: Text(path)),
          ),
        GoRoute(
          path: '/calculator',
          builder: (context, state) =>
              const Scaffold(body: Text('Calculator opened')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(_MenuApi()),
          authProvider.overrideWith(_MenuAuth.new),
          activeClientCodeProvider.overrideWithValue(null),
          clientProfileProvider.overrideWithValue(const AsyncData(null)),
          selfBuyoutAvailabilityProvider.overrideWithValue(
            const AsyncLoading(),
          ),
          garageAvailabilityProvider.overrideWithValue(const AsyncLoading()),
          clientPartnerProgramProvider.overrideWithValue(const AsyncData(null)),
        ],
        child: MaterialApp.router(
          theme: ThemeData(fontFamily: 'Gilroy'),
          routerConfig: router,
        ),
      ),
    );
    await tester.tap(find.text('Open menu'));
    await tester.pumpAndSettle();
    expect(find.text('Магазин'), findsNothing);
    for (final title in [
      'Профиль',
      'Реферальная программа',
      'Партнёрская программа',
      'Выкуп по бланку',
      'Самовыкуп',
      if (!kIsWeb) 'Переводчик',
      'Совместные покупки',
      'Товары без кода',
      'Тарифы',
      'Калькулятор доставки',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(find.text('Диагностика сети'), findsNothing);
    expect(find.text('Сообщить о проблеме'), findsNothing);
    expect(find.text('Справка и сервисы'), findsNothing);
    if (kIsWeb) {
      expect(find.text('Переводчик'), findsNothing);
      expect(find.text('Проверить обновления'), findsNothing);
      final search = find.byKey(const ValueKey('more-menu-search'));
      await tester.enterText(search, 'переводчик');
      await tester.pumpAndSettle();
      expect(find.text('Переводчик'), findsNothing);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
    }
    for (final (title, destination) in [
      ('Обучение', 'Catalog'),
      ('Где взять адрес склада', 'warehouse'),
      ('Как добавить трек', 'tracks'),
      ('Как создать сборку', 'assembly'),
      ('Правила', '/rules'),
      ('Новости', '/news'),
    ]) {
      final entry = find.text(title);
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text(destination), findsOneWidget);
      expect(find.byType(MoreSheet), findsNothing);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open menu'));
      await tester.pumpAndSettle();
    }

    await tester.enterText(
      find.byKey(const ValueKey('more-menu-search')),
      'расчет',
    );
    await tester.pumpAndSettle();
    expect(find.text('Калькулятор доставки'), findsOneWidget);
    expect(find.text('Профиль'), findsNothing);
    expect(find.text('Поддержка'), findsNothing);
    await tester.ensureVisible(find.text('Калькулятор доставки'));
    await tester.tap(find.text('Калькулятор доставки'));
    await tester.pumpAndSettle();
    expect(find.text('Calculator opened'), findsOneWidget);
    expect(
      router.routerDelegate.currentConfiguration.last.matchedLocation,
      '/calculator',
    );
  });

  testWidgets('desktop presents all customer menu actions directly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 900);
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(
            body: Row(
              children: [
                SizedBox(width: 220, child: DesktopSideNav()),
                Expanded(child: SizedBox()),
              ],
            ),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(_MenuApi()),
          authProvider.overrideWith(_MenuAuth.new),
          clientCodesControllerProvider.overrideWith(_MenuCodes.new),
          shopAvailabilityProvider.overrideWithValue(const AsyncLoading()),
          notificationsControllerProvider.overrideWith(_MenuNotifications.new),
          activeClientCodeProvider.overrideWithValue(null),
          selfBuyoutAvailabilityProvider.overrideWithValue(
            const AsyncLoading(),
          ),
          garageAvailabilityProvider.overrideWithValue(const AsyncLoading()),
          clientPartnerProgramProvider.overrideWithValue(const AsyncData(null)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Магазин'), findsNothing);
    for (final title in [
      'Диагностика',
      'Диагностика сети',
      'Проблема',
      'Сообщить о проблеме',
    ]) {
      expect(find.text(title), findsNothing);
    }
    expect(
      find.byWidgetPredicate(
        (widget) => widget is TrainingTarget && widget.id == 'menu.report',
      ),
      findsNothing,
    );
    expect(find.text('Поддержка'), findsOneWidget);
    expect(find.text('Справка и сервисы'), findsNothing);
    for (final entry in MenuSearchEntry.values) {
      if (entry == MenuSearchEntry.sentry) continue;
      final hidden = switch (entry) {
        MenuSearchEntry.marketplace => true,
        MenuSearchEntry.translator => kIsWeb,
        MenuSearchEntry.updates =>
          kIsWeb || UpdateService.isRustoreDistribution,
        _ => false,
      };
      expect(
        find.byTooltip(entry.ru),
        hidden ? findsNothing : findsOneWidget,
        reason: entry.name,
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    router.dispose();
  });

  group('shouldShowManualUpdateMenu', () {
    test('shows update check for direct Android builds', () {
      expect(
        shouldShowManualUpdateMenu(
          isAndroid: true,
          isRustoreDistribution: false,
        ),
        isTrue,
      );
    });

    test('hides update check for RuStore Android builds', () {
      expect(
        shouldShowManualUpdateMenu(
          isAndroid: true,
          isRustoreDistribution: true,
        ),
        isFalse,
      );
    });

    test('hides update check outside Android', () {
      expect(
        shouldShowManualUpdateMenu(
          isAndroid: false,
          isRustoreDistribution: false,
        ),
        isFalse,
      );
    });
  });

  testWidgets(
    'iOS translator checks platform and server access before native launch',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const channel = MethodChannel('com.twoalogistic.user/screen_translation');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      var iosVersion = '26.9';
      final api = _MenuApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            screenTranslationIOSVersionProvider.overrideWith(
              (ref) async => iosVersion,
            ),
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_MenuAuth.new),
            activeClientCodeProvider.overrideWithValue(null),
            clientProfileProvider.overrideWithValue(const AsyncData(null)),
            selfBuyoutAvailabilityProvider.overrideWithValue(
              const AsyncData(
                SelfBuyoutAvailability(
                  available: true,
                  firstExchangeActive: false,
                  showFirstExchangeOnboarding: false,
                  requiresAlipayExperienceAnswer: false,
                ),
              ),
            ),
            garageAvailabilityProvider.overrideWithValue(const AsyncLoading()),
            clientPartnerProgramProvider.overrideWithValue(
              const AsyncData(null),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: MoreSheet(screenTranslationEnabled: true)),
          ),
        ),
      );
      await tester.pump();
      final entry = find.text('Переводчик');
      expect(entry, findsOneWidget);
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pumpAndSettle();
      expect(find.text('Переводчик временно недоступен'), findsOneWidget);
      expect(find.byType(MoreSheet), findsOneWidget);
      expect(api.translationAccessReads, 0);
      expect(api.tokenReads, 0);
      expect(calls, isEmpty);
      AppToast.hide();
      iosVersion = '27.0';
      ProviderScope.containerOf(
        tester.element(find.byType(MoreSheet)),
      ).invalidate(screenTranslationIOSVersionProvider);
      await tester.pump();
      await tester.pump();
      final selfBuyout = tester.getCenter(find.text('Самовыкуп'));
      final translator = tester.getCenter(find.text('Переводчик'));
      expect(translator.dy, greaterThan(selfBuyout.dy));
      expect(api.tokenReads, 0);
      expect(calls, isEmpty);

      final search = find.byKey(const ValueKey('more-menu-search'));
      await tester.enterText(search, 'переводчик');
      await tester.pumpAndSettle();
      final entitlement = Completer<bool>();
      api.pendingTranslationAccess = entitlement.future;
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.tap(entry);
      await tester.pump();
      expect(api.translationAccessReads, 1);
      expect(api.tokenReads, 0);
      expect(calls, isEmpty);
      entitlement.complete(false);
      await tester.pumpAndSettle();
      expect(find.text('Переводчик временно недоступен'), findsOneWidget);
      expect(find.byType(MoreSheet), findsOneWidget);
      expect(api.tokenReads, 0);
      expect(calls, isEmpty);
      AppToast.hide();
      await tester.enterText(search, '');
      await tester.pumpAndSettle();

      final oldSessionEntitlement = Completer<bool>();
      api.pendingTranslationAccess = oldSessionEntitlement.future;
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await tester.pump();
      final auth =
          ProviderScope.containerOf(
                tester.element(find.byType(MoreSheet)),
              ).read(authProvider.notifier)
              as _MenuAuth;
      auth.switchClient(42);
      oldSessionEntitlement.complete(true);
      await tester.pumpAndSettle();
      expect(api.translationAccessReads, 2);
      expect(api.tokenReads, 0);
      expect(calls, isEmpty);

      api.pendingTranslationAccess = null;

      await tester.ensureVisible(find.text('Переводчик'));
      await tester.tap(find.text('Переводчик'));
      await tester.pump();
      expect(find.byType(MoreSheet), findsOneWidget);
      expect(api.translationAccessReads, 3);
      expect(api.tokenReads, 1);
      expect(calls.map((call) => call.method), ['present']);
      expect(calls.single.arguments, {
        'endpoint': 'https://synthetic.test/api/screen-translate/v1',
        'accessToken': 'synthetic-token',
        'appearance': {
          'primary': Theme.of(
            tester.element(find.byType(MoreSheet)),
          ).colorScheme.primary.toARGB32(),
          'dark': false,
          'language': 'en',
          'palette': {
            'background': 0xFFF1EFE9,
            'surface': 0xFFFFFDFA,
            'inset': 0xFFF5F2EB,
            'border': 0xFFCEC9BB,
            'ink': 0xFF292822,
            'muted': 0xFF555348,
            'onPrimary': 0xFFFFFFFF,
          },
        },
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(calls.map((call) => call.method), ['present', 'stop']);
      await tester.pump(const Duration(seconds: 10));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    skip: kIsWeb,
  );

  for (final (language, title, message) in [
    (
      'ru',
      'Переводчик',
      'Пробный доступ закончился. Переводчик снова станет доступен после поступления товара на наш склад.',
    ),
    ('zh', '翻译器', '试用期已结束。您的货物入库后，翻译器将重新开放。'),
  ]) {
    testWidgets(
      'translator explains warehouse activity requirement in $language',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(430, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final api = _MenuApi()
          ..pendingTranslationAccess = Future.value(false)
          ..translationDeniedReason = 'warehouse_activity_required';
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              screenTranslationIOSVersionProvider.overrideWith(
                (ref) async => '27.0',
              ),
              apiClientProvider.overrideWithValue(api),
              authProvider.overrideWith(_MenuAuth.new),
              activeClientCodeProvider.overrideWithValue(null),
              clientProfileProvider.overrideWithValue(const AsyncData(null)),
              shopAvailabilityProvider.overrideWithValue(const AsyncLoading()),
              selfBuyoutAvailabilityProvider.overrideWithValue(
                const AsyncLoading(),
              ),
              garageAvailabilityProvider.overrideWithValue(
                const AsyncLoading(),
              ),
              clientPartnerProgramProvider.overrideWithValue(
                const AsyncData(null),
              ),
            ],
            child: MaterialApp(
              locale: Locale(language),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: const Scaffold(
                body: MoreSheet(screenTranslationEnabled: true),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final translator = find.text(title);
        await tester.ensureVisible(translator);
        await tester.tap(translator);
        await tester.pumpAndSettle();

        expect(find.text(message), findsOneWidget);
        expect(find.byType(MoreSheet), findsOneWidget);
        expect(api.translationAccessReads, 1);
        expect(api.tokenReads, 0);
        AppToast.hide();
        await tester.pump(const Duration(seconds: 10));
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
      skip: kIsWeb,
    );
  }

  testWidgets(
    'unsupported Android translator shows a toast without auth API or session access',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const channel = MethodChannel('com.twoalogistic.user/screen_translation');
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        calls.add(call);
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWith(
              (ref) =>
                  throw StateError('Disabled translator must not read API'),
            ),
            showCargoShopProvider.overrideWithValue(false),
            authProvider.overrideWith(
              () => throw StateError('Disabled translator must not read auth'),
            ),
            activeClientCodeProvider.overrideWithValue(null),
            clientProfileProvider.overrideWithValue(const AsyncData(null)),
            selfBuyoutAvailabilityProvider.overrideWithValue(
              const AsyncLoading(),
            ),
            garageAvailabilityProvider.overrideWithValue(const AsyncLoading()),
            clientPartnerProgramProvider.overrideWithValue(
              const AsyncData(null),
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(body: MoreSheet(screenTranslationEnabled: true)),
          ),
        ),
      );
      await tester.pump();
      final translator = find.text('Переводчик');
      expect(translator, findsOneWidget);
      await tester.ensureVisible(translator);
      await tester.tap(translator);
      await tester.pumpAndSettle();
      expect(find.text('Переводчик временно недоступен'), findsOneWidget);
      expect(find.byType(MoreSheet), findsOneWidget);
      expect(find.text('Калькулятор доставки'), findsOneWidget);
      expect(calls, isEmpty);
      AppToast.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(calls, isEmpty);
      await tester.pump(const Duration(seconds: 10));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
    skip: kIsWeb,
  );

  testWidgets('shows the calculator entry in More', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          shopAvailabilityProvider.overrideWithValue(const AsyncLoading()),
          activeClientCodeProvider.overrideWithValue(null),
          clientProfileProvider.overrideWithValue(const AsyncData(null)),
          selfBuyoutAvailabilityProvider.overrideWithValue(
            const AsyncLoading(),
          ),
          garageAvailabilityProvider.overrideWithValue(const AsyncLoading()),
          clientPartnerProgramProvider.overrideWithValue(const AsyncData(null)),
        ],
        child: const MaterialApp(home: Scaffold(body: MoreSheet())),
      ),
    );

    expect(find.text('Калькулятор доставки'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 10));
  });
}
