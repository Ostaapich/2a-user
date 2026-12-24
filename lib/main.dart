import 'dart:async';
import 'dart:io' if (dart.library.html) 'src/core/platform/platform_stub.dart';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart'
    show
        debugPrint,
        defaultTargetPlatform,
        kDebugMode,
        kIsWeb,
        kReleaseMode,
        visibleForTesting;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:app_tracking_transparency/app_tracking_transparency.dart';

import 'src/app/app.dart';
import 'src/app/router.dart';
import 'src/app/theme/web_cjk_font.dart';
import 'src/core/config/sentry_config.dart';
import 'src/core/logging/client_log_service.dart';
import 'src/core/persistence/shared_preferences_provider.dart';
import 'src/core/services/analytics_service.dart';
import 'src/core/services/app_appearance_provider.dart';
import 'src/core/ui/cargo_launch.dart';
import 'src/core/ui/startup_screen.dart';
import 'src/features/auth/application/sentry_context_provider.dart';
import 'src/features/auth/data/auth_provider.dart';

/// Запрос разрешения на отслеживание (ATT) для iOS
Future<void> _requestTrackingPermission() async {
  if (kIsWeb) return;
  if (!Platform.isIOS) return;

  try {
    final status = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (status == TrackingStatus.notDetermined) {
      await Future.delayed(const Duration(milliseconds: 500));
      await AppTrackingTransparency.requestTrackingAuthorization();
    }
  } catch (e) {
    debugPrint('ATT: Ошибка запроса разрешения - $e');
  }
}

Future<PackageInfo?> _loadPackageInfo() async {
  try {
    return await PackageInfo.fromPlatform().timeout(const Duration(seconds: 3));
  } catch (e) {
    debugPrint('PackageInfo init failed (non-blocking): $e');
    return null;
  }
}

bool _globalErrorLoggingInstalled = false;
bool _analyticsStartupStarted = false;

void _installGlobalErrorLogging() {
  if (_globalErrorLoggingInstalled) return;
  _globalErrorLoggingInstalled = true;

  final previousFlutterHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    ClientLogService.instance.error(
      'Flutter framework error',
      error: details.exception,
      stackTrace: details.stack,
    );
    if (previousFlutterHandler != null) {
      previousFlutterHandler(details);
    } else {
      FlutterError.presentError(details);
    }
  };

  final previousPlatformHandler = ui.PlatformDispatcher.instance.onError;
  ui.PlatformDispatcher.instance.onError = (error, stackTrace) {
    ClientLogService.instance.error(
      'Platform dispatcher error',
      error: error,
      stackTrace: stackTrace,
    );
    return previousPlatformHandler?.call(error, stackTrace) ?? false;
  };
}

final _sentryTrackCard = RegExp(r'client-track-card-[A-Za-z0-9_.%-]+');

String? _redactSentryTrackCard(String? value) =>
    value?.replaceAll(_sentryTrackCard, 'client-track-card-:id');

@visibleForTesting
SentryEvent? filterSentryEvent(SentryEvent event, Hint hint) {
  final keepHttpError = hint.get('keep_http_error') == true;
  final exType = event.exceptions?.firstOrNull?.type ?? '';
  final exValue = event.exceptions?.firstOrNull?.value ?? '';

  final frames = event.exceptions?.firstOrNull?.stackTrace?.frames;
  final joinedFrames = frames == null
      ? ''
      : frames
            .map(
              (f) =>
                  '${f.package ?? ''}:${f.fileName ?? ''}:${f.function ?? ''}',
            )
            .join('\n');

  // Browser global handlers can only report "Script error." for cross-origin
  // JavaScript failures without CORS details. The event has no actionable Dart
  // stack or source context, so keep it out of Sentry issue noise.
  if (_isOpaqueWebScriptError(event, exValue)) return null;
  if (_isFlutterWebEngineNoise(exType, exValue, joinedFrames)) return null;
  if (_isFlutterTextInputSelectionNoise(exType, exValue, joinedFrames)) {
    return null;
  }
  if (_isFlutterNoticesAssetNoise(exType, exValue, joinedFrames)) return null;
  if (_isFlutterCacheDatabaseNoise(exType, exValue, joinedFrames)) return null;

  // Сетевые сбои у клиентов ожидаемы: плохой интернет, VPN, DPI, China/RF routes.
  // Их оставляем в breadcrumbs, но не создаём отдельные issues. На Flutter Web
  // dart2js/Sentry иногда присылают тип как `minified:*`, поэтому проверяем не
  // только exceptionType, но и текст/стек ошибки.
  if (!keepHttpError && _isClientNetworkNoise(exType, exValue, joinedFrames)) {
    return null;
  }

  // A stale FileImage can disappear between caching and decoding. Keep other
  // filesystem failures, including errors writing data and permission errors.
  if (!keepHttpError &&
      joinedFrames.contains('FileImage._loadAsync') &&
      (exType == 'PathNotFoundException' ||
          exValue.contains('No such file or directory'))) {
    return null;
  }

  // Не отправляем PII и auth headers.
  if (event.user != null) {
    event.user!.email = null;
    event.user!.username = null;
    event.user!.ipAddress = null;
  }
  final request = event.request;
  if (request != null) {
    const sensitiveHeaders = {'authorization', 'cookie', 'set-cookie'};
    request.headers = {
      for (final entry in request.headers.entries)
        if (!sensitiveHeaders.contains(entry.key.toLowerCase()))
          entry.key: entry.value,
    };
    request.cookies = null;
  }

  event.culprit = _redactSentryTrackCard(event.culprit);
  event.transaction = _redactSentryTrackCard(event.transaction);
  final httpFailure = event.contexts['http_failure'];
  if (httpFailure is Map && httpFailure['route'] is String) {
    event.contexts['http_failure'] = {
      ...httpFailure,
      'route': _redactSentryTrackCard(httpFailure['route'] as String),
    };
  }
  for (final breadcrumb in event.breadcrumbs ?? const <Breadcrumb>[]) {
    breadcrumb.message = _redactSentryTrackCard(breadcrumb.message);
    final data = breadcrumb.data;
    if (data == null) continue;
    breadcrumb.data = data.map(
      (key, value) => MapEntry(
        key,
        value is String ? _redactSentryTrackCard(value) : value,
      ),
    );
  }

  event.tags ??= {};
  event.tags!['app'] = SentryConfig.appName;

  return event;
}

bool _isClientNetworkNoise(
  String exceptionType,
  String exceptionValue,
  String joinedFrames,
) {
  const networkErrorTypes = {
    'SocketException',
    '_ClientSocketException',
    '_HttpException',
    'ClientException',
    'HandshakeException',
    'TlsException',
    '_TlsException',
    'HttpException',
    'HttpExceptionWithStatus',
    'TimeoutException',
    'WebSocketException',
    'DioException',
    'HTTPClientError',
  };
  if (networkErrorTypes.contains(exceptionType)) return true;

  final normalized = '$exceptionType\n$exceptionValue\n$joinedFrames'
      .toLowerCase();
  const networkMarkers = [
    'dioexception',
    'connection timeout',
    'connectiontimeout',
    'connection timed out',
    'connection error',
    'connectionerror',
    'connection refused',
    'connection reset',
    'connection closed',
    'the request connection took longer',
    'network is unreachable',
    'software caused connection abort',
    'failed host lookup',
    'xmlhttprequest error',
    'websocketexception',
    'websocket connection',
    'socketexception',
    'clientexception',
    'handshakeexception',
    'tlsexception',
    'timeoutexception',
  ];

  return networkMarkers.any(normalized.contains);
}

bool _isOpaqueWebScriptError(SentryEvent event, String exceptionValue) {
  if (!kIsWeb) return false;

  final message = event.message?.formatted ?? '';
  final value = exceptionValue.trim();
  final isScriptError =
      value == 'Script error.' ||
      value == 'Script error' ||
      message.trim() == 'Script error.' ||
      message.trim() == 'Script error';
  if (!isScriptError) return false;

  final frames = event.exceptions?.firstOrNull?.stackTrace?.frames;
  if (frames == null || frames.isEmpty) return true;

  return frames.every((frame) {
    final location = [
      frame.absPath,
      frame.fileName,
      frame.module,
      frame.package,
      frame.function,
    ].whereType<String>().join(' ').toLowerCase();

    final hasUnknownLocation =
        location.isEmpty ||
        location.contains('<unknown') ||
        location.contains('unknown module') ||
        location.contains('http://') ||
        location.contains('https://');
    final hasNoPosition =
        (frame.lineNo == null || frame.lineNo == 0) &&
        (frame.colNo == null || frame.colNo == 0);

    return hasUnknownLocation || hasNoPosition;
  });
}

bool _isFlutterWebEngineNoise(
  String exceptionType,
  String exceptionValue,
  String joinedFrames,
) {
  if (!kIsWeb) return false;

  final value = exceptionValue.trim();
  final normalized = '$exceptionType\n$value\n$joinedFrames'.toLowerCase();

  if (exceptionType == 'LateInitializationError' &&
      value == "Field '' has not been initialized." &&
      normalized.contains('main.dart.js') &&
      (normalized.contains('offscreencanvas') ||
          normalized.contains('offscanvas') ||
          normalized.contains('offscreen_canvas') ||
          normalized.contains('offscreen canvas') ||
          normalized.contains('clipboard') ||
          normalized.contains('font_fallback') ||
          normalized.contains('fontfallback') ||
          normalized.contains('object.b') ||
          normalized.contains('tear_off') ||
          normalized.contains('kg.'))) {
    return true;
  }

  return exceptionType == 'NoSuchMethodError' &&
      value.contains('Null check operator used on a null value') &&
      (normalized.contains('canvaskit') ||
          normalized.contains('offscreencanvas') ||
          normalized.contains('offscanvas') ||
          normalized.contains('offscreen_canvas') ||
          normalized.contains('offscreen canvas'));
}

bool _isFlutterTextInputSelectionNoise(
  String exceptionType,
  String exceptionValue,
  String joinedFrames,
) {
  final normalized = '$exceptionType\n$exceptionValue\n$joinedFrames';
  return normalized.contains('invalid selection start') &&
      normalized.contains('TextInputChannel');
}

bool _isFlutterNoticesAssetNoise(
  String exceptionType,
  String exceptionValue,
  String joinedFrames,
) {
  if (!kIsWeb) return false;
  final normalized = '$exceptionType\n$exceptionValue\n$joinedFrames';
  return normalized.toLowerCase().contains('unable to load asset: "notices"');
}

bool _isFlutterCacheDatabaseNoise(
  String exceptionType,
  String exceptionValue,
  String joinedFrames,
) {
  final normalized = '$exceptionType\n$exceptionValue\n$joinedFrames';
  return (normalized.contains('SqfliteDatabaseException') ||
          normalized.contains('DatabaseException')) &&
      normalized.contains('cacheObject') &&
      normalized.contains('unable to open database file');
}

Future<void> main() async {
  await runZonedGuarded<Future<void>>(_bootstrapApp, _handleUncaughtZoneError);
}

void _handleUncaughtZoneError(Object error, StackTrace stackTrace) {
  ClientLogService.instance.error(
    'Uncaught zone error',
    error: error,
    stackTrace: stackTrace,
  );

  if (Sentry.isEnabled) {
    unawaited(Sentry.captureException(error, stackTrace: stackTrace));
  }
}

int _bootstrapAttempt = 0;
Future<void>? _bootstrapPending;
Future<bool>? _sentryStartup;
String? _initialWebLocation;

Future<void> _bootstrapApp() => _bootstrapPending ??= _bootstrapAppOnce()
    .whenComplete(() => _bootstrapPending = null);

Future<void> _bootstrapAppOnce() async {
  final attempt = ++_bootstrapAttempt;
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) _initialWebLocation ??= webBootLocation(Uri.base);

  if (kReleaseMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Ограничиваем кэш декодированных изображений в памяти
  PaintingBinding.instance.imageCache.maximumSize =
      300; // до 300 изображений (для списков с 100+ треками)
  PaintingBinding.instance.imageCache.maximumSizeBytes =
      100 * 1024 * 1024; // 100 МБ

  if (kIsWeb) await prepareWebCjkFont();
  // Queue the session read before the first frame and optional native SDKs.
  final preferences = SharedPreferences.getInstance();
  runApp(const CargoLaunch(child: StartupScreen()));
  // Sentry chains the existing handlers when it finishes initializing.
  _installGlobalErrorLogging();
  final sentryStartup = _sentryStartup ??= _initializeSentry();
  final SharedPreferences sharedPreferences;
  try {
    // A cold iOS debug launch can suspend the isolate while LLDB attaches.
    final iosDebug =
        !kIsWeb && kDebugMode && defaultTargetPlatform == TargetPlatform.iOS;
    sharedPreferences = await preferences.timeout(
      Duration(seconds: iosDebug ? 30 : 10),
    );
  } catch (error, stackTrace) {
    ClientLogService.instance.error(
      'Essential local storage unavailable',
      error: error,
      stackTrace: stackTrace,
    );
    runApp(
      CargoLaunch(
        skip: true,
        child: StartupScreen(
          onRetry: Zone.current.bindCallback(() {
            if (attempt == _bootstrapAttempt) unawaited(_bootstrapApp());
          }),
        ),
      ),
    );
    unawaited(_reportStorageStartupFailure(sentryStartup, error, stackTrace));
    if (error is TimeoutException) {
      // timeout() does not cancel the plugin read. A manual retry takes
      // ownership of the shared result and invalidates this attempt.
      unawaited(
        preferences.then<void>((value) {
          if (attempt == _bootstrapAttempt) _startClient(value, sentryStartup);
        }, onError: (Object _, StackTrace _) {}),
      );
    }
    return;
  }

  _startClient(sharedPreferences, sentryStartup);
}

void _startClient(
  SharedPreferences sharedPreferences,
  Future<bool> sentryStartup,
) {
  // Invalidate a retry that was queued just before a late read succeeded.
  _bootstrapAttempt++;
  // ATT remains before analytics, but neither delays the first visible frame.
  // A stuck ATT request skips analytics rather than bypassing consent ordering.
  if (!_analyticsStartupStarted) {
    _analyticsStartupStarted = true;
    unawaited(() async {
      try {
        await WidgetsBinding.instance.endOfFrame;
        await _requestTrackingPermission().timeout(const Duration(seconds: 15));
        await AnalyticsService.initialize().timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('Analytics startup failed (non-blocking): $e');
      }
    }());
  }

  runApp(
    CargoLaunch(
      child: ProviderScope(
        overrides: [
          sentryReadyProvider.overrideWith((ref) => sentryStartup),
          sharedPreferencesProvider.overrideWithValue(sharedPreferences),
          hadClientAccountAtLaunchProvider.overrideWithValue(
            hasPreviouslySignedIn(sharedPreferences),
          ),
          initialWebLocationProvider.overrideWithValue(_initialWebLocation),
        ],
        // Keep the same app and Navigator mounted while the SDK becomes ready.
        child: SentryConfig.enabled
            ? SentryWidget(child: const App())
            : const App(),
      ),
    ),
  );
}

Future<void> _reportStorageStartupFailure(
  Future<bool> sentryStartup,
  Object error,
  StackTrace stackTrace,
) async {
  await sentryStartup;
  if (!Sentry.isEnabled) return;
  await Sentry.captureException(
    StateError('Essential local storage unavailable'),
    stackTrace: stackTrace,
    withScope: (scope) async {
      await scope.setTag('startup.phase', 'local_storage');
      await scope.setTag('startup.error_type', error.runtimeType.toString());
    },
  );
}

Future<bool> _initializeSentry() async {
  if (!SentryConfig.enabled) return false;
  final packageInfo = await _loadPackageInfo();
  try {
    await SentryFlutter.init((options) {
      options.dsn = SentryConfig.dsn;
      if (kIsWeb) {
        // Use the Dart SDK's default HTTP transport even if the browser SDK
        // cannot load from its CDN. The browser integration still handles JS.
        options.transport = SentryOptions().transport;
      }
      options.environment = SentryConfig.environment;
      options.release = SentryConfig.release(
        packageName: packageInfo?.packageName ?? SentryConfig.appName,
        version: packageInfo?.version ?? 'unknown',
        buildNumber: packageInfo?.buildNumber ?? 'unknown',
      );
      options.dist = SentryConfig.dist(
        buildNumber: packageInfo?.buildNumber ?? 'unknown',
      );
      options.sampleRate = SentryConfig.sampleRate;
      options.tracesSampleRate = SentryConfig.tracesSampleRate;
      options.maxBreadcrumbs = SentryConfig.maxBreadcrumbs;
      options.sendDefaultPii = false;
      options.debug = SentryConfig.debug;
      options.attachStacktrace = true;
      options.enableAutoSessionTracking = true;
      options.enablePrintBreadcrumbs = false;
      options.anrEnabled = true;
      options.enableTombstone = true;
      options.replay.sessionSampleRate = SentryConfig.replaySessionSampleRate;
      options.replay.onErrorSampleRate = SentryConfig.replayOnErrorSampleRate;
      options.privacy.maskAllText = true;
      options.privacy.maskAllImages = true;
      options.beforeSend = filterSentryEvent;
    }).timeout(const Duration(seconds: 10));
    return Sentry.isEnabled;
  } catch (error, stackTrace) {
    ClientLogService.instance.error(
      'Sentry startup failed',
      error: error,
      stackTrace: stackTrace,
    );
    return false;
  }
}
