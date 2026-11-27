import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';

const _cacheKey = 'client_profile_cache_v1';

Map<String, dynamic> _profile(int id) => {'id': id, 'fullName': 'Client $id'};

class _Auth extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoggedIn: true, isLoading: false, clientId: 1);

  void switchAccount(int clientId) {
    state = AuthState(isLoggedIn: true, isLoading: false, clientId: clientId);
  }
}

class _Api extends ApiClient {
  final requests = <Completer<Map<String, dynamic>>>[];

  @override
  Future<bool> hasTokenAsync() async => true;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/profile');
    final response = Completer<Map<String, dynamic>>();
    requests.add(response);
    return Response<T>(
      data: {'data': await response.future} as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'switching accounts ignores old cache and late refresh results',
    () async {
      SharedPreferences.setMockInitialValues({
        _cacheKey: jsonEncode(_profile(1)),
      });
      final api = _Api();
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          apiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      expect((await container.read(clientProfileProvider.future))?.id, 1);
      expect(api.requests, hasLength(1));

      (container.read(authProvider.notifier) as _Auth).switchAccount(2);
      final nextProfile = container.read(clientProfileProvider.future);
      await Future<void>.delayed(Duration.zero);
      expect(api.requests, hasLength(2));
      expect(container.read(clientProfileProvider).isLoading, isTrue);
      api.requests[1].complete(_profile(2));
      expect((await nextProfile)?.id, 2);

      api.requests[0].complete(_profile(1));
      await Future<void>.delayed(Duration.zero);
      final preferences = await SharedPreferences.getInstance();
      expect(jsonDecode(preferences.getString(_cacheKey)!)['id'], 2);
      expect(container.read(clientProfileProvider).value?.id, 2);
    },
  );
}
