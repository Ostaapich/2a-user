import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../persistence/shared_preferences_provider.dart';

enum AppLanguage {
  system(null),
  ru(Locale('ru')),
  be(Locale('be')),
  en(Locale('en')),
  zh(Locale('zh'));

  const AppLanguage(this.locale);
  final Locale? locale;

  // Russian stays first as the fallback for unsupported system languages.
  static final supportedLocales = List<Locale>.unmodifiable(
    values.map((language) => language.locale).whereType<Locale>(),
  );
}

// Resolve the same preference list as MaterialApp, including a supported
// secondary language. Device registration and the inbox share this value.
final effectiveLanguageProvider = Provider<String>((ref) {
  final explicit = ref.watch(appLanguageProvider).locale;
  return (explicit ??
          basicLocaleListResolution(
            WidgetsBinding.instance.platformDispatcher.locales,
            AppLanguage.supportedLocales,
          ))
      .languageCode;
});

final appLanguageProvider = NotifierProvider<AppLanguageNotifier, AppLanguage>(
  AppLanguageNotifier.new,
);

class AppLanguageNotifier extends Notifier<AppLanguage> {
  static const _key = 'app_language';
  bool _saving = false;

  @override
  AppLanguage build() {
    final raw = ref.watch(sharedPreferencesProvider).get(_key);
    return AppLanguage.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AppLanguage.system,
    );
  }

  Future<bool> setLanguage(AppLanguage language) async {
    if (_saving) return false;
    if (state == language) return true;
    _saving = true;
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      final saved = language == AppLanguage.system
          ? await prefs.remove(_key)
          : await prefs.setString(_key, language.name);
      if (saved && ref.mounted) state = language;
      return saved;
    } catch (_) {
      return false;
    } finally {
      _saving = false;
    }
  }
}
