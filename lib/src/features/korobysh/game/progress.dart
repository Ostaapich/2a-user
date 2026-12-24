import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier;

part 'earnings.dart';
part 'journey.dart';
part 'life.dart';
part 'wallet.dart';

int chinaDay(DateTime time) =>
    time.toUtc().add(const Duration(hours: 8)).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

enum Need {
  food(12, 37),
  fun(16, 40),
  bath(24, 44),
  order(20, 33);

  const Need(this.hours, this.initial);
  final int hours, initial;
  Duration get initialAge =>
      Duration(minutes: hours * 60 * (100 - initial) ~/ 100);
}

enum Department { food, wear, upgrades, design, games, operations }

enum Milestone {
  firstCare,
  fullDay,
  firstPurchase,
  helper,
  outfitter,
  operator,
}

enum Goods {
  mango(Department.food, 0, 15),
  peach(Department.food, 1, 20),
  pineapple(Department.food, 2, 25),
  strawberry(Department.food, 3, 30),
  pear(Department.food, 4, 15),
  watermelon(Department.food, 5, 20),
  avocado(Department.food, 6, 25),
  kiwi(Department.food, 7, 30),
  orange(Department.food, 8, 15),
  grapes(Department.food, 9, 20),
  cherry(Department.food, 10, 25),
  dragonFruit(Department.food, 11, 30),
  scarf(Department.wear, 0, 15),
  scarfSun(Department.wear, 1, 25),
  scarfMint(Department.wear, 2, 25),
  scarfLilac(Department.wear, 3, 25),
  glasses(Department.wear, 4, 35),
  glassesSun(Department.wear, 5, 35),
  glassesMint(Department.wear, 6, 35),
  glassesLilac(Department.wear, 7, 35),
  cap(Department.wear, 8, 45),
  capSun(Department.wear, 9, 45),
  capMint(Department.wear, 10, 45),
  capLilac(Department.wear, 11, 45),
  vest(Department.wear, 12, 55),
  vestSun(Department.wear, 13, 55),
  vestMint(Department.wear, 14, 55),
  vestLilac(Department.wear, 15, 55),
  phones(Department.wear, 16, 65),
  phonesSun(Department.wear, 17, 65),
  phonesMint(Department.wear, 18, 65),
  phonesLilac(Department.wear, 19, 65),
  bag(Department.wear, 20, 75),
  bagSun(Department.wear, 21, 75),
  bagMint(Department.wear, 22, 75),
  bagLilac(Department.wear, 23, 75),
  scanner(Department.upgrades, 0, 40),
  cart(Department.upgrades, 1, 45),
  scales(Department.upgrades, 2, 50),
  lights(Department.upgrades, 3, 55),
  racks(Department.upgrades, 4, 60),
  printer(Department.upgrades, 5, 65),
  beltTool(Department.upgrades, 6, 70),
  duct(Department.upgrades, 7, 75),
  sign(Department.upgrades, 8, 80),
  gateLamp(Department.upgrades, 9, 85),
  twilight(Department.design, 0, 35),
  dawn(Department.design, 1, 40),
  citrus(Department.design, 2, 45),
  plum(Department.design, 3, 50),
  ice(Department.design, 4, 55),
  coral(Department.design, 5, 60),
  ocean(Department.design, 6, 65),
  honey(Department.design, 7, 70),
  garden(Department.design, 8, 75),
  pearl(Department.design, 9, 80),
  route(Department.games, 0, 60),
  pairs(Department.games, 1, 70),
  dispatcher(Department.games, 2, 80),
  crane(Department.games, 3, 90),
  scaleGame(Department.games, 4, 100);

  const Goods(this.department, this.slotIndex, this.price);
  final Department department;
  final int slotIndex, price;
  int get _wearKind => slotIndex ~/ 4;
  bool conflictsWith(Goods other) =>
      department == other.department &&
      switch (department) {
        Department.food || Department.design => true,
        Department.wear => _wearKind == other._wearKind,
        _ => false,
      };
  static List<Goods> of(Department department) =>
      values.where((e) => e.department == department).toList();
}

/// Local progress and purchases. Only the server can confirm cabinet rewards.
class GameProgress {
  final journey = Journey();
  final _life = _Life();
  static const saveKey = 'warehouse.demo.v1';
  static const ratio = 1000, dailyReward = 15, rent = 100, freight = 15;
  static const visitReward = 2,
      dailyLimit = 4 * dailyReward + 10 * visitReward,
      monthlyLimit = 2000;
  final _levels = <String, int>{};
  int stageFor(String id) => _levels[id] ?? 1;
  void advanceStage(String id) => _levels[id] = stageFor(id) + 1;

  // Standalone games are local. In the cabinet only server acknowledgements credit coins.
  bool serverRewards = false;
  WalletGateway? wallet;
  Future<void> Function(String)? saveWallet;
  final _bank = _WalletState();
  // The result sheet lives on a separate route from the warehouse.
  final earningsRevision = ValueNotifier<int>(0);
  final _pending = <Need, int>{};
  // Only new, unsent actions may be dated on the first server read. A
  // persisted claim might already have reached the server on its own day.
  final _undated = <Need>{};
  int? _dayOffset;
  bool get needsRewardDate =>
      serverRewards && (_dayOffset == null || day != _rewardDay);
  int _serverTotal = 0;
  int _rewardDay = -1, _todayAmount = 0, _monthAmount = 0;
  int get earnedToday => _rewardDay == day ? _todayAmount : 0;
  int get earnedMonth =>
      _monthOf(_rewardDay) == _monthOf(day) ? _monthAmount : 0;
  int get remainingMonth => (monthlyLimit - earnedMonth).clamp(0, monthlyLimit);
  int get dayLimit =>
      serverRewards ? dailyLimit : Need.values.length * dailyReward;
  int get remainingCoins => (dayLimit - earnedToday).clamp(0, remainingMonth);
  bool get pendingRewards => pendingTasks.isNotEmpty;
  Iterable<Need> get pendingTasks =>
      _pending.keys.where((n) => _pending[n] == day);

  int reconcile(GameEarnings result) {
    if (!serverRewards) return 0;
    if (result.hasHelped) recordGuestHelp();
    if (result.earnedTotal < _serverTotal) return 0;
    var amount = result.earnedTotal - _serverTotal;
    _serverTotal = result.earnedTotal;
    final credited = result.walletEarnedTotal;
    if (usesWallet && credited != null) {
      // The first read establishes the opening balance, not a new reward.
      // Old clients also earned coins that were never wallet credits.
      amount = _bank.confirmed || _bank.hasLiveEarnings
          ? (credited - _bank.credited).clamp(0, amount)
          : 0;
      _bank.credit(credited);
    } else if (!_bank.confirmed) {
      _coins += amount;
      if (usesWallet) amount = 0;
    } else {
      amount = 0;
    }
    if (result.day < _rewardDay) return amount;
    final localDay = chinaDay(now);
    final previousDay = day;
    _dayOffset = result.day - localDay;
    for (final n in _undated) {
      if (_pending[n] == previousDay) {
        _pending[n] = result.day;
        _earned[n] = result.day;
      }
    }
    _undated.clear();
    // Never replay a claim from another day under a new idempotency key.
    _pending.removeWhere((_, d) => d != result.day);
    _earned.removeWhere((_, d) => d > result.day);
    if (result.day != _rewardDay || result.earnedToday >= _todayAmount) {
      _rewardDay = result.day;
      _todayAmount = result.earnedToday;
      _monthAmount = result.earnedMonth;
    }
    for (final n in result.tasks) {
      if ((_earned[n] ?? -1) < result.day) _earned[n] = result.day;
      if (_pending[n] == result.day) _pending.remove(n);
    }
    earningsRevision.value++;
    return amount;
  }

  int _gesture = 0;
  DateTime? _until;
  Map<String, Object>? _event;
  Map<String, Object>? get reaction =>
      _until?.isAfter(now) == true ? _event : null;
  void replayReaction() {
    final last = _event;
    if (last != null) _react(last['kind'] as String, last['slot'] as int);
  }

  void _react(String kind, int slot) {
    _until = now.add(const Duration(seconds: 4));
    _event = {'id': ++_gesture, 'kind': kind, 'slot': slot};
  }

  static const _actionXp = 10, _levelXp = 100;
  final DateTime Function() clock;
  DateTime _demoStartedAt;
  DateTime get demoStartedAt => _demoStartedAt;
  int _advance = 0;
  DateTime get now => clock().toUtc().add(Duration(days: _advance));
  int get day => chinaDay(now) + (serverRewards ? _dayOffset ?? 0 : 0);
  int _coins = 0;
  int get coins => _bank.confirmed ? _bank.balance : _coins;
  int _xp = 0;
  int get xp => _xp;
  int get levelNumber => 1 + xp ~/ _levelXp;
  double get levelProgress => 1 - experienceToNext / _levelXp;
  int get experienceToNext => _levelXp - xp % _levelXp;
  final _milestones = <Milestone>{};
  Set<Milestone> get milestones => Set.unmodifiable(_milestones);
  int _kg = 0;
  int get kg => _kg;
  int _leaseEnd = 0, _rideDay = -1;
  int get daysLeft => (_leaseEnd - day).clamp(0, 7);
  bool get paid => day == _rideDay;
  int _trips = 0;
  int get demoTrips => _trips;
  int? get paidDay => paid ? _rideDay : null;
  void recordGuestHelp() => _milestones.add(Milestone.helper);

  bool hapticsEnabled = true;
  final _last = <Need, DateTime>{};
  final _earned = <Need, int>{};
  final _owned = <Goods>{}, _active = <Goods>{};

  GameProgress({this.clock = DateTime.now}) : _demoStartedAt = clock().toUtc() {
    for (final need in Need.values) {
      _last[need] = demoStartedAt.subtract(need.initialAge);
    }
  }

  /// Only the published appearance is shared. Do not award purchases or badges.
  factory GameProgress.forGuest(Iterable<Goods> items) {
    final guest = GameProgress();
    guest._life.guest = true;
    guest._active.addAll(items);
    guest._owned.addAll(guest._active);
    for (final need in Need.values) {
      guest._last[need] = guest.demoStartedAt;
    }
    return guest;
  }

  int level(Need need) {
    final minutes = now.difference(_last[need]!).inMinutes;
    return (100 - minutes * 100 ~/ (need.hours * 60)).clamp(0, 100);
  }

  bool due(Need n) => _earned[n] != day;
  bool owns(Goods item) => _owned.contains(item);
  List<int> activeIn(Department department) => _active
      .where((e) => e.department == department)
      .map((e) => e.slotIndex)
      .toList();
  bool uses(Goods item) => _active.contains(item);

  void _recordCare() {
    if (_earned.isNotEmpty) _milestones.add(Milestone.firstCare);
    if (_earned.length == Need.values.length &&
        _earned.values.toSet().length == 1) {
      _milestones.add(Milestone.fullDay);
    }
  }

  void _recordInventory() {
    if (_owned.isNotEmpty) _milestones.add(Milestone.firstPurchase);
    if (_owned.any((item) => item.department == Department.upgrades)) {
      _milestones.add(Milestone.operator);
    }
    final outfit = {
      for (final item in _active)
        if (item.department == Department.wear) item._wearKind,
    };
    if (outfit.length >= 3) _milestones.add(Milestone.outfitter);
  }

  int complete(Need need) {
    final at = now;
    final today = day;
    _last[need] = at;
    if (need == Need.food) {
      final dessert = _active
          .where((g) => g.department == Department.food)
          .firstOrNull;
      if (dessert != null) {
        _life.meals.update(dessert, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    _react(switch (need) {
      Need.food => 'meal',
      Need.fun => 'play',
      Need.bath => 'wash',
      Need.order => 'clean',
    }, need == Need.food ? activeIn(Department.food).firstOrNull ?? -1 : -1);
    if ((_earned[need] ?? -1) >= today) return 0;
    _earned[need] = today;
    _xp += _actionXp;
    _recordCare();
    if (serverRewards) {
      _pending[need] = today;
      if (needsRewardDate) _undated.add(need);
      return 0;
    }
    final reward = remainingCoins.clamp(0, dailyReward);
    _todayAmount = earnedToday + reward;
    _monthAmount = earnedMonth + reward;
    _rewardDay = today;
    _coins += reward;
    return reward;
  }

  bool _spend(int amount) {
    if (usesWallet || _bank.confirmed) return false;
    if (_coins < amount) return false;
    _coins -= amount;
    return true;
  }

  bool buy(Goods item) {
    if (owns(item) || !_spend(item.price)) return false;
    _receiveItem(item);
    return true;
  }

  void _receiveItem(Goods item) {
    _owned.add(item);
    if (item.department == Department.food) {
      // A first taste restores up to 10%, without completing the daily game.
      final after = _last[Need.food]!.add(
        Duration(minutes: Need.food.hours * 6),
      );
      final at = now;
      final oldest = at.subtract(Duration(minutes: Need.food.hours * 54));
      _last[Need.food] = after.isAfter(at)
          ? at
          : after.isBefore(oldest)
          ? oldest
          : after;
    }
    _activate(item);
  }

  void toggle(Goods item) {
    if (!owns(item) || item.department == Department.games) return;
    if (_active.remove(item)) {
      if (item.department == Department.wear) journey.outfit = null;
      _react(item.department.name, -1);
    } else {
      _activate(item);
    }
  }

  void _activate(Goods item) {
    if (item.department == Department.wear) journey.outfit = null;
    _active.removeWhere(item.conflictsWith);
    _active.add(item);
    if (item.department != Department.games) {
      _react(item.department.name, item.slotIndex);
    }
    _recordInventory();
  }

  bool lease() {
    if (daysLeft > 0 || !_spend(rent)) return false;
    _leaseEnd = day + 7;
    return true;
  }

  bool send() {
    if (paid || !_spend(freight)) return false;
    _rideDay = day;
    _trips++;
    return true;
  }

  bool exchange() {
    if (serverRewards || !_spend(ratio)) return false;
    _kg++;
    return true;
  }

  void nextDay() => _advance++;

  String encode() => jsonEncode({
    'journey': journey.encode(),
    'life': _life.encode(),
    'demoStartedAt': demoStartedAt.toIso8601String(),
    'hapticsEnabled': hapticsEnabled,
    'xp': xp,
    'milestones': _milestones.map((m) => m.name).toList(),
    'coins': _coins,
    if (_bank.confirmed || _bank.pending != null) 'wallet': _bank.encode(),
    'levels': _levels,
    'pending': {for (final e in _pending.entries) e.key.name: e.value},
    'serverTotal': _serverTotal,
    'rewardDay': _rewardDay,
    'todayAmount': _todayAmount,
    'monthAmount': _monthAmount,
    'days': _advance,
    'kg': kg,
    'end': _leaseEnd,
    'ride': _rideDay,
    'trips': _trips,
    // Older installations used this field to restore the helper badge.
    'helped': _milestones.contains(Milestone.helper),
    'owned': _owned.map((g) => g.name).toList(),
    'active': _active.map((g) => g.name).toList(),
    'last': {
      for (final n in Need.values) n.name: _last[n]!.millisecondsSinceEpoch,
    },
    'earned': {for (final e in _earned.entries) e.key.name: e.value},
  });

  factory GameProgress.decode(
    String encoded, {
    DateTime Function() clock = DateTime.now,
  }) {
    final data = jsonDecode(encoded) as Map<String, dynamic>;
    final game = GameProgress(clock: clock)
      ..hapticsEnabled = data['hapticsEnabled'] as bool? ?? true
      .._coins = data['coins'] as int
      .._kg = data['kg'] as int
      .._advance = data['days'] as int
      .._rideDay = data['ride'] as int
      .._leaseEnd = data['end'] as int;
    game.journey.restore(data['journey']);
    game._life.restore(data['life']);
    if (data['helped'] == true) game.recordGuestHelp();
    game._levels.addAll(Map<String, int>.from(data['levels'] as Map? ?? {}));
    game._serverTotal = data['serverTotal'] as int? ?? 0;
    if (data.containsKey('wallet')) {
      final saved = data['wallet'];
      if (saved is! Map<String, dynamic>) {
        throw const FormatException('invalid_wallet');
      }
      game._bank.restore(saved);
    }
    game._rewardDay = data['rewardDay'] as int? ?? -1;
    game._todayAmount = data['todayAmount'] as int? ?? 0;
    game._monthAmount = data['monthAmount'] as int? ?? 0;
    game._trips = data['trips'] as int? ?? (game._rideDay >= 0 ? 1 : 0);
    for (final item in Goods.values) {
      if ((data['owned'] as List).contains(item.name)) {
        game._owned.add(item);
        if ((data['active'] as List).contains(item.name)) {
          game._active.add(item);
        }
      }
    }
    for (final need in Need.values) {
      final at = data['last'][need.name] as int;
      game._last[need] = DateTime.fromMillisecondsSinceEpoch(at, isUtc: true);
      final pending = data['pending']?[need.name] as int?;
      if (pending != null) game._pending[need] = pending;
      final reward = data['earned'][need.name] as int?;
      if (reward != null) game._earned[need] = reward;
    }
    // Legacy saves only prove the most recent rewarded day for each need.
    game._xp = data['xp'] as int? ?? game._earned.length * _actionXp;
    final saved = data['milestones'] as List? ?? const [];
    game._milestones.addAll(
      Milestone.values.where((m) => saved.contains(m.name)),
    );
    game._recordCare();
    game._recordInventory();
    final start = data['demoStartedAt'] as String?;
    if (start != null) {
      game._demoStartedAt = DateTime.parse(start).toUtc();
    } else {
      // Older saves keep the initial offset for each untouched need. If all
      // were played, the earliest action and the unadvanced clock bound start.
      for (final need in Need.values) {
        final last = game._last[need]!;
        final at = game._earned.containsKey(need)
            ? last
            : last.add(need.initialAge);
        if (at.isBefore(game.demoStartedAt)) game._demoStartedAt = at;
      }
    }
    return game;
  }
}
