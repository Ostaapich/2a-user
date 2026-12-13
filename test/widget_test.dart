import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// The platform interface supplies the in-memory backend for SharedPreferencesAsync.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/analytics_service.dart';
import 'package:twoalogisticcabineuser/src/app/app.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // Keep the web login screen's event queue out of the test clock.
    final reporter = AnalyticsService.funnelReporterOverride;
    AnalyticsService.funnelReporterOverride = (_, _) async {};
    addTearDown(() => AnalyticsService.funnelReporterOverride = reporter);
    SharedPreferences.setMockInitialValues({});
    final platform = SharedPreferencesAsyncPlatform.instance;
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = platform);
  });

  Future<void> pumpApp(WidgetTester tester, _BootApiClient api) async {
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          apiClientProvider.overrideWithValue(api),
        ],
        child: const App(),
      ),
    );
    // Give time for initial routing/navigation
    await tester.pumpAndSettle(const Duration(seconds: 2));
  }

  for (final language in ['ru', 'zh']) {
    testWidgets(
      'saved data notice is visible in $language above the routed screen',
      (tester) async {
        SharedPreferences.setMockInitialValues({'app_language': language});
        await pumpApp(tester, _BootApiClient());
        final app = tester.element(find.byType(MaterialApp));
        final container = ProviderScope.containerOf(app, listen: false);
        container.read(staleDataNoticeProvider.notifier).show('test');
        await tester.pump();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        final notice = find.textContaining(
          language == 'zh' ? '已保存' : 'Показаны сохранённые данные',
        );
        expect(notice, findsOneWidget);
        await tester.pump(const Duration(seconds: 7));
        await tester.pumpAndSettle();
        expect(notice, findsNothing);
      },
    );
  }

  testWidgets('App boots without crashing', (tester) async {
    await pumpApp(tester, _BootApiClient());
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets(
    'memory pressure releases cached responses and private photo bytes',
    (tester) async {
      final api = _BootApiClient();
      await pumpApp(tester, api);
      final context = tester.element(find.byType(MaterialApp));
      final container = ProviderScope.containerOf(context, listen: false);
      tester.binding.handleMemoryPressure();
      expect(container.read(otcommerceReadCacheProvider.exists), isFalse);
      final store = container.read(otcommerceReadCacheProvider);
      await store.read(
        key: 'sample',
        ttl: const Duration(minutes: 1),
        load: () async => {'text': 'sample'},
      );
      Future<void> loadImage(double scale) async {
        Object? failure;
        await tester.runAsync(
          () => precacheImage(
            AuthenticatedMediaImage('/uploads/sample.png', api, scale: scale),
            context,
            onError: (error, stack) {
              failure = error;
            },
          ),
        );
        expect(failure, isNull);
        await tester.pump();
      }

      await loadImage(1);
      await loadImage(2);
      expect(api.photoReads, 1);
      expect(store.byteSize, greaterThan(0));
      tester.binding.handleMemoryPressure();
      expect(store.byteSize, 0);
      await loadImage(3);
      expect(api.photoReads, 2);
    },
  );
}

class _BootApiClient extends ApiClient {
  int photoReads = 0;
  @override
  Future<Response<T>> getWithProgress<T>(
    String path, {
    Options? options,
    required ProgressCallback onReceiveProgress,
  }) async {
    photoReads++;
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: png as T,
    );
  }

  @override
  bool get hasToken => false;

  @override
  Future<bool> hasTokenAsync() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final data = path == '/public/tariffs'
        ? <String, dynamic>{'tariffs': const <dynamic>[]}
        : <String, dynamic>{};
    return Response<T>(
      data: data as T,
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
    );
  }
}
