import 'dart:io';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/core/utils/english_copy.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_language_service.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/cargo_profile_ui.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/utils/belarusian_copy.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/loyalty/data/client_loyalty_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_language_selector.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_screen.dart';

import '../../helpers/pixso_render.dart';

class _RejectedWrites implements SharedPreferences {
  @override
  Object? get(String key) => 'zh';
  @override
  Future<bool> remove(String key) async => false;
  @override
  Future<bool> setString(String key, String value) async =>
      throw StateError('read only');
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    final path = kIsWeb ? null : Platform.environment['PROFILE_TEST_ZH_FONT'];
    if (path != null) {
      final font = FontLoader('ProfileCJK');
      font.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await font.load();
    }
  });

  test('English and Belarusian share keys and preserve amounts and units', () {
    expect(englishCopy.keys, unorderedEquals(belarusianCopy.keys));
    final tokens = RegExp(r'[0-9]+|[¥₽№$%²³]|USD|CNY|RUB');
    for (final entry in englishCopy.entries) {
      expect(entry.value.trim(), isNotEmpty, reason: entry.key);
      expect(
        RegExp(
          r'[а-яА-ЯёЁ♪⁇]|\b(ransom|bribery)\b',
          caseSensitive: false,
        ).hasMatch(entry.value),
        isFalse,
        reason: entry.key,
      );
      expect(
        tokens.allMatches(entry.value).map((m) => m[0]),
        tokens.allMatches(entry.key).map((m) => m[0]),
        reason: entry.key,
      );
    }
  });

  test('failed writes leave the previous language active', () async {
    final scope = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(_RejectedWrites()),
      ],
    );
    addTearDown(scope.dispose);
    final notifier = scope.read(appLanguageProvider.notifier);
    expect(await notifier.setLanguage(AppLanguage.be), isFalse);
    expect(await notifier.setLanguage(AppLanguage.system), isFalse);
    expect(scope.read(appLanguageProvider), AppLanguage.zh);
  });

  test(
    'Belarusian catalogue keeps numbers, units and placeholder boundaries',
    () {
      final tokens = RegExp(r'[0-9]+|[¥₽№$%²³]|USD|CNY|RUB');
      for (final entry in belarusianCopy.entries) {
        expect(entry.value.trim(), isNotEmpty, reason: entry.key);
        expect(entry.value, isNot(contains('⁇')), reason: entry.key);
        expect(
          tokens.allMatches(entry.value).map((m) => m[0]),
          tokens.allMatches(entry.key).map((m) => m[0]),
          reason: entry.key,
        );
      }
    },
  );

  for (final small in [false, true]) {
    testWidgets(
      'profile language follows system, persists choice and resets (small=$small)',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = small
            ? const Size(320, 568)
            : const Size(440, 956);
        addTearDown(tester.view.reset);
        final dispatcher = tester.platformDispatcher;
        dispatcher.localesTestValue = const [Locale('zh', 'CN')];
        addTearDown(dispatcher.clearLocalesTestValue);
        if (small) {
          dispatcher.textScaleFactorTestValue = 1.35;
          addTearDown(dispatcher.clearTextScaleFactorTestValue);
        }
        SharedPreferences.setMockInitialValues({'app_language': 'unexpected'});
        final prefs = await SharedPreferences.getInstance();
        final key = GlobalKey();
        final theme = small
            ? AppTheme.darkWithColors(
                BrandColors.defaultColors,
                style: AppInterfaceStyle.bubble,
              )
            : AppTheme.lightWithColors(BrandColors.defaultColors);
        Future<void> launch() async {
          await tester.pumpWidget(
            ProviderScope(
              key: UniqueKey(),
              retry: (_, _) => null,
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                activeClientCodeProvider.overrideWithValue('2A-DEMO'),
                clientLoyaltyProvider.overrideWith((ref) async => null),
                clientProfileProvider.overrideWith((ref) async {
                  if (small) throw StateError('offline');
                  return ClientProfile(
                    id: 17,
                    fullName: 'Анна Смирнова',
                    email: 'anna@example.test',
                    phone: '+79000000001',
                    balance: 0,
                    isActive: true,
                    codes: const [],
                    createdAt: DateTime.utc(2026),
                  );
                }),
              ],
              child: Consumer(
                builder: (context, ref, _) => RepaintBoundary(
                  key: key,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    locale: ref.watch(appLanguageProvider).locale,
                    supportedLocales: AppLanguage.supportedLocales,
                    localizationsDelegates: const [
                      AppCopy.delegate,
                      ...GlobalMaterialLocalizations.delegates,
                    ],
                    theme: theme.copyWith(
                      textTheme: theme.textTheme.apply(
                        fontFamilyFallback: const ['ProfileCJK'],
                      ),
                    ),
                    home: Builder(
                      builder: (context) => Scaffold(
                        backgroundColor: CargoDesign(context).background,
                        body: const ProfileScreen(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        Future<void> choose(String label) async {
          await tester.tap(find.byType(ProfileLanguageSelector));
          await tester.pumpAndSettle();
          expect(find.byType(ListTile), findsAtLeastNWidgets(5));
          for (final name in ['Русский', 'Беларуская', 'English', '中文']) {
            expect(find.widgetWithText(ListTile, name), findsOneWidget);
          }
          if (label == 'Русский')
            await savePixsoRender(tester, key, 'languages-zh-$small');
          final row = find.widgetWithText(ListTile, label);
          await tester.ensureVisible(row);
          await tester.pumpAndSettle();
          await tester.tap(row);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        await launch();
        expect(find.text('应用语言'), findsOneWidget);
        await choose('Русский');
        expect(find.text('Профиль'), findsOneWidget);
        expect(prefs.getString('app_language'), 'ru');
        await choose('Беларуская');
        expect(find.text('Профіль'), findsOneWidget);
        expect(prefs.getString('app_language'), 'be');
        if (!small) expect(find.text('Анна Смирнова'), findsWidgets);
        await savePixsoRender(tester, key, 'profile-be-$small');
        await tester.pumpWidget(const SizedBox.shrink());
        await launch();
        expect(find.text('Мова праграмы'), findsOneWidget);
        await choose('English');
        expect(find.text('App language'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);
        expect(prefs.getString('app_language'), 'en');
        await savePixsoRender(tester, key, 'profile-en-$small');
        await tester.pumpWidget(const SizedBox.shrink());
        await launch();
        expect(find.text('App language'), findsOneWidget);
        await choose('中文');
        expect(find.widgetWithText(CargoProfileHeader, '个人资料'), findsOneWidget);
        dispatcher.localesTestValue = const [Locale('be', 'BY')];
        await tester.pumpAndSettle();
        expect(find.text('应用语言'), findsOneWidget);
        await choose('跟随系统');
        expect(prefs.containsKey('app_language'), isFalse);
        expect(find.text('Мова праграмы'), findsOneWidget);
        dispatcher.localesTestValue = const [Locale('fr')];
        await tester.pumpAndSettle();
        expect(find.text('Язык приложения'), findsOneWidget);
      },
    );
  }
}
