import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/assemblies_provider.dart';

class _Api extends Mock implements ApiClient {}

void main() {
  test(
    'lost response retry preserves key, parses both insured assemblies',
    () async {
      final api = _Api();
      final bodies = <Map<String, dynamic>>[];
      when(
        () => api.postOnce('/assemblies', data: any(named: 'data')),
      ).thenAnswer((call) async {
        bodies.add(
          Map<String, dynamic>.from(call.namedArguments[#data] as Map),
        );
        if (bodies.length == 1) {
          throw DioException(
            requestOptions: RequestOptions(path: '/assemblies'),
            type: DioExceptionType.receiveTimeout,
          );
        }
        return Response<Map<String, dynamic>>(
          requestOptions: RequestOptions(path: '/assemblies'),
          statusCode: 201,
          data: {
            'assemblies': [
              {
                'id': 10,
                'number': 'A-10',
                'hasInsurance': true,
                'insuranceAmount': 1000,
                'arrivalMarketId': 401,
              },
              {
                'id': 11,
                'number': 'B-11',
                'hasInsurance': true,
                'insuranceAmount': 1000,
                'arrivalMarketId': 401,
              },
            ],
          },
        );
      });
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final service = container.read(assembliesApiServiceProvider);
      when(
        () => api.postOnce('/assemblies/resolve', data: any(named: 'data')),
      ).thenAnswer((call) async {
        expect(call.namedArguments[#data], bodies.single);
        return Response(
          requestOptions: RequestOptions(path: '/assemblies/resolve'),
          statusCode: 200,
          data: {'found': false},
        );
      });
      Future<AssemblyCreateResult> create({
        bool reverse = false,
        AssemblyResolution? verification,
      }) => service.createAssembly(
        clientId: 3,
        draftScope: 'batch',
        verification: verification,
        trackIds: reverse ? [2, 1] : [1, 2],
        hasInsurance: true,
        insuranceAmount: 1000,
        arrivalMarketId: 401,
      );
      final unconfirmed = await create();
      expect(unconfirmed.isSuccess, isFalse);
      expect(unconfirmed.outcomeUnknown, isTrue);
      final verification = await service.resolveAssembly('batch');
      expect(verification.missing, isTrue);
      final result = await create(reverse: true, verification: verification);
      expect(result.isSuccess, isTrue);
      expect(result.assembly!.id, 10);
      expect(result.assemblies.map((a) => a.id), [10, 11]);
      expect(result.assemblies.map((a) => a.insuranceAmount), [1000, 1000]);
      expect(result.assemblies.map((a) => a.arrivalMarketId), [401, 401]);
      expect(bodies.map((b) => b['arrivalMarketId']), [401, 401]);
      expect(bodies[0]['assemblyRequestId'], bodies[1]['assemblyRequestId']);
      expect(bodies[0]['assemblyBatchProtocol'], 1);
      expect(bodies[0]['insuranceAmount'], 1000);
      await create();
      expect(
        bodies[2]['assemblyRequestId'],
        isNot(bodies[1]['assemblyRequestId']),
      );
    },
  );

  test('an HTTP timeout or gateway error leaves the write unconfirmed', () {
    for (final code in [408, 500, 502, 503, 504]) {
      final result = AssemblyCreateResult.fromErrorResponse(
        Response(
          requestOptions: RequestOptions(path: '/assemblies'),
          statusCode: code,
          data: {'message': 'internal diagnostics'},
        ),
      );
      expect(result.outcomeUnknown, isTrue);
      expect(result.message, isNull);
    }
    final rejection = AssemblyCreateResult.fromErrorResponse(
      Response(
        requestOptions: RequestOptions(path: '/assemblies'),
        statusCode: 409,
        data: {'code': 'ARRIVAL_MARKET_REQUIRED'},
      ),
    );
    expect(rejection.outcomeUnknown, isFalse);
    expect(rejection.errorCode, 'ARRIVAL_MARKET_REQUIRED');
  });

  test('only an explicit negative for this attempt permits a retry', () async {
    final api = _Api();
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    final service = container.read(assembliesApiServiceProvider);
    final sent = <Map<String, dynamic>>[];
    final checks = <Map<String, dynamic>>[];
    var status = 200;
    Object? reply;
    when(
      () => api.postOnce('/assemblies', data: any(named: 'data')),
    ).thenAnswer((call) async {
      sent.add(call.namedArguments[#data] as Map<String, dynamic>);
      throw DioException(
        requestOptions: RequestOptions(path: '/assemblies'),
        type: DioExceptionType.receiveTimeout,
      );
    });
    when(
      () => api.postOnce('/assemblies/resolve', data: any(named: 'data')),
    ).thenAnswer((call) async {
      checks.add(call.namedArguments[#data] as Map<String, dynamic>);
      return Response(
        requestOptions: RequestOptions(path: '/assemblies/resolve'),
        statusCode: status,
        data: reply,
      );
    });
    final tracks = [1, 2];
    final packing = [7, 8];
    Future<AssemblyCreateResult> submit([AssemblyResolution? result]) =>
        service.createAssembly(
          clientId: 3,
          clientCodeId: 6,
          tariffId: 8,
          arrivalMarketId: 401,
          trackIds: tracks,
          packagingTypeIds: packing,
          draftScope: 'first',
          verification: result,
          cancelPendingQuestions: true,
          goodsDescription: '  blue jeans ',
          supportsPackagingRemovalTargets: true,
          hasInsurance: true,
          insuranceAmount: 200,
        );

    await submit();
    expect(service.hasPendingAssembly('first'), isTrue);
    expect(service.hasPendingAssembly('other'), isFalse);
    await service.resolveAssembly('other');
    expect(checks, isEmpty);
    tracks.add(19);
    packing.clear();
    const valid = {'id': '991', 'number': 'SB-991'};
    for (final bad in <Object?>[
      null,
      'bad',
      [],
      {},
      {'found': 0},
      {'found': 'false'},
      {'found': false, 'assembly': valid},
      {'found': true},
      {
        'found': true,
        'assembly': {'id': '0', 'number': 'unknown'},
      },
      {
        'found': true,
        'assembly': {'id': '12', 'number': '   '},
      },
    ]) {
      reply = bad;
      final result = await service.resolveAssembly('first');
      expect(result.missing, isFalse, reason: 'malformed $bad');
      expect(result.number, isNull);
      expect(service.hasPendingAssembly('first'), isTrue);
      await submit(result);
      expect(sent, hasLength(1));
    }
    reply = {'found': false};
    for (final code in [201, 204, 400, 401, 403, 404, 408, 409, 502, 503]) {
      status = code;
      final result = await service.resolveAssembly('first');
      expect(result.statusCode, code);
      expect(result.missing, isFalse);
      expect(result.number, isNull);
      await submit(result);
      expect(sent, hasLength(1));
    }
    expect(checks, everyElement(sent.single));
    expect(checks.first['trackIds'], [1, 2]);
    expect(checks.first['packagingTypeIds'], [7, 8]);
    expect(checks.first['goodsDescription'], 'blue jeans');
    expect(checks.first['cancelPendingQuestions'], isTrue);
    expect(checks.first.containsKey('packagingRemovalTarget'), isTrue);
    expect(checks.first['assemblyBatchProtocol'], 1);
    expect(checks.first['assemblyRequestId'], isA<String>());

    status = 200;
    final missing = await service.resolveAssembly('first');
    expect(missing.missing, isTrue);
    await submit(missing);
    expect(sent, hasLength(2));
    expect(
      sent.last['assemblyRequestId'],
      isNot(sent.first['assemblyRequestId']),
    );
    await submit(missing);
    expect(sent, hasLength(2), reason: 'stale check after a second timeout');
    reply = {'found': true, 'assembly': valid};
    final resolved = await service.resolveAssembly('first');
    expect(checks.sublist(checks.length - 2), [sent.last, sent.first]);
    expect(resolved.number, 'SB-991');
    expect(resolved.missing, isFalse);
    expect(service.hasPendingAssembly('first'), isFalse);
    await submit();
    expect(sent, hasLength(3));
    expect(sent.last['assemblyRequestId'], isNot(sent[1]['assemblyRequestId']));
    verifyNever(
      () => api.get(
        '/assemblies',
        queryParameters: any(named: 'queryParameters'),
      ),
    );
  });

  test(
    'repeated edits keep unique unresolved keys across a later 4xx',
    () async {
      final api = _Api();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final service = container.read(assembliesApiServiceProvider);
      final writes = <Map<String, dynamic>>[];
      final reads = <Map<String, dynamic>>[];
      var failFirstCheck = false;
      var reject = false;
      when(
        () => api.postOnce('/assemblies', data: any(named: 'data')),
      ).thenAnswer((call) async {
        writes.add(call.namedArguments[#data] as Map<String, dynamic>);
        final request = RequestOptions(path: '/assemblies');
        if (reject) {
          return Response(
            requestOptions: request,
            statusCode: 400,
            data: {'code': 'ASSEMBLY_PRODUCT_INFO_REQUIRED'},
          );
        }
        throw DioException(
          requestOptions: request,
          type: DioExceptionType.receiveTimeout,
        );
      });
      when(
        () => api.postOnce('/assemblies/resolve', data: any(named: 'data')),
      ).thenAnswer((call) async {
        final body = call.namedArguments[#data] as Map<String, dynamic>;
        reads.add(body);
        return Response(
          requestOptions: RequestOptions(path: '/assemblies/resolve'),
          statusCode: failFirstCheck && body['insuranceAmount'] == 200
              ? 503
              : 200,
          data: {'found': false},
        );
      });
      Future<AssemblyCreateResult> submit(
        double amount, [
        AssemblyResolution? verification,
      ]) => service.createAssembly(
        clientId: 3,
        trackIds: [1, 2],
        packagingTypeIds: [9],
        draftScope: 'insurance',
        hasInsurance: true,
        insuranceAmount: amount,
        verification: verification,
      );
      await submit(200);
      await submit(300, await service.resolveAssembly('insurance'));
      expect(
        writes.last['assemblyRequestId'],
        isNot(writes.first['assemblyRequestId']),
      );
      await submit(200, await service.resolveAssembly('insurance'));
      expect(writes.last, writes.first);
      reads.clear();
      failFirstCheck = true;
      final partial = await service.resolveAssembly('insurance');
      expect(reads, [writes.first, writes[1]]);
      expect(partial.missing, isFalse);
      await submit(400, partial);
      expect(writes, hasLength(3));
      failFirstCheck = false;
      reject = true;
      final failure = await submit(
        400,
        await service.resolveAssembly('insurance'),
      );
      expect(failure.errorCode, 'ASSEMBLY_PRODUCT_INFO_REQUIRED');
      expect(writes, hasLength(4));
      reads.clear();
      await service.resolveAssembly('insurance');
      expect(reads, [writes.first, writes[1]]);
    },
  );

  test(
    'an identifier without a number cannot confirm a successful creation',
    () async {
      final api = _Api();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final service = container.read(assembliesApiServiceProvider);
      for (final body in [
        {'id': 12},
        {'id': '12', 'number': '  '},
        {
          'assemblies': [
            {'id': 11, 'number': 'A-11'},
            {'id': 12},
          ],
        },
      ]) {
        when(
          () => api.postOnce('/assemblies', data: any(named: 'data')),
        ).thenAnswer(
          (_) async => Response(
            statusCode: 200,
            requestOptions: RequestOptions(path: '/assemblies'),
            data: body,
          ),
        );
        final result = await service.createAssembly(
          clientId: 3,
          trackIds: [1],
          draftScope: body.toString(),
        );
        expect(result.outcomeUnknown, isTrue);
        expect(service.hasPendingAssembly(body.toString()), isTrue);
      }
    },
  );

  test('legacy single response remains a one-item batch', () async {
    final api = _Api();
    when(
      () => api.postOnce('/assemblies', data: any(named: 'data')),
    ).thenAnswer(
      (_) async => Response<Map<String, dynamic>>(
        requestOptions: RequestOptions(path: '/assemblies'),
        statusCode: 201,
        data: {'id': 9, 'number': 'A-9'},
      ),
    );
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    final result = await container
        .read(assembliesApiServiceProvider)
        .createAssembly(clientId: 3, trackIds: [1]);
    expect(result.assemblies.single.id, 9);
    expect(result.assembly, same(result.assemblies.single));
    expect(() => result.assemblies.clear(), throwsUnsupportedError);
  });
}
