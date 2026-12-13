import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoggedIn: true, isLoading: false, clientId: 1);
}

class _Api extends ApiClient {
  final requests = <(String, Map<String, dynamic>)>[];
  bool failCatalog = false;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final query = queryParameters ?? <String, dynamic>{};
    requests.add((path, Map.of(query)));
    final request = RequestOptions(path: path, queryParameters: query);
    final search = query['search'];
    final catalogQuery = query['query'];
    if (path == '/client/search' && failCatalog) {
      throw DioException(
        type: DioExceptionType.connectionError,
        requestOptions: request,
      );
    }
    final Object data = switch (path) {
      '/tracks' when query['projection'] == 'count' => {
        'total': search == 'HIDDEN123' ? 1 : 0,
      },
      '/tracks' => {'data': [], 'total': 0, 'hasMore': false},
      '/client/search' => {
        'results': [
          {
            'id': 40,
            'trackNumber': catalogQuery,
            'status': 'На складе',
            'clientCode': 'NOCODE',
            'isNocode': true,
            'showBindButton': true,
          },
        ],
        'total': 1,
        'hasMore': false,
      },
      _ => {'data': []},
    };
    return Response<T>(
      requestOptions: request,
      statusCode: 200,
      data: data as T,
    );
  }

  List<Map<String, dynamic>> get catalogCalls => requests
      .where((entry) => entry.$1 == '/client/search')
      .map((entry) => entry.$2)
      .toList();
}

Future<void> _pumpDirectory(WidgetTester tester, _Api api) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_Auth.new),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        staleDataCacheEnabledProvider.overrideWithValue(false),
      ],
      child: const MaterialApp(home: Scaffold(body: TracksScreen())),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _search(WidgetTester tester, String value) async {
  await tester.enterText(find.byType(TextField), value);
  await tester.pump(const Duration(milliseconds: 501));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'desktop search stays centered when typing and clearing on both tabs',
    (tester) async {
      await _pumpDirectory(tester, _Api());
      final field = find.byType(TextField);
      final icon = find.descendant(of: field, matching: find.byType(CargoIcon));
      void expectCentered(Finder text) {
        final center = tester.getCenter(field).dy;
        expect(tester.getCenter(icon).dy, closeTo(center, 0.5));
        expect(tester.getCenter(text).dy, closeTo(center, 0.5));
      }

      expectCentered(find.text('Трек или товар'));
      await _search(tester, '12');
      expectCentered(find.byType(EditableText));
      await tester.tap(find.byTooltip('Очистить поиск'));
      await tester.pumpAndSettle();
      expectCentered(find.text('Трек или товар'));
      await tester.tap(find.text('Сборки'));
      await tester.pumpAndSettle();
      expectCentered(find.text('Найти сборку'));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  testWidgets('shows searchable NOCODE cards and binding in the track list', (
    tester,
  ) async {
    final api = _Api();
    await _pumpDirectory(tester, api);
    expect(api.catalogCalls, isEmpty);
    await _search(tester, '12');
    expect(api.catalogCalls, isEmpty);
    await _search(tester, 'NOC123');
    expect(api.catalogCalls.single, containsPair('query', 'NOC123'));
    expect(api.catalogCalls.single, containsPair('onlyNocode', 'true'));
    expect(
      api.requests.singleWhere((entry) => entry.$2['projection'] == 'count').$2,
      {'search': 'NOC123', 'projection': 'count', 'take': 1},
    );
    expect(find.text('Товары без кода'), findsOneWidget);
    expect(find.text('NOC123'), findsWidgets);
    await tester.tap(find.text('Запросить привязку'));
    await tester.pumpAndSettle();
    expect(find.text('Код клиента'), findsOneWidget);
    expect(find.text('2A-TEST'), findsOneWidget);
  });

  testWidgets('does not search NOCODE for a hidden owned track or assemblies', (
    tester,
  ) async {
    final api = _Api();
    await _pumpDirectory(tester, api);
    await _search(tester, 'HIDDEN123');
    expect(find.text('Трек есть у клиента'), findsOneWidget);
    expect(api.catalogCalls, isEmpty);

    await tester.tap(find.text('Сборки'));
    await tester.pumpAndSettle();
    await _search(tester, 'MISSING123');
    expect(api.catalogCalls, isEmpty);
  });

  testWidgets('retries a failed NOCODE search with the same track number', (
    tester,
  ) async {
    final api = _Api()..failCatalog = true;
    await _pumpDirectory(tester, api);
    await _search(tester, 'NOC123');
    expect(find.text('Не удалось завершить поиск'), findsOneWidget);
    api.failCatalog = false;
    await tester.tap(find.text('Повторить'));
    await tester.pumpAndSettle();
    expect(find.text('Товары без кода'), findsOneWidget);
    expect(api.catalogCalls.map((query) => query['query']), [
      'NOC123',
      'NOC123',
    ]);
  });
}
