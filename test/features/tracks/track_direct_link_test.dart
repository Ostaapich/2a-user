import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';

class _Api extends Mock implements ApiClient {}

const _path = '/tracks/42';

Response<Map<String, dynamic>> _track(String clientCode) => Response(
  requestOptions: RequestOptions(path: _path),
  statusCode: 200,
  data: {
    'data': {
      'id': 42,
      'trackNumber': 'YT-DIRECT-42',
      'status': 'shipped',
      'statusName': 'Отправлен',
      'createdAt': '2026-11-01T00:00:00Z',
      'updatedAt': '2026-11-02T00:00:00Z',
      'clientCode': {'id': 7, 'code': clientCode},
    },
  },
);

Future<void> _openLink(WidgetTester tester, _Api api) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 710);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        trackStatusesProvider.overrideWith((_) async => []),
        assemblyStatusesProvider.overrideWith((_) async => []),
      ],
      child: const MaterialApp(
        home: Scaffold(body: TracksScreen(initialTrackId: 42)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => initializeDateFormatting('ru'));
  testWidgets('direct link shows the existing tabs in a fullscreen route', (
    tester,
  ) async {
    final api = _Api();
    when(() => api.get(_path)).thenAnswer((_) async => _track('2A-TEST'));
    await _openLink(tester, api);

    final sheet = tester.widget<TrackSheetSurface>(
      find.bySubtype<TrackSheetSurface>(),
    );
    expect(sheet.fullScreen, isTrue);
    expect(sheet.showHandle, isFalse);
    expect(find.byKey(const ValueKey('client-track-detail-tab-0')), findsOne);
    expect(find.byKey(const ValueKey('client-track-detail-tab-2')), findsOne);
    verify(() => api.get(_path)).called(1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a direct link cannot display another client code', (
    tester,
  ) async {
    final api = _Api();
    when(() => api.get(_path)).thenAnswer((_) async => _track('2A-OTHER'));
    await _openLink(tester, api);

    expect(find.text('Трек недоступен'), findsOne);
    expect(find.text('YT-DIRECT-42'), findsNothing);
    expect(find.bySubtype<TrackSheetSurface>(), findsNothing);
  });
}
