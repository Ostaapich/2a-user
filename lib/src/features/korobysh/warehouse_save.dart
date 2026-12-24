import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'game/progress.dart';

/// Do not overwrite a save whose outstanding debit cannot be verified.
class UnreadableWarehouseSave implements Exception {
  const UnreadableWarehouseSave();
}

class WarehouseSave {
  WarehouseSave(this._storage, this._scope);

  final SharedPreferences _storage;
  final String _scope;
  String get _key => 'warehouse.game.v1.$_scope';

  Future<GameProgress> restore() async {
    final raw = _storage.getString(_key);
    if (raw == null) return GameProgress();
    try {
      return GameProgress.decode(raw);
    } catch (_) {
      // Keep the original intact unless both repair and backup succeed. Even
      // when setString updates the cache, only its result confirms persistence.
      final GameProgress game;
      try {
        game = _repair(raw);
      } catch (_) {
        throw const UnreadableWarehouseSave();
      }
      await _write('warehouse.game.backup.v1.$_scope', raw);
      return game;
    }
  }

  Future<void> save(String data) => _write(_key, data);

  Future<void> _write(String key, String value) async {
    if (!await _storage.setString(key, value)) {
      throw StateError('warehouse_save_failed');
    }
  }

  GameProgress _repair(String raw) {
    final saved = jsonDecode(raw) as Map<String, dynamic>;
    final defaults =
        jsonDecode(GameProgress().encode()) as Map<String, dynamic>;
    for (final key in defaults.keys) {
      final initial = defaults[key], value = saved[key];
      if (key == 'journey' || key == 'life') {
        defaults[key] = value;
        continue;
      }
      if (initial is Map && value is Map) {
        for (final entry in value.entries) {
          if (entry.value is! int) continue;
          if (key == 'last' && (entry.value as int).abs() > 8640000000000000) {
            continue;
          }
          initial[entry.key] = entry.value;
        }
      } else if ((initial is int && value is int) ||
          (initial is bool && value is bool) ||
          (initial is List && value is List) ||
          (initial is String &&
              value is String &&
              DateTime.tryParse(value) != null)) {
        defaults[key] = value;
      }
    }
    // Only the wallet decoder can validate the original order and version.
    // Never fill missing financial fields from a fresh game.
    if (saved.containsKey('wallet')) defaults['wallet'] = saved['wallet'];
    return GameProgress.decode(jsonEncode(defaults));
  }
}
