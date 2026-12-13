import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';

class _InterruptedAdapter implements HttpClientAdapter {
  bool online = false;
  final started = <String>[];
  final interrupted = Completer<void>();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    started.add(options.path);
    if (!online) {
      await Future.any([
        interrupted.future,
        if (cancelFuture != null) cancelFuture,
      ]);
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
    return ResponseBody.fromString(
      '{"value":"fresh"}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Response<dynamic> _response(String value) => Response<dynamic>(
  requestOptions: RequestOptions(path: '/tracks'),
  statusCode: 200,
  data: <String, dynamic>{'value': value},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  late Ref ref;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StaleDataCache.clearAll();
    container = ProviderContainer(retry: (_, _) => null);
    addTearDown(container.dispose);
    ref = container.read(Provider<Ref>((ref) => ref));
  });
  Future<String> read(
    String key,
    Future<Response<dynamic>> Function() request, {
    Duration timeout = StaleDataCache.defaultTimeout,
  }) async {
    final data = await StaleDataCache.getJson(
      ref: ref,
      cacheKey: key,
      label: 'test',
      request: request,
      timeout: timeout,
    );
    return data['value'] as String;
  }

  test(
    'reconnected refresh can use all three occupied metadata slots',
    () async {
      final adapter = _InterruptedAdapter();
      final api = ApiClient(
        adapterFactory: () => adapter,
        runtimeHeaders: () async => {},
      );
      const paths = ['/tracks', '/assemblies', '/photos'];
      for (final path in paths) {
        await read(path, () async => _response('saved'));
      }
      await Future<void>.delayed(Duration.zero);
      Future<List<String>> load() => Future.wait([
        for (final path in paths)
          read(
            path,
            () => api.get(path),
            timeout: const Duration(milliseconds: 750),
          ),
      ]);
      final saved = await load();
      expect(adapter.started, unorderedEquals(paths));
      expect(saved, ['saved', 'saved', 'saved']);
      expect(container.read(staleDataNoticeProvider), isNotNull);
      adapter.online = true;
      try {
        final retry = await load();
        expect(retry, ['fresh', 'fresh', 'fresh']);
        expect(adapter.started, unorderedEquals([...paths, ...paths]));
      } finally {
        adapter.interrupted.complete();
      }
    },
  );

  test(
    'old completion cannot retire a retry or replace newer cached data',
    () async {
      for (final oldFirst in [true, false]) {
        final key = 'tracks-$oldFirst';
        final old = Completer<Response<dynamic>>();
        final replacement = Completer<Response<dynamic>>();
        var starts = 0;
        Future<Response<dynamic>> request() =>
            ++starts == 1 ? old.future : replacement.future;
        await expectLater(
          read(key, request, timeout: const Duration(milliseconds: 15)),
          throwsA(isA<TimeoutException>()),
        );
        final retry = read(key, request);
        if (oldFirst) old.complete(_response('old'));
        await Future<void>.delayed(Duration.zero);
        final concurrent = read(key, request);
        replacement.complete(_response('new'));
        await Future<void>.delayed(Duration.zero);
        if (!oldFirst) old.complete(_response('old'));
        await Future<void>.delayed(Duration.zero);
        expect(await retry, 'new');
        expect(await concurrent, 'new');
        expect(starts, 2);
        expect(
          await read(key, () => Future.error(TimeoutException('offline'))),
          'new',
        );
      }
    },
  );

  test(
    'access errors and explicit cancellation never expose saved data',
    () async {
      const key = 'invoices';
      await read(key, () async => _response('saved'));
      await Future<void>.delayed(Duration.zero);
      final options = RequestOptions(path: '/invoices');
      for (final error in [
        for (final status in [401, 403, 404])
          DioException.badResponse(
            statusCode: status,
            requestOptions: options,
            response: Response<dynamic>(
              requestOptions: options,
              statusCode: status,
            ),
          ),
        DioException(requestOptions: options, type: DioExceptionType.cancel),
        DioException(
          requestOptions: options,
          type: DioExceptionType.badCertificate,
        ),
      ]) {
        await expectLater(
          read(key, () => Future.error(error)),
          throwsA(same(error)),
        );
        expect(container.read(staleDataNoticeProvider), isNull);
      }
      expect(
        await read(key, () => Future.error(TimeoutException('offline'))),
        'saved',
      );
    },
  );

  test('one short timeout keeps the read shared by longer readers', () async {
    final pending = Completer<Response<dynamic>>();
    var starts = 0;
    Future<Response<dynamic>> request() {
      starts++;
      return pending.future;
    }

    final long = read('tracks', request);
    await expectLater(
      read('tracks', request, timeout: const Duration(milliseconds: 15)),
      throwsA(isA<TimeoutException>()),
    );
    final other = read('tracks', request);
    pending.complete(_response('fresh'));
    await Future<void>.delayed(Duration.zero);
    expect(await long, 'fresh');
    expect(await other, 'fresh');
    expect(starts, 1);
  });
}
