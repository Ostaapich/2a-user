import 'dart:async';
import 'dart:io' as io;
import 'package:cronet_http/cronet_http.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import '../logging/client_log_service.dart';

HttpClientAdapter? createNativeHttpAdapter() {
  if (!_NativeHttpAdapter.isSupportedPlatform) return null;
  return _NativeHttpAdapter();
}

@visibleForTesting
HttpClientAdapter createNativeHttpAdapterForTest(http.Client client) =>
    _NativeHttpAdapter(client);

class _NativeHttpAdapter implements HttpClientAdapter {
  _NativeHttpAdapter([this._client]);

  http.Client? _client;
  String? _clientKind;
  bool _closed = false;
  bool _loggedClient = false;
  bool _closeAfterActiveRequests = false;
  int _activeRequests = 0;

  static bool get isSupportedPlatform {
    // На iOS/macOS `cupertino_http` может бросать StateError/JNI-подобные
    // ошибки при lifecycle resetConnections, когда URLSession ещё считает
    // запрос живым. Для Apple-платформ оставляем штатный Dio/dart:io adapter;
    // native stack используем только на Android, где нужен Cronet fallback.
    return defaultTargetPlatform == TargetPlatform.android;
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (_closed) {
      throw StateError("Can't establish connection after adapter was closed.");
    }

    final client = _ensureClient();
    _activeRequests++;
    final abort = Completer<void>();
    Future<http.StreamedResponse>? pending;
    try {
      final bodyBytes = await _collectRequestBody(
        options,
        requestStream,
        cancelFuture,
      );
      final request =
          http.AbortableStreamedRequest(
              options.method,
              options.uri,
              abortTrigger: abort.future,
            )
            ..followRedirects = options.followRedirects
            ..maxRedirects = options.maxRedirects
            ..persistentConnection = options.persistentConnection;

      _copyHeaders(options, request);
      options.extra['native_http_client'] = _clientKind;
      request.contentLength = bodyBytes.length;
      if (bodyBytes.isNotEmpty) request.sink.add(bodyBytes);
      unawaited(request.sink.close());

      pending = client.send(request);
      // send() waits for headers. Even a bodyless mutation may already have
      // committed when this timer fires.
      final response = await _withRequestStartTimeout(
        _withCancel(pending, cancelFuture, options),
        options,
        mayHaveSentData: bodyBytes.isNotEmpty || options.method != 'GET',
      );
      return ResponseBody(
        _trackResponseStream(
          _withReceiveTimeout(response.stream, options).map(_asUint8List),
        ),
        response.statusCode,
        headers: response.headers.map((key, value) => MapEntry(key, [value])),
        isRedirect: response.isRedirect,
        statusMessage: response.reasonPhrase,
      );
    } on DioException {
      if (pending == null) {
        _markRequestComplete();
      } else {
        abort.complete();
        unawaited(_finishAbortedRequest(pending));
      }
      rethrow;
    } catch (error) {
      _markRequestComplete();
      throw DioException.connectionError(
        requestOptions: options,
        reason: error.toString(),
        error: error,
      );
    }
  }

  Future<void> _finishAbortedRequest(
    Future<http.StreamedResponse> pending,
  ) async {
    try {
      // Cancellation can race a successful response. Release its stream even
      // though Dio has already received the cancellation or timeout.
      final response = await pending;
      await response.stream.listen(null, onError: (Object _) {}).cancel();
    } catch (_) {
      // The native abort also rejects send(). The caller already has the error.
    } finally {
      _markRequestComplete();
    }
  }

  http.Client _ensureClient() {
    final existing = _client;
    if (existing != null) return existing;

    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        _clientKind = 'android_cronet';
        final engine = CronetEngine.build(
          cacheMode: CacheMode.memory,
          cacheMaxSize: 2 * 1024 * 1024,
          enableHttp2: true,
          enableQuic: true,
        );
        final client = CronetClient.fromCronetEngine(engine, closeEngine: true);
        _logClientCreated();
        return _client = client;
      } catch (error, stackTrace) {
        _logClientInitFailed(error, stackTrace);
        return _client = _createAndroidFallbackClient();
      }
    }

    // createNativeHttpAdapter() must prevent unsupported platforms from using
    // this adapter. Keep this as a defensive guard instead of falling back to
    // dart:io on mobile.
    throw UnsupportedError('Unsupported native HTTP platform');
  }

  void _logClientCreated() {
    if (_loggedClient) return;
    _loggedClient = true;
    ClientLogService.instance.add(
      type: 'native_http_adapter_created',
      level: 'info',
      message: 'API запросы используют platform-native HTTP stack',
      data: {
        'client': _clientKind,
        'targetPlatform': defaultTargetPlatform.name,
      },
    );
  }

  void _logClientInitFailed(Object error, StackTrace stackTrace) {
    ClientLogService.instance.add(
      type: 'native_http_adapter_init_failed',
      level: 'warning',
      message:
          'Cronet недоступен на устройстве, переключаемся на стандартный Android HTTP',
      data: {
        'client': _clientKind,
        'targetPlatform': defaultTargetPlatform.name,
        'error': error.toString(),
        'stack': stackTrace.toString().split('\n').take(6).join('\n'),
      },
    );
    debugPrint(
      '[NativeHttpAdapter] Cronet init failed, using IOClient: $error',
    );
  }

  http.Client _createAndroidFallbackClient() {
    _clientKind = 'android_dart_io_fallback';
    final client = IOClient(io.HttpClient());
    _logClientCreated();
    return client;
  }

  Future<Uint8List> _collectRequestBody(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (requestStream == null) {
      return _withCancel(Future.value(Uint8List(0)), cancelFuture, options);
    }

    final chunks = <int>[];
    Stream<Uint8List> stream = requestStream;
    final sendTimeout = options.sendTimeout;
    if (sendTimeout != null && sendTimeout > Duration.zero) {
      stream = stream.timeout(
        sendTimeout,
        onTimeout: (sink) {
          sink.addError(
            DioException.sendTimeout(
              timeout: sendTimeout,
              requestOptions: options,
            ),
          );
          sink.close();
        },
      );
    }

    final iterator = StreamIterator(stream);
    Future<Uint8List> collect() async {
      while (await iterator.moveNext()) {
        chunks.addAll(iterator.current);
      }
      return Uint8List.fromList(chunks);
    }

    try {
      return await _withCancel(collect(), cancelFuture, options);
    } finally {
      await iterator.cancel();
    }
  }

  Future<http.StreamedResponse> _withRequestStartTimeout(
    Future<http.StreamedResponse> future,
    RequestOptions options, {
    required bool mayHaveSentData,
  }) {
    final timeout = mayHaveSentData
        ? (options.sendTimeout ?? options.connectTimeout)
        : options.connectTimeout;
    if (timeout == null || timeout <= Duration.zero) {
      return future;
    }
    return future.timeout(
      timeout,
      onTimeout: () {
        if (mayHaveSentData) {
          throw DioException.sendTimeout(
            timeout: timeout,
            requestOptions: options,
          );
        }
        throw DioException.connectionTimeout(
          requestOptions: options,
          timeout: timeout,
        );
      },
    );
  }

  Stream<List<int>> _withReceiveTimeout(
    http.ByteStream stream,
    RequestOptions options,
  ) {
    final receiveTimeout = options.receiveTimeout;
    if (receiveTimeout == null || receiveTimeout <= Duration.zero) {
      return stream;
    }
    return stream.timeout(
      receiveTimeout,
      onTimeout: (sink) {
        sink.addError(
          DioException.receiveTimeout(
            timeout: receiveTimeout,
            requestOptions: options,
          ),
        );
        sink.close();
      },
    );
  }

  Future<T> _withCancel<T>(
    Future<T> future,
    Future<void>? cancelFuture,
    RequestOptions options,
  ) {
    if (cancelFuture == null) return future;
    return Future.any<T>([
      cancelFuture.then<T>((_) {
        throw DioException.requestCancelled(
          requestOptions: options,
          reason: 'request cancelled',
        );
      }),
      future,
    ]);
  }

  void _copyHeaders(RequestOptions options, http.BaseRequest request) {
    options.headers.forEach((key, value) {
      if (value == null) return;
      request.headers[key] = value.toString();
    });

    final contentType = options.contentType;
    if (contentType != null &&
        !request.headers.keys.any(
          (key) => key.toLowerCase() == Headers.contentTypeHeader,
        )) {
      request.headers[Headers.contentTypeHeader] = contentType;
    }
  }

  Uint8List _asUint8List(List<int> chunk) {
    return chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
  }

  Stream<Uint8List> _trackResponseStream(Stream<Uint8List> stream) async* {
    try {
      yield* stream;
    } finally {
      _markRequestComplete();
    }
  }

  void _markRequestComplete() {
    if (_activeRequests > 0) {
      _activeRequests--;
    }
    if (_activeRequests == 0 && _closeAfterActiveRequests) {
      _disposeClient();
    }
  }

  void _disposeClient() {
    _closeAfterActiveRequests = false;
    final client = _client;
    final clientKind = _clientKind;
    _client = null;
    _clientKind = null;
    if (client == null) return;
    try {
      client.close();
    } catch (error) {
      // close() у cupertino_http/cronet_http бросает исключение, если нативный
      // стек считает, что запрос ещё жив. Это не должно падать в приложение:
      // новый Dio уже создан, старый клиент просто будет освобождён ОС позже.
      ClientLogService.instance.add(
        type: 'native_http_adapter_close_failed',
        level: 'warning',
        message: 'Нативный HTTP-клиент не удалось закрыть синхронно',
        data: {'client': clientKind, 'error': error.toString()},
      );
      debugPrint('[NativeHttpAdapter] close ignored: $error');
    }
  }

  @override
  void close({bool force = false}) {
    _closed = true;
    if (_activeRequests > 0) {
      _closeAfterActiveRequests = true;
      ClientLogService.instance.add(
        type: 'native_http_adapter_close_deferred',
        level: 'info',
        message:
            'Закрытие нативного HTTP-клиента отложено до завершения запросов',
        data: {
          'client': _clientKind,
          'activeRequests': _activeRequests,
          'force': force,
        },
      );
      return;
    }
    _disposeClient();
  }
}
