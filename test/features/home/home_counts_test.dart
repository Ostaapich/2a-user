import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/home_counts_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';

class _CountsApi extends ApiClient {
  bool grouped = false;
  Completer<void>? holdGrouped;
  @override
  String activeBaseUrl = 'https://primary.test';
  int calls = 0;
  final queries = <String, Map<String, dynamic>>{};
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    calls++;
    queries[path] = queryParameters!;
    if (queryParameters['includeHomeCounts'] == 'true' && holdGrouped != null) {
      await holdGrouped!.future;
    }
    return Response<T>(
      data:
          {
                'data': <dynamic>[],
                if (grouped && queryParameters['includeHomeCounts'] == 'true')
                  'homeCounts': {
                    'pending': queryParameters['clientCode'] == 'A' ? 0 : 3,
                    'shipped': 17,
                    'arrived_terminal': 32,
                  },
                'total': 1234,
                'pagination': {'total': 5678},
              }
              as T,
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final changeSession in [false, true]) {
    test(
      'refresh during a legacy home request, session change: $changeSession',
      () async {
        SharedPreferences.setMockInitialValues({});
        await StaleDataCache.clearAll();
        final hold = Completer<void>();
        final api = _CountsApi()..holdGrouped = hold;
        final container = ProviderContainer(
          retry: (_, _) => null,
          overrides: [apiClientProvider.overrideWithValue(api)],
        );
        addTearDown(container.dispose);
        final counts = [
          homeTracksCountProvider('A'),
          homePendingTracksCountProvider('A'),
          for (final stage in HomeAssemblyStage.values)
            homeAssemblyStageCountProvider(('A', stage)),
        ];
        for (final count in counts) {
          container.listen(count, (_, _) {});
        }
        await container.pump();
        expect(api.calls, 2);
        if (changeSession) await StaleDataCache.clearAll();
        for (final count in counts) {
          container.invalidate(count);
        }
        final results = Future.wait([
          for (final count in counts) container.read(count.future),
        ]);
        await container.pump();
        expect(api.calls, changeSession ? 4 : 2);
        hold.complete();
        expect(await results, [1234, 1234, 5678, 5678, 5678]);
        expect(api.calls, changeSession ? 7 : 5);
      },
    );
  }
  for (final grouped in [true, false]) {
    test(
      'concurrent Cargo totals stay scoped by code (grouped: $grouped)',
      () async {
        SharedPreferences.setMockInitialValues({});
        final api = _CountsApi()..grouped = grouped;
        final container = ProviderContainer(
          overrides: [apiClientProvider.overrideWithValue(api)],
        );
        addTearDown(container.dispose);
        final totals = await Future.wait([
          for (final code in ['A', 'B']) ...[
            container.read(homeTracksCountProvider(code).future),
            container.read(homePendingTracksCountProvider(code).future),
            for (final stage in HomeAssemblyStage.values)
              container.read(
                homeAssemblyStageCountProvider((code, stage)).future,
              ),
          ],
        ]);
        expect(api.calls, grouped ? 4 : 10);
        expect(totals, [
          for (final pending in [0, 3]) ...[
            1234,
            grouped ? pending : 1234,
            5678,
            grouped ? 17 : 5678,
            grouped ? 32 : 5678,
          ],
        ]);
      },
    );
  }

  test(
    'legacy refresh runs in parallel and does not disable other endpoints',
    () async {
      SharedPreferences.setMockInitialValues({});
      final api = _CountsApi();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      Future<List<int>> tracks(String code) => Future.wait([
        container.read(homeTracksCountProvider(code).future),
        container.read(homePendingTracksCountProvider(code).future),
      ]);
      expect(await tracks('A'), [1234, 1234]);
      expect(api.calls, 2);
      final next = tracks('B');
      // Both legacy requests started before either response could be awaited.
      expect(api.calls, 4);
      expect(await next, [1234, 1234]);
      api.grouped = true;
      expect(
        await Future.wait([
          for (final stage in HomeAssemblyStage.values)
            container.read(homeAssemblyStageCountProvider(('C', stage)).future),
        ]),
        [5678, 17, 32],
      );
      expect(api.calls, 5);
      api.activeBaseUrl = 'https://fallback.test';
      expect(await tracks('D'), [1234, 3]);
      expect(api.calls, 6);
    },
  );

  test('home counts use server totals and exact status filters', () async {
    SharedPreferences.setMockInitialValues({});
    final api = _CountsApi();
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    expect(await container.read(homeTracksCountProvider('TEST').future), 1234);
    expect(
      await container.read(homeAssembliesCountProvider('TEST').future),
      5678,
    );
    expect(await container.read(invoicesCountProvider('TEST').future), 1234);
    expect(api.queries['/tracks'], {
      'clientCode': 'TEST',
      'take': 1,
      'projection': 'count',
      'statuses': 'in_warehouse',
    });
    expect(
      await container.read(homePendingTracksCountProvider('TEST').future),
      1234,
    );
    expect(api.queries['/tracks'], {
      'clientCode': 'TEST',
      'take': 1,
      'projection': 'count',
      'statuses': 'pending',
    });
    expect(api.queries['/assemblies'], {
      'clientCode': 'TEST',
      'take': 1,
      'projection': 'count',
      'statuses': 'new,in_warehouse,in_assembly,shipped',
    });
    for (final (stage, status) in [
      (HomeAssemblyStage.warehouse, 'in_warehouse'),
      (HomeAssemblyStage.shipped, 'shipped'),
      (HomeAssemblyStage.arrived, 'arrived_terminal'),
    ]) {
      final provider = homeAssemblyStageCountProvider(('TEST', stage));
      final subscription = container.listen(provider, (_, _) {});
      expect(await container.read(provider.future), 5678);
      expect(api.queries['/assemblies'], {
        'clientCode': 'TEST',
        'take': 1,
        'projection': 'count',
        'statuses': status,
      });
      subscription.close();
    }
    expect(api.queries['/invoices'], {
      'clientCode': 'TEST',
      'take': 1,
      'projection': 'count',
      'status': 'unpaid',
    });
  });

  test(
    'home digests select the latest records by their displayed date',
    () async {
      SharedPreferences.setMockInitialValues({});
      final api = _CountsApi();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);

      await container.read(tracksDigestProvider('TEST').future);
      await container.read(invoicesDigestProvider('TEST').future);

      expect(api.queries['/tracks'], {
        'clientCode': 'TEST',
        'take': 10,
        'sortBy': 'updatedAt',
      });
      expect(api.queries['/invoices'], {
        'clientCode': 'TEST',
        'take': 10,
        'sortBy': 'createdAt',
      });
    },
  );
}
