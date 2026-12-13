import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/agent_domain_resolver.dart';
import 'package:twoalogisticcabineuser/src/core/services/analytics_service.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/client_partner_invite_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/partner_link_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/passkey_auth_service.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/auth_pixso.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/forgot_password_screen.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/login_screen.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/register_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tariffs/data/tariffs_provider.dart';

import '../../helpers/pixso_render.dart';

class _Api implements ApiClient {
  int failedAccountLoads = 0;
  int failedSaves = 0;
  bool invalidReferral = false;
  bool expireCall = false;
  final accountRecords = [
    {'id': 11, 'code': '2A-DEMO-01', 'domain': 'cargo.example'},
    {'id': 12, 'code': 'EAST-DEMO-04', 'domain': 'east.example'},
    {'id': 13, 'code': 'EAST-DEMO-09', 'domain': 'east.example'},
  ];
  final posts = <({String path, Map data})>[];

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    posts.add((path: path, data: data as Map));
    final request = RequestOptions(path: path);
    Never failure(String code, int status) => throw DioException.badResponse(
      statusCode: status,
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: status,
        data: {'code': code},
      ),
    );
    if (path == '/password-reset/phone/accounts' && failedAccountLoads > 0) {
      failedAccountLoads--;
      failure('RECOVERY_UNAVAILABLE', 503);
    }
    if (path == '/password-reset/phone/complete' && failedSaves > 0) {
      failedSaves--;
      throw DioException.connectionError(
        requestOptions: request,
        reason: 'fixture response lost',
      );
    }
    if (path == '/password-reset/phone/verify' && expireCall) {
      failure('RECOVERY_EXPIRED', 410);
    }
    if (path == '/register' &&
        invalidReferral &&
        data['referralCode'] != null) {
      failure('INVALID_REFERRAL_CODE', 400);
    }
    final deadline = DateTime.now()
        .add(const Duration(minutes: 5))
        .toIso8601String();
    final Map<String, dynamic> response = switch (path) {
      '/password-reset/phone/request' => {
        'requestId': 'recovery-proof',
        'callPhone': '78000000000',
        'callPhonePretty': '+7 800 000-00-00',
        'expiresAt': deadline,
      },
      '/password-reset/phone/verify' => {'confirmed': true},
      '/password-reset/phone/accounts' => {'accounts': accountRecords},
      '/password-reset/phone/complete' => {'success': true},
      '/register/phone-verification/request' => {
        'verificationToken': 'pending',
        'callPhone': '78000000000',
        'callPhonePretty': '+7 800 000-00-00',
        'expiresAt': deadline,
      },
      '/register/phone-verification/verify' => {
        'confirmed': true,
        'phoneVerificationToken': 'confirmed',
      },
      '/register' => {
        'token': 'registered',
        'user': <String, dynamic>{'id': 55},
      },
      _ => throw StateError('Unexpected path $path'),
    };
    return Response<T>(
      requestOptions: request,
      statusCode: 200,
      data: response as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends AuthNotifier {
  int completed = 0;
  String? loginScope;

  @override
  AuthState build() => const AuthState(isLoading: false);

  @override
  Future<bool> login({
    required String email,
    required String domain,
    required String password,
    Future<void> Function(Map<String, dynamic> userData)? beforeComplete,
  }) async {
    loginScope = domain;
    return true;
  }

  @override
  Future<bool> loginWithData({
    required String token,
    required Map<String, dynamic> userData,
  }) async {
    expect(token, 'registered');
    completed++;
    state = const AuthState(isLoading: false, isLoggedIn: true);
    return true;
  }
}

class _Partner extends PartnerLinkNotifier {
  @override
  PartnerLinkState build() =>
      const PartnerLinkState(phase: PartnerLinkPhase.idle);
}

class _Invite extends ClientPartnerInviteNotifier {
  @override
  ClientPartnerInviteState build() =>
      const ClientPartnerInviteState(phase: ClientPartnerInvitePhase.idle);
}

class _Biometrics extends PasskeyAuthService {
  _Biometrics(super.apiClient, this.enabled);
  final bool enabled;
  int attempts = 0;

  @override
  Future<bool> isAvailable() async => enabled;

  @override
  Future<PasskeyLoginResult> authenticate({String? login}) async {
    attempts++;
    expect(login, isNull);
    return const PasskeyLoginResult(token: 'registered', userData: {'id': 55});
  }
}

const _tariffs = [
  UserDeliveryTariff(id: 1, name: 'Сборный груз', baseCost: 2.8),
  UserDeliveryTariff(id: 2, name: 'Одежда', baseCost: 2.8),
  UserDeliveryTariff(id: 3, name: 'Обувь', baseCost: 2.9),
  UserDeliveryTariff(
    id: 4,
    name: 'Зарядные станции и батареи',
    baseCost: 0,
    pricingType: 'density',
    densityTiers: [
      UserDensityTier(minDensity: 0, clientPricePerKg: 1.8),
      UserDensityTier(minDensity: 100, clientPricePerM3: 320.2),
    ],
  ),
];

Future<void> _tap(WidgetTester tester, String label) async {
  await tester.pump();
  final target = find.text(label).hitTestable().last;
  await tester.ensureVisible(find.text(label).last);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump();
}

Finder _field(String hint, {int index = 0}) => find
    .byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.hintText == hint,
    )
    .at(index);

Future<void> _mount(
  WidgetTester tester,
  GlobalKey boundary,
  Widget child,
  _Api api, {
  bool dark = false,
  double width = 440,
  String locale = 'ru',
  ThemeData? theme,
  _Auth? auth,
  _Biometrics? biometrics,
  String? agentDomain,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = Size(width, 956);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(() => auth ?? _Auth()),
        partnerLinkProvider.overrideWith(_Partner.new),
        clientPartnerInviteProvider.overrideWith(_Invite.new),
        currentAgentDomainProvider.overrideWithValue(agentDomain),
        passkeyAuthServiceProvider.overrideWithValue(
          biometrics ?? _Biometrics(api, false),
        ),
        publicDefaultTariffsProvider.overrideWith((_) async => _tariffs),
      ],
      child: RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: child,
          theme:
              theme ??
              ThemeData(
                brightness: dark ? Brightness.dark : Brightness.light,
                fontFamily: 'Gilroy',
              ),
          locale: Locale(locale),
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _render(WidgetTester tester, GlobalKey key, String frame) async {
  await savePixsoRender(
    tester,
    key,
    frame,
    environmentKey: 'PIXSO01_RENDER_DIR',
  );
}

Future<void> _assertTicket(
  WidgetTester tester,
  GlobalKey key,
  bool dark,
) async {
  final perforation = tester.getRect(
    find.byKey(const ValueKey('auth-tariff-perforation')),
  );
  final bg = AuthPalette(dark).background.toARGB32();
  final stroke = AuthPalette(dark).border.toARGB32();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bitmap = await boundary.toImage();
    try {
      final data = (await bitmap.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      int pixel(int x, int y) {
        final offset = (y * bitmap.width + x) * 4;
        return (data.getUint8(offset + 3) << 24) |
            (data.getUint8(offset) << 16) |
            (data.getUint8(offset + 1) << 8) |
            data.getUint8(offset + 2);
      }

      final y = perforation.center.dy.floor();
      final x = perforation.left.round();
      expect(pixel(x, y), bg);
      expect(pixel(perforation.right.round() - 1, y), bg);
      expect(pixel(x, y + 10), stroke);
    } finally {
      bitmap.dispose();
    }
  });
}

void main() {
  if (!kIsWeb) setUpAll(loadPixsoFonts);
  setUp(() => AnalyticsService.funnelReporterOverride = (_, _) async {});
  tearDown(() => AnalyticsService.funnelReporterOverride = null);

  for (final platform
      in kIsWeb
          ? [TargetPlatform.macOS]
          : [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets('cabinet domain is locked only on web (${platform.name})', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = platform;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final auth = _Auth();
      const domain = 'partner.example';
      await _mount(
        tester,
        GlobalKey(),
        const LoginScreen(),
        _Api(),
        auth: auth,
        agentDomain: domain,
      );

      final scope = find.byType(TextField).first;
      final field = tester.widget<TextField>(scope);
      expect(field.controller!.text, kIsWeb ? domain : isEmpty);
      expect(field.readOnly, kIsWeb);
      const alternateScope = 'another.example';
      if (!kIsWeb) await tester.enterText(scope, alternateScope);

      await tester.enterText(
        _field('Email или номер телефона'),
        'client@example.com',
      );
      await tester.enterText(_field('Введите пароль'), 'fixture-password');
      await _tap(tester, 'Войти');
      expect(auth.loginScope, kIsWeb ? domain : alternateScope);
      await tester.pump(const Duration(seconds: 1));
      debugDefaultTargetPlatformOverride = null;
    });
  }

  testWidgets('cabinet domain stays editable without a recognized host', (
    tester,
  ) async {
    await _mount(tester, GlobalKey(), const LoginScreen(), _Api());
    final scope = find.byType(TextField).first;
    expect(tester.widget<TextField>(scope).readOnly, isFalse);
    await tester.enterText(scope, '2A-DEMO-01');
    expect(tester.widget<TextField>(scope).controller!.text, '2A-DEMO-01');
    await tester.pump(const Duration(seconds: 1));
  });

  for (final (screen, scope) in [
    (const LoginScreen(invitationDomain: 'invite.example'), 'invite.example'),
    (
      const LoginScreen(
        recoveredScope: '2A-DEMO-01',
        recoveredPhone: '79000000001',
      ),
      '2A-DEMO-01',
    ),
  ]) {
    testWidgets('cabinet domain preserves the auth scope from $scope', (
      tester,
    ) async {
      final auth = _Auth();
      await _mount(
        tester,
        GlobalKey(),
        screen,
        _Api(),
        auth: auth,
        agentDomain: 'partner.example',
      );
      final field = tester.widget<TextField>(find.byType(TextField).first);
      expect(field.controller!.text, scope);
      expect(field.readOnly, kIsWeb || screen.invitationDomain != null);
      if (screen.recoveredPhone == null) {
        await tester.enterText(
          _field('Email или номер телефона'),
          'client@example.com',
        );
      }
      await tester.enterText(_field('Введите пароль'), 'fixture-password');
      await _tap(tester, 'Войти');
      expect(auth.loginScope, scope);
      await tester.pump(const Duration(seconds: 1));
    });
  }

  for (final dark in [false, true]) {
    testWidgets('Bubble login keeps the tariff and form on $dark', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final boundary = GlobalKey();
      final themeForBrightness = dark
          ? AppTheme.darkWithColors
          : AppTheme.lightWithColors;
      await _mount(
        tester,
        boundary,
        const LoginScreen(),
        _Api(),
        theme: themeForBrightness(
          BrandColors.defaultColors,
          style: AppInterfaceStyle.bubble,
        ),
      );
      final field = tester.widget<TextField>(
        _field('cargo.example или DEMO-01'),
      );
      final border = field.decoration!.enabledBorder! as OutlineInputBorder;
      expect(border.borderRadius, BorderRadius.circular(24));
      expect(border.borderSide.color, Color(dark ? 0xff72839b : 0xff818c9d));
      expect(
        field.decoration!.fillColor,
        Color(dark ? 0xff202f47 : 0xfff3f6fc),
      );
      expect(
        find.byKey(const ValueKey('auth-tariff-perforation')),
        findsNothing,
      );
      expect(
        tester.getTopLeft(find.text('Все тарифы')).dy,
        lessThan(tester.getTopLeft(find.text('Возможности приложения')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Возможности приложения')).dy,
        lessThan(tester.getTopLeft(find.text('Вход в личный кабинет')).dy),
      );
      await _render(tester, boundary, dark ? '26:1427174' : '26:1426128');
      await _tap(tester, 'Все тарифы');
      expect(find.text('Зарядные станции и батареи'), findsOneWidget);
      await _render(tester, boundary, dark ? '26:1431330' : '26:1431154');
      await _tap(tester, 'Закрыть');
      expect(find.text('Закрыть'), findsNothing);
      expect(tester.takeException(), isNull);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets(
      'tariffs ticket cuts through both borders and list shows kg only (dark $dark)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final boundary = GlobalKey();
        await _mount(tester, boundary, const LoginScreen(), _Api(), dark: dark);
        await _assertTicket(tester, boundary, dark);
        await _render(tester, boundary, dark ? '16:27490' : '16:26970');
        await _tap(tester, 'Все тарифы');
        expect(find.text('Зарядные станции и батареи'), findsOneWidget);
        expect(find.textContaining('/м³'), findsNothing);
        expect(find.text('По весу'), findsNothing);
        expect(find.text('По плотности'), findsNothing);
        final row = find.byKey(const ValueKey('auth-public-tariff-4'));
        final price = find.descendant(
          of: row,
          matching: find.text('от\u202f1,80\u202f\$/кг'),
        );
        final title = find.descendant(
          of: row,
          matching: find.text('Зарядные станции и батареи'),
        );
        expect(tester.getRect(price).right, tester.getRect(row).right);
        expect(tester.getRect(title).width, closeTo(262, .01));
        await _render(tester, boundary, dark ? '16:34234' : '16:34058');
        await tester.tapAt(const Offset(8, 100));
        await tester.pumpAndSettle();
        expect(find.text('Закрыть'), findsNothing);
        expect(tester.takeException(), isNull);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }

  for (final enabled in [false, true]) {
    testWidgets(
      kIsWeb
          ? 'iOS browser keeps native quick login hidden (available $enabled)'
          : 'iPhone quick login action is visible before enrollment (available $enabled)',
      (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        final api = _Api();
        final auth = _Auth();
        final passkeys = _Biometrics(api, enabled);
        final boundary = GlobalKey();
        await _mount(
          tester,
          boundary,
          const LoginScreen(),
          api,
          auth: auth,
          biometrics: passkeys,
          width: 320,
        );
        const quickLogin = 'Быстрый вход · Face ID / Touch ID';
        if (kIsWeb) {
          expect(find.text(quickLogin), findsNothing);
          expect(find.text('Войти'), findsOneWidget);
          expect(passkeys.attempts, 0);
          return;
        }
        await _tap(tester, quickLogin);
        if (enabled) {
          expect(passkeys.attempts, 1);
          expect(auth.completed, 1);
        } else {
          expect(passkeys.attempts, 0);
          expect(find.text('Быстрый вход недоступен'), findsOneWidget);
          await _tap(tester, 'Войти с паролем');
          expect(find.text('Быстрый вход недоступен'), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 1));
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }

  testWidgets('the login content scrolls through the bottom safe area', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
    final boundary = GlobalKey();
    await _mount(tester, boundary, const LoginScreen(), _Api(), width: 320);
    final list = find.byType(ListView);
    expect(tester.getRect(list).bottom, 956);
    await tester.drag(list, const Offset(0, -350));
    await tester.pumpAndSettle();
    final buttons = [find.text('Создать аккаунт'), find.text('Войти')];
    for (final button in buttons) {
      expect(tester.getRect(button).bottom, lessThan(956 - 34));
      expect(button.hitTestable(), findsOneWidget);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'recovery can retry the account list and retries the same save safely',
    (tester) async {
      final api = _Api()
        ..failedAccountLoads = 1
        ..failedSaves = 1;
      final boundary = GlobalKey();
      await _mount(tester, boundary, const ForgotPasswordScreen(), api);
      await _render(tester, boundary, '16:27858');
      await tester.tap(find.byTooltip('Код страны'));
      await tester.pumpAndSettle();
      expect(find.text('Беларусь'), findsOneWidget);
      await _render(tester, boundary, '16:29889');
      await _tap(tester, 'Россия');
      await tester.enterText(_field('••• •••-••-••'), '9000000001');
      await _render(tester, boundary, '16:27540');
      await _tap(tester, 'Получить номер для звонка');
      await _render(tester, boundary, '16:27583');
      await _tap(tester, 'Я позвонил');
      expect(find.text('Не удалось загрузить аккаунты'), findsOneWidget);
      await _render(tester, boundary, '16:28083');
      await _tap(tester, 'Повторить');
      expect(find.text('2A-DEMO-01'), findsOneWidget);
      await _render(tester, boundary, '16:27636');
      await _tap(tester, 'EAST-DEMO-04');
      await _render(tester, boundary, '16:27702');
      await _tap(tester, 'Продолжить');
      await _render(tester, boundary, '16:27770');
      await tester.enterText(_field('••••••••'), 'new-password');
      await tester.enterText(
        _field('••••••••', index: 1),
        'wrong-confirmation',
      );
      await _tap(tester, 'Обновить пароль');
      expect(find.text('Пароли не совпадают.'), findsOneWidget);
      await _render(tester, boundary, '16:28227');
      await tester.enterText(_field('••••••••', index: 1), 'new-password');
      await _tap(tester, 'Обновить пароль');
      expect(find.text('Пароль пока не обновлён'), findsOneWidget);
      await _render(tester, boundary, '16:30126');
      await _tap(tester, 'Вернуться к паролю');
      await _tap(tester, 'Обновить пароль');
      expect(find.text('Пароль обновлён'), findsOneWidget);
      await _render(tester, boundary, '16:27835');
      final saves = api.posts
          .where((post) => post.path.endsWith('/complete'))
          .toList();
      expect(saves, hasLength(2));
      expect(saves.first.data, saves.last.data);
      expect(saves.first.data['accountId'], 12);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'registration rejects the optional referral and opens the cabinet on request',
    (tester) async {
      final api = _Api()..invalidReferral = true;
      final auth = _Auth();
      final boundary = GlobalKey();
      await _mount(tester, boundary, const RegisterScreen(), api, auth: auth);
      await _render(tester, boundary, '16:28585');
      await tester.enterText(_field('Введите имя и фамилию'), 'Анна Смирнова');
      await tester.enterText(_field('name@example.com'), 'anna@example.com');
      await tester.enterText(_field('••• •••-••-••'), '9000000001');
      await _tap(tester, 'Подтвердить телефон звонком');
      await _render(tester, boundary, '16:28873');
      await _tap(tester, 'Я позвонил');
      await _render(tester, boundary, '16:28385');
      await _tap(tester, 'Продолжить');
      await _render(tester, boundary, '16:28443');
      await tester.enterText(_field('••••••••'), 'fixture-password');
      await tester.enterText(_field('••••••••', index: 1), 'fixture-password');
      await _tap(tester, 'Продолжить');
      await _render(tester, boundary, '16:28492');
      await tester.enterText(_field('Необязательно', index: 1), 'K7M4N2');
      await _tap(tester, 'Создать аккаунт');
      expect(find.textContaining('Проверьте реферальный код.'), findsOneWidget);
      await _render(tester, boundary, '16:28746');
      await tester.enterText(_field('Необязательно', index: 1), '');
      await _tap(tester, 'Создать аккаунт');
      expect(find.text('Аккаунт создан'), findsOneWidget);
      expect(auth.completed, 0);
      await _render(tester, boundary, '16:28829');
      final attempts = api.posts
          .where((post) => post.path == '/register')
          .toList();
      expect(attempts, hasLength(2));
      expect(attempts.first.data['referralCode'], 'K7M4N2');
      expect(attempts.last.data.containsKey('referralCode'), isFalse);
      await _tap(tester, 'Открыть кабинет');
      expect(auth.completed, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
