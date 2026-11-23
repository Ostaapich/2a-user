import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/screen_translation/presentation/android_screen_translation.dart';
import 'package:twoalogisticcabineuser/src/features/screen_translation/presentation/screen_translation_section.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 12,
    userDomain: 'test',
  );

  void signOutForTest() => state = const AuthState(isLoading: false);
}

class _Api implements ApiClient {
  @override
  String activeBaseUrl = 'https://translate.example.test/api/';

  Future<String?> Function() token = () async => 'test-token';
  int reads = 0;

  @override
  Future<String?> getToken() {
    reads++;
    return token();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const channel = MethodChannel('com.twoalogistic.user/screen_translation');
  final calls = <MethodCall>[];
  Completer<bool>? pendingLaunch;

  setUp(() {
    calls.clear();
    pendingLaunch = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (call.method == 'present') {
            return pendingLaunch == null ? true : pendingLaunch!.future;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Future<void> pump(
    WidgetTester tester,
    ProviderContainer container, {
    bool visible = true,
    bool enabled = true,
  }) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: visible
                ? ScreenTranslationSection(
                    enabled: false,
                    androidEnabled: enabled,
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ProviderContainer session(WidgetTester tester, _Api api, {int sdk = 26}) {
    final container = ProviderContainer(
      overrides: [
        authProvider.overrideWith(_Auth.new),
        apiClientProvider.overrideWithValue(api),
        screenTranslationAndroidSdkProvider.overrideWith((ref) async => sdk),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  final platform = TargetPlatformVariant.only(TargetPlatform.android);

  testWidgets(
    'Android 7 does not expose screen translation',
    (tester) async {
      final api = _Api();
      await pump(tester, session(tester, api, sdk: 25));
      expect(find.byType(OutlinedButton), findsNothing);
      expect(api.reads, 0);
      expect(calls, isEmpty);
    },
    variant: platform,
    skip: kIsWeb,
  );

  testWidgets(
    'Android flag can disable the action',
    (tester) async {
      final api = _Api();
      await pump(tester, session(tester, api), enabled: false);
      expect(find.byType(OutlinedButton), findsNothing);
      expect(calls, isEmpty);
    },
    variant: platform,
    skip: kIsWeb,
  );

  testWidgets(
    'Android 8 starts with the account API and stays active after closing the menu',
    (tester) async {
      final api = _Api();
      final container = session(tester, api);
      await pump(tester, container);
      expect(api.reads, 0);
      await tester.tap(find.byType(OutlinedButton));
      await tester.pumpAndSettle();

      expect(calls.single.method, 'present');
      final arguments = calls.single.arguments as Map;
      expect(
        arguments['endpoint'],
        'https://translate.example.test/api/screen-translate/v1',
      );
      expect(arguments['accessToken'], 'test-token');

      await pump(tester, container, visible: false);
      expect(calls, hasLength(1));

      (container.read(authProvider.notifier) as _Auth).signOutForTest();
      await tester.pumpAndSettle();
      expect(calls.map((call) => call.method), ['present', 'stop']);
    },
    variant: platform,
    skip: kIsWeb,
  );

  testWidgets(
    'logout cancels a pending native launch',
    (tester) async {
      final container = session(tester, _Api());
      pendingLaunch = Completer<bool>();
      await pump(tester, container);
      await tester.tap(find.byType(OutlinedButton));
      await tester.pump();

      (container.read(authProvider.notifier) as _Auth).signOutForTest();
      await tester.pump();
      expect(calls.map((call) => call.method), ['present', 'stop']);

      pendingLaunch!.complete(false);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    },
    variant: platform,
    skip: kIsWeb,
  );

  testWidgets(
    'an account change during token lookup never starts a stale session',
    (tester) async {
      final token = Completer<String?>();
      final container = session(tester, _Api()..token = () => token.future);
      await pump(tester, container);
      await tester.tap(find.byType(OutlinedButton));
      await tester.pump();

      (container.read(authProvider.notifier) as _Auth).signOutForTest();
      token.complete('stale-token');
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
    },
    variant: platform,
    skip: kIsWeb,
  );
}
