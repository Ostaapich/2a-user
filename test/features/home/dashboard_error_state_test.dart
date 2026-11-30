import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/domain/assembly_item.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_screen.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/cargo_home_widgets.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/home_counts_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/domain/photo_item.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import '../../helpers/pixso_render.dart';

class _UnavailableApi extends ApiClient {
  _UnavailableApi({this.assemblyDetails});

  final Map<String, dynamic>? assemblyDetails;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/assemblies/19' && assemblyDetails != null) {
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        data: assemblyDetails as T,
        statusCode: 200,
      );
    }
    throw DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.connectionError,
    );
  }
}

class _LoggedIn extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isLoggedIn: true, isLoading: false);
}

Widget _dashboardWithSidebarBounds() => MaterialApp(
  home: Scaffold(
    body: Builder(
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: AppLayout.useSideNavigation(context)
              ? AppLayout.sideNavWidth(context)
              : 0,
        ),
        child: const HomeScreen(),
      ),
    ),
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadPixsoFonts();
  });
  for (final (width, scale) in [(320.0, 1.0), (360.0, 1.5), (390.0, 1.8)]) {
    testWidgets('home cards and service shortcuts fit at $width × $scale', (
      tester,
    ) async {
      const name = 'Анна Александрова';
      const code = 'QA-756';
      final openedServices = <String>[];
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 900);
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  CargoHomeIdentity(name: name, onProfile: () {}),
                  CargoHomeStages(
                    title: 'Сборки',
                    assembly: true,
                    stages: [
                      for (final label in [
                        'На складе',
                        'Отправлены',
                        'Прибыли',
                      ])
                        (title: label, icon: 'truck', count: 1, onTap: () {}),
                    ],
                  ),
                  const CargoWarehouseLabel(
                    agent: AgentInfo(
                      id: 1,
                      name: 'Тест',
                      warehouseAddress: '中国',
                    ),
                    clientCode: code,
                    highlightCopy: false,
                  ),
                  CargoHomeServices(
                    onSelfBuyout: () => openedServices.add('self-buyout'),
                    onTariffs: () => openedServices.add('tariffs'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final surname = tester.renderObject<RenderParagraph>(find.text(name));
      final span = surname.getBoxesForSelection(
        const TextSelection(baseOffset: 5, extentOffset: name.length),
      );
      expect(span.map((box) => box.top).toSet(), hasLength(1));
      for (final label in [code, 'Отправлены']) {
        final paragraph = tester.renderObject<RenderParagraph>(
          find.text(label),
        );
        final span = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: label.length),
        );
        expect(span.map((box) => box.top).toSet(), hasLength(1));
        final box = tester.getRect(find.text(label));
        expect(box.right, lessThanOrEqualTo(width));
        expect(box.left, greaterThanOrEqualTo(0));
      }
      for (final subtitle in [
        'Помощь с Alipay и WeChat',
        'Цены и калькулятор',
      ]) {
        final label = find.text(subtitle);
        await tester.ensureVisible(label);
        await tester.tap(label);
      }
      expect(openedServices, ['self-buyout', 'tariffs']);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'dashboard retries failed data without refetching successful cards',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 930);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'terms_accepted': true});
      final prefs = await SharedPreferences.getInstance();
      var trackCalls = 0;
      var assemblyCalls = 0;
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authProvider.overrideWith(_LoggedIn.new),
          activeClientCodeProvider.overrideWithValue('TEST'),
          clientProfileProvider.overrideWith(
            (ref) async => ClientProfile(
              id: 1,
              fullName: 'Анна',
              email: 'fixture@example.test',
              balance: 0,
              isActive: true,
              codes: const [],
              createdAt: DateTime(2026),
              agent: const AgentInfo(
                id: 1,
                name: '2A Test',
                warehouseAddress: '浙江省义乌市',
              ),
            ),
          ),
          homeTracksCountProvider('TEST').overrideWith((ref) async {
            if (++trackCalls == 1) throw StateError('offline');
            return 7;
          }),
          homePendingTracksCountProvider('TEST').overrideWith((ref) async => 0),
          for (final stage in HomeAssemblyStage.values)
            homeAssemblyStageCountProvider(('TEST', stage)).overrideWith((
              ref,
            ) async {
              if (stage == HomeAssemblyStage.shipped) assemblyCalls++;
              return stage == HomeAssemblyStage.shipped ? 37 : 0;
            }),
          invoicesCountProvider('TEST').overrideWith((ref) async => 8),
          tracksWeeklyCountProvider('TEST').overrideWith((ref) async => 1),
          assembliesWeeklyCountProvider('TEST').overrideWith((ref) async => 2),
          invoicesWeeklyCountProvider('TEST').overrideWith((ref) async => 3),
          tracksDigestProvider('TEST').overrideWith((ref) async => []),
          assembliesDigestProvider('TEST').overrideWith((ref) async => []),
          invoicesDigestProvider('TEST').overrideWith((ref) async => []),
          photosRecentProvider.overrideWith((ref, arg) async => []),
          currentCnyRateProvider.overrideWith((ref) async => null),
          selfBuyoutAvailabilityProvider.overrideWithValue(
            const AsyncData(SelfBuyoutAvailability(available: true)),
          ),
          referralProvider.overrideWith(
            (ref) async => throw StateError('unused'),
          ),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: _dashboardWithSidebarBounds(),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('dashboard-load-error')),
        findsOneWidget,
      );
      await tester.tap(find.widgetWithText(TextButton, 'Повторить'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('dashboard-load-error')), findsNothing);
      expect(container.read(homeTracksCountProvider('TEST')).requireValue, 7);
      void expectServicesAboveWarehouse() {
        final services = tester.getRect(find.byType(CargoHomeServices));
        final warehouse = tester.getRect(find.byType(CargoWarehouseLabel));
        expect(services.bottom, lessThan(warehouse.top));
      }

      expect(find.text('Помощь с Alipay и WeChat'), findsOneWidget);
      expectServicesAboveWarehouse();
      for (final (width, left, right, cardWidth) in [
        (834.0, 90.0, 460.0, 352.0),
        (1440.0, 413.0, 839.0, 408.0),
      ]) {
        tester.view.physicalSize = Size(width, 930);
        await tester.pumpAndSettle();
        final identity = tester.getRect(find.byType(CargoHomeIdentity));
        final services = tester.getRect(find.byType(CargoHomeServices));
        final rates = tester.getRect(find.byType(CargoHomeRates));
        final tracks = tester.getRect(find.byType(CargoHomeStages).first);
        expect(identity.left, left);
        expect(identity.width, rates.width);
        expect(services.left, right);
        expect(services.width, cardWidth);
        expect(services.top, tracks.top);
        expect(rates.left, left);
        expect(rates.width, 2 * cardWidth + 18);
        expect(rates.top - identity.bottom, 14);
        expect(tracks.top - rates.bottom, 16);
        expectServicesAboveWarehouse();
      }
      tester.view.physicalSize = const Size(768, 930);
      await tester.pumpAndSettle();
      final identity = tester.getRect(find.byType(CargoHomeIdentity));
      final services = tester.getRect(find.byType(CargoHomeServices));
      expect(services.left, identity.left);
      expect(services.top, greaterThan(identity.bottom));
      expectServicesAboveWarehouse();
      expect(assemblyCalls, 1);
      expect(trackCalls, 2);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('shows ten latest updates and opens a loading assembly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final pendingAssemblyTracks = Completer<List<TrackItem>>();
    final now = DateTime(2026, 11, 25, 12);
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        apiClientProvider.overrideWithValue(
          _UnavailableApi(
            assemblyDetails: {
              'id': '19',
              'number': 'SB-19',
              'status': 'shipped',
              'statusName': 'Отправлена',
            },
          ),
        ),
        authProvider.overrideWith(_LoggedIn.new),
        activeClientCodeProvider.overrideWithValue('TEST'),
        clientProfileProvider.overrideWith((ref) async => null),
        homeTracksCountProvider.overrideWith((ref, arg) async => 0),
        homePendingTracksCountProvider.overrideWith((ref, arg) async => 0),
        homeAssemblyStageCountProvider.overrideWith((ref, arg) async => 0),
        invoicesCountProvider.overrideWith((ref, arg) async => 0),
        tracksDigestProvider.overrideWith((ref, arg) async => []),
        tracksListProvider.overrideWith(
          (ref, arg) => pendingAssemblyTracks.future,
        ),
        assembliesDigestProvider.overrideWith(
          (ref, arg) async => [
            AssemblyItem(
              id: 19,
              number: 'SB-19',
              status: 'Отправлена',
              statusCode: 'shipped',
              date: now,
              createdAt: now,
              updatedAt: now,
            ),
          ],
        ),
        invoicesDigestProvider.overrideWith((ref, arg) async => []),
        photosRecentProvider.overrideWith(
          (ref, arg) async => [
            for (var index = 11; index >= 1; index--)
              PhotoItem(
                url: '',
                date: now.subtract(Duration(hours: index)),
                trackingNumber: 'PHOTO-$index',
              ),
          ],
        ),
        currentCnyRateProvider.overrideWith((ref) async => null),
        selfBuyoutAvailabilityProvider.overrideWithValue(const AsyncLoading()),
        referralProvider.overrideWith(
          (ref) async => throw StateError('unused'),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _dashboardWithSidebarBounds(),
      ),
    );
    await tester.pumpAndSettle();

    final activity = find.byType(CargoHomeUpdates);
    final rates = find.byType(CargoHomeRates);
    final identity = find.byType(CargoHomeIdentity);
    final tracks = find.byType(CargoHomeStages).first;

    tester.view.physicalSize = const Size(1440, 900);
    await tester.pumpAndSettle();
    expect(tester.getRect(identity).left, 413);
    expect(tester.getRect(activity).right, 1247);
    expect(tester.getRect(activity).left - tester.getRect(tracks).right, 18);
    expect(
      tester.getRect(activity).top,
      greaterThan(tester.getRect(identity).top),
    );

    tester.view.physicalSize = const Size(834, 1112);
    await tester.pumpAndSettle();
    expect(tester.getRect(activity).left, 460);
    expect(
      tester.getRect(activity).top,
      greaterThan(tester.getRect(rates).bottom),
    );

    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpAndSettle();
    final assembly = find.text('SB-19');
    await tester.scrollUntilVisible(assembly, 200);
    expect(find.text('Фотоотчёт готов'), findsNWidgets(9));
    expect(find.text('PHOTO-9'), findsOneWidget);
    expect(find.text('PHOTO-10'), findsNothing);
    expect(find.text('Все уведомления'), findsOneWidget);

    await tester.tap(assembly);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final sheet = find.byType(TrackSheetSurface);
    expect(sheet, findsOneWidget);
    expect(tester.widget<TrackSheetSurface>(sheet).title, 'SB-19');
    expect(
      find.descendant(
        of: sheet,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );

    pendingAssemblyTracks.complete([]);
    await tester.pumpAndSettle();
    final details = find.widgetWithText(FilledButton, 'Открыть подробности');
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(tester.widget<TrackSheetSurface>(sheet).title, 'SB-19');
    expect(find.text('Основное'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'unavailable uncached dashboard remains error instead of false zero/empty',
    () async {
      SharedPreferences.setMockInitialValues({});
      await StaleDataCache.clearAll();
      final container = ProviderContainer(
        retry: (_, _) => null,
        overrides: [apiClientProvider.overrideWithValue(_UnavailableApi())],
      );
      addTearDown(container.dispose);
      final providers = [
        tracksDigestProvider('TEST'),
        homeTracksCountProvider('TEST'),
        homePendingTracksCountProvider('TEST'),
        tracksWeeklyCountProvider('TEST'),
        assembliesDigestProvider('TEST'),
        homeAssembliesCountProvider('TEST'),
        assembliesWeeklyCountProvider('TEST'),
        invoicesDigestProvider('TEST'),
        invoicesCountProvider('TEST'),
        invoicesWeeklyCountProvider('TEST'),
      ];
      for (final provider in providers) {
        await expectLater(
          container.read(provider.future),
          throwsA(isA<DioException>()),
        );
        expect(container.read(provider).hasError, isTrue);
      }
    },
  );
}
