import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/scroll_to_top_button.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/assembly_selection_warning_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';
import 'package:twoalogisticcabineuser/src/features/training/data/assembly_training_session.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: assemblyTrainingClientId,
    userDomain: 'training.invalid',
  );
}

class _TrackRestrictionsApi extends ApiClient {
  _TrackRestrictionsApi(this.delegate);

  final ApiClient delegate;
  final cancelledRequests = <String>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final response = await delegate.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
    if (path != '/tracks') return response;
    final payload = response.data as Map;
    final rows = (payload['data'] as List).whereType<Map>().toList();
    if (rows.isEmpty) return response;
    final ready = Map<String, dynamic>.from(rows.first);
    final tracks = <Map<String, dynamic>>[
      ready,
      {
        ...ready,
        'id': 1201,
        'code': 'ARRIVED-TODAY',
        'createdAt': '2020-01-02T00:00:00.000Z',
        'canAddToAssembly': false,
        'assemblyBlockReason': 'warehouse_arrival_cooldown',
      },
      {
        ...ready,
        'id': 1202,
        'code': 'WITH-PHOTO',
        'createdAt': '2020-01-01T00:00:00.000Z',
        'canAddToAssembly': false,
        'assemblyBlockReason': cancelledRequests.isEmpty
            ? 'photo_request_pending'
            : 'photo_request_cooldown',
        'photoRequests': <Map<String, dynamic>>[
          {
            'id': 45,
            'status': cancelledRequests.isEmpty ? 'pending' : 'cancelled',
          },
        ],
      },
      {
        ...ready,
        'id': 1203,
        'code': 'WITH-RETURN',
        'createdAt': '2019-12-31T00:00:00.000Z',
        'canAddToAssembly': false,
        'assemblyBlockReason': 'return_requested',
      },
    ];
    return Response<T>(
      requestOptions: response.requestOptions,
      statusCode: 200,
      data:
          <String, dynamic>{
                'data': tracks,
                'total': tracks.length,
                'hasMore': false,
              }
              as T,
    );
  }

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/photo-requests/45');
    expect(data, {'status': 'cancelled'});
    cancelledRequests.add(path);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
    );
  }
}

void main() {
  testWidgets(
    'select all skips returns and warns about arrivals and photos together',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await initializeDateFormatting('ru');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final registry = TrainingTargetRegistry();
      final sandbox = AssemblyTrainingSession(registry: registry);
      addTearDown(sandbox.dispose);
      final api = _TrackRestrictionsApi(
        sandbox.container.read(apiClientProvider),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
            activeClientCodeProvider.overrideWithValue(
              assemblyTrainingClientCode,
            ),
            activeClientCodeIdProvider.overrideWithValue(
              assemblyTrainingClientCodeId,
            ),
            staleDataCacheEnabledProvider.overrideWithValue(false),
            sharedPreferencesProvider.overrideWithValue(prefs),
          ],
          child: const MaterialApp(home: Scaffold(body: TracksScreen())),
        ),
      );
      await tester.pumpAndSettle();
      final notifier = ProviderScope.containerOf(
        tester.element(find.byType(TracksScreen)),
        listen: false,
      ).read(paginatedTracksProvider(assemblyTrainingClientCode));
      expect(notifier.state.error, isNull);
      expect(notifier.state.tracks, hasLength(4));

      Finder card(String code) => find.byWidgetPredicate(
        (widget) =>
            widget is ClientTrackCompactCard && widget.trackNumber == code,
      );
      Finder checkbox(String code) => find.descendant(
        of: card(code),
        matching: find.byKey(const ValueKey('client-track-selection')),
      );
      final returned = card('WITH-RETURN');
      final controller = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView).first)
          .controller!;
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(tester.widget<ClientTrackCompactCard>(returned).selectable, false);
      final scrollToTop = find.byType(ScrollToTopButton);
      expect(
        tester
            .widget<AnimatedOpacity>(
              find.descendant(
                of: scrollToTop,
                matching: find.byType(AnimatedOpacity),
              ),
            )
            .opacity,
        controller.offset > 300 ? 1 : 0,
      );

      final ready = checkbox(assemblyTrainingTrackCodes.first);
      controller.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.ensureVisible(ready);
      await tester.tap(ready);
      await tester.pumpAndSettle();
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.byType(ScrollToTopButton), findsNothing);
      await tester.tap(find.text('Все'));
      await tester.pumpAndSettle();
      final send = find.text('Отправка на сборку (3)');
      expect(send, findsOneWidget);

      await tester.tap(send);
      await tester.pumpAndSettle();
      final warning = find.byType(AssemblySelectionWarningSheet);
      expect(warning, findsOneWidget);
      for (final text in [
        'Приняты сегодня',
        'ARRIVED-TODAY',
        'Ожидают фотоотчёта',
        'WITH-PHOTO',
      ]) {
        expect(
          find.descendant(of: warning, matching: find.text(text)),
          findsOneWidget,
        );
      }
      expect(
        find.descendant(of: warning, matching: find.text('WITH-RETURN')),
        findsNothing,
      );
      expect(find.text('Подождать'), findsOneWidget);
      final warningRect = tester.getRect(warning);
      await tester.tapAt(Offset(warningRect.center.dx, warningRect.top - 8));
      await tester.pumpAndSettle();
      expect(warning, findsNothing);
      expect(send, findsOneWidget);
      expect(api.cancelledRequests, isEmpty);

      await tester.tap(send);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Отменить запрос на фото'));
      await tester.pumpAndSettle();
      expect(api.cancelledRequests, ['/photo-requests/45']);
      expect(find.text('Фотоотчёт закрыт сегодня'), findsOneWidget);
      await tester.tap(find.text('Продолжить без них'));
      await tester.pumpAndSettle();
      expect(warning, findsNothing);
      expect(find.text('Создать сборку'), findsOneWidget);
      expect(find.text('1 трек'), findsOneWidget);
      expect(sandbox.assemblyCreated, false);
      expect(tester.takeException(), isNull);
    },
  );
}
