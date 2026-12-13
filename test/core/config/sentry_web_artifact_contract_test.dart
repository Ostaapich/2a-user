import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('web verifies Flutter stable and revalidates fixed asset URLs', () {
    final dockerfile = File('Dockerfile').readAsStringSync();
    expect(dockerfile, matches(RegExp(r'ARG FLUTTER_TAG=\d+\.\d+\.\d+\n')));
    expect(dockerfile, matches(RegExp(r'ARG FLUTTER_REVISION=[a-f0-9]{40}\n')));
    expect(
      dockerfile,
      contains(
        r'test "$(git -C /sdks/flutter rev-parse HEAD)" = "${FLUTTER_REVISION}"',
      ),
    );
    final nginx = File('deploy/nginx.conf').readAsStringSync();
    for (final location in ['^~ /assets/', '^~ /canvaskit/', '= /NOTICES']) {
      final rule = nginx.split('location $location {').last.split('}').first;
      expect(rule, contains('Cache-Control "no-cache"'));
      expect(rule, contains('=404'));
    }
  });

  test('production web build uploads exact artifacts then removes live maps', () {
    final dockerfile = File('Dockerfile').readAsStringSync();

    expect(dockerfile, contains('SENTRY_AUTH_TOKEN build secret is required'));
    expect(
      dockerfile,
      contains(r'RESOLVED_SENTRY_DIST="$BUILD_NUMBER-$SOURCE_HASH"'),
    );
    expect(
      dockerfile,
      contains("find build/web -type f -name '*.map' -delete"),
    );
    expect(
      dockerfile,
      contains(r"sed -i '/^[[:space:]]*\/\/# sourceMappingURL="),
    );

    final upload = dockerfile.indexOf('sentry-cli sourcemaps upload');
    final embedSources = dockerfile.indexOf(
      'dart tools/embed_sentry_web_sources.dart build/sentry-web/main.dart.js.map',
    );
    final inject = dockerfile.indexOf(
      'sentry-cli sourcemaps inject build/sentry-web',
    );
    final verify = dockerfile.indexOf(
      'dart tools/embed_sentry_web_sources.dart --verify',
    );
    final publish = dockerfile.indexOf(
      'cp build/sentry-web/main.dart.js build/web/main.dart.js',
    );
    final deleteMaps = dockerfile.indexOf(
      "find build/web -type f -name '*.map' -delete",
    );
    expect(embedSources, greaterThanOrEqualTo(0));
    expect(inject, greaterThan(embedSources));
    expect(verify, greaterThan(inject));
    expect(upload, greaterThan(verify));
    expect(publish, greaterThan(upload));
    expect(deleteMaps, greaterThan(publish));
  });
}
