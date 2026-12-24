import 'package:flutter/services.dart';

import '../../../core/services/platform_helper.dart';

const _tilt = EventChannel('com.twoalogistic.user/korobysh_tilt');

Stream<Offset> watchKorobyshTilt() async* {
  if (!isMobilePlatformImpl()) return;
  await for (final data in _tilt.receiveBroadcastStream()) {
    if (data case [num x, num y] when x.isFinite && y.isFinite) {
      yield Offset(x.toDouble().clamp(-1, 1), y.toDouble().clamp(-1, 1));
    }
  }
}
