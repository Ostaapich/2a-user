import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../../../core/utils/image_compressor.dart';

import '../../../core/network/api_client.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_store_api.dart';
import 'otcommerce_read_cache.dart';
import 'otcommerce_request.dart';

final otcommerceCatalogProvider = Provider<OtcommerceCatalog>((ref) {
  ref.watch(otcommerceIdentityProvider);
  return OtcommerceCatalog(
    ref.watch(apiClientProvider),
    cache: ref.watch(otcommerceReadCacheProvider),
  );
});

class OtcommerceProductUnavailable implements Exception {
  const OtcommerceProductUnavailable();
}

class OtcommerceCatalog {
  static const _textDeadline = Duration(seconds: 20);
  OtcommerceCatalog(this._api, {OtcommerceReadCache? cache})
    : _cache = cache ?? OtcommerceReadCache();
  final ApiClient _api;
  final OtcommerceReadCache _cache;

  Future<OtcommerceSearchPage> _searchRead(
    String path,
    Map<String, dynamic> query, {
    bool forceRefresh = false,
    Duration? remaining,
    List<OtcommerceMarketplace>? markets,
  }) {
    final textSearch =
        path.endsWith('/search') &&
        (query['q'] as String?)?.trim().isNotEmpty == true &&
        query['photoToken'] == null;
    final requireVisibleItems = textSearch || path.endsWith('/feed');
    if (textSearch && remaining != null && remaining <= Duration.zero) {
      throw DioException.receiveTimeout(
        timeout: Duration.zero,
        requestOptions: RequestOptions(path: path),
      );
    }
    final textDeadline = remaining != null && remaining < _textDeadline
        ? remaining
        : _textDeadline;
    var hasVisibleItems = false;
    return _cache.readParsed(
      parse: (data) {
        final page = OtcommerceSearchPage.fromJson(data);
        hasVisibleItems = page.items.isNotEmpty;
        return page;
      },
      // The same "all" query can mean a different merged feed after an
      // access refresh. Scope both cached and in-flight reads locally.
      key: OtcommerceReadCache.requestKey(path, {
        ...query,
        if (markets != null)
          'markets': [for (final market in markets) market.code],
      }),
      ttl: const Duration(minutes: 2),
      forceRefresh: forceRefresh,
      shouldCache: (data) =>
          (!requireVisibleItems || hasVisibleItems) &&
          !(data['maintenanceProviders'] is List &&
              (data['maintenanceProviders'] as List).isNotEmpty) &&
          data['autoContinue'] != true &&
          !data.containsKey('categorySuggestions') &&
          data['ephemeral'] != true &&
          data['partial'] != true &&
          data['retryFromStart'] != true &&
          data['unavailableReason'] == null &&
          !(data['unavailableProviders'] is List &&
              (data['unavailableProviders'] as List).isNotEmpty) &&
          !(data['pendingProviders'] is List &&
              (data['pendingProviders'] as List).isNotEmpty),
      load: () async {
        final response = await otcommerceGet(
          _api,
          path,
          queryParameters: query,
          deadline: textSearch
              ? textDeadline
              : Duration(
                  seconds: path.endsWith('/search')
                      ? 110
                      : path.endsWith('/photo')
                      ? 95
                      : 55,
                ),
        );
        return response.data as Map<String, dynamic>;
      },
    );
  }

  /// A single server cursor owns all selected supplier streams and their order.
  Future<OtcommerceSearchPage> searchMarketplaces({
    OtcommerceMarketplace? provider,
    List<OtcommerceMarketplace>? markets,
    required String query,
    required String sort,
    String? cursor,
    String? photoToken,
    String? categoryId,
    String? brandId,
    bool tmallOnly = false,
    List<String> properties = const [],
    String language = 'ru',
    double? minPriceRub,
    double? maxPriceRub,
    bool forceRefresh = false,
    Duration? remaining,
  }) {
    if (tmallOnly &&
        (provider != OtcommerceMarketplace.taobao || photoToken != null)) {
      throw ArgumentError('invalid_search_filters');
    }
    if (brandId != null || properties.isNotEmpty) {
      if (provider == null ||
          photoToken != null ||
          (query.trim().isEmpty && categoryId == null) ||
          (brandId != null && !OtcommerceFacets.validId(brandId)) ||
          properties.length > OtcommerceFacets.maxSelections ||
          !properties.every(OtcommerceFacets.validId) ||
          properties.toSet().length != properties.length) {
        throw ArgumentError('invalid_search_filters');
      }
    }
    return _searchRead(
      '/shop/otcommerce/search',
      {
        'provider': provider?.code ?? 'all',
        'q': query,
        'sort': sort,
        'language': language,
        if (cursor != null) 'cursor': cursor,
        if (photoToken != null) 'photoToken': photoToken,
        if (categoryId != null) 'categoryId': categoryId,
        if (tmallOnly) 'tmallOnly': '1',
        if (brandId != null) 'brandId': brandId,
        if (properties.isNotEmpty) 'properties': properties.join(','),
        if (minPriceRub != null) 'minPriceRub': minPriceRub.toStringAsFixed(2),
        if (maxPriceRub != null) 'maxPriceRub': maxPriceRub.toStringAsFixed(2),
      },
      forceRefresh: forceRefresh,
      remaining: remaining,
      markets: provider == null ? markets : null,
    );
  }

  Future<OtcommerceSearchPage> photoResults({
    required OtcommerceMarketplace provider,
    required String photoToken,
    required int page,
    required String sort,
    String language = 'ru',
    double? minPrice,
    double? maxPrice,
    bool forceRefresh = false,
  }) async {
    return _searchRead('/shop/otcommerce/photo', {
      'provider': provider.code,
      'language': language,
      'photoToken': photoToken,
      'page': page,
      'sort': sort,
      if (minPrice != null) 'minPrice': minPrice,
      if (maxPrice != null) 'maxPrice': maxPrice,
    }, forceRefresh: forceRefresh);
  }

  Future<OtcommerceSearchPage> photoSearch({
    required OtcommerceMarketplace? provider,
    required XFile image,
    bool unified = false,
    String sort = 'default',
    double? minPriceRub,
    double? maxPriceRub,
    String language = 'ru',
    bool Function()? isCurrent,
  }) async {
    final bytes = await image.readAsBytes();
    if (isCurrent != null && !isCurrent()) throw StateError('cancelled');
    if (bytes.length > 5 * 1024 * 1024) {
      throw const FormatException('photo_too_large');
    }
    final type = bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8
        ? 'image/jpeg'
        : bytes.length >= 8 && bytes[0] == 137 && bytes[1] == 80
        ? 'image/png'
        : bytes.length >= 12 &&
              String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
              String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP'
        ? 'image/webp'
        : null;
    if (type == null) throw const FormatException('photo_format');
    // iPhone camera JPEGs can store rotation only in EXIF. Search engines must
    // receive upright pixels even when they ignore that metadata.
    final prepared = await ImageCompressor.compressForUpload(
      bytes,
      sourceName: type == 'image/png'
          ? 'photo.png'
          : type == 'image/webp'
          ? 'photo.webp'
          : 'photo.jpg',
      preferredFormat: CompressFormat.jpeg,
      maxSide: 2048,
      quality: 90,
      forceTranscode: true,
    );
    if (isCurrent != null && !isCurrent()) throw StateError('cancelled');
    final response = await _api.post(
      unified ? '/shop/otcommerce/search' : '/shop/otcommerce/photo',
      queryParameters: {
        'provider': provider?.code ?? 'all',
        'language': language,
        if (unified) 'sort': sort,
        if (unified && minPriceRub != null)
          'minPriceRub': minPriceRub.toStringAsFixed(2),
        if (unified && maxPriceRub != null)
          'maxPriceRub': maxPriceRub.toStringAsFixed(2),
      },
      options: Options(receiveTimeout: Duration(seconds: unified ? 150 : 95)),
      data: FormData.fromMap({
        'image': MultipartFile.fromBytes(
          prepared.bytes,
          filename: prepared.mimeType == type && image.name.isNotEmpty
              ? image.name
              : 'photo.${prepared.extension}',
          contentType: DioMediaType.parse(prepared.mimeType),
        ),
      }),
    );
    return OtcommerceSearchPage.fromJson(response.data as Map<String, dynamic>);
  }

  Future<OtcommerceSearchPage> search({
    required OtcommerceMarketplace provider,
    required String query,
    required int page,
    required String sort,
    String? imageUrl,
    String language = 'ru',
    String? categoryId,
    double? minPrice,
    double? maxPrice,
    bool forceRefresh = false,
  }) async {
    return _searchRead('/shop/otcommerce', {
      'operation': 'search',
      'provider': provider.code,
      'q': query,
      'page': page,
      'limit': 24,
      'sort': sort,
      'language': language,
      if (imageUrl != null) 'imageUrl': imageUrl,
      if (categoryId != null) 'categoryId': categoryId,
      if (minPrice != null) 'minPrice': minPrice,
      if (maxPrice != null) 'maxPrice': maxPrice,
    }, forceRefresh: forceRefresh);
  }

  Future<OtcommerceSearchPage> feed({
    required OtcommerceMarketplace provider,
    String? cursor,
    String language = 'ru',
    bool forceRefresh = false,
  }) => _searchRead('/shop/otcommerce/feed', {
    'provider': provider.code,
    'language': language,
    if (cursor != null) 'cursor': cursor,
  }, forceRefresh: forceRefresh);

  Future<OtcommerceSearchPage> discovery({
    required OtcommerceMarketplace provider,
    required String itemId,
    required String kind,
    int page = 1,
    String language = 'ru',
    bool forceRefresh = false,
  }) => _searchRead('/shop/otcommerce/discovery', {
    'provider': provider.code,
    'itemId': itemId,
    'kind': kind,
    'page': page,
    'limit': 12,
    'language': language,
  }, forceRefresh: forceRefresh);

  Future<OtcommerceProduct> product(
    OtcommerceMarketplace provider,
    String id, {
    String language = 'ru',
    bool forceRefresh = false,
  }) {
    const path = '/shop/otcommerce';
    final query = {
      'operation': 'product',
      'provider': provider.code,
      'itemId': id,
      'language': language,
    };
    OtcommerceProduct parse(Map<String, dynamic> data) {
      final product = OtcommerceProduct.fromJson({
        ...data['item'] as Map<String, dynamic>,
        'partial': data['partial'] == true,
      });
      if (product.hiddenFromCatalog) {
        throw const OtcommerceProductUnavailable();
      }
      return product;
    }

    return _cache.readParsed(
      parse: parse,
      key: OtcommerceReadCache.requestKey(path, query),
      ttl: const Duration(seconds: 30),
      forceRefresh: forceRefresh,
      shouldCache: (data) => data['partial'] != true,
      load: () async {
        try {
          final response = await otcommerceGet(
            _api,
            path,
            queryParameters: query,
            deadline: const Duration(seconds: 35),
          );
          return response.data as Map<String, dynamic>;
        } on DioException catch (error) {
          final body = error.response?.data;
          if (body is Map &&
              (body['reason'] == 'product_stale' ||
                  body['reason'] == 'item_not_for_sale' ||
                  body['reason'] == 'product_incomplete' ||
                  body['reason'] == 'product_not_found')) {
            throw const OtcommerceProductUnavailable();
          }
          rethrow;
        }
      },
    );
  }
}
