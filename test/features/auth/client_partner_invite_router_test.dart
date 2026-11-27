import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/router.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/startup_screen.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/client_partner_invite_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/auth_pixso.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/client_partner_invite_screen.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/partner_registration_codes.dart';

import '../../helpers/pixso_render.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadPixsoFonts);
  const token =
      '123e4567-e89b-12d3-a456-426614174000.1.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA';
  const secondToken =
      '223e4567-e89b-12d3-a456-426614174000.1.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB';

  for (final (failure, loggedIn, title, frame) in [
    (null, false, 'Проверяем приглашение', '16:29014'),
    (null, false, 'Приглашение подтверждено', '16:28960'),
    (null, true, 'Вы уже вошли', '16:29080'),
    (404, false, 'Приглашение недействительно', '16:29056'),
    (410, false, 'Срок приглашения истёк', '16:29032'),
    (500, false, 'Не удалось проверить приглашение', '16:29104'),
  ]) {
    testWidgets('Pixso invite $frame', (tester) async {
      tester.view.physicalSize = const Size(440, 956);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final boundary = GlobalKey();
      final response = frame == '16:29014' ? Completer<void>() : null;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(
              _InviteApiClient(
                failureStatus: failure,
                colorPrimary: '#FF6B35',
                responseGate: response?.future,
                referenceLabels: true,
              ),
            ),
            authProvider.overrideWith(
              loggedIn ? _LoggedInAuthNotifier.new : _LoggedOutAuthNotifier.new,
            ),
          ],
          child: RepaintBoundary(
            key: boundary,
            child: const MaterialApp(
              locale: Locale('ru'),
              supportedLocales: [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              debugShowCheckedModeBanner: false,
              home: ClientPartnerInviteScreen(token: token),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      if (failure == 404 || failure == 410) {
        expect(find.text('Повторить'), findsNothing);
        expect(find.text('Перейти ко входу'), findsOneWidget);
      }
      if (loggedIn) {
        expect(find.text('Вернуться в кабинет'), findsOneWidget);
        expect(find.text('Зарегистрироваться'), findsNothing);
      }
      await savePixsoRender(
        tester,
        boundary,
        frame,
        environmentKey: 'PIXSO01_RENDER_DIR',
      );
      if (response != null) {
        response.complete();
        await tester.pumpAndSettle();
        expect(find.text('Приглашение подтверждено'), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('партнёрская регистрация показывает данные только для чтения', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final boundary = GlobalKey();
    var submits = 0;

    Future<void> pump(ClientPartnerInviteState invite) => tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          home: PartnerRegistrationCodes(
            invite: invite,
            submitting: false,
            onBack: () {},
            onSubmit: () => submits++,
            onRetry: () {},
          ),
        ),
      ),
    );

    const invite = ClientPartnerInviteState(
      phase: ClientPartnerInvitePhase.valid,
      token: token,
      registrationIdempotencyKey: 'test-registration-key',
      agentName: 'Доставка из Китая',
      prefix: 'DEMO',
    );
    await pump(invite);
    expect(find.text('Доставка из Китая'), findsOneWidget);
    expect(find.text('DEMO'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await savePixsoRender(
      tester,
      boundary,
      '10:130969',
      environmentKey: 'PIXSO21_RENDER_DIR',
    );
    await tester.tap(find.text('Зарегистрироваться'));
    expect(submits, 1);

    await pump(
      invite.copyWith(
        phase: ClientPartnerInvitePhase.error,
        failure: ClientPartnerInviteFailure.expired,
      ),
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Зарегистрироваться'),
    );
    expect(button.onPressed, isNull);
    expect(find.text('Срок приглашения истёк'), findsOneWidget);
  });

  test('web startup retains the hash route and query parameters', () {
    expect(
      webBootLocation(Uri.parse('https://local.test/#/profile?panel=contacts')),
      '/profile?panel=contacts',
    );
    expect(
      webBootLocation(Uri.parse('https://local.test/#//elsewhere.test')),
      isNull,
    );
    expect(webBootLocation(Uri.parse('https://local.test/')), isNull);
  });

  for (final retry in [false, true]) {
    testWidgets('cold-start invite survives startup (retry: $retry)', (
      tester,
    ) async {
      final initialRoute = '/client-partner/invite/$token';
      tester.platformDispatcher.defaultRouteNameTestValue = initialRoute;
      final startupNavigation = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        (call) async {
          startupNavigation.add(call.method);
          // Flutter web consumes defaultRouteName as soon as a Navigator
          // sends a navigation message, before the real router is created.
          tester.platformDispatcher.defaultRouteNameTestValue = '/';
          return null;
        },
      );
      addTearDown(() {
        tester.platformDispatcher.clearDefaultRouteNameTestValue();
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.navigation,
          null,
        );
      });

      await tester.pumpWidget(const StartupScreen());
      if (retry) {
        await tester.pumpWidget(StartupScreen(onRetry: () {}));
        await tester.pumpWidget(const StartupScreen());
      }
      expect(startupNavigation, isEmpty);
      expect(tester.platformDispatcher.defaultRouteName, initialRoute);

      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(_InviteApiClient()),
          authProvider.overrideWith(_LoggedOutAuthNotifier.new),
        ],
      );
      final router = container.read(routerProvider);
      addTearDown(() {
        router.dispose();
        container.dispose();
      });
      // No router.go(): boot must recover the original platform URL itself.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      for (var attempt = 0; attempt < 30; attempt += 1) {
        await tester.pump(const Duration(milliseconds: 30));
        if (container.read(clientPartnerInviteProvider).isValidated) break;
      }
      expect(router.routeInformationProvider.value.uri.path, initialRoute);
      expect(container.read(clientPartnerInviteProvider).isValidated, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
    });
  }

  testWidgets('публичная партнёрская ссылка ведёт в защищённую регистрацию', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = _InviteApiClient();
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_LoggedOutAuthNotifier.new),
      ],
    );
    final router = container.read(routerProvider);
    router.go('/client-partner/invite/$token');
    addTearDown(() {
      router.dispose();
      container.dispose();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    for (var attempt = 0; attempt < 30; attempt += 1) {
      if (container.read(clientPartnerInviteProvider).isValidated) break;
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pump(const Duration(milliseconds: 350));
    final inviteState = container.read(clientPartnerInviteProvider);
    expect(
      inviteState.isValidated,
      isTrue,
      reason: '${inviteState.phase}: ${inviteState.failure}',
    );

    expect(
      router.routeInformationProvider.value.uri.path,
      contains('/client-partner/invite/'),
    );
    expect(find.text('Приглашение подтверждено'), findsOneWidget);
    expect(find.text('Партнёр Иван'), findsOneWidget);
    expect(find.text('agent-a.test'), findsOneWidget);
    final brandedButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Зарегистрироваться'),
    );
    expect(
      brandedButton.style?.backgroundColor?.resolve({}),
      AuthPalette.primary,
    );

    final registerButton = find.text('Зарегистрироваться');
    await tester.ensureVisible(registerButton);
    await tester.pump();
    await tester.tap(registerButton);
    await tester.pump(const Duration(milliseconds: 50));
    expect(router.routeInformationProvider.value.uri.path, '/register');
    expect(
      container.read(clientPartnerInviteProvider).hasPendingInvite,
      isTrue,
    );
    final key = container
        .read(clientPartnerInviteProvider)
        .registrationIdempotencyKey;

    router.go('/client-partner/invite/$token');
    for (var attempt = 0; attempt < 30; attempt += 1) {
      await tester.pump(const Duration(milliseconds: 30));
      if (api.requestedPaths.length == 2 &&
          container.read(clientPartnerInviteProvider).isValidated) {
        break;
      }
    }
    expect(api.requestedPaths, hasLength(2));
    expect(
      container.read(clientPartnerInviteProvider).registrationIdempotencyKey,
      key,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('ZH retry работает на 320 px, неверные цвета дают fallback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final api = _InviteApiClient(
      failFirst: true,
      colorPrimary: 'javascript:alert(1)',
      colorSecondary: '#12',
    );
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_LoggedOutAuthNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          locale: Locale('zh'),
          supportedLocales: [Locale('ru'), Locale('zh')],
          localizationsDelegates: [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: ClientPartnerInviteScreen(token: token),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('合作伙伴邀请'), findsOneWidget);
    expect(find.text('无法验证合作伙伴邀请链接'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('重试'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('邀请已验证'), findsOneWidget);
    expect(find.text('注册'), findsOneWidget);
    final fallbackButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '注册'),
    );
    expect(
      fallbackButton.style?.backgroundColor?.resolve({}),
      AuthPalette.primary,
    );
    expect(api.requestedPaths, hasLength(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('открытие ссылки B поверх A заменяет партнёра и токен', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final api = _InviteApiClient(secondToken: secondToken);
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_LoggedOutAuthNotifier.new),
      ],
    );
    final router = container.read(routerProvider);
    router.go('/client-partner/invite/$token');
    addTearDown(() {
      router.dispose();
      container.dispose();
    });

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await _pumpUntil(
      tester,
      () => container.read(clientPartnerInviteProvider).isValidated,
    );
    expect(
      container.read(clientPartnerInviteProvider).partnerName,
      'Партнёр Иван',
    );

    router.go('/client-partner/invite/$secondToken');
    await _pumpUntil(
      tester,
      () =>
          container.read(clientPartnerInviteProvider).token == secondToken &&
          container.read(clientPartnerInviteProvider).isValidated,
    );

    final state = container.read(clientPartnerInviteProvider);
    expect(state.token, secondToken);
    expect(state.partnerName, 'Партнёр Борис');
    expect(state.prefix, 'PB');
    await tester.pump();
    expect(find.text('Партнёр Борис'), findsOneWidget);
  });
}

Future<void> _pumpUntil(WidgetTester tester, bool Function() predicate) async {
  for (var attempt = 0; attempt < 50; attempt += 1) {
    if (predicate()) return;
    await tester.pump(const Duration(milliseconds: 20));
  }
  fail('Condition was not met in time');
}

class _LoggedOutAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isLoggedIn: false, isLoading: false);
}

class _LoggedInAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isLoggedIn: true, isLoading: false);
}

class _InviteApiClient extends ApiClient {
  _InviteApiClient({
    this.failFirst = false,
    this.failureStatus,
    this.colorPrimary = '#123456',
    this.colorSecondary = '#ABCDEF',
    this.secondToken,
    this.responseGate,
    this.referenceLabels = false,
  });

  final bool failFirst;
  final int? failureStatus;
  final String colorPrimary;
  final String colorSecondary;
  final String? secondToken;
  final Future<void>? responseGate;
  final bool referenceLabels;
  final requestedPaths = <String>[];
  var _attempt = 0;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    requestedPaths.add(path);
    _attempt += 1;
    await responseGate;
    if (failureStatus case final status?) {
      final options = RequestOptions(path: path);
      throw DioException.badResponse(
        statusCode: status,
        requestOptions: options,
        response: Response<void>(requestOptions: options, statusCode: status),
      );
    }
    if (failFirst && _attempt == 1) {
      throw DioException(requestOptions: RequestOptions(path: path));
    }
    final isSecond = secondToken != null && path.contains(secondToken!);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'data': {
                  'partnerName': referenceLabels
                      ? 'Демо-партнёр'
                      : (isSecond ? 'Партнёр Борис' : 'Партнёр Иван'),
                  'agentName': referenceLabels
                      ? 'Доставка из Китая'
                      : (isSecond ? 'Agent B' : 'Agent A'),
                  'agentDomain': 'agent-a.test',
                  'colorPrimary': colorPrimary,
                  'colorSecondary': colorSecondary,
                  'prefix': referenceLabels ? 'DEMO' : (isSecond ? 'PB' : 'PA'),
                  'shortCode': 'ABCDEFGH',
                },
              }
              as T,
    );
  }
}
