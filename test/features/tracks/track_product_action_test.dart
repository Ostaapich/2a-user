import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';

import '../../helpers/keyboard_acceptance.dart';

class _Api extends Mock implements ApiClient {}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadKeyboardAcceptanceFonts();
  });

  testWidgets('product opens its editor and return stays in its detail tab', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    addTearDown(tester.view.reset);
    final api = _Api();
    const code = 'YT-PRODUCT-42';
    const product = {'name': 'Чехол', 'quantity': 2};
    List<Map<String, Object>> products = [];
    when(
      () => api.get('/tracks', queryParameters: any(named: 'queryParameters')),
    ).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: '/tracks'),
        statusCode: 200,
        data: {
          'data': [
            {
              'id': 42,
              'trackNumber': code,
              'status': 'in_warehouse',
              'statusName': 'На складе',
              'createdAt': '2026-11-10T00:00:00Z',
              'updatedAt': '2026-11-10T00:00:00Z',
              'productInfo': products,
            },
          ],
          'total': 1,
        },
      ),
    );
    when(
      () => api.put('/tracks/42', data: {'productInfo': product}),
    ).thenAnswer((_) async {
      products = [product];
      return Response<dynamic>(
        requestOptions: RequestOptions(path: '/tracks/42'),
        statusCode: 200,
        data: {
          'data': {'productInfo': products},
        },
      );
    });
    const returnPath = '/client/tracks/42/return';
    when(() => api.get(returnPath, options: any(named: 'options'))).thenAnswer(
      (_) async => Response<dynamic>(
        requestOptions: RequestOptions(path: returnPath),
        statusCode: 404,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          staleDataCacheEnabledProvider.overrideWithValue(false),
          activeClientCodeProvider.overrideWithValue('2A-TEST'),
          trackStatusesProvider.overrideWith((_) async => []),
          assemblyStatusesProvider.overrideWith((_) async => []),
          photoRequestStatusesProvider.overrideWith((_) async => []),
          questionStatusesProvider.overrideWith((_) async => []),
        ],
        child: const MaterialApp(home: Scaffold(body: TracksScreen())),
      ),
    );
    await tester.pumpAndSettle();

    final action = find.byKey(const ValueKey('client-track-indicator-0'));
    final sheet = find.bySubtype<TrackSheetSurface>();
    final fields = find.descendant(of: sheet, matching: find.byType(TextField));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    expect(find.text('Данные о товаре'), findsOneWidget);
    expect(find.text('шт.'), findsOneWidget);
    expect(tester.widget<TextField>(fields.first).controller?.text, isEmpty);
    expect(tester.widget<TextField>(fields.last).controller?.text, '1');

    await tester.enterText(fields.first, 'Чехол');
    await tester.enterText(fields.last, '2');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    verify(
      () => api.put('/tracks/42', data: {'productInfo': product}),
    ).called(1);
    expect(sheet, findsNothing);

    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(fields.first).controller?.text, 'Чехол');
    expect(tester.widget<TextField>(fields.last).controller?.text, '2');
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);

    await tester.tap(find.byKey(const ValueKey('client-track-card-$code')));
    await tester.pumpAndSettle();
    expect(find.text('Запросить возврат'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-4')));
    await tester.pumpAndSettle();
    expect(find.text('Запросить возврат'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
