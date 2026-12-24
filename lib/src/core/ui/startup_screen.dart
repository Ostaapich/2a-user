import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../../app/theme/web_cjk_font.dart';
import '../../features/splash/presentation/splash_screen.dart';

/// Visible startup/error state while essential local storage is unavailable.
/// Never substitutes empty preferences for a failed session-store load.
class StartupScreen extends StatelessWidget {
  const StartupScreen({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(fontFamily: 'Gilroy', fontFamilyFallback: webCjkFallback),
    darkTheme: ThemeData(
      brightness: Brightness.dark,
      fontFamily: 'Gilroy',
      fontFamilyFallback: webCjkFallback,
    ),
    supportedLocales: const [Locale('ru'), Locale('zh')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    // A home/route would create a Navigator and consume the platform's initial
    // deep link before the real GoRouter starts. Keep bootstrap navigation-free.
    builder: (context, _) => onRetry == null
        ? const SplashScreen()
        : Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Не удалось запустить приложение / 启动失败'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: onRetry,
                    child: const Text('Повторить / 重试'),
                  ),
                ],
              ),
            ),
          ),
  );
}
