import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/tariffs/data/tariffs_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/assembly_delivery_history.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/forwarding_policy.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';

class _Api extends Mock implements ApiClient {}

const _policy = {
  'mode': 'transport_company',
  'allowCustom': false,
  'companyIds': [8],
  'companies': [
    {'id': 8, 'name': 'РБ'},
  ],
  'destination': 'warehouse',
  'warehouseAddress': 'Минск, склад 5',
};
const _delivery = {
  'deliveryMethod': 'transport_company',
  'transportCompanyName': 'РБ',
  'recipientCity': 'Минск, склад 5',
  'recipientName': 'Иван Иванов',
  'recipientPhone': '+375291112233',
};

void main() {
  test(
    'legacy assembly ignores the current tariff and keeps its old choices',
    () {
      final assembly = TrackAssembly.fromJson({
        'id': 1,
        'number': 'A1',
        'status': 'shipped',
        'tariff': {'forwardingPolicy': _policy},
      });
      expect(assembly.forwardingPolicy, isNull);
      expect(assembly.canSaveDeliveryMethod('self_pickup'), isTrue);
      expect(assembly.canSaveDeliveryMethod('transport_company'), isTrue);
    },
  );

  test('tariff, assembly and track contracts agree on the fixed route', () {
    final row = {
      'id': 1,
      'number': 'A1',
      'status': 'shipped',
      'name': 'Тест',
      'forwardingPolicy': _policy,
    };
    final track = TrackAssembly.fromJson(row);
    expect(track.canSaveDeliveryMethod('self_pickup'), isFalse);
    expect(track.canSaveDeliveryMethod(''), isFalse);
    for (final value in [
      track.forwardingPolicy,
      Assembly.fromJson(row).forwardingPolicy,
      Tariff.fromJson(row).forwardingPolicy,
      UserDeliveryTariff.fromJson(row).forwardingPolicy,
    ]) {
      expect(value!.fixedMethod, 'transport_company');
      expect(value.companyFor('ПЭК'), 'РБ');
      expect(value.warehouseAddress, 'Минск, склад 5');
    }
  });

  test('a restricted empty list never enables manual entry', () {
    final disabled = {..._policy, 'companies': []};
    expect(ForwardingPolicy.parse(disabled)!.available, isFalse);
    final pickup = ForwardingPolicy.parse({...disabled, 'mode': 'choice'})!;
    expect(pickup.fixedMethod, 'self_pickup');
    expect(pickup.allows('transport_company'), isFalse);
    expect(
      ForwardingPolicy.parse({
        ..._policy,
        'allowCustom': true,
      })!.companyFor('  Своя '),
      'Своя',
    );
  });

  test('malformed policies never fall back to a free-text company', () {
    for (final data in [
      {},
      'unexpected',
      {..._policy, 'warehouseAddress': '   '},
      {
        ..._policy,
        'companyIds': [9],
      },
      {..._policy, 'mode': 'unknown'},
      {..._policy, 'allowCustom': 1},
    ]) {
      expect(ForwardingPolicy.parse(data)!.available, isFalse);
    }
  });

  late _Api api;
  late AssembliesApiService service;
  setUp(() {
    api = _Api();
    final container = ProviderContainer(
      overrides: [apiClientProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    service = container.read(assembliesApiServiceProvider);
  });

  test(
    'warehouse history does not offer the warehouse as a client address',
    () async {
      when(
        () => api.get(
          '/assemblies',
          queryParameters: any(named: 'queryParameters'),
        ),
      ).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: '/assemblies'),
          statusCode: 200,
          data: {
            'assemblies': [
              {
                'id': 1,
                'number': 'A1',
                'forwardingPolicy': _policy,
                ..._delivery,
              },
            ],
          },
        ),
      );
      final page = await fetchAssemblyDeliveryHistory(
        api,
        assemblyId: 2,
        offset: 0,
      );
      expect(page.entries.single.recipientCity, isEmpty);
      expect(page.entries.single.recipientPhone, '+375291112233');
    },
  );

  Future<AssemblyDeliveryUpdateResult> save({int? expectedTariffId}) =>
      service.updateAssemblyDelivery(
        assemblyId: 2,
        expectedTariffId: expectedTariffId,
        deliveryMethod: _delivery['deliveryMethod']!,
        transportCompanyName: _delivery['transportCompanyName'],
        recipientName: _delivery['recipientName'],
        recipientCity: _delivery['recipientCity'],
        recipientPhone: _delivery['recipientPhone'],
      );

  test('an empty method cannot reset a saved delivery', () async {
    expect(
      await service.updateAssemblyDelivery(assemblyId: 2, deliveryMethod: ''),
      AssemblyDeliveryUpdateResult.failed,
    );
    verifyZeroInteractions(api);
  });

  const path = '/assemblies/2';
  final request = RequestOptions(path: path);
  for (final saved in [true, false]) {
    test(
      'a lost PATCH response triggers one read and no replay, saved=$saved',
      () async {
        when(() => api.patch(path, data: _delivery)).thenThrow(
          DioException(
            requestOptions: request,
            type: DioExceptionType.receiveTimeout,
          ),
        );
        when(() => api.get(path)).thenAnswer(
          (_) async => Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'id': 2,
              ..._delivery,
              if (!saved) 'recipientCity': 'Другой адрес',
            },
          ),
        );
        expect(
          await save(),
          saved
              ? AssemblyDeliveryUpdateResult.saved
              : AssemblyDeliveryUpdateResult.unknown,
        );
        verify(() => api.patch(path, data: _delivery)).called(1);
        verify(() => api.get(path)).called(1);
        verifyNoMoreInteractions(api);
      },
    );
  }

  test('old servers never get the new delivery precondition', () {
    final row = {'id': 2, 'number': 'A2', 'tariffId': 41, 'status': 'shipped'};
    expect(TrackAssembly.fromJson(row).expectedTariffId, isNull);
    expect(
      TrackAssembly.fromJson({
        ...row,
        'forwardingPolicy': null,
      }).expectedTariffId,
      41,
    );
    expect(
      TrackAssembly.fromJson({
        ...row,
        'forwardingPolicy': _policy,
        'tariffId': '42',
      }).expectedTariffId,
      42,
    );
  });
  for (final sameTariff in [true, false]) {
    test(
      'lost PATCH response checks tariffId with snapshot precondition, match=$sameTariff',
      () async {
        const body = {..._delivery, 'expectedTariffId': 41};
        when(() => api.patch(path, data: body)).thenThrow(
          DioException(
            requestOptions: request,
            type: DioExceptionType.receiveTimeout,
          ),
        );
        when(() => api.get(path)).thenAnswer(
          (_) async => Response(
            requestOptions: request,
            statusCode: 200,
            data: {
              'id': '2',
              ..._delivery,
              'tariffId': sameTariff ? '41' : '42',
            },
          ),
        );
        expect(
          await save(expectedTariffId: 41),
          sameTariff
              ? AssemblyDeliveryUpdateResult.saved
              : AssemblyDeliveryUpdateResult.forwardingChanged,
        );
        verify(() => api.patch(path, data: body)).called(1);
        verify(() => api.get(path)).called(1);
        verifyNoMoreInteractions(api);
      },
    );
  }

  test(
    'server cannot silently replace the warehouse or delivery method',
    () async {
      when(() => api.patch(path, data: _delivery)).thenThrow(
        DioException(
          requestOptions: request,
          type: DioExceptionType.badResponse,
          response: Response(
            requestOptions: request,
            statusCode: 409,
            data: {'code': 'FORWARDING_ADDRESS_MISMATCH'},
          ),
        ),
      );
      expect(await save(), AssemblyDeliveryUpdateResult.forwardingChanged);
      verifyNever(() => api.get(path));
    },
  );
}
