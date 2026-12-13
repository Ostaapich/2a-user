import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../data/fake_search_repository.dart';
import '../domain/search_result.dart';

String trackBindingRequestErrorMessage(
  TrackBindingRequestErrorCode? code, {
  required bool isZh,
}) {
  return switch (code ?? TrackBindingRequestErrorCode.unknown) {
    TrackBindingRequestErrorCode.trackNotFound =>
      isZh
          ? '未找到该运单，请重新搜索。'
          : 'Трек больше не найден. Выполните поиск ещё раз.',
    TrackBindingRequestErrorCode.trackNotAvailable =>
      isZh
          ? '该运单已绑定或不再可申请。'
          : 'Трек уже привязан или больше недоступен для заявки.',
    TrackBindingRequestErrorCode.requestExists =>
      isZh ? '该运单的绑定申请已发送。' : 'Запрос на привязку этого трека уже отправлен.',
    TrackBindingRequestErrorCode.clientCodeRequired ||
    TrackBindingRequestErrorCode.clientCodeNotOwned ||
    TrackBindingRequestErrorCode.clientCodeMismatch =>
      isZh
          ? '当前客户代码不可用，请刷新账户数据后重试。'
          : 'Текущий код клиента недоступен. Обновите данные и попробуйте снова.',
    TrackBindingRequestErrorCode.proofRequired =>
      isZh ? '请先上传物流证明。' : 'Сначала загрузите подтверждение логистики.',
    TrackBindingRequestErrorCode.unauthorized =>
      isZh
          ? '会话已过期，请重新登录。'
          : 'Сессия устарела. Войдите заново и повторите попытку.',
    TrackBindingRequestErrorCode.unknown =>
      isZh
          ? '发送申请失败，请稍后重试。'
          : 'Не удалось отправить запрос. Попробуйте ещё раз.',
  };
}

class NoCodeCatalogState {
  const NoCodeCatalogState({
    this.items = const [],
    this.total = 0,
    this.hasMore = false,
    this.query = '',
    this.hasOwnMatch = false,
    this.isLoadingMore = false,
    this.loadMoreError,
  });

  final List<SearchResult> items;
  final int total;
  final bool hasMore;
  final String query;
  final bool hasOwnMatch;
  final bool isLoadingMore;
  final Object? loadMoreError;

  NoCodeCatalogState copyWith({
    List<SearchResult>? items,
    int? total,
    bool? hasMore,
    String? query,
    bool? isLoadingMore,
    Object? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return NoCodeCatalogState(
      items: items ?? this.items,
      total: total ?? this.total,
      hasMore: hasMore ?? this.hasMore,
      query: query ?? this.query,
      hasOwnMatch: hasOwnMatch,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      loadMoreError: clearLoadMoreError
          ? null
          : loadMoreError ?? this.loadMoreError,
    );
  }
}

final searchControllerProvider =
    AsyncNotifierProvider<SearchController, NoCodeCatalogState>(
      SearchController.new,
    );

final trackNoCodeFallbackProvider = AsyncNotifierProvider.autoDispose
    .family<
      SearchController,
      NoCodeCatalogState,
      ({int clientId, String clientCode, String? domain, String query})
    >(
      (scope) => SearchController(fallbackQuery: scope.query),
      retry: (_, _) => null,
    );

class SearchController extends AsyncNotifier<NoCodeCatalogState> {
  SearchController({String? fallbackQuery}) : _fallbackQuery = fallbackQuery;

  static const _pageSize = 20;
  final String? _fallbackQuery;
  int _requestVersion = 0;
  String _query = '';

  @override
  Future<NoCodeCatalogState> build() async {
    final repository = ref.read(searchRepositoryProvider);
    _requestVersion++;
    final query = _fallbackQuery ?? _query;
    if (_fallbackQuery != null) {
      // Track filters can hide an owned match. Check all of the client's
      // codes and assembly states before looking for an unassigned parcel.
      final response = await ref
          .read(apiClientProvider)
          .get(
            '/tracks',
            queryParameters: {
              'search': query,
              'projection': 'count',
              'take': 1,
            },
          );
      if (!ref.mounted) return NoCodeCatalogState(query: query);
      final data = response.data;
      final total = data is Map ? data['total'] : null;
      if (total is! int || total < 0) {
        throw const FormatException('Invalid tracks count');
      }
      if (total > 0) {
        return NoCodeCatalogState(query: query, hasOwnMatch: true);
      }
    }
    final page = await repository.fetchNoCodeTracks(
      query: query,
      take: _pageSize,
    );
    return NoCodeCatalogState(
      items: page.items,
      total: page.total,
      hasMore: page.hasMore,
      query: query,
    );
  }

  /// Фильтрует серверный каталог NOCODE. Пустой запрос возвращает весь каталог.
  Future<void> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isNotEmpty && trimmed.length < 3) return;

    // Let Riverpod discard obsolete builds, including the initial catalog
    // when the user submits a query before the first response arrives.
    _query = trimmed;
    ref.invalidateSelf(asReload: true);
    // The provider exposes errors to the retry UI.
    await AsyncValue.guard(() => future);
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null ||
        !current.hasMore ||
        current.isLoadingMore ||
        state.isLoading) {
      return;
    }

    // A repeated query can belong to a different search after A → B → A.
    final requestVersion = _requestVersion;
    state = AsyncValue.data(
      current.copyWith(isLoadingMore: true, clearLoadMoreError: true),
    );
    try {
      final page = await ref
          .read(searchRepositoryProvider)
          .fetchNoCodeTracks(
            query: current.query,
            skip: current.items.length,
            take: _pageSize,
          );
      if (!ref.mounted || requestVersion != _requestVersion) return;
      final latest = state.value;
      if (latest == null || latest.query != current.query) return;

      final existingIds = latest.items.map((item) => item.id).toSet();
      final newItems = page.items
          .where((item) => existingIds.add(item.id))
          .toList(growable: false);
      state = AsyncValue.data(
        latest.copyWith(
          items: [...latest.items, ...newItems],
          total: page.total,
          hasMore: page.hasMore,
          isLoadingMore: false,
          clearLoadMoreError: true,
        ),
      );
    } catch (error) {
      if (!ref.mounted || requestVersion != _requestVersion) return;
      final latest = state.value;
      if (latest == null || latest.query != current.query) return;
      state = AsyncValue.data(
        latest.copyWith(isLoadingMore: false, loadMoreError: error),
      );
    }
  }

  /// Загружает фото и возвращает URL. null при ошибке.
  Future<String?> uploadBindingPhoto(Uint8List bytes, String fileName) {
    final repo = ref.read(searchRepositoryProvider);
    return repo.uploadBindingPhoto(bytes, fileName);
  }

  Future<bool?> checkBindingAvailability(
    int trackId,
    String trackNumber,
  ) async {
    try {
      final page = await ref
          .read(searchRepositoryProvider)
          .fetchNoCodeTracks(query: trackNumber, take: _pageSize);
      if (!ref.mounted) return null;
      final checked = page.items
          .where((item) => item.id == trackId)
          .firstOrNull;
      if (checked == null && page.hasMore) return null;
      final current = state.value;
      if (current != null) {
        final items = current.items
            .where((item) => item.id != trackId || checked != null)
            .map((item) => item.id == trackId ? checked! : item)
            .toList();
        state = AsyncData(
          current.copyWith(
            items: items,
            total: checked == null && items.length < current.items.length
                ? current.total - 1
                : current.total,
          ),
        );
      }
      return checked?.showBindButton ?? false;
    } catch (_) {
      return null;
    }
  }

  Future<TrackBindingRequestResult> requestBinding({
    required int trackId,
    required String trackNumber,
    required String clientCode,
    required int clientId,
    required int? clientCodeId,
    String? currentClientCode,
    required String photoUrl,
  }) async {
    try {
      final repo = ref.read(searchRepositoryProvider);
      await repo.requestBinding(
        trackId: trackId,
        trackNumber: trackNumber,
        clientCode: clientCode,
        clientId: clientId,
        clientCodeId: clientCodeId,
        currentClientCode: currentClientCode,
        photoUrl: photoUrl,
      );
      if (!ref.mounted) return const TrackBindingRequestResult.success();

      // Локально помечаем трек как имеющий pending-вопрос.
      final current = state.value;
      if (current != null) {
        final updated = current.items.map((item) {
          if (item.id == trackId) {
            return item.copyWith(
              hasQuestion: true,
              hasPendingQuestion: true,
              showBindButton: false,
            );
          }
          return item;
        }).toList();
        state = AsyncValue.data(current.copyWith(items: updated));
      }

      return const TrackBindingRequestResult.success();
    } on TrackBindingRequestException catch (error) {
      return TrackBindingRequestResult.failure(error.code);
    } catch (_) {
      return const TrackBindingRequestResult.failure(
        TrackBindingRequestErrorCode.unknown,
      );
    }
  }
}
