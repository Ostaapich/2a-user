import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/app_foreground.dart';

/// Stop periodic reads for covered routes and offstage navigation branches.
mixin VisiblePolling<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Duration get pollInterval;
  void pollVisible({required bool first});

  Timer? _timer;
  bool _onTop = false;
  bool _foreground = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(appForegroundProvider, (_, visible) {
      _foreground = visible;
      _syncPolling();
    }, fireImmediately: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _onTop =
        TickerMode.valuesOf(context).enabled &&
        ModalRoute.isCurrentOf(context) != false;
    _syncPolling();
  }

  void _syncPolling() {
    if (!_onTop || !_foreground) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_timer != null) return;
    final timer = _timer = Timer.periodic(
      pollInterval,
      (_) => pollVisible(first: false),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || timer != _timer) return;
      pollVisible(first: !_started);
      _started = true;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
