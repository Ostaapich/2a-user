import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_appearance_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_interface_style_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_theme_mode_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';

void main() {
  test(
    'existing preferences load and concurrent profile changes both persist',
    () async {
      SharedPreferences.setMockInitialValues({
        'app_interface_style': 'bubble',
        'app_theme_mode': 'light',
      });
      final preferences = await SharedPreferences.getInstance();
      final container = _container(preferences);
      expect(
        container.read(appInterfaceStyleProvider),
        AppInterfaceStyle.bubble,
      );
      expect(container.read(appThemeModeProvider), ThemeMode.light);

      final writes = await Future.wait([
        container
            .read(appInterfaceStyleProvider.notifier)
            .setStyle(AppInterfaceStyle.strict),
        container.read(appThemeModeProvider.notifier).setMode(ThemeMode.dark),
      ]);
      expect(writes, [true, true]);
      container.dispose();

      final restored = _container(preferences);
      addTearDown(restored.dispose);
      expect(
        restored.read(appInterfaceStyleProvider),
        AppInterfaceStyle.strict,
      );
      expect(restored.read(appThemeModeProvider), ThemeMode.dark);
      expect(
        restored.read(appAppearanceProvider).initialSelectionComplete,
        false,
      );
    },
  );

  test(
    'failed confirmation keeps both choices pending until a successful write',
    () async {
      final preferences = _Preferences();
      final container = _container(preferences);
      addTearDown(container.dispose);
      final notifier = container.read(appAppearanceProvider.notifier);
      await notifier.prepareInitialSelection('4:17');
      expect(notifier.hasPendingInitialSelection('4:17'), true);
      expect(notifier.hasPendingInitialSelection('4:18'), false);

      Future<bool> confirm() => notifier.save(
        style: AppInterfaceStyle.bubble,
        themeMode: ThemeMode.dark,
        completeInitialSelection: true,
      );

      preferences.failWrite = true;
      expect(await confirm(), false);
      expect(
        container.read(appInterfaceStyleProvider),
        AppInterfaceStyle.strict,
      );
      expect(container.read(appThemeModeProvider), ThemeMode.system);
      expect(notifier.hasPendingInitialSelection('4:17'), true);

      preferences.failWrite = false;
      expect(await confirm(), true);
      expect(
        container.read(appInterfaceStyleProvider),
        AppInterfaceStyle.bubble,
      );
      expect(container.read(appThemeModeProvider), ThemeMode.dark);
      expect(notifier.hasPendingInitialSelection('4:17'), false);
      final restored = _container(preferences);
      addTearDown(restored.dispose);
      expect(
        restored.read(appAppearanceProvider).initialSelectionComplete,
        true,
      );
    },
  );
}

ProviderContainer _container(SharedPreferences preferences) =>
    ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(preferences)],
    );

class _Preferences extends Fake implements SharedPreferences {
  final _values = <String, Object>{};
  bool failWrite = false;

  @override
  String? getString(String key) => _values[key] as String?;

  @override
  bool? getBool(String key) => _values[key] as bool?;

  @override
  Future<bool> setBool(String key, bool value) async {
    _values[key] = value;
    return true;
  }

  @override
  Future<bool> setString(String key, String value) async {
    if (failWrite) return false;
    _values[key] = value;
    return true;
  }
}
