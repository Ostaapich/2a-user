import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logging/client_log_service.dart';
import '../network/api_client.dart';

class StaleDataNotice {
  const StaleDataNotice({required this.createdAt, required this.label});

  final DateTime createdAt;
  final String label;
}

final staleDataNoticeProvider =
    NotifierProvider<StaleDataNoticeNotifier, StaleDataNotice?>(
      StaleDataNoticeNotifier.new,
    );

class StaleDataNoticeNotifier extends Notifier<StaleDataNotice?> {
  static const _throttle = Duration(seconds: 8);

  @override
  StaleDataNotice? build() => null;

  void show(String label) {
    final now = DateTime.now();
    final previous = state;
    if (previous != null && now.difference(previous.createdAt) < _throttle) {
      return;
    }

    state = StaleDataNotice(createdAt: now, label: label);
  }

  void clear() {
    state = null;
  }
}

/// A scoped opt-out for isolated sessions that must not share persisted or
/// in-flight responses with the signed-in application.
final staleDataCacheEnabledProvider = Provider<bool>((_) => true);

// Reuse metadata only while SharedPreferences still holds the same immutable
// string. Reloads, external replacements and legacy values are re-indexed.
typedef _Snapshot = ({String raw, DateTime at, int bytes});

class _PendingRead {
  _PendingRead(this.request);

  final Future<Response<dynamic>> request;
  int readers = 0;
}

class StaleDataCache {
  StaleDataCache._();

  static const _prefix = 'stale_data_cache_v1';
  static const defaultTimeout = Duration(seconds: 8);
  static const maxAge = Duration(days: 7);
  static const maxEntries = 100;
  static const maxBytes = 4 * 1024 * 1024;
  static const maxEntryBytes = 512 * 1024;
  static final _snapshots = <String, _Snapshot>{};
  static int _generation = 0;
  static Future<void> _pendingWrite = Future<void>.value();
  static final _inFlight = <String, _PendingRead>{};

  /// Changes when a session is cleared, including for in-flight multi-step reads.
  static int get sessionGeneration => _generation;

  static String buildKey(String namespace, Map<String, dynamic> parts) {
    final normalized =
        parts.entries
            .where((entry) => entry.value != null)
            .map((entry) => {'key': entry.key, 'value': entry.value.toString()})
            .toList()
          ..sort((a, b) => a['key']!.compareTo(b['key']!));
    final encoded = base64Url.encode(utf8.encode(jsonEncode(normalized)));
    return '$namespace:$encoded';
  }

  static Future<Map<String, dynamic>> getJson({
    required Ref ref,
    required String cacheKey,
    required String label,
    required Future<Response<dynamic>> Function() request,
    Duration timeout = defaultTimeout,
  }) async {
    if (ref.mounted && !ref.read(staleDataCacheEnabledProvider)) {
      final response = await request().timeout(timeout);
      if (response.statusCode == 200 && response.data is Map<String, dynamic>) {
        return response.data as Map<String, dynamic>;
      }
      throw StateError(
        'Unexpected response for $label: ${response.statusCode}',
      );
    }
    final generation = _generation;
    try {
      final flightKey = '$generation:$cacheKey';
      var pending = _inFlight[flightKey];
      // A late response can still warm the cache until the user retries.
      // Never cancel a read while another screen is still waiting for it.
      if (pending == null || pending.readers == 0) {
        final previous = pending;
        pending = _PendingRead(request());
        _inFlight[flightKey] = pending;
        if (previous != null && !identical(previous.request, pending.request)) {
          ApiClient.cancelSupersededGet(previous.request);
        }
        _trackResponse(pending, flightKey, cacheKey, generation);
      }
      pending.readers++;
      final Response<dynamic> response;
      try {
        response = await pending.request.timeout(timeout);
      } finally {
        pending.readers--;
      }
      if (generation != _generation) throw StateError('Cache session changed');
      final data = response.data;
      if (response.statusCode == 200 && data is Map<String, dynamic>) {
        return data;
      }
      throw StateError(
        'Unexpected response for $label: ${response.statusCode}',
      );
    } catch (error, stackTrace) {
      if (!_isFallbackEligible(error)) {
        Error.throwWithStackTrace(error, stackTrace);
      }

      final cached = await _read(cacheKey);
      if (cached != null && generation == _generation) {
        if (ref.mounted) {
          ref.read(staleDataNoticeProvider.notifier).show(label);
        }
        ClientLogService.instance.add(
          type: 'stale_cache_hit',
          level: 'warning',
          message: 'Показаны сохранённые данные: $label',
          data: {
            'label': label,
            'cacheKey': _safeKey(cacheKey),
            'errorType': error.runtimeType.toString(),
            'error': _safeError(error),
          },
        );
        return cached;
      }

      ClientLogService.instance.add(
        type: 'stale_cache_miss',
        level: 'warning',
        message: 'Нет сохранённых данных для $label',
        data: {
          'label': label,
          'cacheKey': _safeKey(cacheKey),
          'errorType': error.runtimeType.toString(),
          'error': _safeError(error),
        },
      );
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  static void _trackResponse(
    _PendingRead pending,
    String flightKey,
    String cacheKey,
    int generation,
  ) {
    // Some sources cannot be cancelled. An obsolete response must neither
    // overwrite the new snapshot nor remove the replacement from the map.
    void finish(Response<dynamic>? response) {
      if (!identical(_inFlight[flightKey], pending)) return;
      _inFlight.remove(flightKey);
      final data = response?.data;
      if (response?.statusCode == 200 && data is Map<String, dynamic>) {
        unawaited(_write(cacheKey, data, generation));
      }
    }

    pending.request.then<void>(
      finish,
      onError: (Object error, StackTrace stack) => finish(null),
    );
  }

  static Future<void> clearAll() async {
    // Fence responses started by the previous login before any asynchronous IO.
    _generation++;
    _inFlight.clear();
    final previousWrite = _pendingWrite;
    final clear = _clear(previousWrite);
    _pendingWrite = clear;
    await clear;
  }

  static Future<void> _clear(Future<void> previousWrite) async {
    await previousWrite;
    _snapshots.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs
          .getKeys()
          .where((key) => key.startsWith('$_prefix:'))
          .toList();
      await Future.wait(keys.map(prefs.remove));
    } catch (error) {
      ClientLogService.instance.add(
        type: 'stale_cache_clear_error',
        level: 'warning',
        message: 'Не удалось очистить сохранённый кэш',
        data: {'error': _safeError(error)},
      );
    }
  }

  static Future<void> _write(
    String cacheKey,
    Map<String, dynamic> data,
    int generation,
  ) {
    final write = _pendingWrite.then(
      (_) => _writeCurrent(cacheKey, data, generation),
    );
    _pendingWrite = write;
    return write;
  }

  static Future<void> _writeCurrent(
    String cacheKey,
    Map<String, dynamic> data,
    int generation,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (generation != _generation) return;
      final now = DateTime.now().toUtc();
      final encoded = jsonEncode({
        'cachedAt': now.toIso8601String(),
        'data': data,
      });
      final size = utf8.encode(encoded).length;
      if (size > maxEntryBytes) return;
      final key = '$_prefix:$cacheKey';
      await prefs.setString(key, encoded);
      _snapshots[key] = (raw: encoded, at: now, bytes: size);
      await _trim(prefs, now);
    } catch (error) {
      ClientLogService.instance.add(
        type: 'stale_cache_write_error',
        level: 'warning',
        message: 'Не удалось сохранить данные для офлайн-показа',
        data: {'cacheKey': _safeKey(cacheKey), 'error': _safeError(error)},
      );
    }
  }

  static _Snapshot? _metadata(String key, Object? raw) {
    if (raw is! String) return null;
    final known = _snapshots[key];
    if (known != null && identical(known.raw, raw)) return known;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['cachedAt'] is! String) return null;
      final at = DateTime.tryParse(decoded['cachedAt'] as String);
      if (at == null) return null;
      return (raw: raw, at: at, bytes: utf8.encode(raw).length);
    } on FormatException {
      return null;
    }
  }

  static Future<void> _trim(SharedPreferences prefs, DateTime now) async {
    final keys = prefs.getKeys();
    _snapshots.removeWhere((key, _) => !keys.contains(key));
    var bytes = 0;
    for (final key in keys.where((key) => key.startsWith('$_prefix:'))) {
      final entry = _metadata(key, prefs.get(key));
      if (entry == null || now.difference(entry.at) > maxAge) {
        _snapshots.remove(key);
        await prefs.remove(key);
        continue;
      }
      _snapshots[key] = entry;
      bytes += entry.bytes;
    }
    if (_snapshots.length <= maxEntries && bytes <= maxBytes) return;
    final oldestFirst = _snapshots.entries.toList()
      ..sort((a, b) => a.value.at.compareTo(b.value.at));
    for (final entry in oldestFirst) {
      if (_snapshots.length <= maxEntries && bytes <= maxBytes) break;
      _snapshots.remove(entry.key);
      bytes -= entry.value.bytes;
      await prefs.remove(entry.key);
    }
  }

  static Future<Map<String, dynamic>?> _read(String cacheKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix:$cacheKey');
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final cachedAt = DateTime.tryParse(decoded['cachedAt']?.toString() ?? '');
      if (cachedAt == null ||
          DateTime.now().toUtc().difference(cachedAt) > maxAge) {
        return null;
      }
      final data = decoded['data'];
      return data is Map<String, dynamic> ? data : null;
    } catch (error) {
      ClientLogService.instance.add(
        type: 'stale_cache_read_error',
        level: 'warning',
        message: 'Не удалось прочитать сохранённые данные',
        data: {'cacheKey': _safeKey(cacheKey), 'error': _safeError(error)},
      );
      return null;
    }
  }

  static bool _isFallbackEligible(Object error) {
    if (error is TimeoutException) return true;
    if (error is! DioException) return false;

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return true;
      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        return statusCode != null && statusCode >= 500;
      case DioExceptionType.badCertificate:
      case DioExceptionType.cancel:
        return false;
    }
  }

  static String _safeKey(String cacheKey) =>
      cacheKey.length > 80 ? '${cacheKey.substring(0, 80)}…' : cacheKey;

  static String _safeError(Object error) {
    return error.toString().replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9._~-]+', caseSensitive: false),
      'Bearer <redacted>',
    );
  }
}
