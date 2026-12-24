import 'dart:async';
import 'dart:typed_data';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product_pages.dart';
import 'package:dio/dio.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_catalog.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';

class _OrientationCompressor extends UnsupportedFlutterImageCompress {
  bool? corrected, retainedExif;
  CompressFormat? requestedFormat;
  final upright = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 9, 8, 7, 6, 5]);
  @override
  Future<Uint8List> compressWithList(
    Uint8List image, {
    int minWidth = 1920,
    int minHeight = 1080,
    int quality = 95,
    int rotate = 0,
    int inSampleSize = 1,
    bool autoCorrectionAngle = true,
    CompressFormat format = CompressFormat.jpeg,
    bool keepExif = false,
  }) async {
    corrected = autoCorrectionAngle;
    retainedExif = keepExif;
    requestedFormat = format;
    return upright;
  }
}

class _SearchClock extends Stopwatch {
  @override
  Duration elapsed = Duration.zero;

  @override
  void reset() => elapsed = Duration.zero;
}

class _Api implements ApiClient {
  bool hang = false;
  final calls = <({String path, Map<String, dynamic> query, dynamic data})>[];
  Map<String, dynamic> response = {
    'items': [
      for (final provider in ['1688', 'taobao', 'poizon'])
        {'id': '123', 'provider': provider, 'title': provider},
    ],
    'hasMore': true,
    'partial': false,
    'nextCursor': 'opaque-next',
  };
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    calls.add((path: path, query: {...?queryParameters}, data: null));
    if (hang) return Completer<Response<T>>().future;
    return Response<T>(
      data: response as T,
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
    calls.add((path: path, query: {...?queryParameters}, data: data));
    return Response<T>(
      data: {...response, 'photoToken': 'opaque-photo'} as T,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'Tmall only is limited to Taobao and never sent during photo search',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      for (final provider in [null, ...OtcommerceMarketplace.values]) {
        expect(
          () => catalog.searchMarketplaces(
            provider: provider,
            tmallOnly: true,
            query: '',
            sort: 'default',
            photoToken: provider == OtcommerceMarketplace.taobao
                ? 'token'
                : null,
          ),
          throwsArgumentError,
        );
      }
      expect(api.calls, isEmpty);
      await catalog.searchMarketplaces(
        provider: OtcommerceMarketplace.taobao,
        query: 'обувь',
        sort: 'default',
        tmallOnly: true,
      );
      expect(api.calls.single.query['tmallOnly'], '1');
    },
  );

  test(
    'old cards remain readable and new marketplace hints do not change SKU prices',
    () {
      final p = OtcommerceProduct.fromJson({
        'id': '19',
        'provider': 'taobao',
        'brandName': 'other/其他',
        'features': ['Tmall'],
        'batchLotQuantity': 3,
        'article': 'AB-01',
        'configuredItems': [
          {
            'id': 'red',
            'options': [],
            'priceCny': 8,
            'listPriceCny': 10,
            'priceTiers': [
              {'minQuantity': 6, 'priceCny': 5},
            ],
          },
        ],
      });
      expect(p.marketplaceLabel, 'Tmall');
      expect(p.brandName, isEmpty);
      expect(p.batchLotQuantity, 3);
      expect(p.article, 'AB-01');
      expect(p.configuredItems.single.priceCny, 8);
      expect(p.configuredItems.single.priceTiers.single.priceCny, 5);
      final page = OtcommerceSearchPage.fromJson({
        'hasMore': false,
        'items': [
          {'id': '2', 'provider': 'taobao', 'title': 'OK'},
          {
            'id': '3',
            'provider': 'taobao',
            'features': ['Incomplete'],
          },
          {'id': '4', 'provider': 'taobao', 'isSellAllowed': false},
        ],
      });
      expect(page.items.single.id, '2');
    },
  );
  test(
    'search facets are optional, bounded and scoped to a known provider',
    () {
      final data = _Api().response;
      expect(OtcommerceSearchPage.fromJson(data).facets, isEmpty);
      final page = OtcommerceSearchPage.fromJson({
        ...data,
        'facets': [
          null,
          {
            'provider': 'other',
            'brands': [
              {'id': 'b', 'name': 'Other'},
            ],
          },
          {'provider': 'poizon', 'brands': 'bad', 'properties': false},
          {
            'provider': '1688',
            'brands': [
              for (final id in [null, 'comma,parts', 'a' * 513, '..', ''])
                {'id': id, 'name': 'Invalid'},
              {'id': 'missing-name'},
              {'id': 'blank', 'name': '  '},
              {'id': 'long', 'name': 'x' * 101},
              for (var i = 0; i < 45; i++) {'id': 'b-$i', 'name': 'Brand $i'},
            ],
            'properties': [
              {
                'id': 'empty',
                'name': 'Empty',
                'values': [null],
              },
              for (var i = 0; i < 10; i++)
                {
                  'id': 'p_$i',
                  'name': 'P$i',
                  'values': [
                    for (var v = 0; v < 26; v++)
                      {'id': 'v$v', 'name': 'Value $v'},
                  ],
                },
            ],
          },
        ],
      });
      expect(page.items, hasLength(3));
      final options = page.facets.single;
      expect(options.provider, OtcommerceMarketplace.alibaba1688);
      expect(options.brands.first.id, 'b-0');
      expect(options.brands, hasLength(40));
      expect(options.properties, hasLength(8));
      expect(options.properties.first.values, hasLength(24));
    },
  );

  test(
    'brand and property IDs participate in the request and cache key',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      Future<OtcommerceSearchPage> search(String? id) =>
          catalog.searchMarketplaces(
            provider: OtcommerceMarketplace.taobao,
            query: '',
            categoryId: '45',
            sort: 'price',
            brandId: id,
            properties: id == null ? [] : ['red-1', 'small_2'],
          );
      await search('brand_1');
      expect(api.calls.single.query['brandId'], 'brand_1');
      expect(api.calls.single.query['properties'], 'red-1,small_2');
      await search('brand_2');
      await search('brand_2');
      await search(null);
      expect(api.calls, hasLength(3));
      expect(api.calls.last.query, isNot(contains('brandId')));
      expect(api.calls.last.query, isNot(contains('properties')));
      expect(
        () => catalog.searchMarketplaces(
          query: 'q',
          sort: 'default',
          brandId: 'unscoped',
        ),
        throwsArgumentError,
      );
      expect(
        () => catalog.searchMarketplaces(
          provider: OtcommerceMarketplace.taobao,
          photoToken: 'photo',
          query: '',
          sort: 'default',
          brandId: 'brand',
        ),
        throwsArgumentError,
      );
      expect(
        () => catalog.searchMarketplaces(
          provider: OtcommerceMarketplace.taobao,
          query: 'q',
          sort: 'default',
          properties: [for (var i = 0; i < 7; i++) 'v$i'],
        ),
        throwsArgumentError,
      );
      expect(api.calls, hasLength(3));
    },
  );

  test(
    'optional search categories tolerate missing and invalid suggestions',
    () {
      final data = _Api().response;
      OtcommerceSearchPage parse(Object? entries) =>
          OtcommerceSearchPage.fromJson({
            ...data,
            'categorySuggestions': entries,
          });
      expect(OtcommerceSearchPage.fromJson(data).categorySuggestions, isEmpty);
      expect(parse({}).categorySuggestions, isEmpty);
      const valid = {'provider': 'taobao', 'id': '50005050', 'name': '耳机'};
      final page = parse([
        null,
        'invalid',
        {...valid, 'provider': 'unknown'},
        for (final id in [null, 12, '', '0', '01', 'abb-53', '1' * 101])
          {...valid, 'id': id},
        for (final name in [null, 12, '  ', 'a' * 101])
          {...valid, 'name': name},
        valid,
        {...valid, 'name': 'duplicate'},
        for (final id in ['2', '3', '4']) {...valid, 'id': id},
        {...valid, 'provider': '1688', 'name': ' Аудио '},
      ]);
      expect(page.items, hasLength(3));
      expect(page.categorySuggestions.map((c) => c.id), [
        '50005050',
        '2',
        '3',
        '50005050',
      ]);
      expect(page.categorySuggestions.first.name, '耳机');
      expect(page.categorySuggestions.last.name, 'Аудио');
      expect(
        page.categorySuggestions.last.provider,
        OtcommerceMarketplace.alibaba1688,
      );
    },
  );

  test(
    'category suggestions are withdrawn by an empty list but survive omitted fields',
    () {
      final pages = OtcommerceProductPages();
      final data = _Api().response;
      pages.addSearchPage(
        OtcommerceSearchPage.fromJson({
          ...data,
          'categorySuggestions': [
            {'provider': 'taobao', 'id': '712', 'name': 'Наушники'},
          ],
        }),
      );
      expect(pages.suggestions.single.id, '712');
      pages.addSearchPage(OtcommerceSearchPage.fromJson(data));
      expect(pages.suggestions.single.id, '712');
      pages.addSearchPage(
        OtcommerceSearchPage.fromJson({'items': [], 'categorySuggestions': []}),
      );
      expect(pages.suggestions, isEmpty);
      expect(pages.items, hasLength(3));
    },
  );

  test(
    'repeating a query refreshes both supplied and withdrawn suggestions',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      final products = api.response;
      Future<OtcommerceSearchPage> read() =>
          catalog.searchMarketplaces(query: 'наушники', sort: 'default');
      api.response = {
        ...products,
        'categorySuggestions': [
          {'provider': 'taobao', 'id': '712', 'name': 'Наушники'},
        ],
      };
      expect((await read()).categorySuggestions.single.id, '712');
      api.response = {...products, 'categorySuggestions': []};
      expect((await read()).categorySuggestions, isEmpty);
      api.response = products;
      expect((await read()).updatesCategorySuggestions, isFalse);
      expect((await read()).items, hasLength(3));
      expect(api.calls, hasLength(3));
    },
  );

  test(
    'ephemeral search previews are shown once in each provider scope and never cached',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      for (final provider in [null, ...OtcommerceMarketplace.values]) {
        final scope = provider?.code ?? 'all';
        Future<OtcommerceSearchPage> read() => catalog.searchMarketplaces(
          provider: provider,
          query: 'горный велосипед',
          sort: 'default',
        );
        api.response = {
          'items': [
            {
              'id': '123',
              'provider': provider?.code ?? '1688',
              'title': 'Велосипед',
            },
          ],
          'hasMore': true,
          'nextCursor': 'preview-$scope',
          'ephemeral': true,
        };
        final preview = await read();
        expect(preview.items.single.title, 'Велосипед');
        expect(preview.nextCursor, 'preview-$scope');
        api.response = {
          ...api.response,
          'ephemeral': false,
          'nextCursor': 'fresh-$scope',
        };
        expect((await read()).nextCursor, 'fresh-$scope');
        expect((await read()).nextCursor, 'fresh-$scope');
        expect(
          api.calls.where((call) => call.query['provider'] == scope),
          hasLength(2),
        );
      }
    },
  );

  test('maintenance is optional and only accepts known marketplace codes', () {
    for (final value in [
      null,
      'poizon',
      {'provider': 'poizon'},
    ]) {
      expect(
        OtcommerceSearchPage.fromJson({
          'items': [],
          'maintenanceProviders': value,
        }).maintenanceProviders,
        isEmpty,
      );
    }
    final page = OtcommerceSearchPage.fromJson({
      'items': [
        {'provider': 'taobao', 'id': '1'},
        {'provider': 'poizon', 'id': '2', 'expired': true},
      ],
      'maintenanceProviders': [
        'poizon',
        'poizon',
        'taobao',
        'unknown',
        1688,
        {'provider': '1688'},
      ],
    });
    expect(page.maintenanceProviders, [OtcommerceMarketplace.poizon]);
    expect(page.items.single.provider, OtcommerceMarketplace.taobao);
    expect(page.incomplete, isFalse);
  });

  test(
    'maintenance does not cache mixed marketplace results or photo searches',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      final ready = api.response;
      for (final token in [null, 'photo']) {
        Future<OtcommerceSearchPage> read() => catalog.searchMarketplaces(
          query: '',
          photoToken: token,
          sort: 'default',
        );
        api.response = {
          'items': [
            {'provider': '1688', 'id': '1'},
          ],
          'maintenanceProviders': ['taobao', 'poizon'],
          'hasMore': true,
          'nextCursor': 'next',
        };
        final mixed = await read();
        expect(mixed.maintenanceProviders, [
          OtcommerceMarketplace.taobao,
          OtcommerceMarketplace.poizon,
        ]);
        expect(mixed.items.single.provider, OtcommerceMarketplace.alibaba1688);
        expect(mixed.hasMore, isTrue);
        expect(mixed.nextCursor, 'next');
        api.response = ready;
        expect((await read()).maintenanceProviders, isEmpty);
        expect((await read()).items, hasLength(3));
      }
      expect(api.calls, hasLength(4));
    },
  );

  test(
    'pending and partial providers survive parsing without caching an unfinished page',
    () async {
      final api = _Api();
      api.response = {
        ...api.response,
        'items': [
          {
            ...(api.response['items'] as List).first as Map<String, dynamic>,
            'searchMatch': 'alternative',
          },
        ],
        'pendingProviders': ['taobao', 'taobao', 'unknown'],
      };
      final catalog = OtcommerceCatalog(api);
      Future<OtcommerceSearchPage> read() =>
          catalog.searchMarketplaces(query: 'кабриолет', sort: 'default');
      final pending = await read();
      expect(pending.pendingProviders, [OtcommerceMarketplace.taobao]);
      expect(pending.items.single.isSearchAlternative, isTrue);
      api.response = {
        'items': [],
        'partial': true,
        'retryFromStart': true,
        'unavailableProviders': [
          {'provider': 'poizon', 'reason': 'search_timeout'},
          {'provider': 'unknown'},
        ],
      };
      final partial = await read();
      expect(partial.retryFromStart, isTrue);
      expect(partial.unavailableProviders, [OtcommerceMarketplace.poizon]);
      expect(partial.pendingProviders, isEmpty);
      await read();
      expect(api.calls, hasLength(3));
    },
  );

  testWidgets('product deadline releases shared read after 35 seconds', (
    tester,
  ) async {
    final api = _Api()..hang = true;
    final catalog = OtcommerceCatalog(api);
    Future<OtcommerceProduct> open() =>
        catalog.product(OtcommerceMarketplace.taobao, '123');
    final timeout = expectLater(
      open(),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.receiveTimeout,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 35));
    await timeout;
    api.hang = false;
    api.response = {
      'item': {'id': '123', 'provider': 'taobao', 'title': 'Доступный товар'},
    };
    expect((await open()).title, 'Доступный товар');
    expect(api.calls, hasLength(2));
  });

  testWidgets('text search has a deadline and retry starts a fresh request', (
    tester,
  ) async {
    final api = _Api()..hang = true;
    final catalog = OtcommerceCatalog(api);
    Future<OtcommerceSearchPage> search() =>
        catalog.searchMarketplaces(query: 'Машика для барби', sort: 'default');
    final first = expectLater(
      search(),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.receiveTimeout,
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 20));
    await first;
    api.hang = false;
    expect((await search()).items.length, 3);
    expect(api.calls, hasLength(2));
    expect(api.calls.last.query['q'], 'Машика для барби');
  });

  test(
    'a search shares 45 seconds between reads until new visible cards arrive',
    () {
      final clock = _SearchClock();
      final window = OtcommerceSearchWindow(clock: clock);
      expect(window.startRead(automatic: false), const Duration(seconds: 45));
      clock.elapsed = const Duration(seconds: 18);
      expect(window.startRead(automatic: true), const Duration(seconds: 27));
      clock.elapsed = const Duration(seconds: 37);
      expect(window.startRead(automatic: true), const Duration(seconds: 8));
      clock.elapsed = const Duration(seconds: 45);
      expect(window.canContinue, isFalse);
      window.finish();
      expect(window.canContinue, isTrue);
      expect(window.startRead(automatic: true), const Duration(seconds: 45));
      clock.elapsed = const Duration(seconds: 43);
      expect(window.startRead(automatic: false), const Duration(seconds: 45));
    },
  );

  testWidgets('the last text page uses only its remaining time', (
    tester,
  ) async {
    final api = _Api()..hang = true;
    final catalog = OtcommerceCatalog(api);
    const remaining = Duration(milliseconds: 850);
    final timeout = expectLater(
      catalog.searchMarketplaces(
        query: 'рюкзак',
        sort: 'default',
        cursor: 'next',
        remaining: remaining,
      ),
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.receiveTimeout,
        ),
      ),
    );
    await tester.pump(remaining);
    await timeout;
    expect(api.calls.single.query, {
      'provider': 'all',
      'q': 'рюкзак',
      'sort': 'default',
      'cursor': 'next',
      'language': 'ru',
    });
  });

  test(
    'empty or unfinished text pages cannot hide a fresh result in the cache',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      Future<OtcommerceSearchPage> read() =>
          catalog.searchMarketplaces(query: 'рюкзак', sort: 'default');
      final success = api.response;
      api.response = {'items': [], 'hasMore': false};
      expect((await read()).autoContinue, isNull);
      api.response = {
        'items': [
          {'id': '1', 'provider': '1688', 'expired': true},
        ],
        'autoContinue': false,
      };
      final expired = await read();
      expect(expired.autoContinue, isFalse);
      expect(expired.items, isEmpty);
      api.response = {...success, 'autoContinue': true};
      expect((await read()).autoContinue, isTrue);
      api.response = success;
      expect((await read()).autoContinue, isNull);
      expect((await read()).items, hasLength(3));
      expect(api.calls, hasLength(4));
    },
  );

  test('appending products keeps supplier order and replaces repeated IDs', () {
    OtcommerceProduct item(String provider, String title) =>
        OtcommerceProduct.fromJson({
          'provider': provider,
          'id': '1',
          'title': title,
        });
    final pages = OtcommerceProductPages();
    final first = item('1688', 'First');
    final second = item('taobao', 'Second');
    pages.addPage([first, second]);
    final updated = item('1688', 'Updated');
    final last = item('poizon', 'Last');
    pages.addPage([last, first, updated, last]);
    expect(pages.items, [updated, second, last]);
    expect(() => pages.items.clear(), throwsUnsupportedError);
  });

  test(
    'invalid pages never enter the cache and concurrent readers stay isolated',
    () async {
      final api = _Api();
      final catalog = OtcommerceCatalog(api);
      Future<OtcommerceSearchPage> read() =>
          catalog.searchMarketplaces(query: 'shoes', sort: 'default');
      final valid = api.response;
      api.response = {
        'items': [
          {'provider': 'unknown', 'id': '123'},
        ],
      };
      await expectLater(read(), throwsFormatException);
      api.response = valid;
      final pages = await Future.wait([read(), read()]);
      expect(api.calls, hasLength(2));
      expect(pages.first.items, hasLength(3));
      expect(pages.last.items.first, isNot(same(pages.first.items.first)));
      final cached = await read();
      expect(cached.items, hasLength(3));
      expect(api.calls, hasLength(2));
    },
  );

  test('expired search items stay hidden when reading the cache', () async {
    final api = _Api();
    api.response['items'] = [
      {'id': '123', 'provider': 'taobao', 'expired': true},
      {'id': '456', 'provider': 'taobao'},
    ];
    final catalog = OtcommerceCatalog(api);
    for (var read = 0; read < 2; read++) {
      final result = await catalog.searchMarketplaces(
        query: 'bags',
        sort: 'default',
      );
      expect(result.items.map((item) => item.id), ['456']);
      expect(result.hasMore, isTrue);
      expect(result.nextCursor, 'opaque-next');
    }
    expect(api.calls, hasLength(1));
  });

  test(
    'all suppliers retain identity and server cursor; filters stay RUB',
    () async {
      final api = _Api(), catalog = OtcommerceCatalog(_Api());
      final search = OtcommerceCatalog(api);
      final first = await search.searchMarketplaces(
        query: 'shoes',
        sort: 'price',
        minPriceRub: 129.5,
        maxPriceRub: 1000,
      );
      expect(api.calls.single.path, '/shop/otcommerce/search');
      expect(api.calls.single.query, {
        'provider': 'all',
        'q': 'shoes',
        'sort': 'price',
        'language': 'ru',
        'minPriceRub': '129.50',
        'maxPriceRub': '1000.00',
      });
      expect(first.items.map((x) => x.identity).toSet(), hasLength(3));
      expect(first.nextCursor, 'opaque-next');
      await search.searchMarketplaces(
        query: 'shoes',
        sort: 'price',
        minPriceRub: 129.5,
        maxPriceRub: 1000,
        cursor: first.nextCursor,
      );
      expect(api.calls.last.query['cursor'], 'opaque-next');
      expect(api.calls.last.query.containsKey('page'), false);
      // The legacy catalog remains callable for older consumers.
      await catalog.search(
        provider: OtcommerceMarketplace.taobao,
        query: 'shoes',
        page: 1,
        sort: 'default',
      );
    },
  );
  test(
    'cache separates scope, cursor, sort and RUB bounds; refresh bypasses',
    () async {
      final api = _Api(), search = OtcommerceCatalog(_Api());
      final catalog = OtcommerceCatalog(api);
      await catalog.searchMarketplaces(query: 'shirt', sort: 'default');
      await catalog.searchMarketplaces(query: 'shirt', sort: 'default');
      expect(api.calls, hasLength(1));
      await catalog.searchMarketplaces(
        query: 'shirt',
        sort: 'default',
        provider: OtcommerceMarketplace.taobao,
      );
      await catalog.searchMarketplaces(query: 'shirt', sort: '-price');
      await catalog.searchMarketplaces(
        query: 'shirt',
        sort: 'default',
        minPriceRub: 10,
      );
      await catalog.searchMarketplaces(
        query: 'shirt',
        sort: 'default',
        cursor: 'cursor-2',
      );
      await catalog.searchMarketplaces(
        query: 'shirt',
        sort: 'default',
        forceRefresh: true,
      );
      expect(api.calls, hasLength(6));
      // Exercise an independent client/cache boundary too.
      await search.searchMarketplaces(query: 'shirt', sort: 'default');
    },
  );
  test(
    'photo upload bakes orientation even for small images and uploads prepared bytes',
    () async {
      final previous = FlutterImageCompressPlatform.instance;
      final compressor = _OrientationCompressor();
      FlutterImageCompressPlatform.instance = compressor;
      addTearDown(() => FlutterImageCompressPlatform.instance = previous);
      final api = _Api();
      final source = Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3, 4]);
      await OtcommerceCatalog(api).photoSearch(
        provider: null,
        unified: true,
        image: XFile.fromData(source, name: 'camera.jpg'),
      );
      expect(compressor.corrected, true);
      expect(compressor.retainedExif, false);
      expect(compressor.requestedFormat, CompressFormat.jpeg);
      final uploaded = (api.calls.single.data as FormData).files.single.value;
      expect(uploaded.contentType.toString(), 'image/jpeg');
      expect(
        await uploaded.finalize().expand((chunk) => chunk).toList(),
        compressor.upright,
      );
      expect(uploaded.length, greaterThan(source.length));
    },
  );

  test(
    'photo upload and later supplier/filter changes reuse only opaque token',
    () async {
      final api = _Api(),
          image = XFile.fromData(
            Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
            name: 'product.png',
          );
      final catalog = OtcommerceCatalog(api);
      final first = await catalog.photoSearch(
        provider: null,
        image: image,
        unified: true,
        sort: '-price',
        minPriceRub: 50,
      );
      expect(api.calls.single.path, '/shop/otcommerce/search');
      expect(api.calls.single.query['provider'], 'all');
      expect(api.calls.single.query.containsKey('q'), false);
      expect(api.calls.single.query['minPriceRub'], '50.00');
      expect((api.calls.single.data as FormData).files.single.key, 'image');
      await catalog.searchMarketplaces(
        query: '',
        sort: 'price',
        provider: OtcommerceMarketplace.poizon,
        photoToken: first.photoToken,
        maxPriceRub: 1500,
      );
      expect(api.calls.last.query['photoToken'], 'opaque-photo');
      expect(api.calls.last.query['provider'], 'poizon');
      expect(api.calls.last.query['maxPriceRub'], '1500.00');
      expect(api.calls.last.data, isNull);
    },
  );
}
