import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import 'web_startup_language_stub.dart'
    if (dart.library.js_interop) 'web_startup_language.dart';

const _family = 'Noto Sans SC';
const webCjkFallback = kIsWeb ? <String>[_family] : null;

Future<void>? _loading;

/// A Chinese splash can otherwise trigger dozens of remote fallback requests.
/// Its font is already preloaded alongside Flutter. Bound the wait so a slow
/// network can't keep the app behind the HTML splash.
Future<void> prepareWebCjkFont() async {
  final binding = WidgetsBinding.instance;
  if (webStartupLanguage == 'zh' ||
      binding.platformDispatcher.locale.languageCode == 'zh') {
    await (_loading ??= _registerFont()).timeout(
      const Duration(milliseconds: 600),
      onTimeout: () {},
    );
    return;
  }
  // A Russian screen can contain untranslated products, addresses and chat.
  binding.addPostFrameCallback((_) => unawaited(_loading ??= _registerFont()));
}

Future<void> _registerFont() async {
  // CanvasKit needs the font registered with Flutter, not just a CSS font face.
  final url = Uri.parse('vendor/noto-sans-sc/v40/regular.woff2');
  for (var attempt = 0; attempt < 2; attempt++) {
    try {
      final bytes = await http
          .readBytes(url)
          .timeout(const Duration(seconds: 30));
      if (bytes.length < 48 ||
          ByteData.sublistView(bytes).getUint32(0) != 0x774f4632) {
        throw const FormatException('Invalid WOFF2 header');
      }
      final loader = FontLoader(_family)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
      return;
    } catch (_) {
      if (attempt == 0) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }
  // A missing asset must not prevent opening the app.
  _loading = null;
}
