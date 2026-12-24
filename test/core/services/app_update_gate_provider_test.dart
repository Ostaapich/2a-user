import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/services/update_gate_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/update_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  for (final scenario in [
    'timeout',
    'offline',
    'resume',
    'required',
    'denied',
  ]) {
    testWidgets('startup version check after $scenario', (tester) async {
      var calls = 0;
      final container = ProviderContainer(
        overrides: [
          appUpdateCheckerProvider.overrideWithValue(() async {
            calls++;
            if (scenario == 'timeout') throw TimeoutException('deadline');
            throw DioException(
              requestOptions: RequestOptions(path: '/version'),
              type: scenario == 'denied'
                  ? DioExceptionType.badResponse
                  : DioExceptionType.connectionTimeout,
            );
          }),
        ],
      );
      try {
        final gate = container.read(appUpdateGateProvider.notifier);
        await gate.check(reason: 'startup');
        expect(calls, 1);
        expect(
          container.read(appUpdateGateProvider).phase,
          AppUpdateGatePhase.idle,
        );
        if (scenario == 'resume') await gate.check(reason: 'resume');
        if (scenario == 'required') {
          gate.requireFromServer({
            'code': 'APP_UPDATE_REQUIRED',
            'update': {
              'latestVersion': '1.2.26+57',
              'minVersion': '1.2.25+56',
              'downloadUrl': 'https://example.test/user.apk',
            },
          });
        }
        await tester.pump(const Duration(seconds: 15));
        await tester.pump(const Duration(minutes: 2));
        expect(calls, scenario == 'required' || scenario == 'denied' ? 1 : 2);
        if (scenario == 'required') {
          expect(
            container.read(appUpdateGateProvider).phase,
            AppUpdateGatePhase.required,
          );
        }
      } finally {
        container.dispose();
      }
    });
  }

  test('показывает необязательное обновление как banner state', () async {
    const update = UpdateInfo(
      latestVersion: '1.2.26+57',
      minVersion: '1.0.0',
      downloadUrl: 'https://example.test/user.apk',
      storeUrl: '',
      rustoreUrl: '',
      size: 100,
      sha256: '',
      changelog: 'Исправления',
      isForced: false,
    );
    final container = ProviderContainer(
      overrides: [
        appUpdateCheckerProvider.overrideWithValue(() async => update),
      ],
    );
    addTearDown(container.dispose);

    await container.read(appUpdateGateProvider.notifier).check(reason: 'test');

    final state = container.read(appUpdateGateProvider);
    expect(state.phase, AppUpdateGatePhase.optional);
    expect(state.update, same(update));
  });

  test(
    '426 всегда переводит приложение в required и обычная проверка не снимает блок',
    () async {
      final container = ProviderContainer(
        overrides: [
          appUpdateCheckerProvider.overrideWithValue(() async => null),
        ],
      );
      addTearDown(container.dispose);

      container.read(appUpdateGateProvider.notifier).requireFromServer({
        'code': 'APP_UPDATE_REQUIRED',
        'update': {
          'latestVersion': '1.2.26+57',
          'minVersion': '1.2.25+56',
          'downloadUrl': 'https://example.test/user.apk',
          'changelog': 'Обязательное обновление',
        },
      });

      expect(
        container.read(appUpdateGateProvider).phase,
        AppUpdateGatePhase.required,
      );
      expect(
        container.read(appUpdateGateProvider).update?.minVersion,
        '1.2.25+56',
      );
      expect(
        container.read(appUpdateGateProvider).update?.rustoreUrl,
        UpdateService.defaultRustoreUrl,
      );

      await container
          .read(appUpdateGateProvider.notifier)
          .check(reason: 'resume');
      expect(
        container.read(appUpdateGateProvider).phase,
        AppUpdateGatePhase.required,
      );
    },
  );

  test('закрытие optional banner сохраняет cooldown', () async {
    const update = UpdateInfo(
      latestVersion: '1.2.26+57',
      minVersion: '1.0.0',
      downloadUrl: 'https://example.test/user.apk',
      storeUrl: '',
      rustoreUrl: '',
      size: 0,
      sha256: '',
      changelog: '',
      isForced: false,
    );
    final container = ProviderContainer(
      overrides: [
        appUpdateCheckerProvider.overrideWithValue(() async => update),
      ],
    );
    addTearDown(container.dispose);

    await container.read(appUpdateGateProvider.notifier).check(reason: 'test');
    await container.read(appUpdateGateProvider.notifier).dismissOptional();
    await container
        .read(appUpdateGateProvider.notifier)
        .check(reason: 'resume');

    expect(
      container.read(appUpdateGateProvider).phase,
      AppUpdateGatePhase.idle,
    );
  });
}
