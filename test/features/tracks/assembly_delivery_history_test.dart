import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/assembly_delivery_history.dart';

class _Api extends Mock implements ApiClient {}

Map<String, dynamic> _query(int offset) => {
  'take': 20,
  'skip': offset,
  'sortBy': 'createdAt',
  'sortDirection': 'desc',
};

void _stubPage(_Api api, int offset, Object? body) {
  when(
    () => api.get('/assemblies', queryParameters: _query(offset)),
  ).thenAnswer(
    (_) async => Response<dynamic>(
      requestOptions: RequestOptions(path: '/assemblies'),
      statusCode: 200,
      data: body,
    ),
  );
}

Map<String, dynamic> _transport(int id, int amount) => {
  'id': '$id',
  'number': ' SB-$id ',
  'deliveryMethod': 'transport_company',
  'transportCompanyName': ' СДЭК ',
  'recipientName': ' Анна Иванова  ',
  'recipientPhone': ' +79990000000 ',
  'recipientCity': ' Москва ',
  'deliveryDeclaredValueKopeks': amount,
};

void main() {
  late _Api api;
  setUp(() => api = _Api());

  test('uses the client assemblies route and selects usable records', () async {
    _stubPage(api, 0, {
      'assemblies': [
        _transport(43, 12000),
        _transport(42, 10000),
        _transport(41, 17000),
        {..._transport(40, 14000), 'recipientCity': '    '},
        {..._transport(39, 10000), 'deliveryMethod': 'self_pickup'},
        {'id': 38, 'number': 'SB-38', 'deliveryMethod': 'self_pickup'},
        {'id': 37, 'number': 'SB-37', 'deliveryMethod': 'unknown'},
        {'number': 'SB-missing-id', 'deliveryMethod': 'self_pickup'},
      ],
      'hasMore': false,
    });

    final page = await fetchAssemblyDeliveryHistory(
      api,
      assemblyId: 43,
      offset: 0,
    );

    expect(page.entries.map((entry) => entry.assemblyNumber), [
      'SB-42',
      'SB-41',
      'SB-39',
      'SB-38',
    ]);
    final transport = page.entries.first;
    expect(transport.method, 'transport_company');
    expect(transport.transportCompanyName, 'СДЭК');
    expect(transport.recipientName, 'Анна Иванова');
    expect(transport.recipientPhone, '+79990000000');
    expect(transport.recipientCity, 'Москва');
    // A different declared amount does not create a separate recipient option.
    expect(transport.identity, page.entries[1].identity);
    final pickup = page.entries[2];
    expect(pickup.method, 'self_pickup');
    expect(pickup.transportCompanyName, isEmpty);
    expect(pickup.recipientName, isEmpty);
    expect(pickup.recipientPhone, isEmpty);
    expect(pickup.recipientCity, isEmpty);
    expect(pickup.identity, page.entries.last.identity);
    expect(page.nextOffset, isNull);
    verify(() => api.get('/assemblies', queryParameters: _query(0))).called(1);
    verifyNoMoreInteractions(api);
  });

  test('uses the raw row count and pagination total', () async {
    _stubPage(api, 20, {
      'assemblies': [
        _transport(43, 12000),
        'malformed row',
        {'id': '42', 'number': 'SB-42', 'deliveryMethod': 'unknown'},
      ],
      'pagination': {'total': 24},
    });
    _stubPage(api, 23, {
      'assemblies': [_transport(41, 10000)],
      'pagination': {'total': 24},
    });

    final first = await fetchAssemblyDeliveryHistory(
      api,
      assemblyId: 43,
      offset: 20,
    );
    expect(first.entries, isEmpty);
    expect(first.nextOffset, 23);

    final last = await fetchAssemblyDeliveryHistory(
      api,
      assemblyId: 43,
      offset: first.nextOffset!,
    );
    expect(last.entries.single.assemblyNumber, 'SB-41');
    expect(last.nextOffset, isNull);
  });

  test('an empty page stops even when the server advertises more', () async {
    _stubPage(api, 40, {'assemblies': [], 'hasMore': true});

    final page = await fetchAssemblyDeliveryHistory(
      api,
      assemblyId: 43,
      offset: 40,
    );

    expect(page.entries, isEmpty);
    expect(page.nextOffset, isNull);
  });

  test(
    'a malformed response is an error instead of an empty history',
    () async {
      _stubPage(api, 0, {
        'assemblies': {'id': 41},
      });

      await expectLater(
        fetchAssemblyDeliveryHistory(api, assemblyId: 43, offset: 0),
        throwsA(isA<FormatException>()),
      );
    },
  );
}
