import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_warehouse.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    userDomain: 'tenant.invalid',
    clientId: 7,
    clientData: {
      'agentId': 10,
      'codes': [
        {'id': 21, 'code': 'A'},
        {'id': 22, 'code': 'B'},
      ],
    },
  );

  void switchTo({int? clientId, int? agentId, String? domain}) {
    state = state.copyWith(
      clientId: clientId,
      userDomain: domain,
      clientData: {
        ...?state.clientData,
        if (agentId != null) 'agentId': agentId,
      },
    );
  }

  void signOut() => state = const AuthState(isLoading: false);
}

class _Codes extends ClientCodesController {
  @override
  ClientCodesState build() =>
      const ClientCodesState(codes: ['A', 'B'], activeCode: 'A');
  void select(String code) =>
      state = AsyncData(build().copyWith(activeCode: code));
}

class _Api extends Fake implements ApiClient {
  final calls = <Map<String, dynamic>>[];
  final requests = <Completer<Object>>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expectSync(path, '/tracks');
    calls.add(queryParameters!);
    final request = Completer<Object>();
    requests.add(request);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: await request.future as T,
    );
  }
}

Map<String, dynamic> _row(int id, {bool secondCode = false}) => {
  'id': id,
  'trackNumber': 'TRACK-$id',
  'status': 'pending',
  'clientCode': secondCode ? {'id': 22, 'code': 'B'} : {'id': 21, 'code': 'A'},
};

ProviderContainer _scope(_Api api) {
  final scope = ProviderContainer(
    overrides: [
      authProvider.overrideWith(_Auth.new),
      clientCodesControllerProvider.overrideWith(_Codes.new),
      apiClientProvider.overrideWithValue(api),
    ],
  );
  addTearDown(scope.dispose);
  return scope;
}

void main() {
  test(
    'Loads all active rows, with assemblies, photo requests and status history',
    () async {
      final api = _Api();
      final scope = _scope(api);
      scope.listen(warehouseTracksProvider, (_, _) {});
      final done = scope.read(warehouseTracksProvider.future);
      expect(api.calls.single, {
        'clientCode': 'A',
        'statuses': 'pending,in_warehouse,in_assembly,return_requested',
        'sortBy': 'createdAt',
        'skip': 0,
        'take': 200,
      });
      api.requests.first.complete({
        'data': [
          // The GET also grants access through ownership of the current code.
          {..._row(1), 'clientId': 8, 'clientCodeId': 21, 'agentId': 10},
          {
            ..._row(2),
            'status': 'in_assembly',
            'assemblyId': 77,
            'assembly': {'id': 77, 'status': 'ready_to_ship'},
          },
        ],
        'skip': 0,
        'total': 3,
        'hasMore': true,
      });
      await scope.pump();
      expect(api.calls.last['skip'], 2);
      expect(scope.read(warehouseTracksProvider).isLoading, isTrue);
      api.requests.last.complete({
        'data': [
          {
            ..._row(3),
            'status': 'in_warehouse',
            'productInfo': [
              {'name': 'Kettle', 'quantity': 1},
            ],
            'statusHistory': [
              {'status': 'in_warehouse', 'createdAt': '2026-12-14T04:58:00Z'},
            ],
            'photoRequests': [
              {'id': 5, 'status': 'in_progress'},
            ],
          },
        ],
        'skip': 2,
        'total': 3,
        'hasMore': false,
      });
      final inventory = (await done)!;
      expect(inventory.scope, scope.read(warehouseScopeProvider));
      expect(inventory.clientCodeId, 21);
      expect(inventory.tracks.map((t) => t.id), [1, 2, 3]);
      expect(inventory.tracks.first.isPending, isTrue);
      expect(inventory.tracks[1].assembly?.status, 'ready_to_ship');
      final last = inventory.tracks.last;
      expect(last.productInfo?.name, 'Kettle');
      expect(last.photoRequests.single.isActive, isTrue);
      expect(
        last.statusHistory.single.createdAt,
        DateTime.utc(2026, 12, 14, 4, 58),
      );
      expect(api.requests, hasLength(2));
    },
  );

  test(
    'Save scope is opaque and differs across tenant, agent, account and code',
    () async {
      final api = _Api();
      final scope = _scope(api);
      final auth = scope.read(authProvider.notifier) as _Auth;
      final codes =
          scope.read(clientCodesControllerProvider.notifier) as _Codes;
      String? key() => scope.read(warehouseScopeProvider);
      final initial = key();
      expect(initial, matches(RegExp(r'^[a-f0-9]{64}$')));
      codes.select('B');
      final byCode = key();
      codes.select('A');
      expect(key(), initial);
      auth.switchTo(clientId: 8);
      final byAccount = key();
      auth.switchTo(agentId: 20);
      final byAgent = key();
      auth.switchTo(domain: 'second.invalid');
      expect({initial, byCode, byAccount, byAgent, key()}, hasLength(5));
      codes.select('UNKNOWN');
      expect(key(), isNull);
      expect(await scope.read(warehouseTracksProvider.future), isNull);
      auth.signOut();
      expect(key(), isNull);
      expect(await scope.read(warehouseTracksProvider.future), isNull);
      expect(api.calls, isEmpty);
    },
  );

  test(
    'Superseded account requests never continue pagination or publish stale rows',
    () async {
      final api = _Api();
      final scope = _scope(api);
      scope.listen(warehouseTracksProvider, (_, _) {});
      final codes =
          scope.read(clientCodesControllerProvider.notifier) as _Codes;
      codes.select('B');
      await scope.pump();
      expect(api.calls.map((q) => q['clientCode']), ['A', 'B']);
      api.requests.last.complete({
        'data': [_row(2, secondCode: true)],
        'total': 1,
      });
      expect(
        (await scope.read(warehouseTracksProvider.future))!.clientCodeId,
        22,
      );
      api.requests.first.complete({
        'data': [_row(1)],
        'total': 3,
        'hasMore': true,
      });
      await scope.pump();
      expect(api.calls, hasLength(2));
      expect(
        scope.read(warehouseTracksProvider).requireValue!.tracks.single.id,
        2,
      );
      (scope.read(authProvider.notifier) as _Auth).signOut();
      expect(await scope.read(warehouseTracksProvider.future), isNull);
    },
  );

  test(
    'Dismissing the warehouse stops a delayed request from fetching more pages',
    () async {
      final api = _Api();
      final scope = _scope(api);
      final subscription = scope.listen(warehouseTracksProvider, (_, _) {});
      subscription.close();
      await scope.pump();
      api.requests.single.complete({
        'data': [_row(1)],
        'total': 2,
      });
      await scope.pump();
      expect(api.calls, hasLength(1));
      final reopened = scope.read(warehouseTracksProvider.future);
      expect(api.calls.map((q) => q['skip']), [0, 0]);
      api.requests.last.complete({'data': [], 'total': 0});
      expect((await reopened)!.tracks, isEmpty);
    },
  );

  test(
    'Failed second page discards all partial data and retry starts from zero',
    () async {
      final api = _Api();
      final scope = _scope(api);
      scope.listen(warehouseTracksProvider, (_, _) {});
      final first = scope.read(warehouseTracksProvider.future);
      api.requests.single.complete({
        'data': [_row(1)],
        'total': 2,
      });
      await scope.pump();
      api.requests.last.completeError(
        DioException(
          requestOptions: RequestOptions(path: '/tracks'),
          type: DioExceptionType.connectionError,
        ),
      );
      await expectLater(first, throwsA(isA<DioException>()));
      expect(scope.read(warehouseTracksProvider).hasValue, isFalse);
      final retry = scope.refresh(warehouseTracksProvider.future);
      expect(api.calls.map((q) => q['skip']), [0, 1, 0]);
      api.requests.last.complete({
        'data': [_row(2)],
        'total': 1,
      });
      expect((await retry)!.tracks.single.id, 2);
    },
  );

  test('A genuine empty warehouse remains a valid snapshot', () async {
    final api = _Api();
    final scope = _scope(api);
    final done = scope.read(warehouseTracksProvider.future);
    api.requests.single.complete({'data': [], 'total': 0, 'hasMore': false});
    expect((await done)!.tracks, isEmpty);
  });

  for (final (description, body) in [
    (
      'missing assembly data',
      {
        'data': [
          {..._row(1), 'assemblyId': 99},
        ],
        'total': 1,
      },
    ),
    (
      'missing status',
      {
        'data': [
          {..._row(1), 'status': null},
        ],
        'total': 1,
      },
    ),
    (
      'other code',
      {
        'data': [_row(1, secondCode: true)],
        'total': 1,
      },
    ),
    (
      'other agent',
      {
        'data': [
          {..._row(1), 'agentId': 11},
        ],
        'total': 1,
      },
    ),
    (
      'inconsistent code reference',
      {
        'data': [
          {..._row(1), 'clientCodeId': 22},
        ],
        'total': 1,
      },
    ),
    (
      'missing total',
      {
        'data': [_row(1)],
      },
    ),
    (
      'invalid record',
      {
        'data': [null],
        'total': 1,
      },
    ),
    (
      'repeated track',
      {
        'data': [_row(1), _row(1)],
        'total': 2,
      },
    ),
    (
      'premature end',
      {
        'data': [_row(1)],
        'total': 2,
        'hasMore': false,
      },
    ),
    ('empty intermediate page', {'data': [], 'total': 1, 'hasMore': true}),
    (
      'skipped row',
      {
        'data': [_row(1)],
        'total': 3,
        'nextSkip': 2,
      },
    ),
  ]) {
    test('No partial inventory for $description', () async {
      final api = _Api();
      final scope = _scope(api);
      final done = scope.read(warehouseTracksProvider.future);
      api.requests.single.complete(body);
      await expectLater(done, throwsFormatException);
      expect(api.calls, hasLength(1));
    });
  }
}
