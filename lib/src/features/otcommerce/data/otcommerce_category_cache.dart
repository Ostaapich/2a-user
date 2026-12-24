import 'dart:async';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/network/api_client.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';

class OtcommerceCategoryUpdate {
  const OtcommerceCategoryUpdate(
    this.provider,
    this.language,
    this.version,
    this.categories,
  );
  final OtcommerceMarketplace provider;
  final String language, version;
  final List<OtcommerceCategory> categories;
}

typedef _CategorySnapshot = ({
  String version,
  List<OtcommerceCategory> categories,
});

/// Public category snapshots only. A scope is one authenticated owner and API origin.
/// No expiry: last-good content survives temporary supplier and network failures.
class OtcommerceCategoryCache {
  OtcommerceCategoryCache({
    this.preferences,
    this.scope = 'memory',
    bool Function()? isCurrent,
  }) : _isCurrent = isCurrent;
  final SharedPreferences? preferences;
  final String scope;
  final bool Function()? _isCurrent;
  static const storageKey = 'otcommerce.public_categories.v1';
  static const maxEntryBytes = 2 * 1024 * 1024, maxTotalBytes = 8 * 1024 * 1024;
  final _memory = <String, _CategorySnapshot>{};
  final _pending = <String, Future<List<OtcommerceCategory>>>{};
  final _blocked = <String>{};
  final _checked = <String, DateTime>{};
  final _updates = StreamController<OtcommerceCategoryUpdate>.broadcast();
  bool _disposed = false;
  Stream<OtcommerceCategoryUpdate> get updates => _updates.stream;
  bool get _current => !_disposed && (_isCurrent?.call() ?? true);
  void _check() {
    if (!_current) throw StateError('store_scope_changed');
  }

  String _key(OtcommerceMarketplace p, String language) =>
      jsonEncode([scope, p.code, language]);

  _CategorySnapshot _parse(
    Map<String, dynamic> data,
    OtcommerceMarketplace provider,
  ) {
    if (data['partial'] != false ||
        data['categories'] is! List ||
        data['version'] is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(data['version'] as String)) {
      throw const FormatException('Incomplete category snapshot');
    }
    void validate(List<dynamic> nodes) {
      for (final node in nodes) {
        if (node is! Map<String, dynamic> ||
            node['provider'] != provider.code) {
          throw const FormatException('Category provider mismatch');
        }
        if (node['children'] != null) validate(node['children'] as List);
      }
    }

    validate(data['categories'] as List);
    return (
      version: data['version'] as String,
      categories: List<OtcommerceCategory>.unmodifiable(
        (data['categories'] as List).map(
          (v) => OtcommerceCategory.fromJson(v as Map<String, dynamic>),
        ),
      ),
    );
  }

  Map<String, dynamic> _stored() {
    try {
      final raw = preferences?.getString(storageKey);
      return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  _CategorySnapshot? _restore(String key, OtcommerceMarketplace provider) {
    try {
      final encoded = _stored()[key];
      if (encoded is! String || encoded.length > maxEntryBytes) return null;
      final compressed = base64Decode(encoded);
      // Check gzip's declared uncompressed size before allocating/decompressing.
      if (compressed.length < 4) return null;
      final n = compressed.length;
      final size =
          compressed[n - 4] |
          compressed[n - 3] << 8 |
          compressed[n - 2] << 16 |
          compressed[n - 1] << 24;
      if (size < 0 || size > 16 * 1024 * 1024) return null;
      final decoded = GZipDecoder().decodeBytes(compressed);
      if (decoded.length > 16 * 1024 * 1024) return null;
      final data = jsonDecode(utf8.decode(decoded)) as Map<String, dynamic>;
      return _parse(data, provider);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persist(String key, Map<String, dynamic>? data) async {
    _check();
    final prefs = preferences;
    if (prefs == null) return;
    final all = _stored();
    all.remove(key);
    if (data != null) {
      final raw = utf8.encode(jsonEncode(data));
      if (raw.length > 16 * 1024 * 1024) return;
      final encoded = base64Encode(GZipEncoder().encode(raw)!);
      if (encoded.length > maxEntryBytes) return;
      all[key] = encoded;
    }
    while (all.length > 12 ||
        all.values.fold<int>(0, (n, v) => n + (v is String ? v.length : 0)) >
            maxTotalBytes) {
      all.remove(all.keys.first);
    }
    _check();
    await prefs.setString(storageKey, jsonEncode(all));
    // Logout during an async write must not leave this owner's just-written entry.
    if (!_current) {
      final latest = _stored()..remove(key);
      await prefs.setString(storageKey, jsonEncode(latest));
    }
  }

  Future<List<OtcommerceCategory>> read(
    ApiClient api,
    OtcommerceMarketplace provider,
    String language, {
    bool forceRefresh = false,
    bool waitForRefresh = false,
  }) async {
    _check();
    final key = _key(provider, language);
    if (_blocked.contains(key)) throw StateError('category_access_revoked');
    final cached = _memory[key] ?? _restore(key, provider);
    if (cached != null) {
      _memory[key] = cached;
      if (!forceRefresh) {
        final checked = _checked[key];
        if (checked == null ||
            DateTime.now().difference(checked) >= const Duration(minutes: 5)) {
          final task = _refresh(api, provider, language, key, cached);
          if (waitForRefresh) return task;
          unawaited(task.catchError((Object _) => <OtcommerceCategory>[]));
        }
        // Background warming serializes revalidations, including those
        // started by the sheet. Visible reads keep stale-while-revalidate.
        final pending = _pending[key];
        if (waitForRefresh && pending != null) return pending;
        _check();
        return cached.categories;
      }
    }
    return _refresh(api, provider, language, key, cached);
  }

  Future<List<OtcommerceCategory>> _refresh(
    ApiClient api,
    OtcommerceMarketplace provider,
    String language,
    String key,
    _CategorySnapshot? cached,
  ) {
    final pending = _pending[key];
    if (pending != null) return pending;
    late Future<List<OtcommerceCategory>> task;
    _checked[key] = DateTime.now();
    task =
        (() async {
          try {
            final response = await api.get(
              '/shop/otcommerce/categories',
              queryParameters: {
                'provider': provider.code,
                'language': language,
              },
              options: Options(
                receiveTimeout: const Duration(seconds: 55),
                headers: {
                  if (cached != null) 'If-None-Match': '"${cached.version}"',
                },
                validateStatus: (status) =>
                    status != null &&
                    (status >= 200 && status < 300 || status == 304),
              ),
            );
            _check();
            if (response.statusCode == 304) {
              if (cached == null) {
                throw const FormatException('Category 304 without snapshot');
              }
              return cached.categories;
            }
            final data = response.data as Map<String, dynamic>;
            if (cached != null && cached.version == data['version']) {
              return cached.categories;
            }
            final snapshot = _parse(data, provider);
            _memory[key] = snapshot;
            try {
              await _persist(key, data);
            } catch (_) {
              _check();
            }
            _check();
            _updates.add(
              OtcommerceCategoryUpdate(
                provider,
                language,
                snapshot.version,
                snapshot.categories,
              ),
            );
            return snapshot.categories;
          } on DioException catch (error) {
            _check();
            if ([401, 403, 409].contains(error.response?.statusCode)) {
              _blocked.add(key);
              _memory.remove(key);
              await _persist(key, null);
              rethrow;
            }
            if (cached != null) return cached.categories;
            rethrow;
          } catch (_) {
            _check();
            if (cached != null) return cached.categories;
            rethrow;
          }
        })().whenComplete(() {
          if (identical(_pending[key], task)) _pending.remove(key);
        });
    _pending[key] = task;
    return task;
  }

  void dispose() {
    _disposed = true;
    _memory.clear();
    _blocked.clear();
    unawaited(_updates.close());
  }
}
