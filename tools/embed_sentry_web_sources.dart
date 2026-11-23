import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  final sourceMap = File(args.last);
  final data = jsonDecode(sourceMap.readAsStringSync()) as Map<String, dynamic>;
  final sources = (data['sources'] as List).cast<String>();
  final contents = (data['sourcesContent'] as List?)?.cast<String?>();
  if (contents != null && contents.length != sources.length) {
    throw const FormatException('Source map has misaligned sourcesContent');
  }
  if (args.first == '--verify') {
    final debugId = data['debug_id'] ?? data['debugId'];
    final script = File(sourceMap.path.substring(0, sourceMap.path.length - 4));
    if (debugId is! String ||
        debugId.isEmpty ||
        !script.readAsLinesSync().contains('//# debugId=$debugId') ||
        contents == null ||
        !contents.any((source) => source?.isNotEmpty == true)) {
      throw const FormatException(
        'Sentry artifacts are missing a matching Debug ID or Dart sources',
      );
    }
    stdout.writeln('Verified Sentry Web Debug ID $debugId');
    return;
  }

  final roots = {
    'lib/': Directory('lib').resolveSymbolicLinksSync(),
    '2a-shared/lib/': Directory('../2a-shared/lib').resolveSymbolicLinksSync(),
  };
  final parentSegments = RegExp(r'^(?:\.\./)+');
  final resolvedContents = contents == null
      ? List<String?>.filled(sources.length, null)
      : List<String?>.of(contents);
  var applicationSources = 0;
  for (var i = 0; i < sources.length; i++) {
    final path = Uri.decodeComponent(
      sources[i].replaceFirst(parentSegments, ''),
    );
    for (final root in roots.entries) {
      if (!path.startsWith(root.key) || !path.endsWith('.dart')) continue;
      final relativePath = path.substring(root.key.length);
      final file = File('${root.value}/$relativePath');
      final resolvedPath = file.resolveSymbolicLinksSync();
      if (!resolvedPath.startsWith('${root.value}/')) {
        throw FormatException('Source map path escapes ${root.key}');
      }
      applicationSources++;
      resolvedContents[i] ??= File(resolvedPath).readAsStringSync();
      break;
    }
  }
  if (applicationSources == 0) {
    throw const FormatException('Source map has no application Dart sources');
  }
  data['sourcesContent'] = resolvedContents;
  sourceMap.writeAsStringSync(jsonEncode(data));
  stdout.writeln(
    'Embedded $applicationSources Dart sources in ${sourceMap.path}',
  );
}
