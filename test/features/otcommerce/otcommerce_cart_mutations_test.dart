import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_cart_mutations.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_orders_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';

Map<String, dynamic> row({
  int revision = 2,
  int quantity = 3,
  String sku = 'blue',
  bool selected = true,
}) => {
  'id': 'line-1',
  'revision': revision,
  'quantity': quantity,
  'configurationId': sku,
  'selected': selected,
  'product': {'provider': '1688', 'id': '99', 'title': 'Test'},
};

class _Api implements ApiClient {
  final writes = <String>[], reads = <int>[];
  final deadlines = <Duration?>[];
  final rows = <Map<String, dynamic>>[];
  Object? failure = TimeoutException('lost response');
  Completer<void>? wait;
  bool readFailed = false;
  Map<String, dynamic> reply = {};
  Future<Response<T>> _reply<T>(
    String method,
    String path,
    Options? options,
  ) async {
    writes.add(method);
    deadlines.add(options?.receiveTimeout);
    await wait?.future;
    if (failure case final e?) throw e;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: reply as T,
    );
  }

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    reads.add(queryParameters?['clientCodeId'] as int? ?? -1);
    if (readFailed) throw TimeoutException('offline');
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'items': rows} as T,
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _reply('POST', path, options);
  @override
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _reply('PUT', path, options);
  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _reply('PATCH', path, options);
  @override
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) => _reply('DELETE', path, options);
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Api api;
  late ProviderContainer container;
  late OtcommerceCartMutations service;
  late int codeId;
  final line = OtcommerceCartLine.fromJson(row(quantity: 1, revision: 1));
  setUp(() {
    codeId = 84;
    api = _Api();
    container = ProviderContainer(
      overrides: [
        otcommerceIdentityProvider.overrideWithValue('client'),
        otcommerceCartScopeProvider.overrideWith(
          (ref) => (identity: 'client', codeId: codeId),
        ),
        otcommerceStoreApiProvider.overrideWithValue(OtcommerceStoreApi(api)),
      ],
    );
    addTearDown(container.dispose);
    service = container.read(otcommerceCartMutationsProvider);
  });

  test('a lost favorite PUT is confirmed with a single fresh read', () async {
    expect(await container.read(otcommerceFavoritesProvider.future), isEmpty);
    api.rows.add(row()['product'] as Map<String, dynamic>);
    await container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(line.product, true);
    expect(api.reads, [-1, -1]);
    expect(api.writes, ['PUT']);
    expect(api.deadlines, [const Duration(seconds: 35)]);
    expect(
      container.read(otcommerceFavoritesProvider).requireValue.single.identity,
      line.product.identity,
    );
  });

  test('double tap shares the same write and its recovery read', () async {
    api.wait = Completer();
    api.rows.add(row());
    final first = service.add(line.product, 'blue', 3);
    final second = service.add(line.product, 'blue', 3);
    api.wait!.complete();
    await Future.wait([first, second]);
    expect(api.writes, ['POST']);
    expect(api.reads, [84]);
  });

  test(
    'lost add acknowledgement uses a fresh cart and never repeats POST',
    () async {
      expect(await container.read(otcommerceCartProvider.future), isEmpty);
      api.rows.add(row());
      await service.add(line.product, 'blue', 3);
      expect(api.writes, ['POST']);
      expect(api.deadlines, [const Duration(seconds: 35)]);
      expect(api.reads, [84, 84]);
      expect(
        container.read(otcommerceCartProvider).requireValue.single.quantity,
        3,
      );
    },
  );

  test(
    'another SKU does not confirm a malformed add acknowledgement',
    () async {
      api.failure = null;
      api.rows.add(row(sku: 'green'));
      await expectLater(
        service.add(line.product, 'blue', 3),
        throwsA(isA<OtcommerceCartRefreshFailed>()),
      );
      expect(api.writes, ['POST']);
      expect(api.reads, [84]);
    },
  );

  test('a lost PATCH checks the requested values and revision', () async {
    api.rows.add(row());
    await service.change(line, quantity: 3);
    expect(api.writes, ['PATCH']);
    expect(api.reads, [84]);
    expect(api.deadlines, [const Duration(seconds: 35)]);
    api.rows[0] = row(revision: 1);
    await expectLater(
      service.change(line, quantity: 3),
      throwsA(isA<OtcommerceCartRefreshFailed>()),
    );
    api.rows[0] = row(quantity: 1, selected: false);
    await service.change(line, selected: false);
    expect(api.writes, hasLength(3));
    expect(api.reads, hasLength(3));
  });

  test('a lost DELETE succeeds only if the item is gone', () async {
    await service.change(line, remove: true);
    expect(api.writes, ['DELETE']);
    expect(api.reads, [84]);
    api.rows.add(row());
    await expectLater(
      service.change(line, remove: true),
      throwsA(isA<OtcommerceCartRefreshFailed>()),
    );
  });

  test('no read for another code when a late response is lost', () async {
    api.wait = Completer();
    final pending = service.add(line.product, 'blue', 3);
    codeId = 85;
    container.invalidate(otcommerceCartScopeProvider);
    api.wait!.complete();
    await pending;
    expect(api.writes, ['POST']);
    expect(api.reads, isEmpty);
  });

  test(
    'changed data and failed recheck is not an invitation to resubmit',
    () async {
      api.failure = null;
      api.reply = {'item': row()};
      api.readFailed = true;
      await expectLater(
        service.change(line, quantity: 3),
        throwsA(
          isA<OtcommerceCartRefreshFailed>().having(
            (e) => e.unknownWrite,
            'unknownWrite',
            false,
          ),
        ),
      );
      expect(api.writes, ['PATCH']);
      expect(api.reads, [84]);
    },
  );

  test(
    'explicit stock rejection preserves original reason without a verification read',
    () async {
      final opts = RequestOptions(path: '/shop/otcommerce/cart');
      final failure = DioException.badResponse(
        statusCode: 409,
        requestOptions: opts,
        response: Response(
          statusCode: 409,
          requestOptions: opts,
          data: {'reason': 'insufficient_stock'},
        ),
      );
      api.failure = failure;
      await expectLater(
        service.add(line.product, 'blue', 3),
        throwsA(same(failure)),
      );
      expect(api.reads, isEmpty);
      expect(api.writes, ['POST']);
    },
  );

  test(
    'quote covers server budget and overall order timeout triggers lookup',
    () async {
      api.failure = null;
      await container.read(otcommerceStoreApiProvider).quote(84);
      expect(api.deadlines, [const Duration(seconds: 50)]);
      expect(
        OtcommerceOrdersApi.outcomeUnknown(TimeoutException('overall')),
        isTrue,
      );
    },
  );
}
