import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../app_distribution.dart';
import '../platform_helper.dart';
import 'app_runtime_info_platform.dart';

// Build metadata only. The server separately authorizes the signed-in client.
@visibleForTesting
bool isLocalChrome(Uri origin, String userAgent) {
  if (origin.scheme != 'http' && origin.scheme != 'https') return false;
  if (origin.host != 'localhost' && origin.host != '127.0.0.1') return false;
  return userAgent.contains('Chrome/') &&
      !RegExp(
        r'\b(Edg|Edge|EdgA|EdgiOS|OPR|Opera|SamsungBrowser|YaBrowser)/',
      ).hasMatch(userAgent);
}

class AppRuntimeSnapshot {
  const AppRuntimeSnapshot({
    required this.appVersion,
    required this.buildNumber,
    required this.platform,
    required this.device,
    required this.osVersion,
  });

  final String appVersion;
  final String buildNumber;
  final String platform;
  final String device;
  final String osVersion;

  bool get isLocalChromeRun =>
      kDebugMode &&
      kIsWeb &&
      appDistribution == 'direct' &&
      platform == 'web' &&
      isLocalChrome(Uri.base, osVersion);

  Map<String, String> toHeaders() {
    return {
      'X-App-Version': _safeHttpHeaderValue(appVersion),
      'X-Build-Number': _safeHttpHeaderValue(buildNumber),
      'X-Platform': _safeHttpHeaderValue(platform),
      if (isLocalChromeRun) 'X-App-Distribution': 'flutter-run-chrome',
      'X-Device': _safeHttpHeaderValue(device),
      'X-OS-Version': _safeHttpHeaderValue(osVersion),
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'appVersion': appVersion,
      'buildNumber': buildNumber,
      'platform': platform,
      'device': device,
      'osVersion': osVersion,
    };
  }
}

class AppRuntimeInfo {
  AppRuntimeInfo._();

  static final AppRuntimeInfo instance = AppRuntimeInfo._();

  Future<PackageInfo>? _packageInfoFuture;
  Future<RuntimePlatformInfo>? _platformInfoFuture;

  Future<AppRuntimeSnapshot> snapshot() async {
    final info = await (_packageInfoFuture ??= PackageInfo.fromPlatform());
    final platformInfo = await (_platformInfoFuture ??=
        getRuntimePlatformInfo());

    return AppRuntimeSnapshot(
      appVersion: info.version,
      buildNumber: info.buildNumber,
      platform: getPlatformNameImpl(),
      device: platformInfo.device.trim(),
      osVersion: platformInfo.osVersion.trim(),
    );
  }

  Future<Map<String, String>> headers() async => (await snapshot()).toHeaders();
}

String _safeHttpHeaderValue(String value) {
  final ascii = value
      .replaceAll(RegExp(r'[^\x20-\x7E]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  final safe = ascii.isEmpty ? 'unknown' : ascii;
  if (safe.length <= 160) return safe;
  return safe.substring(0, 160).trimRight();
}
