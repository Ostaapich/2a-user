import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_catalog.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_read_cache.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';

class _Api implements ApiClient {
  final calls =
      <({String path, Map<String, dynamic> query, Options? options})>[];
  int writes = 0;
  Future<Map<String, dynamic>> Function(String, Map<String, dynamic>)? handler;
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final query = {...?queryParameters};
    calls.add((path: path, query: query, options: options));
    final data =
        await (handler?.call(path, query) ??
            Future.value(_answer(path, query)));
    return Response<T>(
      data: data as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    writes++;
    return Response<T>(
      data: <String, dynamic>{} as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Map<String, dynamic> _answer(String path, Map<String, dynamic> query) {
  if (path.endsWith('/storefront')) {
    return {
      'categories': <dynamic>[],
      'sections': <dynamic>[],
      'partial': false,
    };
  }
  if (query['operation'] == 'product') {
    return {
      'item': {
        'id': query['itemId'],
        'provider': query['provider'],
        'title': 'Product',
      },
      'partial': false,
    };
  }
  return {'items': <dynamic>[], 'partial': false, 'hasMore': false};
}

class _Scope extends Notifier<String?> {
  @override
  String? build() => 'site:1';
  void set(String? value) => state = value;
}

final _scope = NotifierProvider<_Scope, String?>(_Scope.new);
const _provider = OtcommerceMarketplace.alibaba1688;
Future<OtcommerceSearchPage> _search(
  OtcommerceCatalog catalog, {
  bool force = false,
}) => catalog.search(
  provider: _provider,
  query: 'shirt',
  page: 1,
  sort: 'default',
  forceRefresh: force,
);

void main() {
  test(
    'validated model belongs to one reader and is fenced by owner changes',
    () async {
      final cache = OtcommerceReadCache();
      var parses = 0, loads = 0;
      Future<List<int>> read() => cache.readParsed(
        key: 'item',
        ttl: const Duration(minutes: 1),
        load: () async {
          loads++;
          return {'id': 3};
        },
        parse: (data) {
          parses++;
          return [data['id'] as int];
        },
      );
      final results = await Future.wait([read(), read()]);
      expect(loads, 1);
      expect(parses, 2);
      results.first.clear();
      expect(results.last, [3]);
      expect(await read(), [3]);
      expect(parses, 3);
      final stale = read();
      cache.clear();
      await expectLater(stale, throwsStateError);
      expect(parses, 3);
      expect(await read(), [3]);
      expect(loads, 2);
    },
  );

  test(
    'memory pressure preserves in-flight reads without refilling the cache',
    () async {
      final cache = OtcommerceReadCache();
      final pending = Completer<Map<String, dynamic>>();
      var calls = 0;
      Future<Map<String, dynamic>> load() => cache.read(
        key: 'product',
        ttl: const Duration(minutes: 1),
        load: () {
          calls++;
          return pending.future;
        },
      );
      final first = load();
      cache.releaseMemory();
      final second = load();
      expect(calls, 1);
      pending.complete({'id': 'sample'});
      expect(await first, {'id': 'sample'});
      expect(await second, {'id': 'sample'});
      expect(cache.byteSize, 0);
      await load();
      await load();
      expect(calls, 2);
      expect(cache.entryCount, 1);
    },
  );

  test(
    'cache hits avoid network, expire at TTL and refresh bypasses saved data',
    () async {
      var now = DateTime.utc(2026);
      var reads = 0;
      final cache = OtcommerceReadCache(now: () => now);
      Future<Map<String, dynamic>> load() async => {'read': ++reads};
      Future<Map<String, dynamic>> read({bool force = false}) => cache.read(
        key: 'a',
        ttl: const Duration(seconds: 10),
        load: load,
        forceRefresh: force,
      );
      final first = await read();
      first['read'] = 99;
      expect((await read())['read'], 1);
      now = now.add(const Duration(seconds: 10));
      expect((await read())['read'], 2);
      expect((await read(force: true))['read'], 3);
      expect((await read())['read'], 3);
    },
  );

  test(
    'in-flight reads deduplicate and failures/partial data do not get cached',
    () async {
      final cache = OtcommerceReadCache();
      var calls = 0;
      final response = Completer<Map<String, dynamic>>();
      Future<Map<String, dynamic>> load() {
        calls++;
        return response.future;
      }

      final a = cache.read(
        key: 'a',
        ttl: const Duration(minutes: 1),
        load: load,
      );
      final b = cache.read(
        key: 'a',
        ttl: const Duration(minutes: 1),
        load: load,
        forceRefresh: true,
      );
      expect(identical(a, b), isTrue);
      expect(calls, 1);
      response.complete({'ok': true});
      await Future.wait([a, b]);
      for (var i = 0; i < 2; i++) {
        await expectLater(
          cache.read(
            key: 'bad',
            ttl: const Duration(minutes: 1),
            load: () async => throw StateError('network'),
          ),
          throwsStateError,
        );
      }
      expect(cache.entryCount, 1);
      var partial = 0;
      for (var i = 0; i < 2; i++) {
        await cache.read(
          key: 'partial',
          ttl: const Duration(minutes: 1),
          load: () async => {'partial': ++partial},
          shouldCache: (_) => false,
        );
      }
      expect(partial, 2);
      expect(cache.entryCount, 1);
    },
  );

  test(
    'clear and dispose fence late responses before they can populate a new scope',
    () async {
      final cache = OtcommerceReadCache();
      final stale = Completer<Map<String, dynamic>>();
      final old = cache.read(
        key: 'a',
        ttl: const Duration(minutes: 1),
        load: () => stale.future,
      );
      final assertion = expectLater(old, throwsStateError);
      cache.clear();
      await cache.read(
        key: 'a',
        ttl: const Duration(minutes: 1),
        load: () async => {'scope': 'new'},
      );
      stale.complete({'scope': 'old'});
      await assertion;
      expect(
        (await cache.read(
          key: 'a',
          ttl: const Duration(minutes: 1),
          load: () async => throw StateError('must hit cache'),
        ))['scope'],
        'new',
      );
      cache.dispose();
      expect(cache.byteSize, 0);
      expect(cache.entryCount, 0);
      await expectLater(
        cache.read(
          key: 'a',
          ttl: const Duration(minutes: 1),
          load: () async => {},
        ),
        throwsStateError,
      );
    },
  );

  test(
    'LRU entry and byte budgets are bounded; oversized values are not retained',
    () async {
      final cache = OtcommerceReadCache(maxEntries: 2, maxBytes: 64);
      var calls = 0;
      Future<void> read(String key, {String value = 'x'}) async {
        await cache.read(
          key: key,
          ttl: const Duration(minutes: 1),
          load: () async {
            calls++;
            return {'v': value};
          },
        );
      }

      await read('a');
      await read('b');
      await read('a');
      await read('c');
      expect(calls, 3);
      await read('b');
      expect(calls, 4);
      expect(cache.entryCount, 2);
      await read('large', value: 'x' * 100);
      await read('large', value: 'x' * 100);
      expect(calls, 6);
      expect(cache.byteSize, lessThanOrEqualTo(64));
      expect(cache.entryCount, 2);
      final many = OtcommerceReadCache();
      for (var i = 0; i < 80; i++) {
        await many.read(
          key: '$i',
          ttl: const Duration(minutes: 1),
          load: () async => {'i': i},
        );
      }
      expect(many.entryCount, 64);
      expect(many.byteSize, lessThanOrEqualTo(16 * 1024 * 1024));
      expect(
        OtcommerceReadCache.requestKey('/a', {'z': 1, 'a': 2}),
        OtcommerceReadCache.requestKey('/a', {'a': 2, 'z': 1}),
      );
    },
  );

  test(
    'home/product/search/photo/discovery have independent declared TTLs',
    () async {
      var now = DateTime.utc(2026);
      final api = _Api();
      final cache = OtcommerceReadCache(now: () => now);
      final catalog = OtcommerceCatalog(api, cache: cache);
      final store = OtcommerceStoreApi(api, cache: cache);
      Future<void> home() async {
        await store.storefront(_provider);
      }

      Future<void> product() async {
        await catalog.product(_provider, '123');
      }

      Future<void> search() async {
        await _search(catalog);
      }

      Future<void> photo() async {
        await catalog.photoResults(
          provider: _provider,
          photoToken: 'token',
          page: 1,
          sort: 'default',
        );
      }

      Future<void> discovery() async {
        await catalog.discovery(
          provider: _provider,
          itemId: '123',
          kind: 'seller',
        );
      }

      for (var i = 0; i < 2; i++) {
        await home();
        await product();
        await search();
        await photo();
        await discovery();
      }
      expect(api.calls.length, 5);
      now = now.add(const Duration(seconds: 31));
      await product();
      await home();
      await search();
      expect(api.calls.length, 6);
      now = now.add(const Duration(minutes: 2));
      await search();
      await photo();
      await discovery();
      await home();
      expect(api.calls.length, 9);
      now = now.add(const Duration(minutes: 10));
      await home();
      expect(api.calls.length, 10);
      final discoveryCall = api.calls.firstWhere(
        (c) => c.path.endsWith('/discovery'),
      );
      expect(discoveryCall.query, {
        'provider': '1688',
        'itemId': '123',
        'kind': 'seller',
        'page': 1,
        'limit': 12,
        'language': 'ru',
      });
    },
  );

  test(
    'all response-defining search and discovery parameters have separate keys',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      final variants = <Map<String, dynamic>>[
        {},
        {'query': 'shoes'},
        {'page': 2},
        {'sort': 'price'},
        {'provider': OtcommerceMarketplace.taobao},
        {'language': 'zh'},
        {'categoryId': '42'},
        {'minPrice': 2.0},
        {'maxPrice': 50.0},
        {'imageUrl': 'https://example.com/photo.jpg'},
      ];
      for (final v in variants) {
        await catalog.search(
          provider: v['provider'] ?? _provider,
          query: v['query'] ?? 'shirt',
          page: v['page'] ?? 1,
          sort: v['sort'] ?? 'default',
          language: v['language'] ?? 'ru',
          categoryId: v['categoryId'],
          minPrice: v['minPrice'],
          maxPrice: v['maxPrice'],
          imageUrl: v['imageUrl'],
        );
      }
      expect(api.calls.length, variants.length);
      await _search(catalog);
      expect(api.calls.length, variants.length);
      await catalog.discovery(
        provider: _provider,
        itemId: '123',
        kind: 'seller',
      );
      await catalog.discovery(
        provider: _provider,
        itemId: '123',
        kind: 'similar',
      );
      await catalog.discovery(
        provider: _provider,
        itemId: '123',
        kind: 'similar',
        page: 2,
      );
      expect(api.calls.length, variants.length + 3);
      await catalog.photoResults(
        provider: _provider,
        photoToken: 'a',
        page: 1,
        sort: 'default',
      );
      await catalog.photoResults(
        provider: _provider,
        photoToken: 'b',
        page: 1,
        sort: 'default',
      );
      expect(api.calls.length, variants.length + 5);
    },
  );

  test(
    'partial search is not cached, valid partial home is cached, mutable reads never cache',
    () async {
      final api = _Api();
      api.handler = (path, query) async => path.endsWith('/storefront')
          ? {
              'categories': [
                {'id': '1', 'name': 'Category', 'provider': '1688'},
              ],
              'sections': <dynamic>[],
              'partial': true,
            }
          : {'items': <dynamic>[], 'partial': true, 'hasMore': false};
      final cache = OtcommerceReadCache();
      final catalog = OtcommerceCatalog(api, cache: cache);
      final store = OtcommerceStoreApi(api, cache: cache);
      await _search(catalog);
      await _search(catalog);
      expect(api.calls.length, 2);
      await store.storefront(_provider);
      await store.storefront(_provider);
      expect(api.calls.length, 3);
      await store.storefront(_provider, forceRefresh: true);
      expect(api.calls.length, 4);
      for (var i = 0; i < 2; i++) {
        await store.favorites();
        await store.cart(84);
        await store.quote(84);
      }
      expect(api.calls.length, 8);
      expect(api.writes, 2);
    },
  );

  test(
    'provider scope changes clear caches and fence held old clients including logout',
    () async {
      final api = _Api();
      final pending = Completer<Map<String, dynamic>>();
      api.handler = (path, query) => pending.future;
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          otcommerceIdentityProvider.overrideWith((ref) => ref.watch(_scope)),
        ],
      );
      addTearDown(container.dispose);
      final old = container.read(otcommerceCatalogProvider);
      final response = _search(old);
      final assertion = expectLater(response, throwsStateError);
      container.read(_scope.notifier).set('other-domain:2');
      await container.pump();
      final current = container.read(otcommerceCatalogProvider);
      expect(identical(old, current), isFalse);
      pending.complete({
        'items': <dynamic>[],
        'partial': false,
        'hasMore': false,
      });
      await assertion;
      api.handler = null;
      await _search(current);
      await _search(current);
      expect(api.calls.length, 2);
      container.read(_scope.notifier).set(null);
      await container.pump();
      await expectLater(_search(current), throwsStateError);
      expect(container.read(otcommerceReadCacheProvider).entryCount, 0);
    },
  );

  test(
    'unavailable results and malformed successful responses never poison the cache',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      api.handler = (path, query) async => {
        'items': <dynamic>[],
        'partial': false,
        'hasMore': false,
        'unavailableReason': 'category_unavailable',
      };
      await _search(catalog);
      await _search(catalog);
      expect(api.calls.length, 2);
      api.handler = (path, query) async => {
        'item': {'id': 'bad-prefixed-id', 'provider': '1688'},
      };
      await expectLater(
        catalog.product(_provider, '123'),
        throwsFormatException,
      );
      api.handler = null;
      await catalog.product(_provider, '123');
      await catalog.product(_provider, '123');
      expect(api.calls.length, 4);
    },
  );

  test(
    'shop reads allow bounded supplier latency without altering collection requests',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      final store = OtcommerceStoreApi(api);
      await store.storefront(_provider);
      await catalog.product(_provider, '123');
      await _search(catalog);
      await catalog.discovery(
        provider: _provider,
        itemId: '123',
        kind: 'similar',
      );
      await catalog.photoResults(
        provider: _provider,
        photoToken: 'token',
        page: 1,
        sort: 'default',
      );
      expect(
        api.calls.take(4).map((call) => call.options?.receiveTimeout),
        const [
          Duration(seconds: 55),
          Duration(seconds: 35),
          Duration(seconds: 55),
          Duration(seconds: 55),
        ],
      );
      expect(
        api.calls.last.options?.receiveTimeout,
        const Duration(seconds: 95),
      );
      await store.favorites();
      await store.cart(84);
      expect(
        api.calls.skip(5).map((call) => call.options),
        everyElement(isNull),
      );
    },
  );

  test(
    'feed preserves opaque cursors and scopes cache pages, refresh and TTL',
    () async {
      var now = DateTime.utc(2026);
      final api = _Api();
      api.handler = (path, query) async => {
        'items': [
          {'id': '1', 'provider': query['provider']},
        ],
        'hasMore': true,
        'partial': false,
        'nextCursor': 'signed-next',
      };
      final catalog = OtcommerceCatalog(
        api,
        cache: OtcommerceReadCache(now: () => now),
      );
      final first = await catalog.feed(provider: _provider);
      expect(first.nextCursor, 'signed-next');
      expect(first.hasMore, isTrue);
      await catalog.feed(provider: _provider);
      expect(api.calls.length, 1);
      await catalog.feed(provider: _provider, cursor: 'signed-next');
      expect(api.calls.length, 2);
      expect(api.calls.last.path, '/shop/otcommerce/feed');
      expect(api.calls.last.query, {
        'provider': '1688',
        'language': 'ru',
        'cursor': 'signed-next',
      });
      expect(
        api.calls.last.options?.receiveTimeout,
        const Duration(seconds: 55),
      );
      await catalog.feed(provider: OtcommerceMarketplace.taobao);
      await catalog.feed(provider: _provider, language: 'zh');
      expect(api.calls.length, 4);
      await catalog.feed(provider: _provider, forceRefresh: true);
      expect(api.calls.length, 5);
      now = now.add(const Duration(minutes: 2));
      await catalog.feed(provider: _provider);
      expect(api.calls.length, 6);
      for (final cursor in [null, '', 123]) {
        expect(
          OtcommerceSearchPage.fromJson({
            'items': <dynamic>[],
            'nextCursor': cursor,
          }).nextCursor,
          isNull,
        );
      }
    },
  );

  for (final provider in OtcommerceMarketplace.values) {
    test('empty ${provider.code} feed does not hide fresh goods', () async {
      final api = _Api();
      api.handler = (path, query) async => {
        'items': [
          if (api.calls.length > 1)
            {
              'provider': provider.code,
              'id': '77',
              'expired': api.calls.length == 2,
              'incomplete': api.calls.length == 3,
            },
        ],
        if (api.calls.length == 2) 'maintenanceProviders': [provider.code],
        'hasMore': false,
      };
      final catalog = OtcommerceCatalog(api);
      Future<OtcommerceSearchPage> feed() => catalog.feed(provider: provider);
      expect((await feed()).items, isEmpty);
      final maintenance = await feed();
      expect(maintenance.maintenanceProviders, [provider]);
      expect(maintenance.items, isEmpty);
      expect((await feed()).items, isEmpty);
      expect((await feed()).items.single.id, '77');
      expect((await feed()).items.single.id, '77');
      expect(api.calls, hasLength(4));
    });
  }

  test('scope changes also fence a cache-hit future before delivery', () async {
    var current = true;
    final cache = OtcommerceReadCache(isCurrent: () => current);
    await cache.read(
      key: 'a',
      ttl: const Duration(minutes: 1),
      load: () async => {'owner': 1},
    );
    final cached = cache.read(
      key: 'a',
      ttl: const Duration(minutes: 1),
      load: () async => throw StateError('must use cache'),
    );
    current = false;
    await expectLater(cached, throwsStateError);
    expect(cache.entryCount, 0);
  });

  test('ApiClient replacement invalidates same-account cached reads', () async {
    final first = _Api();
    final second = _Api();
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(first),
        otcommerceIdentityProvider.overrideWithValue('site:1'),
      ],
    );
    addTearDown(container.dispose);
    final old = container.read(otcommerceCatalogProvider);
    await _search(old);
    await _search(old);
    expect(first.calls.length, 1);
    container.updateOverrides([
      apiClientProvider.overrideWithValue(second),
      otcommerceIdentityProvider.overrideWithValue('site:1'),
    ]);
    await container.pump();
    await _search(container.read(otcommerceCatalogProvider));
    expect(second.calls.length, 1);
    await expectLater(_search(old), throwsStateError);
  });
}
