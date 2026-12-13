import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadPixsoFonts() async {
  // The browser test host does not serve the application's font manifest.
  if (kIsWeb) return;
  final loader = FontLoader('Gilroy');
  for (final weight in [
    'Light',
    'Regular',
    'Medium',
    'SemiBold',
    'Bold',
    'ExtraBold',
    'Black',
  ]) {
    loader.addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-$weight.ttf'));
  }
  await loader.load();
  await (FontLoader(
    'MaterialIcons',
  )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  await (FontLoader('IBM Plex Mono')..addFont(
        rootBundle.load('assets/fonts/ibm_plex_mono/IBMPlexMono-Medium.ttf'),
      ))
      .load();
}

Future<void> savePixsoRender(
  WidgetTester tester,
  GlobalKey key,
  String frame, {
  String environmentKey = 'PIXSO09_RENDER_DIR',
}) async {
  if (kIsWeb) return;
  final directory = Platform.environment[environmentKey];
  if (directory == null) return;
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  // Flutter's test binding draws opaque-edged shadows by default. Repaint
  // cached layers with the production shadow settings for visual comparisons.
  final disabled = debugDisableShadows;
  try {
    if (disabled) {
      debugDisableShadows = false;
      void repaint(RenderObject node) {
        node.markNeedsPaint();
        node.visitChildren(repaint);
      }

      repaint(boundary);
      await tester.pump();
    }
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      try {
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await Directory(directory).create(recursive: true);
        await File(
          '$directory/${frame.replaceAll(':', '-')}.png',
        ).writeAsBytes(png!.buffer.asUint8List());
      } finally {
        image.dispose();
      }
    });
  } finally {
    debugDisableShadows = disabled;
  }
}
