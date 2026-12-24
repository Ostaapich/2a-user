import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_provider.dart';
import '../../clients/application/client_codes_controller.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_read_cache.dart';
import 'otcommerce_category_cache.dart';
import '../../../core/persistence/shared_preferences_provider.dart';
export 'otcommerce_category_cache.dart' show OtcommerceCategoryUpdate;

bool otcommerceWriteUncertain(Object error) {
  if (error is TimeoutException || error is FormatException) return true;
  if (error is! DioException) return false;
  final status = error.response?.statusCode;
  return status == null || status == 408 || status >= 500;
}

final otcommerceIdentityProvider = Provider<String?>((ref) {
  final auth = ref.watch(
    authProvider.select((v) => (v.isLoggedIn, v.clientId, v.userDomain)),
  );
  return auth.$1 && auth.$2 != null ? '${auth.$3 ?? ''}:${auth.$2}' : null;
});
final otcommerceCartScopeProvider = Provider<({String identity, int codeId})?>((
  ref,
) {
  final identity = ref.watch(otcommerceIdentityProvider);
  if (identity == null) return null;
  final code = ref.watch(activeClientCodeIdProvider);
  return code == null ? null : (identity: identity, codeId: code);
});
final otcommerceReadCacheProvider = Provider<OtcommerceReadCache>((ref) {
  final identity = ref.watch(otcommerceIdentityProvider);
  final api = ref.watch(apiClientProvider);
  final cache = OtcommerceReadCache(
    isCurrent: () =>
        ref.mounted &&
        ref.read(otcommerceIdentityProvider) == identity &&
        identical(ref.read(apiClientProvider), api),
  );
  ref.onDispose(cache.dispose);
  return cache;
});

final otcommerceCategoryCacheProvider = Provider<OtcommerceCategoryCache>((
  ref,
) {
  final owner = ref.watch(otcommerceIdentityProvider);
  final api = ref.watch(apiClientProvider);
  String activeBase() {
    try {
      return api.activeBaseUrl;
    } catch (_) {
      return api.runtimeType.toString();
    }
  }

  final base = activeBase();
  final preferences = (() {
    try {
      return ref.watch(sharedPreferencesProvider);
    } catch (_) {
      return null;
    }
  })();
  final cache = OtcommerceCategoryCache(
    preferences: owner == null ? null : preferences,
    scope: '$owner|$base',
    isCurrent: () =>
        ref.mounted &&
        ref.read(otcommerceIdentityProvider) == owner &&
        identical(ref.read(apiClientProvider), api) &&
        activeBase() == base,
  );
  ref.onDispose(cache.dispose);
  return cache;
});

final otcommerceStoreApiProvider = Provider<OtcommerceStoreApi>((ref) {
  ref.watch(otcommerceIdentityProvider);
  return OtcommerceStoreApi(
    ref.watch(apiClientProvider),
    cache: ref.watch(otcommerceReadCacheProvider),
    categoryCache: ref.watch(otcommerceCategoryCacheProvider),
  );
});
final otcommerceFavoritesProvider =
    AsyncNotifierProvider<OtcommerceFavorites, List<OtcommerceProduct>>(
      OtcommerceFavorites.new,
      retry: (_, _) => null,
    );

final otcommerceFavoriteIdsProvider = Provider.autoDispose<Set<String>>((ref) {
  final saved = ref.watch(otcommerceFavoritesProvider);
  if (saved.isLoading && !saved.isRefreshing) return const {};
  return {
    for (final item in saved.asData?.value ?? const <OtcommerceProduct>[])
      item.identity,
  };
});

class OtcommerceFavorites extends AsyncNotifier<List<OtcommerceProduct>> {
  final _pending = <(String, String)>{};
  int _generation = 0;

  @override
  Future<List<OtcommerceProduct>> build() async {
    _generation++;
    if (ref.watch(otcommerceIdentityProvider) == null) return const [];
    return ref.watch(otcommerceStoreApiProvider).favorites();
  }

  Future<void> setFavorite(OtcommerceProduct product, bool enabled) async {
    final owner = ref.read(otcommerceIdentityProvider);
    if (owner == null) return;
    final id = product.identity;
    final key = (owner, id);
    if (!_pending.add(key)) return;
    final api = ref.read(otcommerceStoreApiProvider);
    bool current() =>
        ref.mounted &&
        owner == ref.read(otcommerceIdentityProvider) &&
        identical(api, ref.read(otcommerceStoreApiProvider));
    try {
      // Do not invert a stale heart while the initial read is still pending.
      if (state.isLoading) await future;
      if (!current()) return;
      final saved = state.asData?.value;
      bool matches(OtcommerceProduct value) =>
          value.provider == product.provider && value.id == product.id;
      if (saved != null && saved.any(matches) == enabled) {
        return;
      }
      final generation = _generation;
      final ({OtcommerceProduct? item})? result;
      try {
        result = await api.favorite(product, enabled);
      } catch (error) {
        if (!current()) return;
        if (!otcommerceWriteUncertain(error)) rethrow;

        // A gateway can lose the reply after the write has committed.
        // Keep the item pending until a fresh read confirms the desired state.
        ref.invalidateSelf();
        final confirmed = await future;
        if (!current() || confirmed.any(matches) == enabled) return;
        rethrow;
      }
      if (!current()) return;
      // A refresh may have raced the write. Reconcile incomplete responses
      // with a read, never by submitting the write again.
      final items = state.asData?.value;
      if (generation != _generation || items == null || result == null) {
        ref.invalidateSelf();
        final confirmed = await future;
        if (current() && confirmed.any(matches) != enabled) {
          throw const OtcommerceFavoriteUnconfirmed();
        }
        return;
      }
      // Merge into the latest list so parallel changes to other items survive.
      state = AsyncData([
        if (result.item case final item?) item,
        for (final entry in items)
          if (!matches(entry)) entry,
      ]);
    } finally {
      _pending.remove(key);
    }
  }
}

class OtcommerceFavoriteUnconfirmed implements Exception {
  const OtcommerceFavoriteUnconfirmed();
}

final otcommerceCartProvider = FutureProvider<List<OtcommerceCartLine>>((ref) {
  final scope = ref.watch(otcommerceCartScopeProvider);
  if (scope == null) return const [];
  return ref.watch(otcommerceStoreApiProvider).cart(scope.codeId);
}, retry: (_, _) => null);

/// Apply the same identity, option and revision checks to an acknowledgement
/// and to a fresh cart fetched after a missing acknowledgement.
extension OtcommerceCartConfirmation on OtcommerceCartLine {
  bool confirmsAddition(OtcommerceProduct item, String? sku, int count) =>
      product.identity == item.identity &&
      configurationId == sku &&
      quantity == count &&
      selected;

  bool confirmsChange(OtcommerceCartLine previous, int? count, bool? checked) =>
      id == previous.id &&
      revision > previous.revision &&
      product.identity == previous.product.identity &&
      configurationId == previous.configurationId &&
      quantity == (count ?? previous.quantity) &&
      selected == (checked ?? previous.selected);
}

class OtcommerceStoreApi {
  OtcommerceStoreApi(
    this.api, {
    OtcommerceReadCache? cache,
    OtcommerceCategoryCache? categoryCache,
  }) : _cache = cache ?? OtcommerceReadCache(),
       _categoryCache = categoryCache ?? OtcommerceCategoryCache();
  final ApiClient api;
  final OtcommerceReadCache _cache;
  final OtcommerceCategoryCache _categoryCache;
  Stream<OtcommerceCategoryUpdate> get categoryUpdates =>
      _categoryCache.updates;
  Future<List<OtcommerceCategory>> categories(
    OtcommerceMarketplace provider, {
    String language = 'ru',
    bool forceRefresh = false,
    bool waitForRefresh = false,
  }) => _categoryCache.read(
    api,
    provider,
    language,
    forceRefresh: forceRefresh,
    waitForRefresh: waitForRefresh,
  );

  Future<OtcommerceStorefront> storefront(
    OtcommerceMarketplace provider, {
    String language = 'ru',
    bool forceRefresh = false,
  }) async {
    const path = '/shop/otcommerce/storefront';
    final query = {'provider': provider.code, 'language': language};
    final data = await _cache.read(
      key: OtcommerceReadCache.requestKey(path, query),
      ttl: const Duration(minutes: 10),
      forceRefresh: forceRefresh,
      shouldCache: (data) =>
          data['partial'] != true ||
          (data['categories'] is List &&
              (data['categories'] as List).isNotEmpty),
      load: () async {
        final response = await api.get(
          path,
          queryParameters: query,
          options: Options(receiveTimeout: const Duration(seconds: 55)),
        );
        final data = response.data as Map<String, dynamic>;
        OtcommerceStorefront.fromJson(data);
        return data;
      },
    );
    return OtcommerceStorefront.fromJson(data);
  }

  Future<List<OtcommerceProduct>> favorites() async {
    final r = await api.get('/shop/otcommerce/favorites');
    return ((r.data as Map<String, dynamic>)['items'] as List)
        .map((v) => OtcommerceProduct.fromJson(v as Map<String, dynamic>))
        .where((product) => !product.unavailable)
        .toList(growable: false);
  }

  /// Null means the server did not supply a usable confirmation.
  Future<({OtcommerceProduct? item})?> favorite(
    OtcommerceProduct product,
    bool enabled,
  ) async {
    const path = '/shop/otcommerce/favorites';
    final data = {'provider': product.provider.code, 'itemId': product.id};
    if (!enabled) {
      final body = (await api.delete(path, data: data)).data;
      return body is Map && body['deleted'] == true ? (item: null) : null;
    }
    final body = (await api.put(
      path,
      data: data,
      options: Options(receiveTimeout: const Duration(seconds: 35)),
    )).data;
    if (body is! Map || body['item'] is! Map<String, dynamic>) return null;
    try {
      final item = OtcommerceProduct.fromJson(
        body['item'] as Map<String, dynamic>,
      );
      if (item.unavailable || item.identity != product.identity) return null;
      return (item: item);
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<List<OtcommerceCartLine>> cart(int codeId) async {
    final r = await api.get(
      '/shop/otcommerce/cart',
      queryParameters: {'clientCodeId': codeId},
    );
    return ((r.data as Map<String, dynamic>)['items'] as List)
        .map((v) => OtcommerceCartLine.fromJson(v as Map<String, dynamic>))
        .toList(growable: false);
  }

  Future<void> add(
    int codeId,
    OtcommerceProduct product,
    String? configurationId,
    int quantity,
  ) async {
    final response = await api.post(
      '/shop/otcommerce/cart',
      options: Options(receiveTimeout: const Duration(seconds: 35)),
      data: {
        'clientCodeId': codeId,
        'provider': product.provider.code,
        'itemId': product.id,
        'configurationId': configurationId,
        'quantity': quantity,
      },
    );
    final item = _confirmedLine(response.data);
    if (!item.confirmsAddition(product, configurationId, quantity)) {
      throw const FormatException('cart_add_unconfirmed');
    }
  }

  OtcommerceCartLine _confirmedLine(Object? body) {
    if (body is Map && body['item'] is Map<String, dynamic>) {
      try {
        final data = body['item'] as Map<String, dynamic>;
        if (data['id'] is String && data['selected'] is bool) {
          return OtcommerceCartLine.fromJson(data);
        }
      } on TypeError {
        throw const FormatException('cart_line_invalid');
      }
    }
    throw const FormatException('cart_line_missing');
  }

  Future<void> update(
    int codeId,
    OtcommerceCartLine line, {
    int? quantity,
    bool? selected,
  }) async {
    final response = await api.patch(
      '/shop/otcommerce/cart',
      options: Options(receiveTimeout: const Duration(seconds: 35)),
      data: {
        'clientCodeId': codeId,
        'id': line.id,
        'revision': line.revision,
        if (quantity != null) 'quantity': quantity,
        if (selected != null) 'selected': selected,
      },
    );
    final item = _confirmedLine(response.data);
    if (!item.confirmsChange(line, quantity, selected)) {
      throw const FormatException('cart_update_unconfirmed');
    }
  }

  Future<void> remove(int codeId, OtcommerceCartLine line) async {
    final response = await api.delete(
      '/shop/otcommerce/cart',
      data: {'clientCodeId': codeId, 'id': line.id, 'revision': line.revision},
    );
    final body = response.data;
    if (body is! Map || body['deleted'] != true) {
      throw const FormatException('cart_delete_unconfirmed');
    }
  }

  Future<Map<String, dynamic>> quote(int codeId) async {
    final r = await api.post(
      '/shop/otcommerce/quote',
      options: Options(receiveTimeout: const Duration(seconds: 50)),
      data: {'clientCodeId': codeId},
    );
    return r.data as Map<String, dynamic>;
  }
}
