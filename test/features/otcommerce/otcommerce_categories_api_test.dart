import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_category_cache.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';

class _CategoriesApi implements ApiClient {
  final queries = <Map<String, dynamic>>[];
  final headers = <Map<String, dynamic>?>[];
  Completer<void>? gate;
  bool partial = false, wrongProvider = false;
  int? failure;
  String version = 'a' * 64, name = 'Shoes';
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/shop/otcommerce/categories');
    expect(options!.receiveTimeout, const Duration(seconds: 55));
    queries.add({...queryParameters!});
    headers.add(options.headers);
    await gate?.future;
    if (failure != null) {
      throw DioException(
        requestOptions: RequestOptions(path: path),
        response: Response(
          requestOptions: RequestOptions(path: path),
          statusCode: failure,
        ),
      );
    }
    if (options.headers?['If-None-Match'] == '"$version"') {
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 304,
      );
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          {
                'categories': [
                  {
                    'id': '10',
                    'name': name,
                    'provider': wrongProvider
                        ? 'all'
                        : queryParameters['provider'],
                    'children': <dynamic>[],
                  },
                ],
                'partial': partial,
                'version': version,
                'checkedAt': '2026-11-20T00:00:00Z',
              }
              as T,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const provider = OtcommerceMarketplace.alibaba1688;
  test(
    'complete snapshots share requests, never expire and conditional refresh avoids upstream force',
    () async {
      final api = _CategoriesApi()..gate = Completer<void>();
      final store = OtcommerceStoreApi(api);
      final a = store.categories(provider), b = store.categories(provider);
      expect(api.queries, hasLength(1));
      api.gate!.complete();
      final tree = await a;
      expect(await b, same(tree));
      expect(await store.categories(provider), same(tree));
      expect(() => tree[0] = tree.first, throwsUnsupportedError);
      expect(api.queries, hasLength(1));
      expect(await store.categories(provider, forceRefresh: true), same(tree));
      expect(api.queries, hasLength(2));
      expect(api.headers.last!['If-None-Match'], '"${api.version}"');
      expect(api.queries.last.containsKey('refresh'), false);
    },
  );
  test(
    'compressed snapshots survive recreation, return before network and update only new version',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final api = _CategoriesApi();
      final firstCache = OtcommerceCategoryCache(
        preferences: prefs,
        scope: 'owner|origin',
      );
      await OtcommerceStoreApi(
        api,
        categoryCache: firstCache,
      ).categories(provider);
      final saved = prefs.getString(OtcommerceCategoryCache.storageKey);
      expect(saved, isNotNull);
      final nextApi = _CategoriesApi()..gate = Completer<void>();
      final cache = OtcommerceCategoryCache(
        preferences: prefs,
        scope: 'owner|origin',
      );
      final store = OtcommerceStoreApi(nextApi, categoryCache: cache);
      expect((await store.categories(provider)).single.name, 'Shoes');
      expect(nextApi.queries, hasLength(1));
      nextApi.gate!.complete();
      await Future<void>.delayed(Duration.zero);
      expect(prefs.getString(OtcommerceCategoryCache.storageKey), saved);
      final event = cache.updates.first;
      nextApi.version = 'b' * 64;
      nextApi.name = 'New shoes';
      await store.categories(provider, forceRefresh: true);
      expect((await event).categories.single.name, 'New shoes');
      expect(prefs.getString(OtcommerceCategoryCache.storageKey), isNot(saved));
    },
  );
  test('provider language owner and origin isolate persisted trees', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = _CategoriesApi();
    final first = OtcommerceStoreApi(
      api,
      categoryCache: OtcommerceCategoryCache(
        preferences: prefs,
        scope: 'a|origin',
      ),
    );
    await first.categories(provider);
    await first.categories(provider, language: 'zh');
    await first.categories(OtcommerceMarketplace.taobao);
    final second = OtcommerceStoreApi(
      api,
      categoryCache: OtcommerceCategoryCache(
        preferences: prefs,
        scope: 'b|origin',
      ),
    );
    await second.categories(provider);
    expect(api.queries, hasLength(4));
  });
  test(
    'bad payloads are not cached and transient errors keep last good',
    () async {
      final api = _CategoriesApi()..partial = true;
      final store = OtcommerceStoreApi(api);
      await expectLater(store.categories(provider), throwsFormatException);
      api.partial = false;
      api.wrongProvider = true;
      await expectLater(store.categories(provider), throwsFormatException);
      api.wrongProvider = false;
      await store.categories(provider);
      api.failure = 503;
      expect(
        (await store.categories(provider, forceRefresh: true)).single.name,
        'Shoes',
      );
      expect(api.queries, hasLength(4));
    },
  );
  test(
    'authorization revocation removes snapshot and blocks later visibility',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final api = _CategoriesApi();
      final cache = OtcommerceCategoryCache(preferences: prefs, scope: 'a');
      final store = OtcommerceStoreApi(api, categoryCache: cache);
      await store.categories(provider);
      api.failure = 403;
      await expectLater(
        store.categories(provider, forceRefresh: true),
        throwsA(isA<DioException>()),
      );
      await expectLater(store.categories(provider), throwsStateError);
      expect(prefs.getString(OtcommerceCategoryCache.storageKey), '{}');
    },
  );
  test(
    'persistent LRU stays bounded and preserves unrelated preferences',
    () async {
      SharedPreferences.setMockInitialValues({'unrelated-setting': 'keep'});
      final prefs = await SharedPreferences.getInstance();
      final store = OtcommerceStoreApi(
        _CategoriesApi(),
        categoryCache: OtcommerceCategoryCache(
          preferences: prefs,
          scope: 'owner',
        ),
      );
      for (var index = 0; index < 14; index++) {
        await store.categories(provider, language: 'language-$index');
      }
      final stored =
          jsonDecode(prefs.getString(OtcommerceCategoryCache.storageKey)!)
              as Map;
      expect(stored.length, 12);
      expect(
        stored.keys.any((key) => (key as String).contains('language-0"')),
        false,
      );
      expect(prefs.getString('unrelated-setting'), 'keep');
    },
  );

  test('owner change fences pending reads and persistent writes', () async {
    var current = true;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final api = _CategoriesApi()..gate = Completer<void>();
    final cache = OtcommerceCategoryCache(
      preferences: prefs,
      scope: 'a',
      isCurrent: () => current,
    );
    final pending = OtcommerceStoreApi(
      api,
      categoryCache: cache,
    ).categories(provider);
    final assertion = expectLater(pending, throwsStateError);
    current = false;
    api.gate!.complete();
    await assertion;
    expect(prefs.getString(OtcommerceCategoryCache.storageKey), null);
  });
}
