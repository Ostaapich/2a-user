part of 'api_client.dart';

const _storeSearchPath = '/shop/otcommerce/search';

/// The GET slot is acquired before Dio assigns a request ID. Retries reuse
/// the slot and token, but every transport attempt has its own request ID.
class _SearchQueue {
  final wait = Stopwatch()..start();
  final elapsed = Stopwatch()..start();
  _StoreSearchTiming? _active;
  Map<String, Object>? _pending;
  int? _retryStart;

  void startRetry() => _retryStart = elapsed.elapsedMilliseconds;

  // Buffer only the sanitized metrics until the next attempt or GET completion.
  // This also covers cancellation while Dio has no active transport.
  void begin(_StoreSearchTiming timing) {
    if (_pending case final metrics?) {
      _StoreSearchTiming.log(metrics);
      _pending = null;
    }
    if (_retryStart case final start?) {
      timing._retryGapMs = elapsed.elapsedMilliseconds - start;
      _retryStart = null;
    }
    _active = timing;
  }

  void finish(CancelToken token, {required bool deadlineExceeded}) {
    elapsed.stop();
    wait.stop();
    if (token.isCancelled) {
      // Cancellation can beat the response interceptor or arrive during retry.
      _active?.finish(null, DioExceptionType.cancel);
      _pending ??= {
        'method': 'GET',
        'attempt': 0,
        'errorType': DioExceptionType.cancel.name,
        'queueMs': wait.elapsedMilliseconds,
        'totalMs': wait.elapsedMilliseconds,
      };
      _pending!['cancelSource'] = deadlineExceeded
          ? 'deadline'
          : token.cancelError?.error == 'Superseded cached GET'
          ? 'superseded'
          : 'cancel';
      if (_retryStart case final start?) {
        _pending!['retryGapMs'] = elapsed.elapsedMilliseconds - start;
      }
    }
    if (_pending case final metrics?) {
      metrics['requestMs'] = elapsed.elapsedMilliseconds;
      _StoreSearchTiming.log(metrics);
    }
  }
}

/// Local debug/profile only. Keep timing state out of headers, Dio extras,
/// Sentry and the persistent client log.
class _StoreSearchTiming {
  _StoreSearchTiming({
    required this.requestId,
    required this.method,
    required this.kind,
    required this.continuation,
    required this.attempt,
    required this.queueMs,
    required this.queue,
  });

  static final _queues = Expando<_SearchQueue>();
  static final _requests = Expando<_StoreSearchTiming>();

  final String requestId;
  final String method;
  final String kind;
  final bool continuation;
  final int attempt;
  final int queueMs;
  final _SearchQueue? queue;
  int? _retryGapMs;
  final _elapsed = Stopwatch()..start();
  final auth = Stopwatch();
  int? _dispatchMs;
  int? _headersMs;

  static _SearchQueue? enqueue(String path, CancelToken token) {
    if (kReleaseMode || path != _storeSearchPath) return null;
    return _queues[token] = _SearchQueue();
  }

  static _StoreSearchTiming? of(RequestOptions options) =>
      kReleaseMode || options.path != _storeSearchPath
      ? null
      : _requests[options];

  static void begin(RequestOptions options, String requestId) {
    if (kReleaseMode || options.path != _storeSearchPath) return;
    if (options.method != 'GET' && options.method != 'POST') return;
    final token = options.cancelToken;
    final queue = token == null ? null : _queues[token];
    if (queue != null && !queue.elapsed.isRunning) return;
    final attempt = (queue?._active?.attempt ?? 0) + 1;
    final query = options.queryParameters;
    final text = query['q'];
    final photo = options.method == 'POST' || query['photoToken'] != null;
    final timing = _StoreSearchTiming(
      requestId: requestId,
      method: options.method,
      kind: photo
          ? 'photo'
          : text is String && text.trim().isNotEmpty
          ? 'text'
          : 'catalog',
      continuation: query['cursor'] != null,
      attempt: attempt,
      queueMs: attempt == 1 ? queue?.wait.elapsedMilliseconds ?? 0 : 0,
      queue: queue,
    );
    queue?.begin(timing);
    _requests[options] = timing;

    // Dio checks the status as soon as fetch returns, before reading and
    // decoding the body. Preserve the caller's policy, including custom 4xx.
    final validate = options.validateStatus;
    options.validateStatus = (status) {
      timing._headersMs ??= timing._elapsed.elapsedMilliseconds;
      options.validateStatus = validate;
      return validate(status);
    };
  }

  // End of the last asynchronous request interceptor. Time to headers also
  // includes Dio encoding, any upload, network and server processing.
  void dispatch() => _dispatchMs = _elapsed.elapsedMilliseconds;

  void finish(Response<dynamic>? response, [DioExceptionType? error]) {
    if (!_elapsed.isRunning) return;
    _elapsed.stop();
    auth.stop();
    final elapsed = _elapsed.elapsedMilliseconds;
    final dispatched = _dispatchMs;
    final headers = _headersMs;
    final server = _serverTimings(response?.headers['server-timing']);
    final metrics = <String, Object>{
      'requestId': requestId,
      'method': method,
      'kind': kind,
      'continuation': continuation,
      'attempt': attempt,
      'queueMs': queueMs,
      if (_retryGapMs case final gap?) 'retryGapMs': gap,
      'authMs': auth.elapsedMilliseconds,
      'setupMs': dispatched ?? elapsed,
      if (dispatched != null && headers != null)
        'toHeadersMs': headers - dispatched,
      if (dispatched != null && headers == null && error != null)
        'toFailureMs': elapsed - dispatched,
      if (headers != null) 'bodyMs': elapsed - headers,
      'totalMs': queueMs + elapsed,
      if (response?.statusCode case final int status) 'status': status,
      if (error != null) 'errorType': error.name,
      if (server.isNotEmpty) 'serverMs': server,
    };
    final get = queue;
    if (get == null) {
      log(metrics);
    } else {
      metrics['requestMs'] = get.elapsed.elapsedMilliseconds;
      get._pending = metrics;
    }
  }

  static final _metric = RegExp(
    r'^(app|auth|search|upload)\s*;\s*dur\s*=\s*(\d{1,6}(?:\.\d{1,3})?)$',
    caseSensitive: false,
  );

  static Map<String, num> _serverTimings(List<String>? values) {
    final result = <String, num>{};
    for (final line in values ?? const <String>[]) {
      for (final part in line.split(',')) {
        final match = _metric.firstMatch(part.trim());
        if (match != null) {
          result[match[1]!.toLowerCase()] ??= num.parse(match[2]!);
        }
      }
    }
    return result;
  }

  static void log(Map<String, Object> metrics) {
    debugPrint('[StoreSearchTiming] ${jsonEncode(metrics)}');
  }
}
