import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';

/// Extension для упрощения тестирования виджетов
extension PumpApp on WidgetTester {
  /// Оборачивает виджет в MaterialApp с необходимыми провайдерами
  Future<void> pumpApp(Widget widget, {List overrides = const []}) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          ...overrides,
        ],
        child: MaterialApp(home: widget),
      ),
    );
  }
}

/// A full-screen boundary keeps modal routes in the captured image.
Widget localizedTestPage({
  required bool zh,
  required GlobalKey boundary,
  required ThemeData theme,
  required Widget body,
}) => MaterialApp(
  locale: zh ? const Locale('zh') : const Locale('ru'),
  supportedLocales: const [Locale('ru'), Locale('zh')],
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  theme: theme,
  builder: (_, child) => RepaintBoundary(key: boundary, child: child!),
  home: Scaffold(backgroundColor: const Color(0xFFF1EFE9), body: body),
);
