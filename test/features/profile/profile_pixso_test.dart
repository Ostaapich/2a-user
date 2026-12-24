import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_theme_mode_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_interface_style_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_theme_selector.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/passkey_auth_service.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/loyalty/data/client_loyalty_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/cargo_profile_ui.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_screen.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/verified_phone_change_sheet.dart';

import '../../helpers/keyboard_acceptance.dart';

class _Passkeys implements PasskeyAuthService {
  _Passkeys({required this.available, this.enrolled = false});
  final bool available;
  bool enrolled;
  int enrollAttempts = 0;
  int unlinkAttempts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<PasskeyStatus> getCurrentUserPasskeyStatus() async =>
      PasskeyStatus(enabled: enrolled, count: enrolled ? 1 : 0);

  @override
  Future<void> registerCurrentUserPasskey() async {
    enrollAttempts++;
    enrolled = true;
  }

  @override
  Future<void> unlinkCurrentUserPasskeys() async => unlinkAttempts++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProfileRepository implements ProfileRepository {
  String email = 'anna@example.test';
  int writes = 0;

  ClientProfile get profile => ClientProfile(
    id: 17,
    fullName: 'Анна Смирнова',
    email: email,
    phone: '+79000000001',
    balance: 0,
    isActive: true,
    codes: const [],
    createdAt: DateTime.utc(2026),
  );

  @override
  Future<void> updateProfile({
    DateTime? expectedUpdatedAt,
    String? fullName,
    String? email,
    String? phone,
    ClientTerminal? terminal,
    bool clearTerminal = false,
    int? terminalMarketId,
    bool clearTerminalMarket = false,
  }) async {
    writes++;
    if (email != null) this.email = email;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PhoneApi extends ApiClient {
  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => Response<T>(
    requestOptions: RequestOptions(path: path),
    statusCode: 200,
    data:
        (switch (path) {
              '/register/phone-verification/request' => {
                'verificationToken': 'fixture-token',
                'callPhone': '+79000000012',
                'expiresAt': DateTime.now()
                    .add(const Duration(minutes: 5))
                    .toIso8601String(),
              },
              '/register/phone-verification/verify' => {'expired': true},
              _ => throw StateError('Unexpected phone operation'),
            })
            as T,
  );
}

Future<void> _pumpProfile(
  WidgetTester tester,
  _ProfileRepository repo, {
  required _Passkeys passkeys,
  Brightness brightness = Brightness.light,
  Future<ClientProfile?> Function()? loadProfile,
  ApiClient? api,
  bool applyInterfaceStyle = false,
  ValueNotifier<bool>? visible,
  String? clientCode,
  AppInterfaceStyle initialStyle = AppInterfaceStyle.strict,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(
    brightness == Brightness.dark ? 320 : 440,
    956,
  );
  addTearDown(tester.view.reset);
  addTearDown(AppToast.hide);
  SharedPreferences.setMockInitialValues({
    'app_interface_style': initialStyle.name,
  });
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        if (api != null) apiClientProvider.overrideWithValue(api),
        activeClientCodeProvider.overrideWithValue(clientCode),
        clientLoyaltyProvider.overrideWith((ref) async => null),
        passkeyAuthServiceProvider.overrideWithValue(passkeys),
        profileRepositoryProvider.overrideWithValue(repo),
        clientProfileProvider.overrideWith(
          (ref) async => loadProfile == null ? repo.profile : loadProfile(),
        ),
      ],
      child: Consumer(
        builder: (context, ref, _) {
          if (applyInterfaceStyle) {
            final style = ref.watch(appInterfaceStyleProvider);
            const brand = BrandColors.defaultColors;
            return MaterialApp(
              theme: AppTheme.lightWithColors(brand, style: style),
              darkTheme: AppTheme.darkWithColors(brand, style: style),
              themeMode: ref.watch(appThemeModeProvider),
              home: const Scaffold(body: ProfileScreen()),
            );
          }
          return MaterialApp(
            theme: ThemeData(brightness: brightness, fontFamily: 'Gilroy'),
            home: Scaffold(
              body: visible == null
                  ? const ProfileScreen()
                  : ValueListenableBuilder<bool>(
                      valueListenable: visible,
                      builder: (_, shown, _) => shown
                          ? const ProfileScreen()
                          : const Text('Signed out'),
                    ),
            ),
          );
        },
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'profile settings use raster icons only on native Android',
    (tester) async {
      await _pumpProfile(
        tester,
        _ProfileRepository(),
        passkeys: _Passkeys(available: false),
      );
      final row = find.widgetWithText(CargoProfileRow, 'Уведомления');
      final icons = find.descendant(of: row, matching: find.byType(SvgPicture));
      expect(icons, findsNWidgets(2));
      final android =
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
      for (final svg in tester.widgetList<SvgPicture>(icons)) {
        expect(svg.renderingStrategy.name, android ? 'raster' : 'picture');
      }
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  for (final action in ['Изменить', 'Безопасность']) {
    testWidgets('logout closes the $action sheet with its owner', (
      tester,
    ) async {
      final visible = ValueNotifier(true);
      addTearDown(visible.dispose);
      await _pumpProfile(
        tester,
        _ProfileRepository(),
        passkeys: _Passkeys(available: false),
        visible: visible,
      );
      await tester.ensureVisible(find.text(action));
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(find.byType(CargoProfileSheet), findsOneWidget);
      visible.value = false;
      await tester.pumpAndSettle();
      expect(find.byType(CargoProfileSheet), findsNothing);
      expect(find.text('Signed out'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  setUpAll(loadKeyboardAcceptanceFonts);

  testWidgets(
    'profile changes day, night and automatic mode and restores the choice',
    (tester) async {
      await _pumpProfile(
        tester,
        _ProfileRepository(),
        passkeys: _Passkeys(available: false),
      );
      final selector = find.byType(ProfileThemeSelector);
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      final scope = ProviderScope.containerOf(tester.element(selector));
      expect(scope.read(appThemeModeProvider), ThemeMode.system);
      for (final (name, mode) in [
        ('Ночь', ThemeMode.dark),
        ('День', ThemeMode.light),
        ('Авто', ThemeMode.system),
        ('Ночь', ThemeMode.dark),
      ]) {
        await tester.tap(
          find.descendant(of: selector, matching: find.text(name)),
        );
        await tester.pumpAndSettle();
        expect(scope.read(appThemeModeProvider), mode);
        expect(
          tester
              .widget<SegmentedButton<ThemeMode>>(
                find.byType(SegmentedButton<ThemeMode>),
              )
              .selected,
          {mode},
        );
      }

      final settings = await SharedPreferences.getInstance();
      final fresh = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(settings)],
      );
      addTearDown(fresh.dispose);
      expect(fresh.read(appThemeModeProvider), ThemeMode.dark);
    },
  );

  testWidgets('interface style persists independently of day and night', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      _ProfileRepository(),
      passkeys: _Passkeys(available: false),
      applyInterfaceStyle: true,
      clientCode: '2A-DEMO',
    );
    await tester.pumpAndSettle();
    final settings = find.byType(ProfileThemeSelector);
    await tester.ensureVisible(settings);
    await tester.pumpAndSettle();
    final scope = ProviderScope.containerOf(tester.element(settings));
    expect(scope.read(appInterfaceStyleProvider), AppInterfaceStyle.strict);
    expect(find.text('2A-DEMO'), findsNothing);
    await tester.tap(find.text('Ночь'));
    await tester.pumpAndSettle();

    final bubble = find.text('Бабл');
    await tester.ensureVisible(bubble);
    await tester.pumpAndSettle();
    await tester.tap(bubble);
    await tester.pumpAndSettle();
    expect(scope.read(appInterfaceStyleProvider), AppInterfaceStyle.bubble);
    expect(scope.read(appThemeModeProvider), ThemeMode.dark);
    expect(
      AppInterfaceStyle.of(tester.element(bubble)),
      AppInterfaceStyle.bubble,
    );
    expect(Theme.of(tester.element(bubble)).brightness, Brightness.dark);
    expect(find.text('2A-DEMO'), findsOneWidget);
    expect(find.text('Код клиента'), findsOneWidget);

    final preferences = await SharedPreferences.getInstance();
    final fresh = ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );
    addTearDown(fresh.dispose);
    expect(fresh.read(appInterfaceStyleProvider), AppInterfaceStyle.bubble);
    expect(fresh.read(appThemeModeProvider), ThemeMode.dark);

    await tester.tap(find.text('День'));
    await tester.pumpAndSettle();
    expect(
      AppInterfaceStyle.of(tester.element(bubble)),
      AppInterfaceStyle.bubble,
    );
    expect(Theme.of(tester.element(bubble)).brightness, Brightness.light);

    await tester.tap(find.text('Строгий'));
    await tester.pumpAndSettle();
    expect(scope.read(appInterfaceStyleProvider), AppInterfaceStyle.strict);
    expect(scope.read(appThemeModeProvider), ThemeMode.light);
    expect(
      AppInterfaceStyle.of(tester.element(bubble)),
      AppInterfaceStyle.strict,
    );
    expect(find.text('2A-DEMO'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bubble profile fits a long active code at 320 with large text', (
    tester,
  ) async {
    const code = '2A-DEMO-SIMULATOR-LONG-CODE';
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pumpProfile(
      tester,
      _ProfileRepository(),
      passkeys: _Passkeys(available: false),
      brightness: Brightness.dark,
      applyInterfaceStyle: true,
      clientCode: code,
      initialStyle: AppInterfaceStyle.bubble,
    );
    await tester.pumpAndSettle();
    final codeText = find.text(code);
    expect(codeText, findsOneWidget);
    expect(
      tester.getRect(codeText).top,
      greaterThan(tester.getRect(find.text('Активен')).bottom),
    );
    expect(tester.getRect(codeText).right, lessThan(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile loading and retry use the redesigned identity card', (
    tester,
  ) async {
    final gate = Completer<ClientProfile?>();
    final repo = _ProfileRepository();
    var requests = 0;
    await _pumpProfile(
      tester,
      repo,
      passkeys: _Passkeys(available: false),
      loadProfile: () async => ++requests == 1 ? gate.future : repo.profile,
    );
    expect(find.byType(CargoProfileSkeleton), findsOneWidget);
    gate.completeError(StateError('synthetic failure'));
    await tester.pumpAndSettle();
    expect(find.text('Не удалось загрузить профиль'), findsOneWidget);
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Код клиента'), findsNothing);
    expect(find.text('Анна Смирнова'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'profile inline email error retains the draft and successful save closes edit',
    (tester) async {
      final repo = _ProfileRepository();
      await _pumpProfile(tester, repo, passkeys: _Passkeys(available: false));
      await tester.tap(find.text('Изменить'));
      await tester.pumpAndSettle();
      final fields = find.descendant(
        of: find.byType(CargoProfileSheet),
        matching: find.byType(TextField),
      );
      final save = find.widgetWithText(FilledButton, 'Сохранить');
      final cancel = find.widgetWithText(OutlinedButton, 'Отмена');
      expect(tester.getSize(cancel), const Size(112, 52));
      expect(tester.getSize(save), const Size(288, 52));
      await tester.enterText(fields.at(1), 'anna.example.test');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.text('Укажите адрес в формате имя@домен.'), findsOneWidget);
      expect(find.text('anna.example.test'), findsOneWidget);
      expect(repo.writes, 0);
      await tester.enterText(fields.at(1), 'updated@example.test');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(find.byType(CargoProfileSheet), findsNothing);
      expect(find.text('updated@example.test'), findsOneWidget);
      expect(find.text('Профиль обновлён'), findsOneWidget);
      expect(repo.writes, 1);
      AppToast.hide();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile sheets dismiss by tap or swipe with the draft guard', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      _ProfileRepository(),
      passkeys: _Passkeys(available: false),
    );
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 70));
    await tester.pumpAndSettle();
    expect(find.byType(CargoProfileSheet), findsNothing);

    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Имя осталось');
    await tester.tapAt(const Offset(10, 70));
    await tester.pumpAndSettle();
    expect(find.text('Отменить изменения?'), findsOneWidget);
    await tester.tap(find.text('Остаться'));
    await tester.pumpAndSettle();
    expect(find.text('Имя осталось'), findsOneWidget);

    await tester.drag(
      find.descendant(
        of: find.byType(CargoProfileSheet),
        matching: find.text('Личные данные'),
      ),
      const Offset(0, 180),
    );
    await tester.pumpAndSettle();
    expect(find.text('Отменить изменения?'), findsOneWidget);
    await tester.tap(find.text('Отменить изменения'));
    await tester.pumpAndSettle();
    expect(find.byType(CargoProfileSheet), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('phone call expiry keeps the number and offers another call', (
    tester,
  ) async {
    await _pumpProfile(
      tester,
      _ProfileRepository(),
      passkeys: _Passkeys(available: false),
      api: _PhoneApi(),
    );
    await tester.tap(find.text('Изменить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Телефон для восстановления'));
    await tester.pumpAndSettle();
    final editor = find.descendant(
      of: find.byType(VerifiedPhoneChangeSheet),
      matching: find.byType(EditableText),
    );
    await tester.enterText(editor, '9000000011');
    await tester.tap(find.text('Подтвердить звонком'));
    await tester.pumpAndSettle();
    expect(find.text('Номер для звонка'), findsOneWidget);
    expect(find.text('+79000000012'), findsOneWidget);
    expect(find.textContaining('Осталось'), findsOneWidget);
    await tester.tap(find.text('Проверить и сохранить номер'));
    await tester.pumpAndSettle();
    expect(find.text('Время проверки истекло'), findsOneWidget);
    expect(find.text('Запросить звонок'), findsOneWidget);
    expect(tester.widget<EditableText>(editor).controller.text, isNotEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'available biometrics offer enrollment through the passkey service',
    (tester) async {
      final passkeys = _Passkeys(available: true);
      await _pumpProfile(tester, _ProfileRepository(), passkeys: passkeys);
      final security = find.text('Безопасность');
      await tester.ensureVisible(security);
      await tester.tap(security);
      await tester.pumpAndSettle();
      expect(find.text('Face ID или отпечаток пальца'), findsOneWidget);
      await tester.tap(find.text('Привязать быстрый вход'));
      await tester.pumpAndSettle();
      expect(passkeys.enrollAttempts, 1);
      expect(find.text('Быстрый вход подключён'), findsOneWidget);
      expect(find.text('Отвязать быстрый вход'), findsOneWidget);
      AppToast.hide();
      await tester.pumpAndSettle();
    },
  );

  for (final supported in [false, true]) {
    testWidgets(
      'dark security sheet gates fast sign-in by device support ($supported)',
      (tester) async {
        final passkeys = _Passkeys(available: supported, enrolled: supported);
        await _pumpProfile(
          tester,
          _ProfileRepository(),
          brightness: Brightness.dark,
          passkeys: passkeys,
        );
        final security = find.text('Безопасность');
        await tester.ensureVisible(security);
        await tester.tap(security);
        await tester.pumpAndSettle();
        final sheet = find.byType(CargoProfileSheet);
        final surface = find
            .descendant(of: sheet, matching: find.byType(Material))
            .first;
        expect(tester.widget<Material>(surface).color, const Color(0xFF262420));
        expect(find.text('Сменить пароль'), findsOneWidget);
        final unlink = find.text('Отвязать быстрый вход');
        expect(unlink, supported ? findsOneWidget : findsNothing);
        expect(
          find.textContaining('Face ID или отпечаток пальца'),
          findsOneWidget,
        );
        if (supported) {
          await tester.tap(unlink);
          await tester.pumpAndSettle();
          expect(find.text('Отвязать быстрый вход?'), findsOneWidget);
          await tester.tap(find.text('Отмена'));
          await tester.pumpAndSettle();
          expect(unlink, findsOneWidget);
          expect(passkeys.unlinkAttempts, 0);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
