import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/logging/client_log_service.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';

const _path = '/shop/otcommerce/search';
const _prefix = '[StoreSearchTiming] ';
const _delay = Duration(milliseconds: 20);

class _Adapter implements HttpClientAdapter {
  _Adapter(this.respond);

  final Future<ResponseBody> Function(RequestOptions options) respond;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    calls.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

class _Client extends ApiClient {
  _Client(_Adapter adapter, {super.requestTimeout})
    : super(adapterFactory: () => adapter, runtimeHeaders: () async => {});

  @override
  Future<String?> getToken() async {
    await Future<void>.delayed(_delay);
    return 'private-token';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Map<String, dynamic>> events;
  late List<String> output;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    events = [];
    output = [];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) output.add(message);
      if (message != null && message.startsWith(_prefix)) {
        events.add(jsonDecode(message.substring(_prefix.length)));
      }
    };
    addTearDown(() => debugPrint = print);
  });

  test(
    'GET separates queue, auth, transport and decoding without extra reads',
    () async {
      final release = Completer<void>();
      final adapter = _Adapter((options) async {
        if (options.path != _path) {
          await release.future;
          return ResponseBody.fromString('{}', 200);
        }
        await Future<void>.delayed(_delay);
        return ResponseBody(
          Stream.fromFuture(
            Future.delayed(_delay, () => Uint8List.fromList(utf8.encode('{}'))),
          ),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
            'x-request-id': ['private-server-id'],
            'server-timing': [
              'app;dur=10, auth;dur=1, Search;dur=7.25, upload;dur=0',
              'private-data;dur=1, app;dur=12',
            ],
          },
        );
      });
      final client = _Client(adapter);
      final busy = List.generate(3, (i) => client.get('/tracks/$i'));
      final pending = client.get(
        _path,
        queryParameters: {'q': 'private-search', 'cursor': 'private-cursor'},
      );
      await Future<void>.delayed(_delay);
      release.complete();
      await Future.wait(busy);
      expect((await pending).data, isEmpty);
      expect(adapter.calls, hasLength(4));
      final request = adapter.calls.singleWhere((o) => o.path == _path);
      expect(request.headers['Authorization'], 'Bearer private-token');
      final event = events.single;
      expect(event['requestId'], request.headers['X-Request-ID']);
      expect(event['serverMs'], {
        'app': 10,
        'auth': 1,
        'search': 7.25,
        'upload': 0,
      });
      expect(event['attempt'], 1);
      expect(event['kind'], 'text');
      expect(event['continuation'], isTrue);
      expect(event['status'], 200);
      for (final key in ['queueMs', 'authMs', 'toHeadersMs', 'bodyMs']) {
        expect(event[key], greaterThanOrEqualTo(15), reason: key);
      }
      expect(event['setupMs'], greaterThanOrEqualTo(event['authMs']));
      expect(
        event['totalMs'],
        event['queueMs'] +
            event['setupMs'] +
            event['toHeadersMs'] +
            event['bodyMs'],
      );
      expect(jsonEncode(events), isNot(contains('private-')));
      expect(output.join(), isNot(contains('private-search')));
      expect(output.join(), isNot(contains('private-cursor')));
      final logs = jsonEncode(ClientLogService.instance.lastLogs());
      expect(logs, isNot(contains('private-search')));
      expect(logs, isNot(contains('private-cursor')));
      expect(logs, isNot(contains('toHeadersMs')));
    },
  );

  test(
    'photo POST preserves custom status validation and drops unsafe metrics',
    () async {
      var checks = 0;
      final adapter = _Adapter(
        (options) async => ResponseBody.fromString(
          'private-body',
          409,
          headers: {
            'Server-Timing': [
              'app;dur=-1, auth;dur=NaN, search;dur=1;desc="private-text", upload;dur=1e20',
              'private;dur=7, auth;dur=99999999',
            ],
          },
        ),
      );
      final result = await _Client(adapter).post(
        _path,
        data: FormData.fromMap({'image': 'private-image'}),
        options: Options(
          validateStatus: (status) {
            checks++;
            return status == 409;
          },
        ),
      );
      expect(result.data, 'private-body');
      expect(adapter.calls, hasLength(1));
      expect(checks, 1);
      expect(events.single['method'], 'POST');
      expect(events.single['kind'], 'photo');
      expect(events.single['continuation'], isFalse);
      expect(events.single['queueMs'], 0);
      expect(events.single['status'], 409);
      expect(events.single, isNot(contains('serverMs')));
      expect(jsonEncode(events), isNot(contains('private-')));
    },
  );

  test(
    'a retry has its own request ID and does not repeat queue wait',
    () async {
      var calls = 0;
      final adapter = _Adapter(
        (options) async =>
            ResponseBody.fromString('private', ++calls == 1 ? 503 : 200),
      );
      final response = await _Client(adapter).get(_path);
      expect(response.statusCode, 200);
      expect(calls, 2);
      expect(events.map((e) => e['attempt']), [1, 2]);
      expect(events.first['kind'], 'catalog');
      expect(events.map((e) => e['requestId']).toSet(), hasLength(2));
      expect(events.first['errorType'], DioExceptionType.badResponse.name);
      expect(events.last['queueMs'], 0);
      expect(events.last['retryGapMs'], greaterThanOrEqualTo(480));
      expect(
        events.last['requestMs'],
        greaterThanOrEqualTo(
          events.first['totalMs'] +
              events.last['retryGapMs'] +
              events.last['totalMs'] -
              2,
        ),
      );
      expect(events.last, isNot(contains('errorType')));
      expect(jsonEncode(events), isNot(contains('private')));
    },
  );

  test(
    'failed photo continuation has no fabricated headers or body duration',
    () async {
      final adapter = _Adapter((options) async {
        await Future<void>.delayed(_delay);
        throw DioException(
          requestOptions: options,
          type: DioExceptionType.badCertificate,
          message: 'request ${options.uri}',
        );
      });
      await expectLater(
        _Client(adapter).get(
          _path,
          queryParameters: {
            'photoToken': 'private-reference',
            'cursor': 'private-page',
          },
        ),
        throwsA(isA<DioException>()),
      );
      expect(adapter.calls, hasLength(1));
      expect(events.single['errorType'], DioExceptionType.badCertificate.name);
      expect(events.single['kind'], 'photo');
      expect(events.single['continuation'], isTrue);
      expect(events.single, isNot(contains('toHeadersMs')));
      expect(events.single, isNot(contains('bodyMs')));
      expect(events.single['toFailureMs'], greaterThanOrEqualTo(15));
      expect(output.join(), isNot(contains('private-reference')));
      expect(
        jsonEncode(ClientLogService.instance.lastLogs()),
        isNot(contains('private-page')),
      );
    },
  );

  test(
    'cancelled queue entry has no request ID and no transport attempt',
    () async {
      final adapter = _Adapter((_) async => ResponseBody.fromString('{}', 200));
      final client = _Client(adapter);
      final busy = List.generate(3, (i) => client.get('/tracks/$i'));
      final queued = client.get(_path);
      ApiClient.cancelSupersededGet(queued);
      await expectLater(queued, throwsA(isA<DioException>()));
      await Future.wait(busy);
      expect(adapter.calls, hasLength(3));
      expect(events.single['attempt'], 0);
      expect(events.single['errorType'], DioExceptionType.cancel.name);
      expect(events.single['cancelSource'], 'superseded');
      expect(events.single, isNot(contains('requestId')));
    },
  );

  test(
    'GET deadline records a single attempt despite a late response',
    () async {
      final lateResponse = Completer<ResponseBody>();
      final adapter = _Adapter((_) => lateResponse.future);
      final client = _Client(
        adapter,
        requestTimeout: const Duration(milliseconds: 140),
      );
      await expectLater(client.get(_path), throwsA(isA<TimeoutException>()));
      lateResponse.complete(ResponseBody.fromString('{}', 200));
      await Future<void>.delayed(_delay);
      expect(adapter.calls, hasLength(1));
      expect(events.single['attempt'], 1);
      expect(events.single['errorType'], DioExceptionType.cancel.name);
      expect(events.single['cancelSource'], 'deadline');
      expect(events.single['requestMs'], greaterThanOrEqualTo(130));
      expect(events.single['toFailureMs'], greaterThan(0));
      expect(events.single, isNot(contains('status')));
    },
  );

  test(
    'cancel during retry includes the partial wait without another ID',
    () async {
      final retrying = Completer<void>();
      final capture = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        capture(message, wrapWidth: wrapWidth);
        if (message != null &&
            message.startsWith('[ApiClient] Network error')) {
          retrying.complete();
        }
      };
      final adapter = _Adapter((_) async => ResponseBody.fromString('{}', 503));
      final request = _Client(adapter).get(_path);
      await retrying.future.timeout(const Duration(seconds: 2));
      await Future<void>.delayed(_delay);
      ApiClient.cancelSupersededGet(request);
      await expectLater(request, throwsA(isA<DioException>()));
      await Future<void>.delayed(const Duration(milliseconds: 520));
      expect(adapter.calls, hasLength(1));
      expect(events.single['attempt'], 1);
      expect(events.single['errorType'], DioExceptionType.badResponse.name);
      expect(events.single['status'], 503);
      expect(events.single['cancelSource'], 'superseded');
      expect(events.single['retryGapMs'], greaterThanOrEqualTo(15));
      expect(events.single['requestMs'], greaterThan(events.single['totalMs']));
    },
  );
}
