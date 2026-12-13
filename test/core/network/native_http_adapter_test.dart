import 'dart:async';
import 'dart:typed_data';

import 'package:twoalogisticcabineuser/src/core/network/native_http_adapter_io.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

class _Client extends http.BaseClient {
  final started = Completer<void>();
  final result = Completer<http.StreamedResponse>();
  var aborted = false;
  var closes = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is http.Abortable) {
      unawaited(
        request.abortTrigger?.then((_) {
          aborted = true;
        }),
      );
    }
    await request.finalize().drain<void>();
    started.complete();
    return result.future;
  }

  @override
  void close() => closes++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Client client;
  late HttpClientAdapter adapter;
  setUp(() {
    client = _Client();
    adapter = createNativeHttpAdapterForTest(client);
  });

  test('cancel waits for native failure before closing the engine', () async {
    final cancel = Completer<void>();
    final response = adapter.fetch(
      RequestOptions(path: '/test'),
      null,
      cancel.future,
    );
    await client.started.future;
    cancel.complete();
    await expectLater(
      response,
      throwsA(
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.cancel,
        ),
      ),
    );
    adapter.close(force: true);
    final closedEarly = client.closes;
    client.result.completeError(http.ClientException('request aborted'));
    await Future<void>.delayed(Duration.zero);
    expect(closedEarly, 0);
    expect(client.aborted, isTrue);
    expect(client.closes, 1);
  });

  test(
    'timeout after empty POST is ambiguous and discards late headers',
    () async {
      final options = RequestOptions(
        path: '/test',
        method: 'POST',
        connectTimeout: const Duration(milliseconds: 25),
        sendTimeout: const Duration(milliseconds: 25),
      );
      final error = await adapter
          .fetch(options, null, null)
          .then<Object>((v) => v, onError: (Object e) => e);
      adapter.close(force: true);
      final closedEarly = client.closes;
      var cancelled = false;
      final body = StreamController<List<int>>(
        onCancel: () {
          cancelled = true;
        },
      );
      client.result.complete(http.StreamedResponse(body.stream, 200));
      await Future<void>.delayed(Duration.zero);
      expect(
        error,
        isA<DioException>().having(
          (e) => e.type,
          'type',
          DioExceptionType.sendTimeout,
        ),
      );
      expect(closedEarly, 0);
      expect(client.aborted, isTrue);
      expect(cancelled, isTrue);
      expect(client.closes, 1);
    },
  );

  test('a cancelled upload never reaches the transport', () async {
    final bytes = StreamController<Uint8List>();
    final cancel = Completer<void>();
    final response = adapter.fetch(
      RequestOptions(path: '/test', method: 'POST'),
      bytes.stream,
      cancel.future,
    );
    final check = expectLater(response, throwsA(isA<DioException>()));
    cancel.complete();
    await check;
    expect(bytes.hasListener, isFalse);
    await bytes.close();
    adapter.close();
    expect(client.started.isCompleted, isFalse);
    expect(client.closes, 1);
  });

  test(
    'an active response keeps the client alive until its last byte',
    () async {
      final response = adapter.fetch(RequestOptions(path: '/test'), null, null);
      await client.started.future;
      client.result.complete(http.StreamedResponse(Stream.value([42]), 200));
      final body = await response;
      adapter.close(force: true);
      expect(client.closes, 0);
      expect(await body.stream.single, [42]);
      expect(client.closes, 1);
    },
  );
}
