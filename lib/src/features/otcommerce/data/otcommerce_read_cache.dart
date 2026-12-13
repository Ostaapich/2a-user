import 'dart:convert';
import 'dart:typed_data';

/// Bounded, memory-only JSON reads. Owner changes dispose and fence this cache.
/// Stored payloads are UTF-8 bytes, so the payload budget is exact and callers
/// cannot mutate a previously cached response through a decoded map.
class OtcommerceReadCache {
  OtcommerceReadCache({
    this.maxEntries = 64,
    this.maxBytes = 16 * 1024 * 1024,
    DateTime Function()? now,
    bool Function()? isCurrent,
  }) : _now = now ?? DateTime.now,
       _isCurrent = isCurrent {
    if (maxEntries < 1 || maxBytes < 1) {
      throw ArgumentError('Cache limits must be positive');
    }
  }

  final int maxEntries, maxBytes;
  final DateTime Function() _now;
  final bool Function()? _isCurrent;
  final _entries = <String, _ReadEntry>{};
  final _pending = <String, Future<Map<String, dynamic>>>{};
  int _bytes = 0, _generation = 0;
  int _cacheEpoch = 0;
  bool _disposed = false;

  int get entryCount => _entries.length;
  int get byteSize => _bytes;

  static String requestKey(String path, Map<String, dynamic> query) {
    final names = query.keys.toList()..sort();
    return '$path:${jsonEncode({for (final name in names) name: query[name]})}';
  }

  /// Validate before caching, then reuse that model after the owner check.
  /// Cache hits and concurrent readers each parse their own instance.
  Future<T> readParsed<T extends Object>({
    required String key,
    required Duration ttl,
    required Future<Map<String, dynamic>> Function() load,
    required T Function(Map<String, dynamic>) parse,
    bool forceRefresh = false,
    bool Function(Map<String, dynamic>)? shouldCache,
  }) async {
    T? validated;
    final data = await read(
      key: key,
      ttl: ttl,
      forceRefresh: forceRefresh,
      shouldCache: shouldCache,
      load: () async {
        final value = await load();
        validated = parse(value);
        return value;
      },
    );
    return validated ?? parse(data);
  }

  Future<Map<String, dynamic>> read({
    required String key,
    required Duration ttl,
    required Future<Map<String, dynamic>> Function() load,
    bool forceRefresh = false,
    bool Function(Map<String, dynamic>)? shouldCache,
  }) {
    if (_disposed || !_current()) {
      dispose();
      return Future.error(StateError('store_scope_changed'));
    }
    final cached = _entries.remove(key);
    if (cached != null) {
      _bytes -= cached.bytes.length;
      if (!forceRefresh && cached.expires.isAfter(_now())) {
        _entries[key] = cached;
        _bytes += cached.bytes.length;
        final generation = _generation;
        return Future<void>.value().then((_) {
          _checkScope(generation);
          return jsonDecode(utf8.decode(cached.bytes)) as Map<String, dynamic>;
        });
      }
    }
    // A running request is already fresh, including for an explicit refresh.
    final inFlight = _pending[key];
    if (inFlight != null) return inFlight;
    final generation = _generation;
    final epoch = _cacheEpoch;
    late final Future<Map<String, dynamic>> request;
    request = Future.sync(load)
        .then((value) {
          if (!_current()) dispose();
          if (_disposed || generation != _generation) {
            throw StateError('store_scope_changed');
          }
          if (epoch == _cacheEpoch &&
              ttl > Duration.zero &&
              (shouldCache?.call(value) ?? true)) {
            final bytes = Uint8List.fromList(utf8.encode(jsonEncode(value)));
            if (bytes.length <= maxBytes) {
              // Evict expired entries before evicting a still-live least-used read.
              final expired = _entries.entries
                  .where((entry) => !entry.value.expires.isAfter(_now()))
                  .map((entry) => entry.key)
                  .toList(growable: false);
              for (final expiredKey in expired) {
                _bytes -= _entries.remove(expiredKey)!.bytes.length;
              }
              while (_entries.length >= maxEntries ||
                  _bytes + bytes.length > maxBytes) {
                _bytes -= _entries.remove(_entries.keys.first)!.bytes.length;
              }
              _entries[key] = _ReadEntry(bytes, _now().add(ttl));
              _bytes += bytes.length;
            }
          }
          return value;
        })
        .whenComplete(() {
          if (identical(_pending[key], request)) _pending.remove(key);
        });
    _pending[key] = request;
    return request;
  }

  void _checkScope(int generation) {
    if (!_current()) dispose();
    if (_disposed || generation != _generation) {
      throw StateError('store_scope_changed');
    }
  }

  bool _current() {
    try {
      return _isCurrent?.call() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Memory pressure leaves active readers and their shared requests intact.
  void releaseMemory() {
    _cacheEpoch++;
    _entries.clear();
    _bytes = 0;
  }

  void clear() {
    _generation++;
    releaseMemory();
    _pending.clear();
  }

  void dispose() {
    _disposed = true;
    clear();
  }
}

class _ReadEntry {
  const _ReadEntry(this.bytes, this.expires);
  final Uint8List bytes;
  final DateTime expires;
}
