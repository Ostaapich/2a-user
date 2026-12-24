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
  final patchResult = Completer<Map<String, dynamic>>();

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/profile');
    return Response<T>(
      data: {'data': await patchResult.future} as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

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

  group('session and profile snapshots', () {
    const earlier = '2026-01-01T08:00:00.000+08:00';
    const later = '2026-01-01T00:00:00.001Z';
    const current = {'id': 5, 'name': 'Old'};
    const directory = [
      {'id': 8, 'name': 'New'},
    ];
    final session = {
      ..._profile(1),
      'agent': {'id': 4, 'colorPrimary': '#364850'},
      'email': 'client@example.test',
    };
    final profile = {
      ...session,
      'terminal': 'lyublino',
      'terminalMarketId': 5,
      'terminalMarket': current,
      'terminalMarkets': directory,
      'updatedAt': earlier,
    };
    late SharedPreferences prefs;
    Map<String, dynamic> cached() => jsonDecode(prefs.getString(_cacheKey)!);

    setUp(() async {
      SharedPreferences.setMockInitialValues({_cacheKey: jsonEncode(profile)});
      prefs = await SharedPreferences.getInstance();
    });

    for (final id in [8, null]) {
      test(
        'new session selects market $id without reviving old fields',
        () async {
          await cacheClientProfileData({
            ...session,
            'terminal': null,
            'terminalMarketId': id,
            'updatedAt': later,
          });
          final saved = cached();
          expect(saved['terminalMarketId'], id);
          expect(saved['terminal'], isNull);
          expect(saved['terminalMarket'], isNull);
          expect(saved['terminalMarkets'], directory);
          expect(saved['updatedAt'], later);
          expect(ClientProfile.fromJson(saved).terminalMarket?.id, id);
        },
      );
    }

    test('late auth cannot roll back a newer profile', () async {
      final fresh = {...profile, 'updatedAt': later};
      await prefs.setString(_cacheKey, jsonEncode(fresh));
      await cacheClientProfileData({
        ...session,
        'email': 'old@example.test',
        'terminalMarketId': null,
        'updatedAt': earlier,
      });
      expect(cached(), fresh);
    });

    for (final source in ['auth', 'GET']) {
      test('late PATCH cannot roll back a newer $source', () async {
        final api = _Api();
        final repository = ProfileRepository(api, (id) => id == 1);
        final pending = repository.updateProfile(email: 'old@example.test');
        final fresh = {...profile, 'updatedAt': later};
        if (source == 'auth') {
          await cacheClientProfileData({...session, 'updatedAt': later});
        } else {
          await prefs.remove(_cacheKey);
          final container = ProviderContainer(
            overrides: [
              authProvider.overrideWith(_Auth.new),
              apiClientProvider.overrideWithValue(api),
            ],
          );
          addTearDown(container.dispose);
          final result = container.read(clientProfileProvider.future);
          await Future<void>.delayed(Duration.zero);
          api.requests.single.complete(fresh);
          expect((await result)?.updatedAt, DateTime.parse(later));
        }
        expect(cached(), fresh);
        api.patchResult.complete({
          'id': 1,
          if (source == 'GET') 'agent': {'id': 4},
          'email': 'old@example.test',
          'terminalMarketId': null,
          'updatedAt': earlier,
        });
        await pending;
        expect(cached(), fresh);
      });
    }

    test('partial PATCH with only a market ID drops the old label', () async {
      final api = _Api();
      final repository = ProfileRepository(api, (id) => id == 1);
      api.patchResult.complete({
        'id': 1,
        'terminalMarketId': 8,
        'updatedAt': later,
      });
      await repository.updateProfile(terminalMarketId: 8);
      final saved = cached();
      expect(saved['terminalMarketId'], 8);
      expect(saved['terminalMarket'], isNull);
      expect(saved['terminal'], isNull);
      expect(saved['terminalMarkets'], directory);
      expect(saved['updatedAt'], later);
      expect(ClientProfile.fromJson(saved).terminalMarket?.name, 'New');
    });

    test(
      'legacy session keeps version only for the same editable snapshot',
      () async {
        await cacheClientProfileData(session);
        expect(cached()['updatedAt'], earlier);
        expect(cached()['terminalMarket'], current);
        await cacheClientProfileData({...session, 'phone': 'new'});
        expect(cached()['updatedAt'], isNull);
        expect(cached()['phone'], 'new');
      },
    );

    test(
      'late GET fills the directory without replacing a fresher login',
      () async {
        await prefs.remove(_cacheKey);
        final api = _Api();
        final container = ProviderContainer(
          overrides: [
            authProvider.overrideWith(_Auth.new),
            apiClientProvider.overrideWithValue(api),
          ],
        );
        addTearDown(container.dispose);
        final result = container.read(clientProfileProvider.future);
        await Future<void>.delayed(Duration.zero);
        await cacheClientProfileData({
          ...session,
          'email': 'fresh@example.test',
          'terminal': null,
          'terminalMarketId': 8,
          'updatedAt': later,
        });
        api.requests.single.complete(profile);
        final displayed = (await result)!;
        expect(displayed.email, 'fresh@example.test');
        expect(displayed.terminalMarket?.name, 'New');
        expect(displayed.terminal, isNull);
        expect(displayed.updatedAt, DateTime.parse(later));
        expect(cached()['updatedAt'], later);
        expect(cached()['terminalMarket'], isNull);
        expect(cached()['terminalMarkets'], directory);
      },
    );
  });

  for (final field in ['fullName', 'email', 'phone', 'codes', 'updatedAt']) {
    test('background GET publishes a changed $field without looping', () async {
      final cached = {
        ..._profile(1),
        'email': 'old@example.test',
        'phone': 'old',
        'codes': [
          {'id': 1, 'code': 'OLD'},
        ],
        'updatedAt': '2026-01-01T00:00:00.000Z',
      };
      final fresh = {
        ...cached,
        field: switch (field) {
          'codes' => [
            {'id': 1, 'code': 'NEW'},
          ],
          'updatedAt' => '2026-01-01T00:00:00.001Z',
          _ => 'new',
        },
      };
      Object? readField(ClientProfile profile) => switch (field) {
        'email' => profile.email,
        'phone' => profile.phone,
        'codes' => profile.codes.single.code,
        'updatedAt' => profile.updatedAt,
        _ => profile.fullName,
      };
      SharedPreferences.setMockInitialValues({_cacheKey: jsonEncode(cached)});
      final api = _Api();
      final container = ProviderContainer(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          apiClientProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      container.listen(clientProfileProvider, (_, _) {});
      final before = await container.read(clientProfileProvider.future);
      expect(readField(before!), readField(ClientProfile.fromJson(cached)));
      api.requests.single.complete(fresh);
      await Future<void>.delayed(Duration.zero);
      await container.pump();
      final result = container.read(clientProfileProvider.future);
      await Future<void>.delayed(Duration.zero);
      if (api.requests.length == 2) api.requests.last.complete(fresh);
      final after = await result.timeout(const Duration(seconds: 1));
      await container.pump();
      expect(readField(after!), readField(ClientProfile.fromJson(fresh)));
      expect(api.requests.length, lessThanOrEqualTo(2));
    });
  }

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

  test(
    'profile parses markets by ID, keeps order and ignores malformed rows',
    () {
      final profile = ClientProfile.fromJson({
        ..._profile(1),
        'terminal': 'lyublino',
        'terminalMarketId': 14,
        'terminalMarkets': [
          {'id': 14, 'name': ' Terminal A ', 'nameZh': ' 北门 '},
          {'id': 0, 'name': 'not an id'},
          {'id': 13, 'name': '   '},
          {'id': 14, 'name': 'duplicate'},
          {'id': 6, 'name': 'Terminal B', 'nameZh': ' '},
        ],
      });
      expect(profile.terminalMarkets, [
        (id: 14, name: 'Terminal A', nameZh: '北门'),
        (id: 6, name: 'Terminal B', nameZh: null),
      ]);
      expect(profile.terminalMarket, profile.terminalMarkets!.first);
      expect(profile.terminal, ClientTerminal.lyublino);
      expect(ClientProfile.fromJson(_profile(1)).terminalMarkets, isNull);
      expect(
        ClientProfile.fromJson({
          ..._profile(1),
          'terminalMarkets': null,
        }).terminalMarkets,
        isEmpty,
      );
    },
  );

  test(
    'a late auth snapshot keeps the directory only for the same client and agent',
    () async {
      Map<String, dynamic> auth(int client, int agent) => {
        ..._profile(client),
        'agent': {'id': agent, 'colorPrimary': '#364850'},
      };
      final profile = {
        ...auth(1, 4),
        'terminalMarketId': 5,
        'terminalMarket': {'id': 5, 'name': 'Saved'},
        'terminalMarkets': [],
      };
      SharedPreferences.setMockInitialValues({_cacheKey: jsonEncode(profile)});
      final prefs = await SharedPreferences.getInstance();
      ClientProfile cached() =>
          ClientProfile.fromJson(jsonDecode(prefs.getString(_cacheKey)!));
      await cacheClientProfileData({...auth(1, 4), 'fullName': 'Updated'});
      expect(cached().fullName, 'Updated');
      expect(cached().terminalMarket?.name, 'Saved');
      expect(cached().terminalMarkets, isEmpty);
      await cacheClientProfileData(auth(1, 8));
      expect(cached().terminalMarkets, isNull);
      await prefs.setString(_cacheKey, jsonEncode(profile));
      await cacheClientProfileData(auth(2, 4));
      expect(cached().terminalMarketId, isNull);
      expect(cached().terminalMarkets, isNull);
    },
  );
}
