import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The platform interface supplies the in-memory backend for SharedPreferencesAsync.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:twoalogisticcabineuser/src/app/app.dart';
import 'package:twoalogisticcabineuser/main.dart' as entrypoint;
import 'package:twoalogisticcabineuser/src/core/ui/startup_screen.dart';
import 'package:twoalogisticcabineuser/src/features/splash/presentation/splash_screen.dart';

// The harness creates its binding before main. Record the real runApp zones
// so a tap from the test zone cannot silently move a retry out of main's zone.
class _BootstrapBinding extends AutomatedTestWidgetsFlutterBinding {
  final launches = <Zone>[];

  @override
  bool debugCheckZone(String entryPoint) {
    if (entryPoint == 'runApp') launches.add(Zone.current);
    return true;
  }
}

void main() {
  final binding = _BootstrapBinding();
  for (final scenario in ['retry', 'late response', 'iOS cold start']) {
    testWidgets('actual main recovers storage on $scenario', (tester) async {
      tester.platformDispatcher.localesTestValue = const [ui.Locale('en')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      final originalErrorHandler = FlutterError.onError;
      final originalPlatformErrorHandler =
          ui.PlatformDispatcher.instance.onError;
      addTearDown(() {
        FlutterError.onError = originalErrorHandler;
        ui.PlatformDispatcher.instance.onError = originalPlatformErrorHandler;
      });
      final platform = SharedPreferencesAsyncPlatform.instance;
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      addTearDown(() => SharedPreferencesAsyncPlatform.instance = platform);
      SharedPreferences.resetStatic();
      final originalPlatform = debugDefaultTargetPlatformOverride;
      debugDefaultTargetPlatformOverride = scenario == 'iOS cold start'
          ? TargetPlatform.iOS
          : TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = originalPlatform);
      final pending = Completer<Map<String, Object>>();
      var reads = 0;
      const channel = MethodChannel('plugins.flutter.io/shared_preferences');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'getAll') {
          reads++;
          return pending.future;
        }
        return true;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );
      binding.launches.clear();
      unawaited(entrypoint.main());
      await tester.pump();
      expect(find.byType(StartupScreen), findsOneWidget);
      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pump();
      if (scenario == 'iOS cold start') {
        expect(find.byType(SplashScreen), findsOneWidget);
        expect(find.byType(FilledButton), findsNothing);
      } else {
        expect(find.text('Could not start the app'), findsOneWidget);
      }
      if (scenario == 'retry') {
        await tester.tap(find.text('Retry'));
        await tester.pump();
        expect(find.byType(SplashScreen), findsOneWidget);
      }
      pending.complete({});
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      FlutterError.onError = originalErrorHandler;
      ui.PlatformDispatcher.instance.onError = originalPlatformErrorHandler;
      expect(find.byType(StartupScreen), findsNothing);
      expect(find.byType(App), findsOneWidget);
      expect(reads, 1);
      expect(binding.launches.toSet(), hasLength(1));
      expect(binding.launches.first, isNot(same(Zone.current)));
      expect(
        binding.launches,
        hasLength(switch (scenario) {
          'retry' => 4,
          'late response' => 3,
          _ => 2,
        }),
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
      debugDefaultTargetPlatformOverride = originalPlatform;
    });
  }
}
