import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_distribution.dart';
import 'package:twoalogisticcabineuser/src/core/services/runtime/app_runtime_info.dart';
import 'package:twoalogisticcabineuser/src/core/services/runtime/app_runtime_info_platform.dart';

const _chrome =
    'Mozilla/5.0 (Macintosh) AppleWebKit/537.36 Chrome/142.0.0.0 Safari/537.36';

void main() {
  test('Chrome distribution is limited to local HTTP origins', () {
    final local = Uri.parse('http://localhost:50123');
    expect(isLocalChrome(local, _chrome), isTrue);
    expect(
      isLocalChrome(Uri.parse('https://127.0.0.1:54321'), _chrome),
      isTrue,
    );
    for (final url in [
      'https://localhost.test',
      'https://cabinet.2a-logistic.ru',
      'file://localhost',
    ]) {
      expect(isLocalChrome(Uri.parse(url), _chrome), isFalse);
    }
    for (final agent in [
      'Safari/537.36',
      'Firefox/143',
      '$_chrome Edg/142',
      '$_chrome OPR/130',
    ]) {
      expect(isLocalChrome(local, agent), isFalse);
    }
  });

  test('only local web debug builds override the direct channel', () {
    Map<String, String> headers(String platform, String userAgent) =>
        AppRuntimeSnapshot(
          appVersion: '1.0.0',
          buildNumber: '1',
          platform: platform,
          device: 'test',
          osVersion: userAgent,
        ).toHeaders();
    const name = 'X-App-Distribution';
    expect(headers('android', _chrome), isNot(contains(name)));
    expect(headers('web', '$_chrome Edg/142'), isNot(contains(name)));
    expect(
      headers('web', _chrome)[name],
      kIsWeb && kDebugMode && appDistribution == 'direct'
          ? 'flutter-run-chrome'
          : isNull,
    );
  });

  test('local Chrome runtime supplies the browser user agent', () async {
    final info = await getRuntimePlatformInfo();
    expect(isLocalChrome(Uri.base, info.osVersion), isTrue);
  }, testOn: 'chrome');

  test('runtime headers contain only ASCII-safe values', () {
    const snapshot = AppRuntimeSnapshot(
      appVersion: '1.0.0',
      buildNumber: '1',
      platform: 'macos',
      device: 'Остапенко’s MacBook Air · Mac14,15',
      osVersion: 'macOS 15.0',
    );

    final headers = snapshot.toHeaders();
    final device = headers['X-Device']!;

    expect(device, 's MacBook Air Mac14,15');
    expect(
      device.codeUnits.every((unit) => unit >= 0x20 && unit <= 0x7E),
      true,
    );
  });
}
