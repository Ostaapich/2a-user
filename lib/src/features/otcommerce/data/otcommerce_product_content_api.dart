import 'otcommerce_request.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../domain/otcommerce_product_details.dart';
import 'otcommerce_read_cache.dart';
import 'otcommerce_store_api.dart';

final otcommerceProductContentApiProvider =
    Provider<OtcommerceProductContentApi>((ref) {
      ref.watch(otcommerceIdentityProvider);
      return OtcommerceProductContentApi(
        ref.watch(apiClientProvider),
        ref.watch(otcommerceReadCacheProvider),
      );
    });

// Keep parsed sections only while a product or seller page needs them.
// OtcommerceReadCache owns reuse across visits, including expiry and eviction.
final otcommerceProductOverviewProvider = FutureProvider.autoDispose
    .family<OtcommerceProductOverview, OtcommerceContentRequest>(
      (ref, request) =>
          ref.watch(otcommerceProductContentApiProvider).overview(request),
      retry: (_, _) => null,
    );
final otcommerceProductDescriptionProvider = FutureProvider.autoDispose
    .family<OtcommerceProductDescription, OtcommerceContentRequest>(
      (ref, request) =>
          ref.watch(otcommerceProductContentApiProvider).description(request),
      retry: (_, _) => null,
    );

class OtcommerceProductContentApi {
  OtcommerceProductContentApi(this.api, this.cache);
  final ApiClient api;
  final OtcommerceReadCache cache;
  Future<T> _read<T extends Object>(
    OtcommerceContentRequest request,
    String section,
    T Function(Map<String, dynamic>) parse, {
    int page = 1,
    bool forceRefresh = false,
  }) {
    const path = '/shop/otcommerce/product-content';
    final query = {
      'provider': request.provider.code,
      'itemId': request.itemId,
      'language': request.language,
      'section': section,
      if (section == 'reviews') 'page': page,
    };
    return cache.readParsed(
      key: OtcommerceReadCache.requestKey(path, query),
      parse: parse,
      ttl: Duration(minutes: section == 'overview' ? 2 : 60),
      forceRefresh: forceRefresh,
      shouldCache: (value) =>
          value['available'] == true && value['partial'] != true,
      load: () async {
        final response = await otcommerceGet(
          api,
          path,
          queryParameters: query,
          deadline: const Duration(seconds: 35),
        );
        return response.data as Map<String, dynamic>;
      },
    );
  }

  Future<OtcommerceProductOverview> overview(
    OtcommerceContentRequest request, {
    bool forceRefresh = false,
  }) => _read(
    request,
    'overview',
    OtcommerceProductOverview.fromJson,
    forceRefresh: forceRefresh,
  );
  Future<OtcommerceProductDescription> description(
    OtcommerceContentRequest request, {
    bool forceRefresh = false,
  }) => _read(
    request,
    'description',
    OtcommerceProductDescription.fromJson,
    forceRefresh: forceRefresh,
  );
  Future<OtcommerceReviewsPage> reviews(
    OtcommerceContentRequest request, {
    int page = 1,
    bool forceRefresh = false,
  }) => _read(
    request,
    'reviews',
    OtcommerceReviewsPage.fromJson,
    page: page,
    forceRefresh: forceRefresh,
  );
}
