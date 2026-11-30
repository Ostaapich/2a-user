import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_activity_reporter.dart';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final keys = <String>{};

  @override
  Future<void> setBool(String key, bool value) async => keys.add(key);

  @override
  Future<Set<String>> getKeys({Set<String>? allowList}) async => {...keys};

  @override
  Future<void> clear({Set<String>? allowList}) async =>
      keys.removeAll(allowList!);
}

void main() {
  late _Preferences preferences;
  late DateTime time;
  late Dio dio;
  late List<RequestOptions> requests;
  late int status;

  setUp(() {
    preferences = _Preferences();
    time = DateTime.utc(2026, 11, 30, 10);
    status = 204;
    requests = [];
    dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          final response = Response<void>(
            requestOptions: options,
            statusCode: status,
          );
          if (status == 204) {
            handler.resolve(response);
          } else {
            handler.reject(
              DioException.badResponse(
                statusCode: status,
                requestOptions: options,
                response: response,
              ),
            );
          }
        },
      ),
    );
  });

  AppActivityReporter reporter({
    bool web = false,
    Future<String?> Function()? getToken,
  }) {
    final result = AppActivityReporter(
      getToken: getToken ?? () async => 'token',
      preferences: preferences,
      dio: dio,
      now: () => time,
      isWeb: web,
    );
    addTearDown(result.dispose);
    return result;
  }

  testWidgets('reports startup and real return from the background', (
    tester,
  ) async {
    final activity = reporter();
    final launch = time;
    activity.lifecycleChanged(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);
    expect(requests, isEmpty);

    time = time.add(const Duration(seconds: 2));
    activity.setClient(12, restoredAtLaunch: true);
    await tester.pump(Duration.zero);
    expect(requests.single.data['openedAtMs'], launch.millisecondsSinceEpoch);

    time = time.add(const Duration(seconds: 1));
    activity.lifecycleChanged(AppLifecycleState.inactive);
    activity.lifecycleChanged(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);
    expect(requests, hasLength(1));

    activity.lifecycleChanged(AppLifecycleState.hidden);
    activity.lifecycleChanged(AppLifecycleState.paused);
    activity.lifecycleChanged(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);
    expect(requests, hasLength(2));
    expect(requests.last.data['openedAtMs'], time.millisecondsSinceEpoch);
  });

  testWidgets('retries offline opening with the original timestamp', (
    tester,
  ) async {
    preferences.keys.add('unrelated_preference');
    status = 503;
    final activity = reporter();
    activity.setClient(12);
    activity.lifecycleChanged(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);
    expect(requests, hasLength(1));
    expect(preferences.keys, hasLength(2));

    time = time.add(const Duration(seconds: 30));
    status = 204;
    await tester.pump(const Duration(seconds: 30));
    await tester.pump(Duration.zero);
    expect(requests, hasLength(2));
    expect(requests.first.data, requests.last.data);
    expect(preferences.keys, {'unrelated_preference'});
  });

  testWidgets('keeps openings on both sides of China midnight while offline', (
    tester,
  ) async {
    status = 503;
    time = DateTime.utc(2026, 11, 30, 15, 59);
    final beforeMidnight = time.millisecondsSinceEpoch;
    final activity = reporter();
    activity.setClient(12);
    activity.lifecycleChanged(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);
    expect(preferences.keys, hasLength(1));

    activity.lifecycleChanged(AppLifecycleState.hidden);
    time = time.add(const Duration(minutes: 2));
    final afterMidnight = time.millisecondsSinceEpoch;
    status = 204;
    requests.clear();
    activity.lifecycleChanged(AppLifecycleState.resumed);
    await tester.pump(Duration.zero);
    expect(requests.map((request) => request.data['openedAtMs']), [
      afterMidnight,
      beforeMidnight,
    ]);
    expect(preferences.keys, isEmpty);
  });

  testWidgets(
    'web visibility and an account switch isolate the pending opening',
    (tester) async {
      final oldToken = Completer<String?>();
      var client = 12;
      final activity = reporter(
        web: true,
        getToken: () => client == 12 ? oldToken.future : Future.value('new'),
      );
      activity.setClient(client);
      activity.lifecycleChanged(AppLifecycleState.inactive);
      await tester.pump(Duration.zero);
      expect(requests, isEmpty);
      expect(preferences.keys.single, contains('.12.'));

      client = 15;
      time = time.add(const Duration(seconds: 1));
      activity.setClient(client);
      oldToken.complete('old');
      await tester.pump(Duration.zero);
      expect(requests.single.headers['Authorization'], 'Bearer new');
      expect(requests.single.data['expectedClientId'], 15);
      expect(requests.single.data['platform'], 'web');
      expect(preferences.keys.single, contains('.12.'));

      activity.lifecycleChanged(AppLifecycleState.resumed);
      await tester.pump(Duration.zero);
      expect(requests, hasLength(1));
    },
  );
}
