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
final otcommerceFavoritesProvider = FutureProvider<List<OtcommerceProduct>>((
  ref,
) {
  if (ref.watch(otcommerceIdentityProvider) == null) return const [];
  return ref.watch(otcommerceStoreApiProvider).favorites();
});
final otcommerceCartProvider = FutureProvider<List<OtcommerceCartLine>>((ref) {
  final scope = ref.watch(otcommerceCartScopeProvider);
  if (scope == null) return const [];
  return ref.watch(otcommerceStoreApiProvider).cart(scope.codeId);
});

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
  }) =>
      _categoryCache.read(api, provider, language, forceRefresh: forceRefresh);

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
        .where((product) => !product.expired)
        .toList(growable: false);
  }

  Future<void> favorite(OtcommerceProduct product, bool enabled) async {
    final data = {'provider': product.provider.code, 'itemId': product.id};
    if (enabled) {
      await api.put('/shop/otcommerce/favorites', data: data);
    } else {
      await api.delete('/shop/otcommerce/favorites', data: data);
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
    await api.post(
      '/shop/otcommerce/cart',
      data: {
        'clientCodeId': codeId,
        'provider': product.provider.code,
        'itemId': product.id,
        'configurationId': configurationId,
        'quantity': quantity,
      },
    );
  }

  Future<void> update(
    int codeId,
    OtcommerceCartLine line, {
    int? quantity,
    bool? selected,
  }) async {
    await api.patch(
      '/shop/otcommerce/cart',
      data: {
        'clientCodeId': codeId,
        'id': line.id,
        'revision': line.revision,
        if (quantity != null) 'quantity': quantity,
        if (selected != null) 'selected': selected,
      },
    );
  }

  Future<void> remove(int codeId, OtcommerceCartLine line) async {
    await api.delete(
      '/shop/otcommerce/cart',
      data: {'clientCodeId': codeId, 'id': line.id, 'revision': line.revision},
    );
  }

  Future<Map<String, dynamic>> quote(int codeId) async {
    final r = await api.post(
      '/shop/otcommerce/quote',
      data: {'clientCodeId': codeId},
    );
    return r.data as Map<String, dynamic>;
  }
}
