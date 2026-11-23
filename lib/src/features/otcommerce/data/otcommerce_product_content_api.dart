import 'package:dio/dio.dart';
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
final otcommerceProductOverviewProvider =
    FutureProvider.family<OtcommerceProductOverview, OtcommerceContentRequest>(
      (ref, request) =>
          ref.watch(otcommerceProductContentApiProvider).overview(request),
    );
final otcommerceProductDescriptionProvider =
    FutureProvider.family<
      OtcommerceProductDescription,
      OtcommerceContentRequest
    >(
      (ref, request) =>
          ref.watch(otcommerceProductContentApiProvider).description(request),
    );

class OtcommerceProductContentApi {
  OtcommerceProductContentApi(this.api, this.cache);
  final ApiClient api;
  final OtcommerceReadCache cache;
  Future<Map<String, dynamic>> _read(
    OtcommerceContentRequest request,
    String section, {
    int page = 1,
    bool forceRefresh = false,
  }) => cache.read(
    key: OtcommerceReadCache.requestKey('/shop/otcommerce/product-content', {
      'provider': request.provider.code,
      'itemId': request.itemId,
      'language': request.language,
      'section': section,
      if (section == 'reviews') 'page': page,
    }),
    ttl: Duration(minutes: section == 'overview' ? 2 : 60),
    forceRefresh: forceRefresh,
    shouldCache: (value) =>
        value['available'] == true && value['partial'] != true,
    load: () async {
      final response = await api.get(
        '/shop/otcommerce/product-content',
        queryParameters: {
          'provider': request.provider.code,
          'itemId': request.itemId,
          'language': request.language,
          'section': section,
          if (section == 'reviews') 'page': page,
        },
        options: Options(receiveTimeout: const Duration(seconds: 55)),
      );
      final data = response.data as Map<String, dynamic>;
      if (section == 'description') OtcommerceProductDescription.fromJson(data);
      if (section == 'overview') OtcommerceProductOverview.fromJson(data);
      if (section == 'reviews') OtcommerceReviewsPage.fromJson(data);
      return data;
    },
  );
  Future<OtcommerceProductOverview> overview(
    OtcommerceContentRequest request, {
    bool forceRefresh = false,
  }) async => OtcommerceProductOverview.fromJson(
    await _read(request, 'overview', forceRefresh: forceRefresh),
  );
  Future<OtcommerceProductDescription> description(
    OtcommerceContentRequest request, {
    bool forceRefresh = false,
  }) async => OtcommerceProductDescription.fromJson(
    await _read(request, 'description', forceRefresh: forceRefresh),
  );
  Future<OtcommerceReviewsPage> reviews(
    OtcommerceContentRequest request, {
    int page = 1,
    bool forceRefresh = false,
  }) async => OtcommerceReviewsPage.fromJson(
    await _read(request, 'reviews', page: page, forceRefresh: forceRefresh),
  );
}
