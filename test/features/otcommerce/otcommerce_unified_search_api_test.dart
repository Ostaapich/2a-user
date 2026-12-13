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

class _Api implements ApiClient {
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
