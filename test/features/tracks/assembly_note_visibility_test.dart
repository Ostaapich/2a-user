import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:twoalogisticcabineuser/src/features/carriers/data/client_carrier_tracking.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';

Future<void> _pump(WidgetTester tester, TargetPlatform platform) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final now = DateTime(2026, 11, 10);
  const assembly = TrackAssembly(
    id: 43,
    number: 'ASM-NOTE',
    status: 'ready_for_pickup',
    comment: 'Исходная заметка',
    trackCount: 1,
  );
  final track = TrackItem(
    code: 'NOTE-TRACK',
    status: 'В сборке',
    statusCode: 'in_assembly',
    date: now,
    createdAt: now,
    updatedAt: now,
    groupId: '43',
    assembly: assembly,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clientCarrierTrackingProvider((
          assemblyId: 43,
          invoiceId: null,
        )).overrideWith((ref) async => const ClientCarrierTracking()),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        trackStatusesProvider.overrideWith((_) async => []),
        assemblyStatusesProvider.overrideWith((_) async => []),
      ],
      child: MaterialApp(
        theme: ThemeData(platform: platform, fontFamily: 'Gilroy'),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: TracksScreen.embedded(tracks: [track], asAssembly: true),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadKeyboardAcceptanceFonts();
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'assembly hides its saved note in the list and details ${platform.name}',
      (tester) async {
        await _pump(tester, platform);

        expect(
          find.byKey(const ValueKey('client-track-action-Заметка')),
          findsNothing,
        );
        expect(find.text('Исходная заметка'), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('client-track-card-ASM-NOTE')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Основное'));
        await tester.pumpAndSettle();

        expect(
          find.byWidgetPredicate((widget) => widget is TrackSheetSurface),
          findsOneWidget,
        );
        expect(find.text('Название'), findsOneWidget);
        expect(find.text('Комментарий пользователя'), findsNothing);
        expect(find.text('Исходная заметка'), findsNothing);
        expect(find.text('Добавить комментарий'), findsNothing);
        expect(find.text('Изменить комментарий'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
