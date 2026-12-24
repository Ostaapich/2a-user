import 'dart:ui_web' as ui_web;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

final _previous = ui_web.TestEnvironment.instance;

void enableAppFonts() {
  // The default web test environment replaces even explicitly loaded fonts
  // with FlutterTest. Keep its other flags unchanged.
  final original = _previous;
  ui_web.TestEnvironment.setUp(
    ui_web.TestEnvironment(
      forceTestFonts: false,
      ignorePlatformMessages: original.ignorePlatformMessages,
      disableFontFallbacks: original.disableFontFallbacks,
      keepSemanticsDisabledOnUpdate: original.keepSemanticsDisabledOnUpdate,
      defaultToTestUrlStrategy: original.defaultToTestUrlStrategy,
    ),
  );
}

void restoreTestFonts() => ui_web.TestEnvironment.setUp(_previous);

// The web test runner serves test/ as its root. test/assets/fonts links to
// the app's actual font directory. Platform messages are unavailable here.
Future<ByteData> loadFontAsset(String asset) async {
  final bytes = await http.readBytes(Uri.base.resolve('/$asset'));
  return ByteData.sublistView(bytes);
}
