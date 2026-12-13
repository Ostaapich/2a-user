import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/delta_sync_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/websocket_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/shell/application/shell_branch_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Pagination silent refresh', () {
    test('a page of box-only assemblies advances the grouped cursor', () async {
      final apiClient = _BoxOnlyAssemblyApiClient();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(apiClient)],
      );
      addTearDown(container.dispose);
      final provider = paginatedTracksProvider('BOX-TEST');
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      final notifier = container.read(provider);
      await _waitUntil(() => !notifier.state.isLoading);

      const groups = TracksFilterParams(
        clientCode: 'BOX-TEST',
        viewMode: 'groups',
      );
      await notifier.updateFilters(groups);
      expect(notifier.state.tracks, isEmpty);
      expect(notifier.state.boxOnlyAssemblies, hasLength(50));
      expect(notifier.state.boxOnlyAssemblies.first.boxes.single.id, 6911);
      expect(notifier.state.hasMore, isTrue);
      await notifier.loadMore();
      expect(apiClient.groupOffsets, [0, 50]);
      expect(notifier.state.tracks.single.id, 52);
      expect(notifier.state.boxOnlyAssemblies.last.id, 6961);
      expect(notifier.state.boxOnlyAssemblies, hasLength(51));
      expect(notifier.state.total, 52);
      expect(notifier.state.hasMore, isFalse);

      apiClient.groupOffsets.clear();
      await notifier.loadInitial(silent: true);
      expect(apiClient.groupOffsets, [0, 50]);
      expect(notifier.state.tracks.single.id, 52);
      expect(notifier.state.boxOnlyAssemblies, hasLength(51));
      expect(notifier.state.total, 52);

      await notifier.updateFilters(groups.copyWith(search: 'SB-2026-6911'));
      expect(notifier.state.tracks, isEmpty);
      expect(notifier.state.boxOnlyAssemblies.single.number, 'SB-2026-6911');
      expect(notifier.state.total, 1);
      expect(notifier.state.hasMore, isFalse);

      await notifier.updateFilters(groups.copyWith(viewMode: 'singles'));
      expect(notifier.state.tracks.single.id, 1);
      expect(notifier.state.boxOnlyAssemblies, isEmpty);
      expect(notifier.state.total, 1);
    });

    test(
      'a late grouped request error does not replace newer search',
      () async {
        final heldPage = Completer<void>();
        final apiClient = _BoxOnlyAssemblyApiClient(heldPage: heldPage.future);
        final container = ProviderContainer(
          overrides: [apiClientProvider.overrideWithValue(apiClient)],
        );
        addTearDown(container.dispose);
        final provider = paginatedTracksProvider('BOX-RACE');
        final subscription = container.listen(provider, (_, _) {});
        addTearDown(subscription.close);
        final notifier = container.read(provider);
        await _waitUntil(() => !notifier.state.isLoading);

        const groups = TracksFilterParams(
          clientCode: 'BOX-RACE',
          viewMode: 'groups',
        );
        final staleLoad = notifier.updateFilters(groups);
        await _waitUntil(() => apiClient.groupOffsets.isNotEmpty);
        await notifier.updateFilters(groups.copyWith(search: 'SB-2026-6911'));
        heldPage.completeError(StateError('Failed first grouped page'));
        await staleLoad;

        expect(apiClient.groupOffsets, [0, 0]);
        expect(notifier.state.error, isNull);
        expect(notifier.state.boxOnlyAssemblies.single.id, 6911);
        expect(notifier.state.hasMore, isFalse);
      },
    );

    test(
      'tracks refresh in bounded pages without truncating oversized groups',
      () async {
        final apiClient = _GroupedTracksApiClient();
        final ws = _FakeWebSocketService();
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            webSocketServiceProvider.overrideWithValue(ws),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(ws.dispose);
        final provider = paginatedTracksProvider('GROUP-TEST');
        final subscription = container.listen(provider, (_, _) {});
        addTearDown(subscription.close);
        final notifier = container.read(provider);
        await _waitUntil(() => notifier.state.tracks.length == 70);
        await notifier.loadMore();
        expect(notifier.state.tracks.length, 125);
        final ids = notifier.state.tracks.map((track) => track.id).toSet();
        apiClient.queries.clear();
        await notifier.loadInitial(silent: true);
        expect(apiClient.queries, [(0, 50), (70, 50)]);
        expect(notifier.state.tracks.map((track) => track.id).toSet(), ids);
        expect(notifier.state.tracks.length, 125);
        expect(notifier.state.total, 125);
        expect(notifier.state.hasMore, isFalse);
        expect(notifier.state.tracks.first.id, 125);
        expect(notifier.state.tracks.last.id, 1);
        expect(notifier.state.tracks.first.assembly?.number, 'ASM-COMPACT');
      },
    );

    test(
      'tracks keep loaded pages when silent refresh finishes late',
      () async {
        final apiClient = _TracksRaceApiClient();
        final ws = _FakeWebSocketService();
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            webSocketServiceProvider.overrideWithValue(ws),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(ws.dispose);

        final provider = paginatedTracksProvider('2A-TEST');
        final subscription = container.listen<PaginatedTracksNotifier>(
          provider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        final notifier = container.read(provider);
        await _waitUntil(() => notifier.state.tracks.length == 50);

        final silentRefresh = notifier.loadInitial(silent: true);
        await _waitUntil(() => apiClient.silentRefreshRequested);

        final loadMore = notifier.loadMore();
        await _waitUntil(() => apiClient.loadMoreRequested);

        apiClient.completeLoadMore();
        await loadMore;
        expect(notifier.state.tracks.length, 75);
        expect(notifier.state.hasMore, isFalse);

        apiClient.completeSilentRefresh();
        await silentRefresh;

        expect(notifier.state.tracks.length, 75);
        expect(notifier.state.hasMore, isFalse);
      },
    );

    test(
      'photos keep loaded pages when silent refresh finishes late',
      () async {
        final apiClient = _PhotosRaceApiClient();
        final ws = _FakeWebSocketService();
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            webSocketServiceProvider.overrideWithValue(ws),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(ws.dispose);
        container
            .read(activeShellBranchIndexProvider.notifier)
            .setIndex(ShellBranchIndex.photos);

        final provider = paginatedPhotosProvider('2A-TEST');
        final subscription = container.listen<PaginatedPhotosNotifier>(
          provider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        final notifier = container.read(provider);
        await _waitUntil(() => notifier.state.photos.length == 12);

        ws.emitDelta('tracks');
        await _waitUntil(() => apiClient.silentRefreshRequested);

        final loadMore = notifier.loadMore();
        await _waitUntil(() => apiClient.loadMoreRequested);

        apiClient.completeLoadMore();
        await loadMore;
        expect(notifier.state.photos.length, 24);
        expect(notifier.state.hasMore, isFalse);

        apiClient.completeSilentRefresh();
        await _waitUntil(() => apiClient.silentRefreshCompleted);

        expect(notifier.state.photos.length, 24);
        expect(notifier.state.hasMore, isFalse);
      },
    );

    test(
      'single tracks refresh the loaded window and preserve offline pages',
      () async {
        SharedPreferences.setMockInitialValues({});
        await StaleDataCache.clearAll();
        final api = _WindowApi()..hold.complete();
        final container = ProviderContainer(
          overrides: [apiClientProvider.overrideWithValue(api)],
        );
        addTearDown(container.dispose);
        final notifier = container
            .listen(paginatedTracksProvider('SINGLE'), (_, _) {})
            .read();
        notifier.seedInitialFilters(
          const TracksFilterParams(
            clientCode: 'SINGLE',
            viewMode: 'singles',
            statusCode: 'pending',
          ),
        );
        await _waitUntil(() => !notifier.state.isLoading);
        expect(api.calls, [(0, 50)]);
        expect(api.lastQuery, containsPair('assemblyId', 'null'));
        expect(api.lastQuery, containsPair('status', 'pending'));
        for (var i = 0; i < 9; i++) {
          await notifier.loadMore();
        }
        final ids = notifier.state.tracks.map((row) => row.id).toList();
        expect(ids, hasLength(500));
        api.calls.clear();
        api.updated = true;
        await notifier.loadInitial(silent: true);
        expect(api.calls, [(0, 50), (50, 200), (250, 200), (450, 50)]);
        expect(api.lastQuery, containsPair('status', 'pending'));
        expect(notifier.state.tracks.map((row) => row.id), ids);
        expect(notifier.state.nextSkip, 500);
        expect(notifier.state.hasMore, isFalse);
        await Future<void>.delayed(Duration.zero);
        api.offline = true;
        await notifier.refresh();
        await notifier.loadMore();
        await notifier.loadMore();
        expect(notifier.state.tracks, hasLength(150));
        expect(
          notifier.state.tracks.every((track) => track.code.startsWith('NEW-')),
          isTrue,
        );
      },
    );

    testWidgets('leaving tracks stops the page loop and return resyncs', (
      tester,
    ) async {
      final api = _WindowApi();
      final ws = _FakeWebSocketService();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          webSocketServiceProvider.overrideWithValue(ws),
        ],
      );
      addTearDown(ws.dispose);
      addTearDown(container.dispose);
      final tab = container.read(activeShellBranchIndexProvider.notifier);
      final notifier = container
          .listen(paginatedTracksProvider('WINDOW'), (_, _) {})
          .read();
      await tester.pump();
      await notifier.loadMore();
      await notifier.loadMore();
      final previous = notifier.state.tracks;
      expect(previous, hasLength(150));
      api.calls.clear();
      tab.setIndex(ShellBranchIndex.tracks);
      await tester.pump(const Duration(milliseconds: 501));
      expect(api.calls, [(0, 50)]);
      tab.setIndex(ShellBranchIndex.home);
      api.hold.complete();
      await tester.pump();
      expect(api.calls, [(0, 50)]);
      expect(notifier.state.tracks, same(previous));
      tab.setIndex(ShellBranchIndex.tracks);
      await tester.pump(const Duration(milliseconds: 501));
      await tester.pump(const Duration(seconds: 3));
      expect(notifier.state.tracks, isNot(same(previous)));
      expect(notifier.state.tracks, hasLength(150));
      expect(notifier.state.nextSkip, 150);
      expect(notifier.state.hasMore, isTrue);
      expect(api.calls.last, (100, 50));
    });

    for (final photos in [false, true]) {
      testWidgets(
        '${photos ? "photos" : "tracks"} consume a reconnect burst once per refresh window',
        (tester) async {
          final api = _VersionedListApi();
          final socket = _FakeWebSocketService();
          final container = _listContainer(api, socket);
          final tab = container.read(activeShellBranchIndexProvider.notifier);
          final active = photos
              ? ShellBranchIndex.photos
              : ShellBranchIndex.tracks;
          final type = photos ? 'photo_requests' : 'tracks';
          tab.setIndex(active);
          final ids = _watchIds(container, photos);
          await tester.pump();
          expect(ids(), isEmpty);
          tab.setIndex(ShellBranchIndex.home);
          api.version = 1;
          socket.emitDelta(type);
          await tester.pump(const Duration(seconds: 1));
          expect(api.calls, 1);
          tab.setIndex(active);
          socket._reconnected.add(null);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 700));
          expect(ids(), [1]);

          api.version = 2;
          socket.emitDelta(type);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 1550));
          api.version = 3;
          socket.emitDelta(type);
          socket.emitDelta(type);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));
          expect(ids(), [3]);
          await tester.pump(const Duration(seconds: 3));
          expect(api.calls, 3);
        },
      );

      testWidgets(
        '${photos ? "photos" : "tracks"} recover missed changes on return and bound continuous updates',
        (tester) async {
          final api = _VersionedListApi();
          final socket = _FakeWebSocketService();
          final container = _listContainer(api, socket);
          final tab = container.read(activeShellBranchIndexProvider.notifier);
          final active = photos
              ? ShellBranchIndex.photos
              : ShellBranchIndex.tracks;
          final type = photos ? 'photo_requests' : 'tracks';
          tab.setIndex(active);
          final ids = _watchIds(container, photos);
          await tester.pump();
          expect(ids(), isEmpty);
          tab.setIndex(ShellBranchIndex.home);
          api.version = 1;
          tab.setIndex(active);
          await tester.pump(const Duration(milliseconds: 500));
          expect(ids(), [1]);
          await tester.pump(const Duration(seconds: 3));
          for (var i = 2; i <= 6; i++) {
            api.version = i;
            socket.emitDelta(type);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 400));
          }
          expect(ids(), [6]);
          await tester.pump(const Duration(seconds: 3));
          expect(api.calls, 3);
        },
      );

      testWidgets(
        '${photos ? "photos" : "tracks"} wait for a slow read and apply a batch received during it',
        (tester) async {
          final api = _VersionedListApi();
          final socket = _FakeWebSocketService();
          final container = _listContainer(api, socket);
          final tab = container.read(activeShellBranchIndexProvider.notifier);
          final active = photos
              ? ShellBranchIndex.photos
              : ShellBranchIndex.tracks;
          final type = photos ? 'photo_requests' : 'tracks';
          tab.setIndex(active);
          final ids = _watchIds(container, photos);
          await tester.pump();
          api.version = 1;
          final gate = api.hold = Completer<void>();
          socket.emitDelta(type);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(api.calls, 2);
          api.version = 2;
          final old = DateTime.utc(2020);
          final batch = DeltaBatchEvent(
            type: type,
            items: [
              DeltaEvent(
                type: type,
                action: 'updated',
                id: '1',
                timestamp: old,
              ),
            ],
            timestamp: old,
          );
          socket.batches.add(batch);
          socket.batches.add(batch);
          await tester.pump();
          await tester.pump(const Duration(seconds: 3));
          expect(api.calls, 2);
          gate.complete();
          await tester.pump();
          expect(ids(), [2]);
          await tester.pump(const Duration(seconds: 3));
          expect(api.calls, 3);

          api.version = 3;
          final previous = api.hold = Completer<void>();
          socket.emitDelta(type);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expect(api.calls, 4);
          tab.setIndex(ShellBranchIndex.home);
          tab.setIndex(active);
          api.version = 4;
          previous.complete();
          await tester.pump();
          expect(ids(), [2]);
          await tester.pump(const Duration(milliseconds: 500));
          expect(ids(), [4]);
          expect(api.calls, 5);
        },
      );

      testWidgets(
        'visible ${photos ? "photos" : "tracks"} tab defers background deltas until resume',
        (tester) async {
          final tracksApi = _TracksCountingApiClient();
          final photosApi = _PhotosCountingApiClient();
          int reads() =>
              photos ? photosApi.photosRequests : tracksApi.tracksRequests;
          final socket = _FakeWebSocketService();
          final container = ProviderContainer(
            overrides: [
              apiClientProvider.overrideWithValue(
                photos ? photosApi : tracksApi,
              ),
              webSocketServiceProvider.overrideWithValue(socket),
            ],
          );
          addTearDown(socket.dispose);
          addTearDown(container.dispose);
          final lifecycle = tester.binding.handleAppLifecycleStateChanged;
          lifecycle(AppLifecycleState.resumed);
          container
              .read(activeShellBranchIndexProvider.notifier)
              .setIndex(
                photos ? ShellBranchIndex.photos : ShellBranchIndex.tracks,
              );
          if (photos) {
            container.listen(paginatedPhotosProvider('TEST'), (_, _) {});
          } else {
            container.listen(paginatedTracksProvider('TEST'), (_, _) {});
          }
          await tester.pump();
          expect(reads(), 1);
          final delta = photos ? 'photo_requests' : 'tracks';
          socket.emitDelta(delta);
          await tester.pump();
          lifecycle(AppLifecycleState.inactive);
          lifecycle(AppLifecycleState.hidden);
          await tester.pump(const Duration(seconds: 1));
          socket.emitDelta(delta);
          await tester.pump(const Duration(seconds: 2));
          expect(reads(), 1);
          lifecycle(AppLifecycleState.inactive);
          lifecycle(AppLifecycleState.resumed);
          await tester.pump(const Duration(seconds: 1));
          expect(reads(), 2);
        },
      );
    }

    test(
      'tracks ignore websocket refresh while shell branch is inactive',
      () async {
        final apiClient = _TracksCountingApiClient();
        final ws = _FakeWebSocketService();
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            webSocketServiceProvider.overrideWithValue(ws),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(ws.dispose);

        final provider = paginatedTracksProvider('2A-TEST');
        final subscription = container.listen<PaginatedTracksNotifier>(
          provider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        final notifier = container.read(provider);
        await _waitUntil(() => notifier.state.tracks.length == 50);
        expect(apiClient.tracksRequests, 1);

        ws.emitDelta('tracks');
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(apiClient.tracksRequests, 1);

        container
            .read(activeShellBranchIndexProvider.notifier)
            .setIndex(ShellBranchIndex.tracks);
        await _waitUntil(() => apiClient.tracksRequests == 2);

        container
            .read(activeShellBranchIndexProvider.notifier)
            .setIndex(ShellBranchIndex.home);
        ws.emitDelta('tracks');
        await Future<void>.delayed(const Duration(milliseconds: 700));

        expect(apiClient.tracksRequests, 2);
      },
    );

    test(
      'photos ignore websocket refresh while shell branch is inactive',
      () async {
        final apiClient = _PhotosCountingApiClient();
        final ws = _FakeWebSocketService();
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            webSocketServiceProvider.overrideWithValue(ws),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(ws.dispose);

        final provider = paginatedPhotosProvider('2A-TEST');
        final subscription = container.listen<PaginatedPhotosNotifier>(
          provider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        final notifier = container.read(provider);
        await _waitUntil(() => notifier.state.photos.length == 12);
        expect(apiClient.photosRequests, 1);

        ws.emitDelta('photo_requests');
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(apiClient.photosRequests, 1);

        container
            .read(activeShellBranchIndexProvider.notifier)
            .setIndex(ShellBranchIndex.photos);
        await _waitUntil(() => apiClient.photosRequests == 2);

        container
            .read(activeShellBranchIndexProvider.notifier)
            .setIndex(ShellBranchIndex.home);
        ws.emitDelta('photo_requests');
        await Future<void>.delayed(const Duration(milliseconds: 700));

        expect(apiClient.photosRequests, 2);
      },
    );

    test(
      'invoice list ignores delta invalidation while shell branch is inactive',
      () async {
        final apiClient = _InvoicesCountingApiClient();
        final ws = _FakeWebSocketService();
        final container = ProviderContainer(
          overrides: [
            apiClientProvider.overrideWithValue(apiClient),
            webSocketServiceProvider.overrideWithValue(ws),
          ],
        );
        addTearDown(container.dispose);
        addTearDown(ws.dispose);

        container.read(deltaSyncProvider);
        final provider = invoicesListProvider('2A-TEST');
        final subscription = container.listen(
          provider,
          (_, _) {},
          fireImmediately: true,
        );
        addTearDown(subscription.close);

        expect(
          (await container.read(provider.future)).single.clientCode,
          '2A-TEST',
        );
        expect(apiClient.invoiceListRequests, 1);

        ws.emitDelta('invoices');
        await Future<void>.delayed(const Duration(milliseconds: 700));
        expect(apiClient.invoiceListRequests, 1);

        container
            .read(activeShellBranchIndexProvider.notifier)
            .setIndex(ShellBranchIndex.invoices);
        ws.emitDelta('invoices');
        await _waitUntil(() => apiClient.invoiceListRequests == 2);
        expect((await container.read(provider.future)).single.id, 'INV-1');
      },
    );
  });
}

Future<void> _waitUntil(
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 2),
}) async {
  final stopwatch = Stopwatch()..start();
  while (stopwatch.elapsed < timeout) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  fail('Condition was not met in time');
}

class _BoxOnlyAssemblyApiClient extends ApiClient {
  final groupOffsets = <int>[];
  final Future<void>? heldPage;

  _BoxOnlyAssemblyApiClient({this.heldPage});

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/tracks');
    final query = queryParameters!;
    if (query['hasAssembly'] != 'true') {
      expect(query, isNot(contains('includeBoxOnlyAssemblies')));
      return _response<T>(path, _tracksPayload(1, 1, total: 1));
    }

    expect(query['includeBoxOnlyAssemblies'], 'true');
    final skip = query['skip'] as int;
    groupOffsets.add(skip);
    if (query['search'] == 'SB-2026-6911') {
      return _response<T>(path, {
        ..._tracksPayload(0, -1, total: 1),
        'boxOnlyAssemblies': [_assembly(6911)],
        'nextSkip': 1,
        'hasMore': false,
      });
    }
    if (skip == 0) {
      await heldPage;
      return _response<T>(path, {
        ..._tracksPayload(0, -1, total: 52),
        'boxOnlyAssemblies': [
          for (var id = 6911; id < 6961; id++) _assembly(id),
        ],
        'nextSkip': 50,
        'hasMore': true,
      });
    }
    return _response<T>(path, {
      ..._tracksPayload(52, 52, total: 52),
      'boxOnlyAssemblies': [_assembly(6961)],
      'nextSkip': 52,
      'hasMore': false,
    });
  }

  Map<String, dynamic> _assembly(int id) => {
    'id': id,
    'number': 'SB-2026-$id',
    'status': 'shipped',
    'trackCount': 0,
    'boxes': [
      {'id': id, 'number': 1},
    ],
  };
}

class _GroupedTracksApiClient extends ApiClient {
  final queries = <(int, int)>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final skip = queryParameters!['skip'] as int;
    final take = queryParameters['take'] as int;
    queries.add((skip, take));
    expect(queryParameters['compact'], 'assemblies-v1');
    final payload = skip == 0
        ? _tracksPayload(1, 70, total: 125)
        : _tracksPayload(71, 125, total: 125);
    payload['encoding'] = 'assemblies-v1';
    payload['assembliesById'] = {
      '42': {'id': 42, 'number': 'ASM-COMPACT', 'status': 'new'},
    };
    for (final row in payload['data'] as List) {
      (row as Map)['assemblyRef'] = 42;
    }
    // Mirrors the API returning whole groups beyond the requested page size.
    return _response<T>(path, payload);
  }
}

class _TracksRaceApiClient extends ApiClient {
  int _firstPageRequests = 0;
  bool silentRefreshRequested = false;
  bool silentRefreshCompleted = false;
  bool loadMoreRequested = false;

  final _silentRefresh = Completer<Response<dynamic>>();
  final _loadMore = Completer<Response<dynamic>>();

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/tracks') {
      throw StateError('Unexpected path: $path');
    }

    final skip = queryParameters?['skip'] as int?;
    final take = queryParameters?['take'] as int?;

    if (skip == 0 && take == 50) {
      _firstPageRequests += 1;
      if (_firstPageRequests == 1) {
        return _response<T>(path, _tracksPayload(1, 50, total: 75));
      }
      silentRefreshRequested = true;
      final response = await _silentRefresh.future;
      silentRefreshCompleted = true;
      return _castResponse<T>(response);
    }

    if (skip == 50 && take == 50) {
      loadMoreRequested = true;
      return _castResponse<T>(await _loadMore.future);
    }

    throw StateError('Unexpected tracks query: $queryParameters');
  }

  void completeSilentRefresh() {
    _silentRefresh.complete(
      _response<dynamic>('/tracks', _tracksPayload(1, 50, total: 75)),
    );
  }

  void completeLoadMore() {
    _loadMore.complete(
      _response<dynamic>('/tracks', _tracksPayload(51, 75, total: 75)),
    );
  }
}

class _PhotosRaceApiClient extends ApiClient {
  int _firstPageRequests = 0;
  bool silentRefreshRequested = false;
  bool silentRefreshCompleted = false;
  bool loadMoreRequested = false;

  final _silentRefresh = Completer<Response<dynamic>>();
  final _loadMore = Completer<Response<dynamic>>();

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/photos') {
      throw StateError('Unexpected path: $path');
    }

    final skip = queryParameters?['skip'] as int?;
    final take = queryParameters?['take'] as int?;

    if (skip == 0 && take == 12) {
      _firstPageRequests += 1;
      if (_firstPageRequests == 1) {
        return _response<T>(path, _photosPayload(1, 12, total: 24));
      }
      silentRefreshRequested = true;
      final response = await _silentRefresh.future;
      silentRefreshCompleted = true;
      return _castResponse<T>(response);
    }

    if (skip == 12 && take == 12) {
      loadMoreRequested = true;
      return _castResponse<T>(await _loadMore.future);
    }

    throw StateError('Unexpected photos query: $queryParameters');
  }

  void completeSilentRefresh() {
    _silentRefresh.complete(
      _response<dynamic>('/photos', _photosPayload(1, 12, total: 24)),
    );
  }

  void completeLoadMore() {
    _loadMore.complete(
      _response<dynamic>('/photos', _photosPayload(13, 24, total: 24)),
    );
  }
}

class _WindowApi extends ApiClient {
  final calls = <(int, int)>[];
  final hold = Completer<void>();
  int firstPages = 0;
  bool updated = false;
  bool offline = false;
  Map<String, dynamic>? lastQuery;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final skip = queryParameters!['skip'] as int;
    final take = queryParameters['take'] as int;
    calls.add((skip, take));
    lastQuery = queryParameters;
    if (skip == 0 && ++firstPages == 2) await hold.future;
    if (offline) throw TimeoutException('test offline');
    final data = _tracksPayload(skip + 1, skip + take, total: 500);
    if (updated) {
      for (final row in data['data'] as List) {
        row['trackNumber'] = 'NEW-${row['id']}';
      }
    }
    return _response<T>(path, data);
  }
}

ProviderContainer _listContainer(
  _VersionedListApi api,
  _FakeWebSocketService socket,
) {
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      staleDataCacheEnabledProvider.overrideWithValue(false),
      webSocketServiceProvider.overrideWithValue(socket),
    ],
  );
  addTearDown(socket.dispose);
  addTearDown(container.dispose);
  return container;
}

Iterable<int?> Function() _watchIds(ProviderContainer container, bool photos) {
  if (photos) {
    final list = container
        .listen(paginatedPhotosProvider('TEST'), (_, _) {})
        .read();
    return () => list.state.photos.map((item) => item.id);
  }
  final list = container
      .listen(paginatedTracksProvider('TEST'), (_, _) {})
      .read();
  return () => list.state.tracks.map((item) => item.id);
}

class _VersionedListApi extends ApiClient {
  Completer<void>? hold;
  int version = 0;
  int calls = 0;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    calls++;
    final snapshot = version;
    final gate = hold;
    hold = null;
    if (gate != null) await gate.future;
    final total = snapshot == 0 ? 0 : 1;
    final payload = path == '/tracks' ? _tracksPayload : _photosPayload;
    return _response<T>(
      path,
      payload(snapshot, snapshot + total - 1, total: total),
    );
  }
}

class _TracksCountingApiClient extends ApiClient {
  int tracksRequests = 0;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/tracks') {
      throw StateError('Unexpected path: $path');
    }

    tracksRequests += 1;
    return _response<T>(path, _tracksPayload(1, 50, total: 50));
  }
}

class _PhotosCountingApiClient extends ApiClient {
  int photosRequests = 0;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/photos') {
      throw StateError('Unexpected path: $path');
    }

    photosRequests += 1;
    return _response<T>(path, _photosPayload(1, 12, total: 12));
  }
}

class _InvoicesCountingApiClient extends ApiClient {
  int invoiceListRequests = 0;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/invoices') {
      throw StateError('Unexpected path: $path');
    }

    invoiceListRequests += 1;
    return _response<T>(path, _invoicesPayload());
  }
}

class _FakeWebSocketService extends WebSocketService {
  _FakeWebSocketService() : super(serverUrl: 'http://localhost');

  final batches = StreamController<DeltaBatchEvent>.broadcast();
  @override
  Stream<DeltaBatchEvent> get deltaBatches => batches.stream;

  final _deltas = StreamController<DeltaEvent>.broadcast();
  final _dataChanged = StreamController<Map<String, dynamic>>.broadcast();
  final _reconnected = StreamController<void>.broadcast();

  @override
  Stream<DeltaEvent> get deltas => _deltas.stream;

  @override
  Stream<Map<String, dynamic>> get dataChanged => _dataChanged.stream;

  @override
  Stream<void> get reconnected => _reconnected.stream;

  void emitDelta(String type) {
    _deltas.add(
      DeltaEvent(
        type: type,
        action: 'updated',
        id: '1',
        timestamp: DateTime.now(),
      ),
    );
  }

  @override
  void dispose() {
    batches.close();
    _deltas.close();
    _dataChanged.close();
    _reconnected.close();
  }
}

Response<T> _response<T>(String path, Map<String, dynamic> data) {
  return Response<T>(
    data: data as T,
    statusCode: 200,
    requestOptions: RequestOptions(path: path),
  );
}

Response<T> _castResponse<T>(Response<dynamic> response) {
  return Response<T>(
    data: response.data as T,
    statusCode: response.statusCode,
    requestOptions: response.requestOptions,
  );
}

Map<String, dynamic> _tracksPayload(
  int startId,
  int endId, {
  required int total,
}) {
  return {
    'data': [
      for (var id = startId; id <= endId; id++)
        {
          'id': id,
          'trackNumber': 'TRK$id',
          'status': 'pending',
          'createdAt': DateTime(2026, 1, 1, 0, id).toIso8601String(),
          'updatedAt': DateTime(2026, 1, 1, 0, id).toIso8601String(),
          'photos': <dynamic>[],
          'productInfo': <dynamic>[],
          'photoRequests': <dynamic>[],
          'questions': <dynamic>[],
          'statusHistory': <dynamic>[],
        },
    ],
    'total': total,
  };
}

Map<String, dynamic> _photosPayload(
  int startId,
  int endId, {
  required int total,
}) {
  return {
    'data': [
      for (var id = startId; id <= endId; id++)
        {
          'id': id,
          'url': '/uploads/photo-$id.jpg',
          'createdAt': DateTime(2026, 1, 1, 0, id).toIso8601String(),
        },
    ],
    'total': total,
  };
}

Map<String, dynamic> _invoicesPayload() {
  return {
    'data': [
      {
        'id': 'INV-1',
        'invoiceNumber': 'INV-1',
        'status': 'unpaid',
        'clientCode': {'id': 1, 'code': '2A-TEST'},
        'totalCostUsd': 10,
        'totalCostCny': 0,
        'totalCostRub': 0,
        'createdAt': DateTime(2026).toIso8601String(),
        'updatedAt': DateTime(2026).toIso8601String(),
      },
    ],
    'total': 1,
  };
}
