import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_config.dart';
import 'package:twoalogisticcabineuser/src/core/services/websocket_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';

String token(int age, {int uid = 17}) {
  final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
  return 'e30.${base64Url.encode(utf8.encode(jsonEncode({'type': 'client', 'role': 'client', 'uid': uid, 'agentId': 4, 'iat': now - age, 'exp': now + 30 * 86400 - age}))).replaceAll('=', '')}.signature';
}

class _Script {
  final paths = <String>[];
  final auth = <String?>[];
  final renewOrigins = <String>[];
  final started = Completer<void>();
  Completer<void>? gate;
  int status = 200;
  late String renewed;
  int renewCalls = 0;
  bool failPrimaryLogin = false;
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.script);
  final _Script script;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    script.paths.add(options.path);
    script.auth.add(options.headers['Authorization'] as String?);
    if (script.failPrimaryLogin &&
        options.path == '/login' &&
        options.baseUrl == ApiConfig.baseUrl) {
      throw DioException(
        type: DioExceptionType.connectionTimeout,
        requestOptions: options,
      );
    }
    if (options.path == '/auth/client/renew') {
      expect(options.followRedirects, false);
      expect(options.maxRedirects, 0);
      script.renewCalls++;
      script.renewOrigins.add(options.baseUrl);
      if (!script.started.isCompleted) script.started.complete();
      if (script.gate != null) await script.gate!.future;
      return ResponseBody.fromString(
        jsonEncode({'token': script.renewed, 'clientId': 17, 'agentId': 4}),
        script.status,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }
    return ResponseBody.fromString(
      '{}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _SocketSpy extends WebSocketService {
  _SocketSpy() : super(serverUrl: 'https://socket.example.test');

  final tokens = <String>[];
  final servers = <String?>[];
  final firstConnect = Completer<void>();
  int disconnects = 0;
  SocketConnectionStatus status = SocketConnectionStatus.disconnected;

  @override
  SocketConnectionStatus get currentStatus => status;

  @override
  Future<void> connect(String token, {String? serverUrl}) async {
    tokens.add(token);
    servers.add(serverUrl);
    status = SocketConnectionStatus.connected;
    if (!firstConnect.isCompleted) firstConnect.complete();
  }

  @override
  Future<void> disconnect() async {
    disconnects++;
    status = SocketConnectionStatus.disconnected;
  }
}

class _SignedIn extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoggedIn: true, isLoading: false, clientId: 17);
}

ProviderContainer _socketContainer(_Script script, _SocketSpy socket) {
  final container = ProviderContainer(
    overrides: [
      authProvider.overrideWith(_SignedIn.new),
      webSocketServiceProvider.overrideWithValue(socket),
      apiClientProvider.overrideWith(
        (ref) => ApiClient(
          adapterFactory: () => _Adapter(script),
          runtimeHeaders: () async => {},
          onSocketCredentialChanged: () {
            if (ref.mounted) {
              ref
                  .read(clientSocketCredentialRevisionProvider.notifier)
                  .advance();
            }
          },
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(socket.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ApiClient api;
  late _Script script;
  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    SharedPreferences.setMockInitialValues({});
    script = _Script()..renewed = token(0);
    api = ApiClient(
      adapterFactory: () => _Adapter(script),
      runtimeHeaders: () async => {},
    );
    await api.clearToken();
    await api.setToken(token(2 * 86400));
  });
  tearDown(() async {
    await api.clearToken();
    debugDefaultTargetPlatformOverride = null;
  });
  test(
    'Android delayed secure write is serialized before logout delete',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      const channel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      final started = Completer<void>(), release = Completer<void>();
      String? secure;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'write') {
              if (!started.isCompleted) {
                started.complete();
                await release.future;
              }
              secure = (call.arguments as Map)['value'] as String?;
            } else if (call.method == 'delete') {
              secure = null;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await api.setToken(token(0));
      await started.future;
      final clear = api.clearToken();
      release.complete();
      await clear;
      expect(secure, isNull);
      expect(
        (await SharedPreferences.getInstance()).getString('auth_token'),
        isNull,
      );
    },
  );
  test(
    'native write completing after timeout and logout is reconciled to logged-out state',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      const channel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      final started = Completer<void>(), release = Completer<void>();
      String? secure;
      var deletes = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            if (call.method == 'write') {
              if (!started.isCompleted) {
                started.complete();
                await release.future;
              }
              secure = (call.arguments as Map)['value'] as String?;
            } else if (call.method == 'delete') {
              deletes++;
              secure = null;
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await api.setToken(token(0));
      await started.future;
      await Future<void>.delayed(const Duration(milliseconds: 5100));
      await api.clearToken();
      expect(secure, isNull);
      expect(deletes, 1);
      release.complete();
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(secure, isNull);
      expect(deletes, 2);
      expect(await api.getToken(), isNull);
    },
  );
  test(
    'renewal durably replaces bearer while retaining media/export identity',
    () async {
      final before = await api.getMediaCacheIdentity();
      await Future.wait([api.get('/one'), api.get('/two')]);
      expect(script.renewCalls, 1);
      expect(await api.getToken(), script.renewed);
      expect(
        (await SharedPreferences.getInstance()).getString('auth_token'),
        script.renewed,
      );
      expect(await api.getMediaCacheIdentity(), before);
      expect(script.auth.last, 'Bearer ${script.renewed}');
      await api.setToken(token(0, uid: 18));
      expect(await api.getMediaCacheIdentity(), isNot(before));
    },
  );
  test(
    'socket and HTTP share renewal and publish its durable credential once',
    () async {
      final original = (await api.getToken())!;
      final prefs = await SharedPreferences.getInstance();
      final published = <String?>[];
      api = ApiClient(
        adapterFactory: () => _Adapter(script),
        runtimeHeaders: () async => {},
        onSocketCredentialChanged: () =>
            published.add(prefs.getString('auth_token')),
      );
      script.gate = Completer<void>();
      final http = api.get('/private');
      await script.started.future;
      final websocket = api.getWebSocketToken(rejectedToken: original);
      script.gate!.complete();

      await http;
      expect(await websocket, script.renewed);
      expect(
        await api.getWebSocketToken(rejectedToken: original),
        script.renewed,
      );
      expect(published, [script.renewed]);
      expect(script.renewCalls, 1);
      expect(
        await api.getWebSocketToken(rejectedToken: script.renewed),
        isNull,
      );
      expect(script.renewCalls, 1);
    },
  );

  test(
    'starting logout blocks socket recovery before HTTP cleanup clears the token',
    () async {
      final original = (await api.getToken())!;
      script.gate = Completer<void>();
      final recovery = api.getWebSocketToken(rejectedToken: original);
      await script.started.future;
      api.prepareForLogout();
      expect(await api.getToken(), original);
      expect(await api.getWebSocketToken(), isNull);
      script.gate!.complete();
      expect(await recovery, isNull);
      expect(await api.getToken(), original);
    },
  );

  test(
    'HTTP renewal updates a running socket and logout clears disconnected recovery',
    () async {
      final socket = _SocketSpy();
      final container = _socketContainer(script, socket);
      api = container.read(apiClientProvider);
      final fresh = script.renewed;
      final state = container.read(authProvider);
      final subscription = container.listen(
        webSocketAutoConnectProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await socket.firstConnect.future.timeout(const Duration(seconds: 3));
      await container.pump();
      expect(socket.tokens, [fresh]);
      expect(socket.currentStatus, SocketConnectionStatus.connected);

      await api.setToken(token(2 * 86400));
      // Ensure the renewed access token differs from the first one even when
      // both requests are completed by this test in the same second.
      script.renewed = token(1);
      await api.get('/private');
      await Future<void>.delayed(Duration.zero);
      expect(socket.tokens, [fresh, script.renewed]);
      expect(container.read(authProvider), same(state));

      socket.status = SocketConnectionStatus.disconnected;
      api.prepareForLogout();
      await Future<void>.delayed(Duration.zero);
      expect(socket.disconnects, 1);
      expect(socket.tokens, hasLength(2));
    },
  );
  test(
    'fallback during socket renewal discards the old origin and connects the new one',
    () async {
      final fallback = ApiConfig.fallbackBaseUrl!;
      final socket = _SocketSpy();
      final container = _socketContainer(script, socket);
      api = container.read(apiClientProvider);
      final rejected = await api.getToken();
      script.gate = Completer<void>();
      script.failPrimaryLogin = true;

      final subscription = container.listen(
        webSocketAutoConnectProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);
      await script.started.future;
      final oldRecovery = api.getWebSocketToken(rejectedToken: rejected);
      await api.post('/login');
      expect(api.activeBaseUrl, fallback);
      script.gate!.complete();

      expect(await oldRecovery, isNull);
      await socket.firstConnect.future.timeout(const Duration(seconds: 3));
      await container.pump();
      expect(script.renewOrigins, [ApiConfig.baseUrl, fallback]);
      expect(socket.tokens, [script.renewed]);
      expect(socket.servers, [fallback.replaceFirst(RegExp(r'/api/?$'), '')]);
      expect(socket.disconnects, 0);
    },
    skip: ApiConfig.fallbackBaseUrl == null
        ? 'Run with FALLBACK_API_BASE_URL to exercise a second ingress'
        : false,
  );
  test(
    'logout during renewal cannot restore persisted credential or issue old request',
    () async {
      script.gate = Completer<void>();
      final request = api.get('/private');
      final rejected = expectLater(request, throwsA(isA<DioException>()));
      await script.started.future;
      api.prepareForLogout();
      await api.clearToken();
      script.gate!.complete();
      await rejected;
      expect(await api.getToken(), isNull);
      expect(
        (await SharedPreferences.getInstance()).getString('auth_token'),
        isNull,
      );
      expect(script.paths, isNot(contains('/private')));
    },
  );
  test(
    'account switch during renewal preserves new identity and rejects old pending work',
    () async {
      script.gate = Completer<void>();
      final rejected = expectLater(
        api.get('/private'),
        throwsA(isA<DioException>()),
      );
      await script.started.future;
      final other = token(0, uid: 18);
      await api.setToken(other);
      script.gate!.complete();
      await rejected;
      expect(await api.getToken(), other);
      expect(
        (await SharedPreferences.getInstance()).getString('auth_token'),
        other,
      );
    },
  );
  test(
    'public authentication POSTs remain independent of stale blocked-owner renewal',
    () async {
      script.status = 401; // Any accidental renewal must fail this test.
      var unauthorized = 0;
      api.setOnUnauthorizedCallback(() => unauthorized++);
      final previous = await api.getToken();
      for (final path in const [
        '/login',
        '/login/verification/request',
        '/login/verification/verify',
        '/register',
        '/register/phone-verification/request',
        '/register/phone-verification/verify',
        '/password-reset/request',
        '/password-reset/verify',
        '/password-reset/complete',
        '/client/passkeys/authenticate/options',
        '/client/passkeys/authenticate/verify',
      ]) {
        final response = await api.post(path, data: {'fixture': 'unchanged'});
        expect(response.statusCode, 200);
        expect(script.auth.last, 'Bearer $previous');
        expect(script.paths.last, path);
      }
      expect(script.renewCalls, 0);
      expect(unauthorized, 0);
      expect(await api.getToken(), previous);
    },
  );
  test(
    'protected auth/me and passkey registration still renew normal client session',
    () async {
      await api.get('/auth/me');
      expect(script.renewCalls, 1);
      await api.setToken(token(2 * 86400));
      await api.post('/client/passkeys/register/options', data: {});
      expect(script.renewCalls, 2);
      expect(script.auth.last, 'Bearer ${script.renewed}');
    },
  );
  test(
    'renewal redirect never follows bearer and retains valid current session',
    () async {
      script.status = 302;
      final previous = await api.getToken();
      var unauthorized = 0;
      api.setOnUnauthorizedCallback(() => unauthorized++);
      await api.get('/private');
      expect(script.renewCalls, 1);
      expect(await api.getToken(), previous);
      expect(script.paths, contains('/private'));
      expect(script.auth.last, 'Bearer $previous');
      expect(unauthorized, 0);
    },
  );
}
