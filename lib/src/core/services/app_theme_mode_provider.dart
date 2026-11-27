import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../persistence/shared_preferences_provider.dart';

final appThemeModeProvider = NotifierProvider<AppThemeModeNotifier, ThemeMode>(
  AppThemeModeNotifier.new,
);

class AppThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'app_theme_mode';

  @override
  ThemeMode build() {
    final saved = ref.watch(sharedPreferencesProvider).getString(_key);
    return switch (saved) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<bool> setMode(ThemeMode value) async {
    if (value == state) return true;
    final preferences = ref.read(sharedPreferencesProvider);
    final previous = state;
    state = value;
    try {
      final saved = await preferences.setString(_key, value.name);
      if (saved) return true;
    } catch (_) {
      // Revert a preference that did not persist.
    }
    if (ref.mounted && state == value) state = previous;
    return false;
  }
}
