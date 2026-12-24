import 'dart:async';

import '../../core/network/api_client.dart';
import 'game/progress.dart';

typedef _Json = Map<String, dynamic>;

String _alias(_Json data) {
  final value = data['alias'];
  if (value is String && RegExp(r'^[A-F0-9]{6}$').hasMatch(value)) return value;
  throw const FormatException('invalid_warehouse_alias');
}

String _day(_Json data) {
  final value = data['day'];
  if (value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    return value;
  }
  throw const FormatException('invalid_warehouse_day');
}

class VisitCard {
  VisitCard.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      alias = _alias(data),
      day = _day(data),
      incoming = data['incoming'] as bool,
      sorted = data['sorted'] == true,
      thanked = data['thanked'] as bool,
      canReturn = data['canReturn'] as bool;

  final String id, alias, day;
  final bool incoming, thanked, canReturn, sorted;
}

class DailyPlayer {
  DailyPlayer.fromJson(Map<String, dynamic> data)
    : id = data['id'] as String,
      alias = _alias(data),
      helped = data['helped'] as bool {
    if (!RegExp(r'^[0-9a-f]{32}$').hasMatch(id)) {
      throw const FormatException('invalid_daily_player');
    }
  }
  final String id, alias;
  final bool helped;
}

class VisitBook {
  VisitBook.fromJson(Map<String, dynamic> data)
    : version = data['version'] as int,
      alias = data['alias'] == null ? null : _alias(data),
      open = data['inviteCode'] != null,
      listed = data['listed'] == true,
      day = data['day'] == null ? null : _day(data),
      players = (data['players'] as List? ?? const [])
          .cast<_Json>()
          .map(DailyPlayer.fromJson)
          .toList(),
      cards = (data['cards'] as List)
          .cast<_Json>()
          .map(VisitCard.fromJson)
          .toList() {
    if (players.length > 10 ||
        players.map((p) => p.id).toSet().length != players.length) {
      throw const FormatException('invalid_daily_players');
    }
  }

  final int version;
  final bool open, listed;
  final String? alias, day;
  final List<DailyPlayer> players;
  final List<VisitCard> cards;
}

class GuestHall {
  GuestHall.fromJson(Map<String, dynamic> data)
    : token = data['visitToken'] as String,
      alias = _alias(data),
      day = _day(data),
      helped = data['helped'] as bool,
      reward = (data['reward'] as _Json?)?['coins'] as int? ?? 0,
      earnings = data['earnings'] == null
          ? null
          : GameEarnings.fromJson(data['earnings'] as _Json),
      appearance = _appearance(data);

  final int reward;
  final GameEarnings? earnings;

  final String token, alias, day;
  final bool helped;
  final GameProgress appearance;

  /// Construct an isolated game with only the displayed outfit and decor.
  /// No owner's save, needs, currency, deliveries or equipment inventory.
  static GameProgress _appearance(_Json data) {
    final wear = (data['wear'] as List).cast<int>();
    final gear = (data['gear'] as List).cast<int>();
    final design = data['design'] as int;
    final items = [
      for (final item in Goods.values)
        if (switch (item.department) {
          Department.wear => wear.contains(item.slotIndex),
          Department.upgrades => gear.contains(item.slotIndex),
          Department.design => design == item.slotIndex,
          _ => false,
        })
          item,
    ];
    return GameProgress.forGuest(items);
  }
}

/// Keep all invitations and visit tokens out of URLs and persistent storage.
class VisitsApi {
  VisitsApi(this._api, this._codeId);
  final ApiClient _api;
  final int _codeId;
  bool _wallet = false, _sorting = false;
  bool get supportsSorting => _sorting;
  static const _path = '/client/korobysh/visits';

  Future<VisitBook> book() async {
    final request = _api.get<_Json>(
      _path,
      queryParameters: {'clientCodeId': _codeId},
    );
    final response = await request.timeout(
      const Duration(seconds: 10),
      onTimeout: () {
        ApiClient.cancelSupersededGet(request);
        throw TimeoutException('visits_timeout');
      },
    );
    final book = VisitBook.fromJson(response.data!);
    _wallet = response.data!['wallet'] == true;
    _sorting = response.data!['sorting'] == true;
    return book;
  }

  Future<_Json> _action(String action, _Json fields) async {
    final response = await _api
        .postOnce<_Json>(
          _path,
          data: {'clientCodeId': _codeId, 'action': action, ...fields},
        )
        .timeout(const Duration(seconds: 10));
    return response.data!;
  }

  Future<VisitBook> open(int version, GameProgress game) async =>
      VisitBook.fromJson(
        await _action('open', {
          'version': version,
          'wear': game.activeIn(Department.wear),
          'gear': game.activeIn(Department.upgrades),
          'design': game.activeIn(Department.design).firstOrNull ?? -1,
        }),
      );

  Future<VisitBook> close(int version) async =>
      VisitBook.fromJson(await _action('close', {'version': version}));
  Future<VisitBook> thank(VisitCard card) async =>
      VisitBook.fromJson(await _action('thank', {'cardId': card.id}));
  Future<VisitBook> block(VisitCard card) async =>
      VisitBook.fromJson(await _action('block', {'cardId': card.id}));
  Future<GuestHall> visit(DailyPlayer player) async =>
      GuestHall.fromJson(await _action('visit', {'playerId': player.id}));
  Future<GuestHall> visitBack(VisitCard card) async =>
      GuestHall.fromJson(await _action('return', {'cardId': card.id}));
  Future<GuestHall> check(GuestHall hall) async =>
      GuestHall.fromJson(await _action('check', {'visitToken': hall.token}));
  Future<GuestHall> help(GuestHall hall, {bool sorted = false}) async =>
      GuestHall.fromJson(
        await _action('help', {
          'visitToken': hall.token,
          if (_wallet) 'wallet': true,
          if (sorted && _sorting) 'sorted': true,
        }),
      );
}
