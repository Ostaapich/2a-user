import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/network/api_client.dart';

enum Gift {
  opener(40),
  keychain(60),
  cap(80);

  const Gift(this.cost);
  final int cost;

  static Gift parse(Object? key) =>
      values.where((v) => v.name == key).firstOrNull ??
      (throw const FormatException('invalid_prize'));
}

enum GiftStatus { pending, fulfilled, cancelled }

final _uuid = RegExp(r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$');

class GiftReceipt {
  const GiftReceipt._(this.id, this.prize, this.created, this.status);
  final String id;
  final Gift prize;
  final DateTime created;
  final GiftStatus status;

  factory GiftReceipt.parse(Object? entry) {
    if (entry case {
      'id': String id,
      'prize': String name,
      'cost': int cost,
      'status': String value,
      'createdAt': String date,
      'processedAt': String? processed,
    } when _uuid.hasMatch(id)) {
      final prize = Gift.parse(name);
      final status = GiftStatus.values
          .where((s) => s.name == value)
          .firstOrNull;
      if (cost == prize.cost &&
          status != null &&
          (status == GiftStatus.pending) == (processed == null)) {
        return GiftReceipt._(id, prize, DateTime.parse(date), status);
      }
    }
    throw const FormatException('invalid_gift_receipt');
  }
}

class GiftOrder {
  GiftOrder(this.prize, this.version) : requestId = const Uuid().v4();
  const GiftOrder._(this.requestId, this.prize, this.version);
  final String requestId;
  final Gift prize;
  final int version;

  factory GiftOrder.parse(Object? data) {
    if (data case {
      'requestId': String id,
      'version': int version,
      'prize': String prize,
    } when _uuid.hasMatch(id) && version >= 0 && version <= 0x7fffffff) {
      return GiftOrder._(id, Gift.parse(prize), version);
    }
    throw const FormatException('invalid_gift_order');
  }

  Map<String, Object> toJson() => {
    'requestId': requestId,
    'prize': prize.name,
    'version': version,
  };
}

/// The key is the same opaque account + agent + client code scope as the game.
/// Preserve the original UUID, prize and version across navigation or restarts.
class GiftJournal {
  GiftJournal(this._prefs, String scope) : _key = 'warehouse.gift.v1.$scope';
  final SharedPreferences _prefs;
  final String _key;

  GiftOrder? read() {
    final raw = _prefs.getString(_key);
    return raw == null ? null : GiftOrder.parse(jsonDecode(raw));
  }

  Future<void> record(GiftOrder order) async {
    final previous = _prefs.getString(_key);
    final encoded = jsonEncode(order.toJson());
    if (previous != null && previous != encoded) throw const GiftStorageError();
    if (!await _prefs.setString(_key, encoded)) throw const GiftStorageError();
  }

  Future<void> finish(GiftOrder order) async {
    if (read()?.requestId == order.requestId && !await _prefs.remove(_key)) {
      throw const GiftStorageError();
    }
  }
}

class GiftStorageError implements Exception {
  const GiftStorageError();
}

class MerchSnapshot {
  const MerchSnapshot._({
    required this.enabled,
    required this.coins,
    required this.stamps,
    required this.earned,
    required this.version,
    required this.applied,
    required this.history,
  });
  final bool enabled, coins, applied;
  final int stamps, earned, version;
  final List<GiftReceipt> history;

  factory MerchSnapshot.parse(Object? data) {
    if (data
        case {
          'shipmentCoinsEnabled': bool coins,
          'merchEnabled': bool enabled,
          'stamps': int stamps,
          'earnedStamps': int earned,
          'version': int version,
          'applied': bool applied,
          'requests': List list,
        }
        when stamps >= 0 &&
            earned >= stamps &&
            version >= 0 &&
            version <= 0x7fffffff &&
            list.length <= 10 &&
            list.length <= version) {
      final history = list.map(GiftReceipt.parse).toList(growable: false);
      if (history.map((r) => r.id).toSet().length == history.length) {
        return MerchSnapshot._(
          enabled: enabled,
          coins: coins,
          stamps: stamps,
          earned: earned,
          version: version,
          applied: applied,
          history: history,
        );
      }
    }
    throw const FormatException('invalid_gift_balance');
  }
}

class MerchApi {
  const MerchApi(this._client, this.codeId);
  final ApiClient _client;
  final int codeId;
  static const _path = '/client/korobysh/merch';
  static const _timeout = Duration(seconds: 10);

  Future<MerchSnapshot> load([GiftOrder? order]) async {
    final request = _client.get<Object?>(
      _path,
      queryParameters: {'clientCodeId': codeId, 'requestId': ?order?.requestId},
    );
    final response = await request.timeout(
      _timeout,
      onTimeout: () {
        ApiClient.cancelSupersededGet(request);
        throw TimeoutException('merch_timeout');
      },
    );
    final value = MerchSnapshot.parse(response.data);
    if (value.applied && (order == null || value.version <= order.version)) {
      throw const FormatException('invalid_gift_confirmation');
    }
    return value;
  }

  Future<MerchSnapshot> submit(GiftOrder order) async {
    final response = await _client
        .postOnce<Object?>(
          _path,
          data: {'clientCodeId': codeId, ...order.toJson()},
        )
        .timeout(_timeout);
    final value = MerchSnapshot.parse(response.data);
    if (!value.applied || value.version <= order.version) {
      throw const FormatException('unconfirmed_gift');
    }
    return value;
  }
}
