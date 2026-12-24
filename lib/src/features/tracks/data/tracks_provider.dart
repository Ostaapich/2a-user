import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http_parser/http_parser.dart';

import '../../../core/cache/stale_data_cache.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/demo_mode_provider.dart';
import '../../../core/services/realtime_list_refresh.dart';
import '../../shell/application/shell_branch_provider.dart';
import '../domain/track_item.dart';
import '../domain/product_price.dart';
import '../domain/photo_report_options.dart';
import '../../auth/data/auth_provider.dart';
import '../../loyalty/data/client_loyalty_api.dart';
import '../../loyalty/data/client_loyalty_provider.dart';

/// Загружает полный список треков клиента для экспорта, независимо от того,
/// сколько страниц пользователь успел открыть на экране.
Future<List<TrackItem>> fetchAllTracksForExport(
  ApiClient apiClient,
  String clientCode, {
  int batchSize = 200,
  int safetyLimit = 50000,
}) async {
  final tracks = <TrackItem>[];
  var skip = 0;

  while (tracks.length < safetyLimit) {
    final response = await apiClient.get(
      '/tracks',
      queryParameters: {
        'clientCode': clientCode,
        'take': batchSize,
        'skip': skip,
        'sortBy': 'createdAt',
      },
    );
    final payload = response.data as Map<String, dynamic>? ?? const {};
    final items = payload['data'] as List<dynamic>? ?? const [];
    final batch = items
        .whereType<Map<String, dynamic>>()
        .map(TrackItem.fromJson)
        .toList();

    tracks.addAll(batch);
    if (batch.isEmpty) break;

    final total = payload['total'] as int?;
    final hasMore = payload['hasMore'] as bool?;
    final isComplete =
        hasMore == false ||
        (total != null && tracks.length >= total) ||
        (hasMore == null && total == null && batch.length < batchSize);
    if (isComplete) break;

    skip += batch.length;
  }

  return tracks;
}

// ==================== Status Model ====================

/// Модель статуса из БД
class TrackStatus {
  final int id;
  final String type;
  final String code;
  final String nameRu;
  final String? nameZh;
  final String? color;
  final String? icon;
  final int sortOrder;
  final bool isActive;

  const TrackStatus({
    required this.id,
    required this.type,
    required this.code,
    required this.nameRu,
    this.nameZh,
    this.color,
    this.icon,
    required this.sortOrder,
    required this.isActive,
  });

  factory TrackStatus.fromJson(Map<String, dynamic> json) {
    return TrackStatus(
      id: json['id'] as int,
      type: json['type'] as String? ?? '',
      code: json['code'] as String? ?? '',
      nameRu: json['nameRu'] as String? ?? '',
      nameZh: json['nameZh'] as String?,
      color: json['color'] as String?,
      icon: json['icon'] as String?,
      sortOrder: json['sortOrder'] as int? ?? 0,
      isActive: json['isActive'] as bool? ?? true,
    );
  }
}

/// Провайдер для получения статусов из БД по типу сущности.
final statusesByTypeProvider = FutureProvider.family<List<TrackStatus>, String>(
  (ref, type) async {
    final apiClient = ref.read(apiClientProvider);

    try {
      final data = await StaleDataCache.getJson(
        ref: ref,
        cacheKey: StaleDataCache.buildKey('track_statuses', {'type': type}),
        label: 'статусы',
        request: () => apiClient.get(
          '/statuses',
          queryParameters: {'type': type, 'activeOnly': 'true'},
        ),
      );

      final statusesJson = data['data'] as List<dynamic>? ?? [];

      debugPrint(
        'statusesByTypeProvider($type): parsed ${statusesJson.length} statuses',
      );

      return statusesJson
          .map((json) => TrackStatus.fromJson(json as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('Error loading $type statuses: $e');
      return [];
    }
  },
);

/// Провайдер для получения статусов треков из БД
final trackStatusesProvider = statusesByTypeProvider('track');

/// Провайдер для получения статусов сборок из БД
final assemblyStatusesProvider = statusesByTypeProvider('assembly');

/// Провайдер для получения статусов фотоотчётов из БД
final photoRequestStatusesProvider = statusesByTypeProvider('photo_request');

/// Провайдер для получения статусов вопросов из БД
final questionStatusesProvider = statusesByTypeProvider('question');

// ==================== Paginated Tracks State ====================

/// Параметры фильтрации треков
class TracksFilterParams {
  final String clientCode;
  final String? statusCode; // код статуса из БД
  final String? assemblyStatusCode; // код статуса сборки из БД
  final String? search;
  final String? viewMode; // 'all', 'groups', 'singles'
  final String? productInfo; // 'filled', 'empty'
  final String? photoRequestStatus; // 'none' или код статуса
  final String? questionStatus; // 'none' или код статуса
  final String? assemblyDeliveryInfo; // 'filled', 'empty'
  final String sortBy; // 'createdAt' или 'updatedAt'

  const TracksFilterParams({
    required this.clientCode,
    this.statusCode,
    this.assemblyStatusCode,
    this.search,
    this.viewMode,
    this.productInfo,
    this.photoRequestStatus,
    this.questionStatus,
    this.assemblyDeliveryInfo,
    this.sortBy = 'createdAt',
  });

  // /tracks ranks exact numbers before prefixes and other text matches.
  // The grouped endpoint instead pages whole assemblies by date.
  bool get usesServerRanking =>
      viewMode != 'groups' && (search?.trim().isNotEmpty ?? false);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TracksFilterParams &&
          runtimeType == other.runtimeType &&
          clientCode == other.clientCode &&
          statusCode == other.statusCode &&
          assemblyStatusCode == other.assemblyStatusCode &&
          search == other.search &&
          viewMode == other.viewMode &&
          productInfo == other.productInfo &&
          photoRequestStatus == other.photoRequestStatus &&
          questionStatus == other.questionStatus &&
          assemblyDeliveryInfo == other.assemblyDeliveryInfo &&
          sortBy == other.sortBy;

  @override
  int get hashCode =>
      clientCode.hashCode ^
      statusCode.hashCode ^
      assemblyStatusCode.hashCode ^
      search.hashCode ^
      viewMode.hashCode ^
      productInfo.hashCode ^
      photoRequestStatus.hashCode ^
      questionStatus.hashCode ^
      assemblyDeliveryInfo.hashCode ^
      sortBy.hashCode;

  TracksFilterParams copyWith({
    String? clientCode,
    String? statusCode,
    String? assemblyStatusCode,
    String? search,
    String? viewMode,
    String? productInfo,
    String? photoRequestStatus,
    String? questionStatus,
    String? assemblyDeliveryInfo,
    String? sortBy,
    bool clearStatus = false,
    bool clearAssemblyStatus = false,
    bool clearSearch = false,
    bool clearProductInfo = false,
    bool clearPhotoRequestStatus = false,
    bool clearQuestionStatus = false,
    bool clearAssemblyDeliveryInfo = false,
  }) {
    return TracksFilterParams(
      clientCode: clientCode ?? this.clientCode,
      statusCode: clearStatus ? null : (statusCode ?? this.statusCode),
      assemblyStatusCode: clearAssemblyStatus
          ? null
          : (assemblyStatusCode ?? this.assemblyStatusCode),
      search: clearSearch ? null : (search ?? this.search),
      viewMode: viewMode ?? this.viewMode,
      productInfo: clearProductInfo ? null : (productInfo ?? this.productInfo),
      photoRequestStatus: clearPhotoRequestStatus
          ? null
          : (photoRequestStatus ?? this.photoRequestStatus),
      questionStatus: clearQuestionStatus
          ? null
          : (questionStatus ?? this.questionStatus),
      assemblyDeliveryInfo: clearAssemblyDeliveryInfo
          ? null
          : (assemblyDeliveryInfo ?? this.assemblyDeliveryInfo),
      sortBy: sortBy ?? this.sortBy,
    );
  }
}

/// Состояние пагинированного списка треков
class PaginatedTracksState {
  final List<TrackItem> tracks;
  final List<TrackAssembly> boxOnlyAssemblies;
  final int nextSkip;
  final bool isLoading;
  final bool hasMore;
  final int total;
  final String? error;
  final TracksFilterParams filters;

  const PaginatedTracksState({
    this.tracks = const [],
    this.boxOnlyAssemblies = const [],
    this.nextSkip = 0,
    this.isLoading = false,
    this.hasMore = true,
    this.total = 0,
    this.error,
    required this.filters,
  });

  PaginatedTracksState copyWith({
    List<TrackItem>? tracks,
    List<TrackAssembly>? boxOnlyAssemblies,
    int? nextSkip,
    bool? isLoading,
    bool? hasMore,
    int? total,
    String? error,
    TracksFilterParams? filters,
    bool clearError = false,
  }) {
    return PaginatedTracksState(
      tracks: tracks ?? this.tracks,
      boxOnlyAssemblies: boxOnlyAssemblies ?? this.boxOnlyAssemblies,
      nextSkip: nextSkip ?? this.nextSkip,
      isLoading: isLoading ?? this.isLoading,
      hasMore: hasMore ?? this.hasMore,
      total: total ?? this.total,
      error: clearError ? null : (error ?? this.error),
      filters: filters ?? this.filters,
    );
  }
}

/// Notifier для управления пагинированным списком треков
/// Использует Provider.family для создания экземпляров с разными фильтрами
class PaginatedTracksNotifier implements Listenable {
  final Ref _ref;
  static const int _pageSize = 50;
  static const int _maxPageSize = 200;

  PaginatedTracksState _state;
  PaginatedTracksState get state => _state;

  final List<void Function()> _listeners = [];

  late final RealtimeListRefresh _realtime;
  bool _silentRefreshInProgress = false;
  int _foregroundRevision = 0;

  static const _tracksTypes = {
    'tracks',
    'photo_requests',
    'questions',
    'assemblies',
  };

  PaginatedTracksNotifier(this._ref, TracksFilterParams initialFilters)
    : _state = PaginatedTracksState(filters: initialFilters, isLoading: true) {
    _realtime = RealtimeListRefresh(
      _ref,
      types: _tracksTypes,
      listenToBroadcasts: true,
      busy: () => _state.isLoading || _silentRefreshInProgress,
      refresh: () => loadInitial(silent: true),
    );
    // The screen can supply route filters synchronously on its first watch.
    // Non-widget callers still get an automatic first page.
    scheduleMicrotask(() {
      if (!_ref.mounted) return;
      _state = _state.copyWith(isLoading: false);
      unawaited(loadInitial());
    });
  }

  void seedInitialFilters(TracksFilterParams filters) {
    if (_foregroundRevision == 0 && _state.filters != filters) {
      assert(_state.filters.clientCode == filters.clientCode);
      _state = _state.copyWith(filters: filters);
    }
  }

  void dispose() => _realtime.setEnabled(false);

  void setRealtimeRefreshEnabled(bool enabled) => _realtime.setEnabled(enabled);

  ApiClient get _apiClient => _ref.read(apiClientProvider);

  @override
  void addListener(VoidCallback listener) {
    if (!_listeners.contains(listener)) {
      _listeners.add(listener);
    }
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
  }

  void _notifyListeners() {
    for (final listener in _listeners) {
      listener();
    }
  }

  void _updateState(PaginatedTracksState newState) {
    _state = newState;
    _notifyListeners();
    if (!newState.isLoading) _realtime.onIdle();
  }

  /// Загрузить начальную страницу
  /// [silent] - если true, не показывать индикатор загрузки (для фонового обновления)
  Future<void> loadInitial({bool silent = false}) async {
    if (_ref.read(demoModeProvider)) {
      _foregroundRevision++;
      _updateState(
        _state.copyWith(
          tracks: const <TrackItem>[],
          boxOnlyAssemblies: const <TrackAssembly>[],
          nextSkip: 0,
          total: 0,
          hasMore: false,
          isLoading: false,
          clearError: true,
        ),
      );
      return;
    }
    if (_state.isLoading) {
      if (silent) {
        _realtime.schedule();
      }
      return;
    }

    // При silent refresh не показываем loader и не очищаем текущие данные.
    // Загружаем столько же треков, сколько уже подгружено, чтобы сохранить
    // позицию скролла и пагинацию.
    if (silent) {
      await _refreshPagesSilently();
      return;
    }
    await _loadPage(take: _pageSize, reset: true);
  }

  Future<void> _refreshPagesSilently() async {
    if (_silentRefreshInProgress) return;
    _silentRefreshInProgress = true;
    final requestFilters = _state.filters;
    final foregroundRevision = _foregroundRevision;
    final refreshEpoch = _realtime.epoch;
    final prefetched = <int, Response<dynamic>>{};
    final take = _state.nextSkip > _pageSize ? _state.nextSkip : _pageSize;
    final tracks = <TrackItem>[];
    final assemblies = <TrackAssembly>[];
    final seenTrackIds = <Object>{};
    final seenAssemblyIds = <int>{};
    var skip = 0;
    var total = _state.total;
    var hasMore = true;

    try {
      do {
        final remaining = take - skip;
        final pageSize = remaining < _pageSize ? remaining : _pageSize;
        final page = await _fetchTracks(
          skip: skip,
          take: pageSize,
          filters: requestFilters,
          // Only singles have fixed offsets, with no assembly boundary to cross.
          request: skip > 0 && requestFilters.viewMode == 'singles'
              ? (query) => _readSinglePage(query, remaining, prefetched)
              : null,
        );
        if (!_ref.mounted ||
            refreshEpoch != _realtime.epoch ||
            _realtime.deferIfHidden()) {
          return;
        }
        if (_state.filters != requestFilters ||
            _foregroundRevision != foregroundRevision) {
          _realtime.schedule();
          return;
        }
        if (skip != 0 && total != page.total) {
          throw StateError('Track total changed during refresh');
        }
        if (page.tracks.any(
              (track) => !seenTrackIds.add(track.id ?? track.code),
            ) ||
            page.boxOnlyAssemblies.any(
              (assembly) => !seenAssemblyIds.add(assembly.id),
            )) {
          throw StateError('Track pages changed during refresh');
        }
        if (page.nextSkip == skip && skip < page.total) {
          throw StateError('Incomplete track refresh');
        }

        tracks.addAll(page.tracks);
        assemblies.addAll(page.boxOnlyAssemblies);
        // Grouped pages may exceed their requested size. The server cursor
        // accounts for both the tracks and the assemblies without tracks.
        skip = page.nextSkip;
        total = page.total;
        hasMore = page.hasMore;
      } while (skip < take && hasMore);

      _updateState(
        _state.copyWith(
          tracks: _orderDirectoryTracks(tracks, requestFilters),
          boxOnlyAssemblies: assemblies,
          nextSkip: skip,
          total: total,
          hasMore: hasMore,
          clearError: true,
        ),
      );
    } catch (e) {
      debugPrint('[TracksProvider] Silent refresh error: $e');
    } finally {
      _silentRefreshInProgress = false;
      _realtime.onIdle();
    }
  }

  /// Загрузить следующую страницу
  Future<void> loadMore({int pageSize = _pageSize}) async {
    if (_state.isLoading || !_state.hasMore) return;
    await _loadPage(take: pageSize.clamp(1, _maxPageSize), reset: false);
  }

  Future<void> _loadPage({required int take, required bool reset}) async {
    final requestFilters = _state.filters;
    final skip = reset ? 0 : _state.nextSkip;
    final foregroundRevision = ++_foregroundRevision;
    _updateState(
      _state.copyWith(
        isLoading: true,
        clearError: true,
        tracks: reset ? const [] : null,
        boxOnlyAssemblies: reset ? const [] : null,
        nextSkip: reset ? 0 : null,
        hasMore: reset ? true : null,
      ),
    );

    _TracksResult? result;
    String? error;
    try {
      result = await _fetchTracks(
        skip: skip,
        take: take,
        filters: requestFilters,
      );
    } catch (e) {
      error = e.toString();
    }
    if (!_ref.mounted) return;
    if (_state.filters != requestFilters ||
        _foregroundRevision != foregroundRevision) {
      _updateState(_state.copyWith(isLoading: false));
      await loadInitial();
      return;
    }
    if (result == null) {
      _updateState(_state.copyWith(error: error, isLoading: false));
      return;
    }

    final assembliesById = {
      for (final assembly in _state.boxOnlyAssemblies) assembly.id: assembly,
      for (final assembly in result.boxOnlyAssemblies) assembly.id: assembly,
    };
    _updateState(
      _state.copyWith(
        tracks: reset
            ? result.tracks
            : _orderDirectoryTracks([
                ..._state.tracks,
                ...result.tracks,
              ], requestFilters),
        boxOnlyAssemblies: assembliesById.values.toList(),
        nextSkip: result.nextSkip,
        total: result.total,
        hasMore: result.hasMore,
        isLoading: false,
      ),
    );
  }

  /// Обновить фильтры и перезагрузить
  Future<void> updateFilters(TracksFilterParams newFilters) async {
    // Сохраняем новые фильтры
    _updateState(_state.copyWith(filters: newFilters));
    // Перезагружаем с новыми фильтрами
    await loadInitial();
  }

  /// Обновить список (pull-to-refresh)
  Future<void> refresh() async {
    await loadInitial();
  }

  /// Обновляем строку сразу после подтверждённого PUT. Фильтры и пагинация
  /// остаются серверными, поэтому заодно обновляем загруженные страницы.
  void applySavedProducts(int trackId, List<ProductInfo> products) {
    final index = _state.tracks.indexWhere((track) => track.id == trackId);
    if (index != -1) {
      _foregroundRevision++;
      final tracks = List.of(_state.tracks);
      tracks[index] = tracks[index].withProducts(products);
      _updateState(_state.copyWith(tracks: tracks));
    }
    unawaited(loadInitial(silent: true));
  }

  /// Оптимистично удалить трек из локального стейта
  void removeTrackOptimistically(int trackId) {
    _foregroundRevision++;
    final updatedTracks = _state.tracks.where((t) => t.id != trackId).toList();
    final removedCount = _state.tracks.length - updatedTracks.length;
    _updateState(
      _state.copyWith(
        tracks: updatedTracks,
        nextSkip: _state.nextSkip - removedCount,
        total: _state.total > 0 ? _state.total - 1 : 0,
      ),
    );
  }

  // Fetch up to four pages together, but pass each through the normal cache
  // key so the next offline visit sees the same rows as the refreshed list.
  Future<Response<dynamic>> _readSinglePage(
    Map<String, dynamic> query,
    int remaining,
    Map<int, Response<dynamic>> prefetched,
  ) async {
    final offset = query['skip'] as int;
    final ready = prefetched.remove(offset);
    if (ready != null) return ready;
    final limit = remaining.clamp(1, _maxPageSize);
    final response = await _apiClient.get(
      '/tracks',
      queryParameters: {...query, 'take': limit},
    );
    final data = response.data as Map<String, dynamic>;
    final rows = data['data'] as List<dynamic>? ?? const [];
    if (rows.length <= _pageSize) return response;
    if (rows.length > limit) throw StateError('Oversized single track page');
    final total = data['total'] as int;
    for (var i = 0; i < rows.length; i += _pageSize) {
      final end = (i + _pageSize).clamp(0, rows.length);
      prefetched[offset + i] = Response<dynamic>(
        requestOptions: response.requestOptions,
        statusCode: response.statusCode,
        data: <String, dynamic>{
          ...data,
          'data': rows.sublist(i, end),
          'skip': offset + i,
          'take': end - i,
          'nextSkip': offset + end,
          'hasMore': offset + end < total,
        },
      );
    }
    return prefetched.remove(offset)!;
  }

  Future<_TracksResult> _fetchTracks({
    required int skip,
    required int take,
    TracksFilterParams? filters,
    Future<Response<dynamic>> Function(Map<String, dynamic>)? request,
  }) async {
    final requestFilters = filters ?? _state.filters;
    final queryParams = <String, dynamic>{
      'clientCode': requestFilters.clientCode,
      'take': take,
      'skip': skip,
      'sortBy': requestFilters.sortBy,
      'compact': 'assemblies-v1',
    };

    // Фильтр по статусу (код статуса из БД)
    if (requestFilters.statusCode != null &&
        requestFilters.statusCode!.isNotEmpty) {
      queryParams['status'] = requestFilters.statusCode;
    }

    if (requestFilters.assemblyStatusCode != null &&
        requestFilters.assemblyStatusCode!.isNotEmpty) {
      queryParams['assemblyStatus'] = requestFilters.assemblyStatusCode;
    }

    // Поиск
    if (requestFilters.search != null && requestFilters.search!.isNotEmpty) {
      queryParams['search'] = requestFilters.search;
    }

    // Фильтр по виду (сборки/одиночные)
    if (requestFilters.viewMode == 'groups') {
      // Треки в сборках - assemblyId не null
      queryParams['hasAssembly'] = 'true';
      queryParams['includeBoxOnlyAssemblies'] = 'true';
    } else if (requestFilters.viewMode == 'singles') {
      // Одиночные треки - без сборки
      queryParams['assemblyId'] = 'null';
    }

    if (requestFilters.productInfo != null &&
        requestFilters.productInfo!.isNotEmpty) {
      queryParams['productInfo'] = requestFilters.productInfo;
    }

    if (requestFilters.photoRequestStatus != null &&
        requestFilters.photoRequestStatus!.isNotEmpty) {
      queryParams['photoRequestStatus'] = requestFilters.photoRequestStatus;
    }

    if (requestFilters.questionStatus != null &&
        requestFilters.questionStatus!.isNotEmpty) {
      queryParams['questionStatus'] = requestFilters.questionStatus;
    }

    if (requestFilters.assemblyDeliveryInfo != null &&
        requestFilters.assemblyDeliveryInfo!.isNotEmpty) {
      queryParams['assemblyDeliveryInfo'] = requestFilters.assemblyDeliveryInfo;
    }

    if (kDebugMode) {
      debugPrint('Fetching tracks: $queryParams');
    }

    final data = await StaleDataCache.getJson(
      ref: _ref,
      cacheKey: StaleDataCache.buildKey('tracks_paginated', queryParams),
      label: 'треки',
      request: () =>
          request?.call(queryParams) ??
          _apiClient.get('/tracks', queryParameters: queryParams),
    );

    final tracksJson = data['data'] as List<dynamic>? ?? [];
    final total = data['total'] as int? ?? 0;

    final tracks = tracksJson.map((json) {
      final row = Map<String, dynamic>.from(json as Map<String, dynamic>);
      if (data['encoding'] == 'assemblies-v1') {
        final assemblyRef = row['assemblyRef'];
        if (assemblyRef != null) {
          final assembly =
              (data['assembliesById'] as Map<String, dynamic>?)?[assemblyRef
                  .toString()];
          if (assembly is! Map<String, dynamic>) {
            throw StateError('Missing compact assembly');
          }
          row['assembly'] = assembly;
        }
      }
      return TrackItem.fromJson(row);
    }).toList();

    final assembliesJson = requestFilters.viewMode == 'groups'
        ? data['boxOnlyAssemblies'] as List<dynamic>? ?? const []
        : const [];
    final boxOnlyAssemblies = assembliesJson
        .map((row) => TrackAssembly.fromJson(row as Map<String, dynamic>))
        .toList();
    final nextSkip =
        data['nextSkip'] as int? ??
        skip + tracks.length + boxOnlyAssemblies.length;
    final hasMore = data['nextSkip'] != null
        ? data['hasMore'] as bool? ?? nextSkip < total
        : nextSkip < total;
    if (nextSkip < skip || (hasMore && nextSkip == skip)) {
      throw StateError('Track page did not advance');
    }

    if (kDebugMode) {
      debugPrint('Fetched ${tracks.length} tracks, total: $total');
    }

    return _TracksResult(
      tracks: _orderDirectoryTracks(tracks, requestFilters),
      boxOnlyAssemblies: boxOnlyAssemblies,
      nextSkip: nextSkip,
      total: total,
      hasMore: hasMore,
    );
  }
}

class _TracksResult {
  final List<TrackItem> tracks;
  final List<TrackAssembly> boxOnlyAssemblies;
  final int nextSkip;
  final int total;
  final bool hasMore;

  const _TracksResult({
    required this.tracks,
    required this.boxOnlyAssemblies,
    required this.nextSkip,
    required this.total,
    required this.hasMore,
  });
}

/// Провайдер для пагинированного списка треков
/// Ключ - clientCode, фильтры обновляются через updateFilters
final paginatedTracksProvider = Provider.autoDispose
    .family<PaginatedTracksNotifier, String>((ref, clientCode) {
      final notifier = PaginatedTracksNotifier(
        ref,
        TracksFilterParams(clientCode: clientCode),
      );
      ref.listen<int>(
        activeShellBranchIndexProvider,
        (_, index) => notifier.setRealtimeRefreshEnabled(
          index == ShellBranchIndex.tracks,
        ),
        fireImmediately: true,
      );
      ref.onDispose(notifier.dispose);
      return notifier;
    });

// ==================== Legacy Providers (for compatibility) ====================

/// Параметры для получения списка треков
class TracksListParams {
  final String clientCode;
  final String? status;
  final String? search;
  final String? assemblyId; // 'null' для треков без сборки
  final int take;
  final int skip;

  const TracksListParams({
    required this.clientCode,
    this.status,
    this.search,
    this.assemblyId,
    this.take = 100,
    this.skip = 0,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TracksListParams &&
          runtimeType == other.runtimeType &&
          clientCode == other.clientCode &&
          status == other.status &&
          search == other.search &&
          assemblyId == other.assemblyId &&
          take == other.take &&
          skip == other.skip;

  @override
  int get hashCode =>
      clientCode.hashCode ^
      status.hashCode ^
      search.hashCode ^
      assemblyId.hashCode ^
      take.hashCode ^
      skip.hashCode;
}

/// Провайдер для получения списка треков с параметрами
final tracksListProvider =
    FutureProvider.family<List<TrackItem>, TracksListParams>((
      ref,
      params,
    ) async {
      final apiClient = ref.read(apiClientProvider);

      try {
        final queryParams = <String, dynamic>{
          'clientCode': params.clientCode,
          'take': params.take,
          'skip': params.skip,
          'sortBy': 'createdAt',
        };

        if (params.status != null && params.status!.isNotEmpty) {
          queryParams['status'] = params.status;
        }
        if (params.search != null && params.search!.isNotEmpty) {
          queryParams['search'] = params.search;
        }
        if (params.assemblyId != null) {
          queryParams['assemblyId'] = params.assemblyId;
        }

        final data = await StaleDataCache.getJson(
          ref: ref,
          cacheKey: StaleDataCache.buildKey('tracks_list', queryParams),
          label: 'треки',
          request: () => apiClient.get('/tracks', queryParameters: queryParams),
        );

        final tracksJson = data['data'] as List<dynamic>? ?? [];

        final tracks = tracksJson
            .map((json) => TrackItem.fromJson(json as Map<String, dynamic>))
            .toList();

        return _sortTracksByCreatedAtDesc(tracks);
      } catch (e) {
        debugPrint('Error loading tracks: $e');
        return [];
      }
    });

/// Провайдер для получения списка треков по коду клиента (простой)
final tracksSimpleListProvider = FutureProvider.family<List<TrackItem>, String>(
  (ref, clientCode) async {
    final apiClient = ref.read(apiClientProvider);

    try {
      final queryParams = {
        'clientCode': clientCode,
        'take': 100,
        'sortBy': 'createdAt',
      };
      final data = await StaleDataCache.getJson(
        ref: ref,
        cacheKey: StaleDataCache.buildKey('tracks_simple_list', queryParams),
        label: 'треки',
        request: () => apiClient.get('/tracks', queryParameters: queryParams),
      );

      final tracksJson = data['data'] as List<dynamic>? ?? [];

      final tracks = tracksJson
          .map((json) => TrackItem.fromJson(json as Map<String, dynamic>))
          .toList();

      return _sortTracksByCreatedAtDesc(tracks);
    } catch (e) {
      debugPrint('Error loading tracks: $e');
      return [];
    }
  },
);

/// Последние обновлённые треки для ленты на главной.
final tracksDigestProvider = FutureProvider.family<List<TrackItem>, String>((
  ref,
  clientCode,
) async {
  if (ref.watch(demoModeProvider)) return const <TrackItem>[];
  final apiClient = ref.read(apiClientProvider);

  try {
    const sortBy = 'updatedAt';
    final queryParams = {
      'clientCode': clientCode,
      'take': 10,
      'sortBy': sortBy,
    };
    final data = await StaleDataCache.getJson(
      ref: ref,
      cacheKey: StaleDataCache.buildKey('tracks_digest', queryParams),
      label: 'последние треки',
      request: () => apiClient.get('/tracks', queryParameters: queryParams),
    );

    final tracksJson = data['data'] as List<dynamic>? ?? [];

    final tracks = tracksJson
        .map((json) => TrackItem.fromJson(json as Map<String, dynamic>))
        .toList();

    return _sortTracksDesc(tracks, sortBy);
  } catch (e) {
    debugPrint('Error loading tracks digest: $e');
    rethrow;
  }
});

List<TrackItem> _sortTracksByCreatedAtDesc(List<TrackItem> tracks) {
  return _sortTracksDesc(tracks, 'createdAt');
}

List<TrackItem> _orderDirectoryTracks(
  List<TrackItem> tracks,
  TracksFilterParams filters,
) => filters.usesServerRanking
    ? tracks
    : _sortTracksDesc(tracks, filters.sortBy);

List<TrackItem> _sortTracksDesc(List<TrackItem> tracks, String sortBy) {
  return [...tracks]..sort((a, b) {
    final aDate = sortBy == 'updatedAt' ? a.updatedAt : a.createdAt;
    final bDate = sortBy == 'updatedAt' ? b.updatedAt : b.createdAt;
    final byDate = bDate.compareTo(aDate);
    if (byDate != 0) return byDate;
    return (b.id ?? 0).compareTo(a.id ?? 0);
  });
}

MediaType _mediaTypeForFileName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
    return MediaType('image', 'jpeg');
  }
  if (lower.endsWith('.png')) return MediaType('image', 'png');
  if (lower.endsWith('.gif')) return MediaType('image', 'gif');
  if (lower.endsWith('.webp')) return MediaType('image', 'webp');
  if (lower.endsWith('.heic')) return MediaType('image', 'heic');
  if (lower.endsWith('.heif')) return MediaType('image', 'heif');
  return MediaType('image', 'jpeg');
}

MediaType? _mediaTypeForMimeType(String? mimeType) {
  if (mimeType == null || mimeType.isEmpty || !mimeType.contains('/')) {
    return null;
  }
  final parts = mimeType.split('/');
  if (parts.length != 2 || parts[0].isEmpty || parts[1].isEmpty) return null;
  return MediaType(parts[0], parts[1]);
}

/// Провайдер количества треков для карточки на главном экране.
/// Считаются только треки в активной обработке: pending / in_warehouse / in_assembly.
final tracksCountProvider = FutureProvider.family<int, String>((
  ref,
  clientCode,
) async {
  if (ref.watch(demoModeProvider)) return 0;
  final apiClient = ref.read(apiClientProvider);

  try {
    final queryParams = {
      'clientCode': clientCode,
      'take': 1,
      'statuses': 'pending,in_warehouse,in_assembly',
    };
    final data = await StaleDataCache.getJson(
      ref: ref,
      cacheKey: StaleDataCache.buildKey('tracks_count', queryParams),
      label: 'количество треков',
      request: () => apiClient.get('/tracks', queryParameters: queryParams),
    );

    return data['total'] as int? ?? 0;
  } catch (e) {
    debugPrint('Error loading tracks count: $e');
    rethrow;
  }
});

/// Количество треков, созданных за последние 7 дней.
final tracksWeeklyCountProvider = FutureProvider.family<int, String>((
  ref,
  clientCode,
) async {
  final weekStart = _weekStart();
  if (ref.watch(demoModeProvider)) return 0;
  final apiClient = ref.read(apiClientProvider);

  try {
    final queryParams = {
      'clientCode': clientCode,
      'take': 1,
      'dateFrom': weekStart.toUtc().toIso8601String(),
      'sortBy': 'createdAt',
    };
    final data = await StaleDataCache.getJson(
      ref: ref,
      cacheKey: StaleDataCache.buildKey('tracks_weekly_count', {
        'clientCode': clientCode,
        'dateFromDay': weekStart.toUtc().toIso8601String().substring(0, 10),
      }),
      label: 'треки за неделю',
      request: () => apiClient.get('/tracks', queryParameters: queryParams),
    );

    return data['total'] as int? ?? 0;
  } catch (e) {
    debugPrint('Error loading weekly tracks count: $e');
    rethrow;
  }
});

DateTime _weekStart() => DateTime.now().subtract(const Duration(days: 7));

/// Провайдер для количества треков без сборки
final tracksWithoutAssemblyCountProvider = FutureProvider.family<int, String>((
  ref,
  clientCode,
) async {
  final apiClient = ref.read(apiClientProvider);

  try {
    final response = await apiClient.get(
      '/tracks',
      queryParameters: {
        'clientCode': clientCode,
        'assemblyId': 'null', // Треки без сборки
        'take': 1,
      },
    );

    if (response.statusCode == 200 && response.data != null) {
      final data = response.data as Map<String, dynamic>;
      return data['total'] as int? ?? 0;
    }
    return 0;
  } on DioException catch (e) {
    debugPrint('Error loading tracks without assembly count: $e');
    return 0;
  }
});

// ==================== API Mutations ====================

/// Сервис для API операций с треками
class TracksApiService {
  final Ref _ref;

  TracksApiService(this._ref);

  ApiClient get _apiClient => _ref.read(apiClientProvider);

  Future<TrackItem?> getTrackById(
    int trackId, {
    bool throwOnError = false,
  }) async {
    try {
      final response = await _apiClient.get('/tracks/$trackId');

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        final trackJson = data['data'] as Map<String, dynamic>?;
        if (trackJson == null) return null;
        return TrackItem.fromJson(trackJson);
      }
      return null;
    } on DioException catch (e) {
      if (throwOnError && e.response?.statusCode != 404) rethrow;
      debugPrint('Error loading track by id: $e');
      return null;
    }
  }

  Future<List<TrackItem>> fetchTracksForDeepLink({
    String? clientCode,
    String? assemblyId,
    String? search,
    int take = 200,
    bool throwOnError = false,
  }) async {
    try {
      final queryParams = <String, dynamic>{
        'take': take,
        'skip': 0,
        'sortBy': 'createdAt',
        if (clientCode != null && clientCode.isNotEmpty)
          'clientCode': clientCode,
        if (assemblyId != null && assemblyId.isNotEmpty)
          'assemblyId': assemblyId,
        if (search != null && search.isNotEmpty) 'search': search,
      };

      final response = await _apiClient.get(
        '/tracks',
        queryParameters: queryParams,
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data as Map<String, dynamic>;
        final tracksJson = data['data'] as List<dynamic>? ?? const [];
        final tracks = tracksJson
            .map((json) => TrackItem.fromJson(json as Map<String, dynamic>))
            .toList();
        return _sortTracksByCreatedAtDesc(tracks);
      }
      return [];
    } on DioException catch (e) {
      if (throwOnError) rethrow;
      debugPrint('Error loading tracks for deep link: $e');
      return [];
    }
  }

  String? lastPhotoRequestErrorCode;

  Future<PhotoReportOptions> photoReportOptions() async {
    final response = await _apiClient.get('/client/photo-report-options');
    final data = Map<String, dynamic>.from(response.data['data'] as Map);
    return PhotoReportOptions.fromJson(data);
  }

  /// Создать запрос фотоотчета
  Future<bool> createPhotoRequest({
    required int clientId,
    required int? clientCodeId,
    required int trackId,
    required String trackNumber,
    String? wish,
    String? reportType,
    String? expectedPriceUsd,
    String? loyaltyRewardType,
  }) async {
    lastPhotoRequestErrorCode = null;
    if (loyaltyRewardType != null) {
      final auth = _ref.read(authProvider);
      final agentId = auth.clientData?['agentId'];
      if (!auth.isLoggedIn || auth.clientId != clientId || agentId is! int) {
        lastPhotoRequestErrorCode = 'loyalty_identity_changed';
        return false;
      }
      try {
        await _ref
            .read(clientLoyaltyApiProvider)
            .redeem(
              agentId: agentId,
              clientId: clientId,
              trackId: trackId,
              rewardType: loyaltyRewardType,
              wish: wish ?? '',
              isCurrentIdentity: () {
                if (!_ref.mounted) return false;
                final current = _ref.read(authProvider);
                return current.isLoggedIn &&
                    current.clientId == clientId &&
                    current.clientData?['agentId'] == agentId;
              },
            );
        if (_ref.mounted) _ref.invalidate(clientLoyaltyProvider);
        return true;
      } on LoyaltyRequestException catch (error) {
        lastPhotoRequestErrorCode = error.code;
      } on DioException catch (error) {
        final body = error.response?.data;
        lastPhotoRequestErrorCode = body is Map
            ? body['code']?.toString() ?? 'loyalty_request_failed'
            : 'loyalty_request_failed';
      } catch (_) {
        lastPhotoRequestErrorCode = 'loyalty_request_failed';
      }
      return false;
    }
    try {
      debugPrint(
        'Creating photo request: clientId=$clientId, clientCodeId=$clientCodeId, trackId=$trackId, trackNumber=$trackNumber',
      );
      final response = await _apiClient.post(
        '/photo-requests',
        data: {
          'clientId': clientId,
          'clientCodeId': clientCodeId,
          'trackId': trackId,
          'trackNumber': trackNumber,
          'wish': wish,
          if (reportType != null) 'reportType': reportType,
          if (expectedPriceUsd != null) 'expectedPriceUsd': expectedPriceUsd,
        },
      );
      debugPrint('Photo request response: ${response.statusCode}');
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map) lastPhotoRequestErrorCode = body['code']?.toString();
      debugPrint('Error creating photo request: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Отменить запрос фотоотчета
  Future<bool> cancelPhotoRequest(int photoRequestId) async {
    try {
      debugPrint('Cancelling photo request: id=$photoRequestId');
      final response = await _apiClient.patch(
        '/photo-requests/$photoRequestId',
        data: {'status': 'cancelled'},
      );
      debugPrint('Cancel photo request response: ${response.statusCode}');
      final success = response.statusCode == 200;
      if (success && _ref.mounted) _ref.invalidate(clientLoyaltyProvider);
      return success;
    } on DioException catch (e) {
      debugPrint('Error cancelling photo request: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Обновить пожелание к фотоотчету
  Future<bool> updatePhotoWish(
    int photoRequestId,
    String wish, {
    String? reportType,
    String? expectedPriceUsd,
  }) async {
    lastPhotoRequestErrorCode = null;
    try {
      debugPrint('Updating photo wish: id=$photoRequestId, wish=$wish');
      final response = await _apiClient.patch(
        '/photo-requests/$photoRequestId',
        data: {
          'wish': wish,
          if (reportType != null) 'reportType': reportType,
          if (expectedPriceUsd != null) 'expectedPriceUsd': expectedPriceUsd,
        },
      );
      debugPrint('Update photo wish response: ${response.statusCode}');
      return response.statusCode == 200;
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map) lastPhotoRequestErrorCode = body['code']?.toString();
      debugPrint('Error updating photo wish: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Создать вопрос по треку
  Future<bool> createTrackQuestion({
    required int clientId,
    required int? clientCodeId,
    required int trackId,
    required String trackNumber,
    required String question,
    String? questionType,
  }) async {
    try {
      debugPrint(
        'Creating track question: clientId=$clientId, clientCodeId=$clientCodeId, trackId=$trackId, trackNumber=$trackNumber',
      );
      final response = await _apiClient.post(
        '/track-questions',
        data: {
          'clientId': clientId,
          'clientCodeId': clientCodeId,
          'trackId': trackId,
          'trackNumber': trackNumber,
          'question': question,
          if (questionType != null) 'questionType': questionType,
        },
      );
      debugPrint('Track question response: ${response.statusCode}');
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      debugPrint('Error creating track question: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Создать складскую задачу на перенос трека на другой код клиента.
  Future<bool> requestClientCodeTransfer({
    required int trackId,
    required int targetClientCodeId,
  }) async {
    try {
      debugPrint(
        'Requesting client code transfer: trackId=$trackId, targetClientCodeId=$targetClientCodeId',
      );
      final response = await _apiClient.post(
        '/client/tracks/$trackId/client-code-transfer',
        data: {'targetClientCodeId': targetClientCodeId},
      );
      debugPrint('Client code transfer response: ${response.statusCode}');
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      debugPrint('Error requesting client code transfer: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Оформить возврат трека
  Future<bool> createTrackReturn({
    required int trackId,
    required String returnCode,
    String? screenshotUrl,
    String? note,
  }) async {
    try {
      debugPrint(
        'Creating track return: trackId=$trackId, returnCode=$returnCode',
      );
      final response = await _apiClient.post(
        '/client/tracks/$trackId/return',
        data: {
          'returnCode': returnCode,
          if (screenshotUrl != null) 'screenshotUrl': screenshotUrl,
          if (note != null && note.isNotEmpty) 'note': note,
        },
      );
      debugPrint('Track return response: ${response.statusCode}');
      return response.statusCode == 200 || response.statusCode == 201;
    } on DioException catch (e) {
      debugPrint('Error creating track return: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  Future<TrackReturnInfo?> getTrackReturn(int trackId) async {
    try {
      final response = await _apiClient.get(
        '/client/tracks/$trackId/return',
        options: Options(
          validateStatus: (status) => status == 200 || status == 404,
        ),
      );
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200 || response.data is! Map) return null;
      return TrackReturnInfo.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      debugPrint('Error loading track return: $e');
      rethrow;
    }
  }

  Future<TrackReturnInfo?> updateTrackReturnCode({
    required int trackId,
    required String returnCode,
  }) async {
    try {
      final response = await _apiClient.patch(
        '/client/tracks/$trackId/return',
        data: {'returnCode': returnCode.trim()},
      );
      if (response.statusCode != 200 || response.data is! Map) return null;
      return TrackReturnInfo.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      debugPrint('Error updating track return code: $e');
      debugPrint('Response data: ${e.response?.data}');
      return null;
    }
  }

  /// Подтвердить выполненный возврат и окончательно удалить трек у клиента.
  Future<bool> confirmCompletedTrackReturn(int trackId) async {
    try {
      final response = await _apiClient.post(
        '/client/tracks/$trackId/return/confirm',
        data: {'acknowledgePermanentRemoval': true},
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error confirming completed track return: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Отменить вопрос
  Future<bool> cancelTrackQuestion(int questionId) async {
    try {
      debugPrint('Cancelling track question: id=$questionId');
      final response = await _apiClient.patch(
        '/track-questions/$questionId',
        data: {'status': 'cancelled'},
      );
      debugPrint('Cancel track question response: ${response.statusCode}');
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error cancelling track question: $e');
      debugPrint('Response data: ${e.response?.data}');
      return false;
    }
  }

  /// Возвращает все подтверждённые сервером позиции, включая их идентификаторы.
  Future<List<ProductInfo>?> updateProductInfo({
    required int trackId,
    int? productInfoId,
    required String productName,
    required int quantity,
    String? priceCny,
    bool clearPriceCny = false,
    File? imageFile,
    String? imageUrl,
  }) async {
    final price = normalizedProductPriceCny(priceCny);
    if (priceCny != null && price == null) {
      throw ArgumentError.value(priceCny, 'priceCny');
    }
    final uploadedImageUrl = imageFile == null
        ? imageUrl
        : await _uploadProductInfoImage(trackId, imageFile, productInfoId);
    if (imageFile != null && uploadedImageUrl == null) return null;

    bool matches(List<ProductInfo> rows) {
      final row = productInfoId == null
          ? rows.firstOrNull
          : rows.where((item) => item.id == productInfoId).firstOrNull;
      return row != null &&
          (row.name?.trim() ?? '') == productName.trim() &&
          row.quantity == quantity &&
          (price == null && !clearPriceCny || row.priceCny == price) &&
          (uploadedImageUrl == null || row.imageUrl == uploadedImageUrl);
    }

    try {
      final response = await _apiClient.put(
        '/tracks/$trackId',
        data: {
          'productInfo': {
            if (productInfoId != null) 'id': productInfoId,
            'name': productName,
            'quantity': quantity,
            if (price != null || clearPriceCny) 'priceCny': price,
            if (uploadedImageUrl != null) 'imageUrl': uploadedImageUrl,
          },
        },
      );
      if (response.statusCode != 200 && response.statusCode != 201) return null;
      if (response.data case {'data': {'productInfo': final List items}}) {
        final rows = items
            .whereType<Map<String, dynamic>>()
            .map(ProductInfo.fromJson)
            .toList(growable: false);
        return matches(rows) ? rows : null;
      }
    } on DioException catch (e) {
      if (e.response != null && (e.response!.statusCode ?? 0) < 500) rethrow;
      // Ответ мог потеряться после записи. Не отправляем повторный PUT.
      if (!_ref.mounted) return null;
      final rows = (await getTrackById(trackId))?.allProductInfos;
      if (rows != null && matches(rows)) return rows;
      rethrow;
    }
    if (!_ref.mounted) return null;
    final rows = (await getTrackById(trackId))?.allProductInfos;
    return rows != null && matches(rows) ? rows : null;
  }

  Future<String?> _uploadProductInfoImage(
    int trackId,
    File file,
    int? productInfoId,
  ) async {
    final filename = file.path.split(Platform.pathSeparator).last;
    final part = await MultipartFile.fromFile(
      file.path,
      filename: filename,
      contentType: _mediaTypeForFileName(filename),
    );
    return _attachProductImage(trackId, productInfoId, part);
  }

  Future<String?> uploadProductInfoImageFromBytes(
    int trackId,
    Uint8List bytes,
    String fileName, {
    String? mimeType,
    int? productInfoId,
  }) => _attachProductImage(
    trackId,
    productInfoId,
    MultipartFile.fromBytes(
      bytes,
      filename: fileName,
      contentType:
          _mediaTypeForMimeType(mimeType) ?? _mediaTypeForFileName(fileName),
    ),
  );

  Future<String?> _attachProductImage(
    int trackId,
    int? productInfoId,
    MultipartFile file,
  ) async {
    final response = await _apiClient.post(
      '/tracks/$trackId/product-info-image',
      data: FormData.fromMap({
        if (productInfoId != null) 'productInfoId': productInfoId,
        'file': file,
      }),
    );
    if (response.statusCode != 200 && response.statusCode != 201) return null;
    if (response.data case {'url': final String url} when url.isNotEmpty) {
      return url;
    }
    return null;
  }

  /// Добавить/обновить комментарий к треку (поле note)
  Future<bool> addTrackComment({
    required int trackId,
    required String comment,
  }) async {
    try {
      final response = await _apiClient.patch(
        '/tracks/$trackId',
        data: {'note': comment},
      );
      return response.statusCode == 200;
    } on DioException catch (e) {
      debugPrint('Error adding track comment: $e');
      return false;
    }
  }

  /// Удалить трек (только в статусе «В ожидании»)
  Future<bool> deleteTrack(int trackId) async {
    try {
      final response = await _apiClient.delete('/tracks/$trackId');
      final code = response.statusCode ?? 0;
      return code >= 200 && code < 300;
    } on DioException catch (e) {
      debugPrint('Error deleting track: $e');
      return false;
    }
  }
}

/// Провайдер для API сервиса треков
final tracksApiServiceProvider = Provider<TracksApiService>((ref) {
  return TracksApiService(ref);
});
