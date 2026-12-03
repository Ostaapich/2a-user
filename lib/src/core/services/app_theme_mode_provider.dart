import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_appearance_provider.dart';

final appThemeModeProvider = NotifierProvider<AppThemeModeNotifier, ThemeMode>(
  AppThemeModeNotifier.new,
);

class AppThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() =>
      ref.watch(appAppearanceProvider.select((value) => value.themeMode));

  Future<bool> setMode(ThemeMode value) =>
      ref.read(appAppearanceProvider.notifier).save(themeMode: value);
}
