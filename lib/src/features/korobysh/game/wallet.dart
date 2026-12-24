part of 'progress.dart';

/// Authoritative balance for one client code. The standalone game has no
/// gateway and never imports networking, account providers or UUID packages.
abstract interface class WalletGateway {
  String requestId();
  Future<WalletSnapshot> load({String? requestId});
  Future<WalletSnapshot> submit(WalletOrder order);
  void exchanged();
}

class WalletOrder {
  const WalletOrder(this.requestId, this.version, this.item);

  factory WalletOrder.fromJson(Map<String, dynamic> data) {
    final id = data['requestId'],
        version = data['version'],
        item = data['item'];
    if (id is! String ||
        !_uuid.hasMatch(id) ||
        version is! int ||
        version < 0 ||
        version > 0x7fffffff) {
      throw const FormatException('invalid_wallet_order');
    }
    if (data['action'] == 'exchange' && !data.containsKey('item')) {
      return WalletOrder(id, version, null);
    }
    if (data['action'] == 'buy' &&
        item is String &&
        (item == 'rent' ||
            item == 'dispatch' ||
            Goods.values.any((g) => g.name == item))) {
      return WalletOrder(id, version, item);
    }
    throw const FormatException('invalid_wallet_order');
  }

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
  );
  final String requestId;
  final int version;
  final String? item;
  bool get exchange => item == null;

  Map<String, Object> toJson() => {
    'requestId': requestId,
    'version': version,
    'action': exchange ? 'exchange' : 'buy',
    if (item != null) 'item': item!,
  };
}

class WalletSnapshot {
  WalletSnapshot._(
    this.balance,
    this.earnedTotal,
    this.walletEarnedTotal,
    this.version,
    this.enabled,
    this.applied,
    this.owned,
    this.leaseEnd,
    this.paidDay,
    this.trips,
    this.day,
  );
  final int balance, earnedTotal, walletEarnedTotal, version, trips, day;
  final int? leaseEnd, paidDay;
  final bool enabled, applied;
  final Set<Goods> owned;

  factory WalletSnapshot.fromJson(Map<String, dynamic> data) {
    const invalid = FormatException('invalid_wallet');
    int number(String key) {
      final value = data[key];
      if (value is! int || value < 0) throw invalid;
      return value;
    }

    int? date(String key) {
      if (!data.containsKey(key)) throw invalid;
      final value = data[key];
      if (value == null) return null;
      final parsed = DateTime.tryParse('${value}T00:00:00Z');
      if (parsed == null || gameDate(chinaDay(parsed)) != value) throw invalid;
      return chinaDay(parsed);
    }

    final balance = number('balance'),
        total = number('earnedTotal'),
        earned = number('walletEarnedTotal');
    final owned = data['owned'],
        enabled = data['enabled'],
        applied = data['applied'];
    if (balance > earned ||
        earned > total ||
        enabled is! bool ||
        applied is! bool ||
        owned is! List ||
        owned.any((e) => e is! String)) {
      throw invalid;
    }
    return WalletSnapshot._(
      balance,
      total,
      earned,
      number('version'),
      enabled,
      applied,
      Goods.values.where((item) => owned.contains(item.name)).toSet(),
      date('leaseEnd'),
      date('paidDay'),
      number('trips'),
      date('day') ?? (throw invalid),
    );
  }
}

enum WalletFault implements Exception {
  unavailable,
  legacy,
  expired,
  forbidden,
  changed,
  disabled,
  insufficient,
  alreadyOwned,
  conflict,
  invalid,
  unconfirmed,
  saveFailed,
  busy,
}

class _WalletState {
  // "confirmed" persists across restarts to disallow falling back to a
  // second, local balance after a server wallet has already been used.
  bool confirmed = false,
      ready = false,
      enabled = false,
      legacy = false,
      busy = false;
  int balance = 0, credited = 0, version = 0, liveEarnings = 0;
  bool hasLiveEarnings = false;
  WalletOrder? pending;
  bool retryable = false;
  WalletFault? failure;
  bool recoveredExchange = false;

  void credit(int total) {
    hasLiveEarnings = true;
    if (total > liveEarnings) liveEarnings = total;
    if (total <= credited) return;
    if (confirmed) balance += total - credited;
    credited = total;
  }

  Map<String, Object> encode() => {
    'balance': balance,
    'credited': credited,
    'version': version,
    if (pending != null) 'pending': pending!.toJson(),
  };

  void restore(Map<String, dynamic> data) {
    confirmed = true;
    balance = data['balance'] as int;
    credited = data['credited'] as int;
    version = data['version'] as int;
    if (data.containsKey('pending')) {
      final order = data['pending'];
      if (order is! Map<String, dynamic> || order['version'] != version) {
        throw const FormatException('invalid_wallet_order');
      }
      pending = WalletOrder.fromJson(order);
    }
  }
}

extension GameWallet on GameProgress {
  bool get usesWallet => wallet != null && !_bank.legacy;
  bool get walletReady => usesWallet && _bank.ready && _bank.pending == null;
  int? get visibleCoins => usesWallet && !walletReady ? null : coins;
  bool get walletBusy => _bank.busy;
  bool get walletEnabled => walletReady && _bank.enabled;
  bool get pendingWallet => _bank.pending != null;
  WalletOrder? get pendingOrder => _bank.pending;
  bool get canRetryWallet => pendingWallet && _bank.retryable && !walletBusy;
  WalletFault? get walletFailure => _bank.failure;
  bool get recoveredExchange => _bank.recoveredExchange;
  void acknowledgeExchange() => _bank.recoveredExchange = false;
  int get walletVersion => _bank.version;

  // A reward can arrive after the read began. Only the positive delta of
  // the *wallet* cursor can supplement a snapshot. Legacy earnings never do.
  bool _accept(WalletSnapshot result, {bool restoring = false}) {
    final order = _bank.pending;
    if (order != null && !result.applied && result.version <= order.version) {
      // The GET can acquire the server lock before the original POST.
      // Only an intervening debit makes this version impossible to commit.
      _bank.retryable = result.version == order.version;
      throw WalletFault.unconfirmed;
    }
    if (_bank.ready && result.version < _bank.version) {
      throw WalletFault.changed;
    }
    if (order != null && result.applied) {
      final item = order.item;
      if (result.version <= order.version ||
          switch (item) {
            null => false,
            'rent' => result.leaseEnd == null,
            'dispatch' => result.paidDay == null,
            _ => !result.owned.any((g) => g.name == item),
          }) {
        throw WalletFault.unconfirmed;
      }
    }
    final earned = result.walletEarnedTotal;
    final extra = (_bank.liveEarnings - earned).clamp(0, _bank.liveEarnings);
    _bank
      ..balance = result.balance + extra
      ..credited = earned + extra
      ..version = result.version
      ..confirmed = true
      ..ready = true
      ..legacy = false
      ..enabled = result.enabled
      ..failure = order != null && !result.applied ? WalletFault.changed : null
      ..retryable = false
      ..pending = null;
    if (result.earnedTotal > _serverTotal) _serverTotal = result.earnedTotal;
    _owned.addAll(result.owned);
    if (result.leaseEnd != null && result.leaseEnd! > _leaseEnd) {
      _leaseEnd = result.leaseEnd!;
    }
    if (result.paidDay != null && result.paidDay! > _rideDay) {
      _rideDay = result.paidDay!;
    }
    if (result.trips > _trips) _trips = result.trips;
    _recordInventory();
    if (order == null || !result.applied) return false;
    if (order.exchange) {
      _bank.recoveredExchange = restoring;
      wallet?.exchanged();
    } else {
      final item = result.owned.where((g) => g.name == order.item).firstOrNull;
      if (item != null) _receiveItem(item);
    }
    return true;
  }

  Future<void> _storeWallet() async {
    // A failed final save leaves the old request id on disk. At the next
    // launch the first operation is a GET for that id, never a second POST.
    try {
      await saveWallet?.call(encode());
    } catch (_) {
      _bank.failure = WalletFault.saveFailed;
    }
  }

  Future<bool> _check(WalletGateway gateway, {bool restoring = false}) async {
    final order = _bank.pending;
    _bank.retryable = false;
    try {
      final result = await gateway.load(requestId: order?.requestId);
      final applied = _accept(result, restoring: restoring);
      if (order != null) await _storeWallet();
      return applied;
    } catch (error) {
      _bank.ready = false;
      if (error == WalletFault.legacy && !_bank.confirmed && order == null) {
        _bank.legacy = true;
        _bank.failure = null;
      } else {
        _bank.failure =
            error == WalletFault.expired || error == WalletFault.forbidden
            ? error as WalletFault
            : order != null
            ? WalletFault.unconfirmed
            : error is WalletFault && error != WalletFault.legacy
            ? error
            : WalletFault.unavailable;
      }
      return false;
    }
  }

  Future<bool> refreshWallet() async {
    final gateway = wallet;
    if (gateway == null || _bank.busy) return false;
    _bank.busy = true;
    try {
      return await _check(gateway, restoring: true);
    } finally {
      _bank.busy = false;
      earningsRevision.value++;
    }
  }

  /// Only the player may retry a saved order. A refresh never issues a POST.
  Future<bool> retryWallet(WalletOrder order) async {
    final gateway = wallet;
    if (gateway == null || !canRetryWallet || order != pendingOrder) {
      return false;
    }
    _bank.busy = true;
    try {
      if (await _check(gateway)) return true;
      if (!_bank.retryable || order != pendingOrder) return false;
      return await _submit(gateway, order, retry: true);
    } finally {
      _bank.busy = false;
      earningsRevision.value++;
    }
  }

  /// Send exactly one version-checked debit. An unresolved debit blocks
  /// any new spend, including a different action on another game panel.
  Future<bool> spendWallet({required int version, String? item}) async {
    final gateway = wallet;
    if (gateway == null || _bank.busy || !walletReady) return false;
    if (version != _bank.version) {
      _bank.failure = WalletFault.changed;
      return false;
    }
    if (item == null && !_bank.enabled) {
      _bank.failure = WalletFault.disabled;
      return false;
    }
    if (item == null && coins < GameProgress.ratio) {
      _bank.failure = WalletFault.insufficient;
      return false;
    }
    final write = saveWallet;
    if (write == null) {
      _bank.failure = WalletFault.saveFailed;
      return false;
    }
    final order = WalletOrder(gateway.requestId(), version, item);
    _bank
      ..busy = true
      ..pending = order
      ..failure = null;
    try {
      try {
        await write(encode());
      } catch (_) {
        _bank.pending = null;
        _bank.failure = WalletFault.saveFailed;
        return false;
      }
      return await _submit(gateway, order);
    } finally {
      _bank.busy = false;
      earningsRevision.value++;
    }
  }

  Future<bool> _submit(
    WalletGateway gateway,
    WalletOrder order, {
    bool retry = false,
  }) async {
    _bank.retryable = false;
    try {
      final result = await gateway.submit(order);
      if (!result.applied) throw WalletFault.unconfirmed;
      final applied = _accept(result);
      await _storeWallet();
      return applied;
    } catch (error) {
      // A session failure on retry says nothing about the first attempt.
      final rejected =
          error is WalletFault &&
          error != WalletFault.unconfirmed &&
          !(retry &&
              (error == WalletFault.expired || error == WalletFault.forbidden));
      if (rejected) _bank.pending = null;
      final applied = await _check(gateway);
      if (rejected) {
        _bank.failure = error;
        await _storeWallet();
      }
      return applied;
    }
  }
}
