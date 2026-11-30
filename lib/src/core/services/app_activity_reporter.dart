import 'dart:async';
import 'dart:ui' show AppLifecycleState;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_config.dart';

class AppActivityReporter {
  AppActivityReporter({
    required Future<String?> Function() getToken,
    SharedPreferencesAsync? preferences,
    Dio? dio,
    DateTime Function()? now,
    bool isWeb = kIsWeb,
  }) : _getToken = getToken,
       _preferences = preferences ?? SharedPreferencesAsync(),
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 5),
               sendTimeout: const Duration(seconds: 5),
               receiveTimeout: const Duration(seconds: 5),
             ),
           ),
       _now = now ?? DateTime.now,
       _isWeb = isWeb;

  final Future<String?> Function() _getToken;
  final SharedPreferencesAsync _preferences;
  final Dio _dio;
  final DateTime Function() _now;
  final bool _isWeb;
  static const _retryDelay = Duration(seconds: 30);
  final String _apiBase = ApiConfig.baseUrl.replaceFirst(RegExp(r'/$'), '');

  int? _clientId;
  DateTime? _visibleSince;
  bool get _visible => _visibleSince != null;
  bool _disposed = false;
  bool _flushing = false;
  bool _flushRequested = false;
  Future<void> _writes = Future.value();
  Timer? _retry;

  void setClient(int? clientId, {bool restoredAtLaunch = false}) {
    if (_clientId == clientId) return;
    _clientId = clientId;
    _retry?.cancel();
    if (_visibleSince case final visibleSince? when clientId != null) {
      _record(clientId, restoredAtLaunch ? visibleSince : _now());
    }
  }

  void lifecycleChanged(AppLifecycleState? state) {
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _visibleSince = null;
      _retry?.cancel();
      return;
    }
    final isVisible =
        state == AppLifecycleState.resumed ||
        (_isWeb && state == AppLifecycleState.inactive);
    if (!isVisible || _visible) return;
    final openedAt = _visibleSince = _now();
    final clientId = _clientId;
    if (clientId != null) _record(clientId, openedAt);
  }

  String _prefix(int clientId) => 'client_app_open.$_apiBase.$clientId.';

  void _record(int clientId, DateTime openedAt) {
    // Each opening has its own key so another browser tab can save an event
    // while this tab is sending or acknowledging an earlier event.
    final key = '${_prefix(clientId)}${openedAt.millisecondsSinceEpoch}';
    _writes = _writes.then((_) async {
      try {
        await _preferences.setBool(key, true);
      } catch (error) {
        debugPrint('Could not save app opening: ${error.runtimeType}');
      }
    });
    _requestFlush();
  }

  void _requestFlush() {
    if (_disposed || !_visible || _clientId == null) return;
    _flushRequested = true;
    _retry?.cancel();
    if (!_flushing) unawaited(_flush());
  }

  Future<void> _flush() async {
    _flushing = true;
    try {
      while (_flushRequested && !_disposed && _visible) {
        _flushRequested = false;
        final clientId = _clientId;
        if (clientId == null) break;
        await _writes;
        await _sendLatestDay(clientId);
      }
    } catch (_) {
      // Telemetry must not interrupt navigation or invalidate the session.
      if (!_disposed && _visible && _clientId != null) {
        _retry = Timer(_retryDelay, _requestFlush);
      }
    } finally {
      _flushing = false;
    }
  }

  Future<void> _sendLatestDay(int clientId) async {
    final prefix = _prefix(clientId);
    final keys = await _preferences.getKeys();
    final pending = <String, int>{};
    var latest = 0;
    for (final key in keys.where((key) => key.startsWith(prefix))) {
      final stamp = int.tryParse(key.substring(prefix.length));
      if (stamp == null || stamp <= 0) continue;
      pending[key] = stamp;
      if (stamp > latest) latest = stamp;
    }
    if (pending.isEmpty || !_canSend(clientId)) return;

    final token = await _getToken();
    if (!_canSend(clientId)) return;
    if (token == null || token.isEmpty) {
      _retry = Timer(_retryDelay, _requestFlush);
      return;
    }

    final result = await _dio.post<void>(
      '$_apiBase/client/app-activity',
      data: {
        'expectedClientId': clientId,
        'openedAtMs': latest,
        'platform': _isWeb ? 'web' : defaultTargetPlatform.name,
      },
      options: Options(
        headers: {'Authorization': 'Bearer $token'},
        followRedirects: false,
        validateStatus: (status) => status == 204 || status == 400,
      ),
    );

    if (result.statusCode == 204) {
      final openedDay = _chinaDay(latest);
      final acknowledged = {
        for (final entry in pending.entries)
          if (_chinaDay(entry.value) == openedDay) entry.key,
      };
      await _preferences.clear(allowList: acknowledged);
      if (pending.length > acknowledged.length && _canSend(clientId)) {
        _flushRequested = true;
      }
    } else {
      // An invalid device timestamp must not block an older valid event.
      await _preferences.remove('$prefix$latest');
      if (pending.length > 1 && _canSend(clientId)) _flushRequested = true;
    }
  }

  int _chinaDay(int stamp) =>
      (stamp + const Duration(hours: 8).inMilliseconds) ~/
      Duration.millisecondsPerDay;

  bool _canSend(int clientId) =>
      !_disposed && _visible && _clientId == clientId;

  void dispose() {
    _disposed = true;
    _retry?.cancel();
    _dio.close(force: true);
  }
}
