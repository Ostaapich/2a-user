@TestOn('browser')
library;

import 'dart:js_interop';

import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/korobysh_tilt_web.dart';

@JS('window.dispatchEvent')
external void _dispatch(JSObject event);

@JS('DeviceOrientationEvent')
extension type _Event._(JSObject _) implements JSObject {
  external factory _Event(String name, JSObject data);
}

void _tilt({double? alpha = 0, double? beta = 0, double? gamma = 0}) {
  final data = {'alpha': alpha, 'beta': beta, 'gamma': gamma}.jsify();
  _dispatch(_Event('deviceorientation', data as JSObject));
}

void main() {
  test(
    'tilt ignores missing data and uses the initial pose as centre',
    () async {
      final values = <Offset>[];
      final stream = watchKorobyshTilt().listen(values.add);
      addTearDown(stream.cancel);
      _tilt(beta: null, gamma: null);
      _tilt(beta: 45, alpha: null);
      _tilt(beta: 60, alpha: null);
      _tilt(beta: 45, gamma: 30, alpha: null);
      await Future<void>.delayed(Duration.zero);
      expect(values.length, 3);
      expect(values.first, Offset.zero);
      expect(values[1].dy, closeTo(0.838, 0.001));
      expect(values[2].dx, 1);
      expect(values[2].dy, closeTo(0, 0.001));
    },
  );

  test(
    'upright phone tracks heading across zero and recentres on resume',
    () async {
      final values = <Offset>[];
      final stream = watchKorobyshTilt().listen(values.add);
      _tilt(beta: 90, alpha: 358);
      _tilt(beta: 90, alpha: 2);
      await Future<void>.delayed(Duration.zero);
      expect(values.last.dx, closeTo(0.226, 0.001));
      expect(values.last.dy, closeTo(0, 0.001));
      stream.pause();
      _tilt(beta: 0);
      stream.resume();
      _tilt(beta: 60);
      await Future<void>.delayed(Duration.zero);
      await stream.cancel();
      _tilt(beta: 30);
      await Future<void>.delayed(Duration.zero);
      expect(values.length, 3);
      expect(values.last, Offset.zero);
    },
  );
}
