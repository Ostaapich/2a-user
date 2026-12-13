import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_foreground.dart';
import 'websocket_provider.dart';

/// Coalesces socket hints for a paginated list. Each read asks the server for
/// current data, so even a late or repeated hint never applies an old payload.
class RealtimeListRefresh {
  RealtimeListRefresh(
    this._ref, {
    required this.types,
    required this.listenToBroadcasts,
    required this.busy,
    required this.refresh,
  }) {
    _foreground = ForegroundRefresh(_ref, schedule);
  }

  final Ref _ref;
  final Set<String> types;
  final bool listenToBroadcasts;
  final bool Function() busy;
  final Future<void> Function() refresh;
  late final ForegroundRefresh _foreground;
  final _subscriptions = <StreamSubscription<void>>[];
  static const _interval = Duration(seconds: 2);
  Timer? _debounce;
  Timer? _deadline;
  Timer? _cooldown;
  bool _pending = false;
  int _epoch = 0;

  int get epoch => _epoch;
  bool get _enabled => _subscriptions.isNotEmpty;

  bool deferIfHidden() => _foreground.deferIfHidden();

  void setEnabled(bool enabled) {
    if (enabled == _enabled) return;
    if (!enabled) {
      // Ignore responses from a previous visit, including after a quick return.
      _epoch++;
      for (final subscription in _subscriptions) {
        unawaited(subscription.cancel());
      }
      _subscriptions.clear();
      _clearBurst();
      _cooldown?.cancel();
      _cooldown = null;
      return;
    }

    final ws = _ref.read(webSocketServiceProvider);
    _subscriptions.addAll([
      ws.deltas.where((e) => types.contains(e.type)).listen((_) => schedule()),
      ws.deltaBatches
          .where((e) => types.contains(e.type))
          .listen((_) => schedule()),
      if (listenToBroadcasts)
        ws.dataChanged
            .where((e) => types.contains(e['type']))
            .listen((_) => schedule()),
      ws.reconnected.listen((_) => schedule()),
    ]);
    // The first page is already loading on initial mount. On return even a
    // previously empty list may have changed while we were unsubscribed.
    if (_epoch > 0 || !busy()) schedule();
  }

  void schedule() {
    if (!_enabled || deferIfHidden()) return;
    _pending = true;
    // The end of the cooldown consumes ALL hints received before that read.
    // A separate trailing debounce here would start another identical read.
    if (_cooldown != null) return;
    _deadline ??= Timer(_interval, _flush);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _flush);
  }

  void _clearBurst() {
    _debounce?.cancel();
    _deadline?.cancel();
    _debounce = _deadline = null;
    _pending = false;
  }

  void _flush() {
    _clearBurst();
    if (!_enabled || deferIfHidden()) return;
    if (busy()) {
      _pending = true;
      return;
    }
    _cooldown = Timer(_interval, () {
      _cooldown = null;
      onIdle();
    });
    unawaited(refresh());
  }

  /// Called when either a page read or the minimum interval ends. A slow
  /// request can outlive that interval, so wait for both without polling.
  void onIdle() {
    if (_pending && _cooldown == null && _deadline == null && !busy()) {
      _flush();
    }
  }
}
