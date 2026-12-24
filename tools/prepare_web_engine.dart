import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

// CanvasKit's JS and WASM bindings have to match. Give the entire renderer
// directory a shared version, including the browser-specific variants.
void main(List<String> args) {
  if (args.length != 1) {
    throw ArgumentError('Usage: dart tools/prepare_web_engine.dart build/web');
  }
  final root = Directory(args.single);
  final bootstrap = File('${root.path}/flutter_bootstrap.js');
  final script = bootstrap.readAsStringSync();
  final marker = RegExp(
    r"const rendererPath = 'canvaskit/(?:v-[a-f0-9]{64}/)?';",
  );
  if (marker.allMatches(script).length != 1 ||
      script.contains('{{flutter_js}}')) {
    throw const FormatException('Expected a built 2A Flutter bootstrap');
  }

  final engine = Directory('${root.path}/canvaskit');
  final files = <String, List<int>>{};
  for (final variant in ['', 'chromium/', 'webparagraph/']) {
    final directory = Directory('${engine.path}/$variant');
    if (variant == 'webparagraph/' && !directory.existsSync()) continue;
    for (final file
        in directory.listSync(followLinks: false).whereType<File>()) {
      final name = file.uri.pathSegments.last;
      if (!name.endsWith('.js') && !name.endsWith('.wasm')) continue;
      files['$variant$name'] = file.readAsBytesSync();
    }
    if (!files.containsKey('${variant}canvaskit.js')) {
      throw FormatException('Missing ${variant}canvaskit.js');
    }
  }

  final manifest = <String, String>{};
  for (final name in files.keys.toList()..sort()) {
    final bytes = files[name]!;
    final stem = name.substring(0, name.lastIndexOf('.'));
    if (bytes.isEmpty ||
        !files.containsKey('$stem.js') ||
        !files.containsKey('$stem.wasm')) {
      throw FormatException('Incomplete renderer pair for $stem');
    }
    if (name.endsWith('.wasm') &&
        (bytes.length < 8 ||
            ascii.decode(bytes.take(4).toList(), allowInvalid: true) !=
                '\x00asm')) {
      throw FormatException('Invalid WebAssembly file $name');
    }
    manifest[name] = sha256.convert(bytes).toString();
  }

  final revision = sha256.convert(utf8.encode(jsonEncode(manifest)));
  final path = 'canvaskit/v-$revision/';
  // Leave the legacy paths and any earlier revisions intact for open tabs.
  for (final entry in files.entries) {
    final file = File('${root.path}/$path${entry.key}');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(entry.value);
  }
  bootstrap.writeAsStringSync(
    script.replaceFirst(marker, "const rendererPath = '$path';"),
  );
  stdout.writeln('Prepared ${files.length} renderer files at $path');
}
