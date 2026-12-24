import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import '../../helpers/keyboard_acceptance.dart';
import '../../fixtures/media_api.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_cached_media_image.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/domain/box.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/core/services/demo_mode_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';

// Compact cards only need to know if media is present. Accessing an
// individual URL before opening the report fails this test.
class _ReportUrls extends Fake implements List<String> {
  @override
  bool get isNotEmpty => true;
}

class _DeliveryApi extends AssembliesApiService {
  _DeliveryApi(super.ref);
  final calls = <(int, String)>[];
  @override
  Future<AssemblyDeliveryUpdateResult> updateAssemblyDelivery({
    required int assemblyId,
    int? expectedTariffId,
    required String deliveryMethod,
    ({int? kopeks})? declaredValueUpdate,
    String? recipientName,
    String? recipientPhone,
    String? recipientCity,
    String? transportCompanyName,
  }) async {
    calls.add((assemblyId, deliveryMethod));
    return AssemblyDeliveryUpdateResult.saved;
  }
}

class _ReturnApi extends TracksApiService {
  _ReturnApi(super.ref);

  @override
  Future<bool> createTrackReturn({
    required int trackId,
    required String returnCode,
    String? screenshotUrl,
    String? note,
  }) async => true;
}

class _LocalTracksMode extends DemoModeNotifier {
  @override
  bool build() => true;
}

Future<void> _pumpEmbeddedAssembly(
  WidgetTester tester,
  TrackAssembly assembly, {
  TargetPlatform platform = TargetPlatform.android,
  ValueNotifier<bool>? visible,
  ApiClient? mediaApi,
}) async {
  final now = DateTime(2026, 9, 1);
  final track = TrackItem(
    code: 'YT-ASSEMBLY-42',
    status: 'В сборке',
    statusCode: 'in_assembly',
    statusColor: '#F97316',
    date: now,
    createdAt: now,
    updatedAt: now,
    groupId: assembly.id.toString(),
    assembly: assembly,
  );

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (mediaApi != null) apiClientProvider.overrideWithValue(mediaApi),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        assembliesApiServiceProvider.overrideWith(_DeliveryApi.new),
        trackStatusesProvider.overrideWith((ref) async => const []),
        assemblyStatusesProvider.overrideWith((ref) async => const []),
      ],
      child: MaterialApp(
        theme: ThemeData(fontFamily: 'Gilroy', platform: platform),
        builder: (context, child) => AppKeyboardDismissRegion(child: child!),
        home: Scaffold(
          body: visible == null
              ? TracksScreen.embedded(tracks: [track], asAssembly: true)
              : ValueListenableBuilder<bool>(
                  valueListenable: visible,
                  builder: (_, shown, _) => shown
                      ? TracksScreen.embedded(tracks: [track], asAssembly: true)
                      : const Text('List removed'),
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _expectAnimatedSheetResize(WidgetTester tester, Finder tab) async {
  final sheet = find.bySubtype<TrackSheetSurface>();
  final before = tester.getRect(sheet);
  await tester.tap(tab);
  await tester.pump();
  expect(tester.getRect(sheet).height, closeTo(before.height, 0.1));

  await tester.pump(const Duration(milliseconds: 80));
  final middle = tester.getRect(sheet);
  await tester.pumpAndSettle();
  final after = tester.getRect(sheet);
  expect(
    after.height,
    isNot(before.height),
    reason: '$tab $before $middle $after',
  );
  final progress =
      (middle.height - before.height) / (after.height - before.height);
  expect(progress, inExclusiveRange(0, 1));
  expect(middle.bottom, closeTo(before.bottom, 0.1));
  expect(after.bottom, closeTo(before.bottom, 0.1));
}

void main() {
  setUpAll(loadKeyboardAcceptanceFonts);
  testWidgets('the server cancellation clears an optimistic return', (
    tester,
  ) async {
    await initializeDateFormatting('ru');
    final receivedAt = DateTime(2026, 9, 9);
    TrackItem warehouseTrack(DateTime updatedAt) => TrackItem(
      id: 42,
      code: 'YT-CANCEL-RETURN',
      status: 'На складе',
      statusCode: 'in_warehouse',
      date: receivedAt,
      createdAt: receivedAt,
      updatedAt: updatedAt,
      canAddToAssembly: true,
    );
    final tracks = ValueNotifier([warehouseTrack(receivedAt)]);
    addTearDown(tracks.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeClientCodeProvider.overrideWithValue('2A-TEST'),
          trackStatusesProvider.overrideWith((ref) async => const []),
          assemblyStatusesProvider.overrideWith((ref) async => const []),
          tracksApiServiceProvider.overrideWith(_ReturnApi.new),
          demoModeProvider.overrideWith(_LocalTracksMode.new),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<List<TrackItem>>(
              valueListenable: tracks,
              builder: (_, value, _) => TracksScreen.embedded(tracks: value),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final card = find.byType(ClientTrackCompactCard);
    List<ClientTrackQuickAction> returnActions() => tester
        .widget<ClientTrackCompactCard>(card)
        .actions
        .where((action) => action.label == 'Возврат')
        .toList();
    returnActions().single.onTap();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'RETURN-CODE');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Оформить возврат'));
    await tester.pumpAndSettle();
    expect(returnActions(), isEmpty);

    // The manager cancelled before the client saw the active server state.
    tracks.value = [warehouseTrack(receivedAt.add(const Duration(minutes: 1)))];
    await tester.pumpAndSettle();
    expect(returnActions(), hasLength(1));
    expect(find.text('Отменить возврат'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });
  testWidgets('photo detail survives removal of its source track card', (
    tester,
  ) async {
    await initializeDateFormatting('ru');
    final now = DateTime(2026, 9, 9);
    final tracks = ValueNotifier<List<TrackItem>>([
      TrackItem(
        code: 'YT-LIFECYCLE',
        status: 'На складе',
        statusCode: 'in_warehouse',
        date: now,
        createdAt: now,
        updatedAt: now,
        photoRequests: [PhotoRequest(id: 1, status: 'new', createdAt: now)],
      ),
    ]);
    addTearDown(tracks.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeClientCodeProvider.overrideWithValue('2A-TEST'),
          trackStatusesProvider.overrideWith((ref) async => const []),
          assemblyStatusesProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<List<TrackItem>>(
              valueListenable: tracks,
              builder: (_, value, _) => value.isEmpty
                  ? const SizedBox.shrink()
                  : TracksScreen.embedded(tracks: value),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final sourceState = tester.state(
      find.byWidgetPredicate(
        (widget) => widget.runtimeType.toString() == '_TrackGroupCard',
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey('client-track-card-YT-LIFECYCLE')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-2')));
    await tester.pumpAndSettle();
    final badgeContainer = find
        .ancestor(of: find.text('Новый'), matching: find.byType(Container))
        .first;
    final originalBadgeDecoration = tester
        .widget<Container>(badgeContainer)
        .decoration;
    expect(originalBadgeDecoration, isA<BoxDecoration>());
    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-0')));
    await tester.pumpAndSettle();
    tracks.value = [];
    await tester.pumpAndSettle();
    expect(sourceState.mounted, isFalse);
    expect(
      find.byKey(
        const ValueKey('client-track-card-YT-LIFECYCLE'),
        skipOffstage: false,
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate((widget) => widget is TrackSheetSurface),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-2')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Новый'), findsOneWidget);
    expect(
      tester.widget<Container>(badgeContainer).decoration,
      originalBadgeDecoration,
    );
  });

  testWidgets('the photo badge does not enumerate the report', (tester) async {
    final now = DateTime(2026, 8, 24);
    final track = TrackItem(
      code: 'YT-PHOTOS',
      status: 'На складе',
      statusCode: 'in_warehouse',
      date: now,
      createdAt: now,
      updatedAt: now,
      photoReportUrls: _ReportUrls(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeClientCodeProvider.overrideWithValue('2A-TEST'),
          trackStatusesProvider.overrideWith((ref) async => const []),
          assemblyStatusesProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          home: Scaffold(body: TracksScreen.embedded(tracks: [track])),
        ),
      ),
    );
    await tester.pump();
    final card = tester.widget<ClientTrackCompactCard>(
      find.byType(ClientTrackCompactCard),
    );
    expect(
      card.indicators.map((item) => item.photoState),
      contains(ClientTrackPhotoState.ready),
    );
  });

  testWidgets('embedded track reuses the production card and detail sheet', (
    tester,
  ) async {
    await initializeDateFormatting('ru');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 720);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final now = DateTime(2026, 8, 24);
    final track = TrackItem(
      code: 'YT-EMBEDDED-42',
      status: 'На складе',
      statusCode: 'in_warehouse',
      statusColor: '#F97316',
      date: now,
      createdAt: now,
      updatedAt: now,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          activeClientCodeProvider.overrideWithValue('2A-TEST'),
          trackStatusesProvider.overrideWith((ref) async => const []),
          assemblyStatusesProvider.overrideWith((ref) async => const []),
        ],
        child: MaterialApp(
          home: Scaffold(body: TracksScreen.embedded(tracks: [track])),
        ),
      ),
    );
    await tester.pump();

    final card = find.byKey(const ValueKey('client-track-card-YT-EMBEDDED-42'));
    expect(card, findsOneWidget);
    expect(find.byKey(const ValueKey('client-track-selection')), findsNothing);

    await tester.tap(card);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-0')));
    await tester.pumpAndSettle();
    await _expectAnimatedSheetResize(
      tester,
      find.byKey(const ValueKey('client-track-detail-tab-2')),
    );
    await _expectAnimatedSheetResize(
      tester,
      find.byKey(const ValueKey('client-track-detail-tab-0')),
    );
  });

  testWidgets(
    'delivered assembly hides delivery action and shows read-only delivery tab',
    (tester) async {
      await initializeDateFormatting('ru');
      const assembly = TrackAssembly(
        id: 42,
        number: 'ASM-DELIVERED-42',
        status: 'delivered',
        statusName: 'Доставлена',
        deliveryMethod: 'self_pickup',
        trackCount: 1,
      );

      await _pumpEmbeddedAssembly(tester, assembly);

      expect(
        find.byKey(const ValueKey('client-track-action-Доставка')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('client-track-action-Заметка')),
        findsNothing,
      );

      await tester.tap(find.byKey(const ValueKey('client-track-indicator-2')));
      await tester.pumpAndSettle();

      expect(find.text('Получена на терминале склада.'), findsOneWidget);
      expect(find.text('Доставлена').hitTestable(), findsOneWidget);
      expect(find.text('Сохранить доставку'), findsNothing);

      final selfPickupOption = find.byKey(
        const ValueKey('assembly-delivery-option-self_pickup'),
      );
      expect(selfPickupOption, findsNothing);
    },
  );

  testWidgets('delivery saves after list removal and closes on client change', (
    tester,
  ) async {
    await initializeDateFormatting('ru');
    final visible = ValueNotifier(true);
    addTearDown(visible.dispose);
    const assembly = TrackAssembly(
      id: 43,
      number: 'ASM-READY-43',
      status: 'shipped',
      statusName: 'Отправлена',
      deliveryMethod: 'self_pickup',
      trackCount: 1,
    );
    await _pumpEmbeddedAssembly(tester, assembly, visible: visible);
    await tester.tap(find.byKey(const ValueKey('client-track-indicator-2')));
    await tester.pumpAndSettle();
    expect(find.text('Сохранить доставку'), findsOneWidget);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
      listen: false,
    );
    final api = container.read(assembliesApiServiceProvider) as _DeliveryApi;
    visible.value = false;
    await tester.pumpAndSettle();
    expect(find.byType(TracksScreen), findsNothing);
    await tester.tap(find.text('Сохранить доставку'));
    await tester.pumpAndSettle();
    expect(api.calls, [(43, 'self_pickup')]);
    container.updateOverrides([
      activeClientCodeProvider.overrideWithValue('2A-OTHER'),
      assembliesApiServiceProvider.overrideWith(_DeliveryApi.new),
      trackStatusesProvider.overrideWith((ref) async => const []),
      assemblyStatusesProvider.overrideWith((ref) async => const []),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('Сохранить доставку'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('List removed'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'box preview bounds original fallback and opens the full gallery',
    (tester) async {
      await initializeDateFormatting('ru');
      tester.view.devicePixelRatio = 3;
      tester.view.physicalSize = const Size(1170, 2532);
      addTearDown(tester.view.reset);
      const urls = ['/uploads/place1.jpg', '/uploads/place2.jpg'];
      const assembly = TrackAssembly(
        id: 43,
        number: 'ASM-43',
        status: 'shipped',
        statusName: 'Отправлена',
        boxes: [
          Box(
            id: 1,
            number: 1,
            height: 30,
            width: 10,
            length: 30,
            weight: 4,
            photos: [
              BoxPhoto(id: '0', url: '  '),
              BoxPhoto(id: '1', url: '/uploads/place1.jpg'),
              BoxPhoto(id: '2', url: '/uploads/place2.jpg'),
            ],
          ),
        ],
      );
      await _pumpEmbeddedAssembly(
        tester,
        assembly,
        mediaApi: mediaFixtureApi(),
      );
      await tester.tap(find.byKey(const ValueKey('client-track-indicator-3')));
      await tester.pumpAndSettle();
      final photo = find.byType(AppCachedMediaImage);
      final preview = tester.widget<AppCachedMediaImage>(photo);
      expect(preview.memCacheWidth, 288);
      expect(preview.memCacheHeight, 288);
      await tester.tap(photo);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final viewer = tester.widget<PhotoViewerScreen>(
        find.byType(PhotoViewerScreen),
      );
      expect(viewer.item.url, urls.first);
      expect(viewer.allPhotos!.map((item) => item.url), urls);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    },
  );

  testWidgets('assembly in transit keeps delivery editing available', (
    tester,
  ) async {
    await initializeDateFormatting('ru');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    const assembly = TrackAssembly(
      id: 43,
      number: 'ASM-READY-43',
      status: 'shipped',
      statusName: 'Отправлена',
      deliveryMethod: 'self_pickup',
      trackCount: 1,
    );

    await _pumpEmbeddedAssembly(tester, assembly);

    expect(
      find.byKey(const ValueKey('client-track-action-Доставка')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('client-track-indicator-2')));
    await tester.pumpAndSettle();

    expect(find.text('Сохранить доставку'), findsOneWidget);
    final selfPickupOption = find.byKey(
      const ValueKey('assembly-delivery-option-self_pickup'),
    );
    final selfPickupInkWell = tester.widget<InkWell>(
      find.descendant(of: selfPickupOption, matching: find.byType(InkWell)),
    );
    expect(selfPickupInkWell.onTap, isNotNull);
    await _expectAnimatedSheetResize(tester, find.text('Места').hitTestable());
    await _expectAnimatedSheetResize(
      tester,
      find.text('Доставка').hitTestable(),
    );
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('assembly delivery inputs stay above IME ${platform.name}', (
      tester,
    ) async {
      await initializeDateFormatting('ru');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      const assembly = TrackAssembly(
        id: 43,
        number: 'ASM-KEYBOARD',
        status: 'ready_for_pickup',
        deliveryMethod: 'transport_company',
        recipientName: 'Клиент',
        recipientPhone: '+79991234567',
        recipientCity: 'Москва',
        transportCompanyName: 'СДЭК',
        trackCount: 1,
      );
      await _pumpEmbeddedAssembly(tester, assembly, platform: platform);
      await tester.tap(find.byKey(const ValueKey('client-track-indicator-2')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('assembly-delivery-declared-value')),
        findsOneWidget,
      );
      expect(await exerciseCurrentRouteEditors(tester), 5);
      expect(find.text('Сохранить доставку'), findsOneWidget);
      Navigator.of(tester.element(find.byType(EditableText).first)).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
