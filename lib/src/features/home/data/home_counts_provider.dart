import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/cache/stale_data_cache.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/demo_mode_provider.dart';

// Only requests from the same synchronous screen build share a response.
// Each tile keeps its original offline cache entry and refresh lifecycle.
final _homeRequestsProvider = Provider(
  (ref) => _HomeRequests(ref, ref.watch(apiClientProvider)),
);

class _HomeBatch {
  late final Future<Response<dynamic>> response;
  bool shared = false;
}

class _HomeRequests {
  _HomeRequests(this._owner, this.api);
  final Ref _owner;
  final ApiClient api;
  final _pending = <((String, String), String, int), _HomeBatch>{};
  // Cache capabilities only. A server update is picked up without restarting.
  final _legacyUntil = <(String, String), DateTime>{};

  Future<Response<dynamic>> get(String path, Map<String, dynamic> query) async {
    final endpoint = (api.activeBaseUrl, path);
    final legacyUntil = _legacyUntil[endpoint];
    if (legacyUntil != null && DateTime.now().isBefore(legacyUntil)) {
      return api.get(path, queryParameters: query);
    }

    // A refresh can reuse an in-flight read after the original tile is gone.
    // Only the shared owner and the signed-in session must still be valid.
    final session = StaleDataCache.sessionGeneration;
    void checkSession() {
      if (!_owner.mounted || session != StaleDataCache.sessionGeneration) {
        throw StateError('Home count session changed');
      }
    }

    final key = (endpoint, query['clientCode'] as String, session);
    final batch = _pending[key];
    if (batch == null) {
      final first = _HomeBatch();
      _pending[key] = first;
      first.response = Future.microtask(() {
        _pending.remove(key);
        checkSession();
        return api.get(
          path,
          queryParameters: {
            ...query,
            if (first.shared) 'includeHomeCounts': 'true',
          },
        );
      });
      return first.response;
    }

    batch.shared = true;
    final response = await batch.response;
    if (response.statusCode != 200) return response;
    final data = response.data;
    final counts = data is Map ? data['homeCounts'] : null;
    final total = counts is Map ? counts[query['statuses']] : null;
    if (total is int && total >= 0) {
      return Response<dynamic>(
        requestOptions: response.requestOptions,
        statusCode: 200,
        data: path == '/tracks'
            ? <String, dynamic>{'total': total}
            : <String, dynamic>{
                'pagination': <String, dynamic>{'total': total},
              },
      );
    }

    // Older servers ignore includeHomeCounts and return just the first tile.
    checkSession();
    if (data is Map && !data.containsKey('homeCounts')) {
      _legacyUntil[endpoint] = DateTime.now().add(const Duration(minutes: 5));
    }
    return api.get(path, queryParameters: query);
  }
}

// Home filters are separate from client switcher totals. The API counts all
// matching records, independently of the single record requested for the page.
final homeTracksCountProvider = FutureProvider.family<int, String>((
  ref,
  code,
) async {
  if (ref.watch(demoModeProvider)) return 0;
  final requests = ref.watch(_homeRequestsProvider);
  final query = {
    'clientCode': code,
    'take': 1,
    'projection': 'count',
    'statuses': 'in_warehouse',
  };
  final data = await StaleDataCache.getJson(
    ref: ref,
    cacheKey: StaleDataCache.buildKey('home_tracks_count', query),
    label: 'количество треков на складе',
    request: () => requests.get('/tracks', query),
  );
  return data['total'] as int? ?? 0;
});

// Count pending tracks on the server, never from the loaded digest page.
final homePendingTracksCountProvider = FutureProvider.family<int, String>((
  ref,
  code,
) async {
  if (ref.watch(demoModeProvider)) return 0;
  final requests = ref.watch(_homeRequestsProvider);
  final query = {
    'clientCode': code,
    'take': 1,
    'projection': 'count',
    'statuses': 'pending',
  };
  final data = await StaleDataCache.getJson(
    ref: ref,
    cacheKey: StaleDataCache.buildKey('home_pending_tracks_count', query),
    label: 'количество треков в ожидании',
    request: () => requests.get('/tracks', query),
  );
  return data['total'] as int? ?? 0;
});

final homeAssembliesCountProvider = FutureProvider.family<int, String>((
  ref,
  code,
) async {
  if (ref.watch(demoModeProvider)) return 0;
  final query = {
    'clientCode': code,
    'take': 1,
    'projection': 'count',
    'statuses': 'new,in_warehouse,in_assembly,shipped',
  };
  final data = await StaleDataCache.getJson(
    ref: ref,
    cacheKey: StaleDataCache.buildKey('home_assemblies_count', query),
    label: 'количество активных сборок',
    request: () =>
        ref.read(apiClientProvider).get('/assemblies', queryParameters: query),
  );
  return (data['pagination'] as Map<String, dynamic>?)?['total'] as int? ?? 0;
});

enum HomeAssemblyStage {
  warehouse('in_warehouse'),
  shipped('shipped'),
  arrived('arrived_terminal');

  const HomeAssemblyStage(this.status);
  final String status;
}

final homeAssemblyStageCountProvider = FutureProvider.autoDispose
    .family<int, (String, HomeAssemblyStage)>((ref, args) async {
      if (ref.watch(demoModeProvider)) return 0;
      final (code, stage) = args;
      final requests = ref.watch(_homeRequestsProvider);
      final query = {
        'clientCode': code,
        'take': 1,
        'projection': 'count',
        'statuses': stage.status,
      };
      final data = await StaleDataCache.getJson(
        ref: ref,
        cacheKey: StaleDataCache.buildKey('home_assembly_stage_count', query),
        label: 'количество сборок',
        request: () => requests.get('/assemblies', query),
      );
      return (data['pagination'] as Map<String, dynamic>)['total'] as int;
    });
