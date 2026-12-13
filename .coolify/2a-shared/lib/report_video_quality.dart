import 'dart:async';
import 'package:flutter/foundation.dart';

/// One automatic downgrade per stream. A paused player or a late HEAD response
/// must never start playback or replace a player that has recovered.
class ReportVideoQuality {
  ReportVideoQuality({required this.available, required this.switchToCompact});

  final Future<bool> Function() available;
  final void Function() switchToCompact;
  Timer? _timer;
  Duration? _position;
  int _generation = 0;
  bool _checked = false;

  // AVPlayer can wait for most of a progressive file even at twice its
  // bitrate. Request independent HLS byte ranges on native iOS only.
  static String get compactPlayback =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? 'compact-hls-v1'
      : 'compact-v1';

  static Uri compactUri(Uri original) => original.replace(
    queryParameters: {...original.queryParameters, 'playback': compactPlayback},
  );

  void observe({required Duration position, required bool playing}) {
    if (_checked) return;
    if (!playing || (_position != null && position < _position!)) {
      ++_generation;
      _timer?.cancel();
      _timer = null;
      _position = null;
    }
    if (!playing) return;
    _position = position;
    if (_timer != null) return;
    _measure(position);
  }

  void _measure(Duration start) {
    final generation = ++_generation;
    _timer = Timer(const Duration(seconds: 5), () async {
      // Short bursts of decoded frames on a slow link are not recovery.
      const minimumProgress = Duration(seconds: 2);
      if (_position! - start >= minimumProgress) {
        _measure(_position!);
        return;
      }
      final beforeProbe = _position!;
      final ready = await available();
      if (generation != _generation) return;
      if (_position! - beforeProbe >= const Duration(milliseconds: 500)) {
        _measure(_position!);
        return;
      }
      _checked = true;
      if (ready) switchToCompact();
    });
  }

  void cancel() {
    ++_generation;
    _timer?.cancel();
    _checked = true;
  }
}
