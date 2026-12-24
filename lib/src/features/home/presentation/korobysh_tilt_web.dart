import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/rendering.dart' show Matrix4;

@JS('window')
external _Window get _window;

extension type _Window(JSObject _) implements JSObject {
  external bool get isSecureContext;
  @JS('DeviceOrientationEvent')
  external JSFunction? get orientationEvent;
  external _Screen get screen;
  external int? get orientation;
  external void addEventListener(String name, JSFunction callback);
  external void removeEventListener(String name, JSFunction callback);
}

extension type _Screen(JSObject _) implements JSObject {
  external _Orientation? get orientation;
}

extension type _Orientation(JSObject _) implements JSObject {
  external int get angle;
}

extension type _Reading(JSObject _) implements JSObject {
  external double? get alpha;
  external double? get beta;
  external double? get gamma;
}

/// Only use events the browser already allows. Never request sensor permission.
Stream<Offset> watchKorobyshTilt() {
  if (!_window.isSecureContext || _window.orientationEvent == null) {
    return const Stream.empty();
  }

  const radians = math.pi / 180;
  final fullTilt = math.sin(18 * radians);
  late final StreamController<Offset> controller;
  Matrix4? reference;
  int? screenAngle;
  bool? hasHeading;

  void read(_Reading event) {
    final beta = event.beta;
    final gamma = event.gamma;
    if (beta == null || gamma == null || !beta.isFinite || !gamma.isFinite) {
      return;
    }
    final alpha = event.alpha;
    final heading = alpha != null && alpha.isFinite;
    final angle = _window.screen.orientation?.angle ?? _window.orientation ?? 0;
    // DeviceOrientation uses intrinsic Z-X-Y rotations. Project the initial
    // screen normal onto the current axes instead of subtracting Euler angles.
    // This also works upright and across the 359°/0° heading boundary.
    final pose = Matrix4.rotationZ(heading ? alpha * radians : 0)
      ..rotateX(beta * radians)
      ..rotateY(gamma * radians)
      ..rotateZ(-angle * radians);
    if (reference == null || screenAngle != angle || hasHeading != heading) {
      reference = pose;
      screenAngle = angle;
      hasHeading = heading;
      controller.add(Offset.zero);
      return;
    }
    final normal = reference!.getColumn(2);
    final x = -pose.getColumn(0).dot(normal) / fullTilt;
    final y = pose.getColumn(1).dot(normal) / fullTilt;
    controller.add(Offset(x.clamp(-1.0, 1.0), y.clamp(-1.0, 1.0)));
  }

  final callback = read.toJS;
  void start() => _window.addEventListener('deviceorientation', callback);
  void stop() {
    _window.removeEventListener('deviceorientation', callback);
    reference = null;
  }

  controller = StreamController<Offset>(
    onListen: start,
    onPause: stop,
    onResume: start,
    onCancel: stop,
  );
  return controller.stream.distinct();
}
