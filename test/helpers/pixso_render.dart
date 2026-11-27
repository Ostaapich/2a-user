import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> loadPixsoFonts() async {
  final loader = FontLoader('Gilroy');
  for (final weight in ['Regular', 'SemiBold', 'Bold', 'ExtraBold', 'Black']) {
    loader.addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-$weight.ttf'));
  }
  await loader.load();
}

Future<void> savePixsoRender(
  WidgetTester tester,
  GlobalKey key,
  String frame, {
  String environmentKey = 'PIXSO09_RENDER_DIR',
}) async {
  final directory = Platform.environment[environmentKey];
  if (directory == null) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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
}
