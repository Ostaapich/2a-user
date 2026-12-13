// Exercise the recorder used on Android without a DSN, native SDK or user data.
// ignore_for_file: implementation_imports, invalid_use_of_internal_member
import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:sentry_flutter/src/replay/replay_recorder.dart';
import 'package:sentry_flutter/src/screen_capture/recorder_config.dart';
import 'package:sentry_flutter/src/screen_capture/sentry_screenshot_widget.dart';

class _LostSurface extends RenderRepaintBoundary {
  int attempts = 0;

  @override
  Future<ui.Image> toImage({double pixelRatio = 1}) {
    attempts++;
    // The GPU loses the surface before the scheduled Replay task runs.
    return Future<ui.Image>.error(Exception('operation failed'));
  }
}

class _CaptureBoundary extends SingleChildRenderObjectWidget {
  _CaptureBoundary()
    : super(
        key: sentryScreenshotWidgetGlobalKey,
        child: const SizedBox.square(dimension: 64),
      );

  @override
  _LostSurface createRenderObject(BuildContext context) => _LostSurface();
}

void main() {
  testWidgets('Replay handles a failed frame before its deferred task starts', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(data: const MediaQueryData(), child: _CaptureBoundary()),
    );
    final recorder = ReplayScreenshotRecorder(SentryFlutterOptions())
      ..config = const ScreenshotRecorderConfig(pixelRatio: 1);
    final uncaught = <Object>[];
    final results = <bool?>[];
    for (var attempt = 0; attempt < 2; attempt++) {
      runZonedGuarded(() {
        recorder.capture<bool?>((_) async => true).then(results.add);
      }, (error, stack) => uncaught.add(error));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 1));
    }
    final boundary = tester.renderObject<_LostSurface>(
      find.byType(_CaptureBoundary),
    );
    expect(boundary.attempts, 2);
    expect(results, [null, null]);
    expect(uncaught, isEmpty);
  });
}
