import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';

const _linkedClient = '2A-LINKED';
const _otherClient = '2A-OTHER';
const _linkedAssembly = 'SB-2026-6911';
const _otherAssembly = 'SB-2026-6912';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 7,
    userDomain: 'client.test',
    clientData: {
      'codes': [_linkedClient, _otherClient],
    },
  );
}

class _Api extends ApiClient {
  final trackQueries = <Map<String, dynamic>>[];
  final groupedCodes = <String>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    Map<String, dynamic> payload = {'data': []};
    if (path == '/tracks') trackQueries.add(queryParameters!);
    if (queryParameters?['clientCode'] case final String clientCode
        when path == '/tracks' &&
            queryParameters?['includeBoxOnlyAssemblies'] == 'true') {
      groupedCodes.add(clientCode);
      final isLinked = clientCode == _linkedClient;
      payload = {
        'data': [],
        'boxOnlyAssemblies': [
          {
            'id': isLinked ? 6911 : 6912,
            'number': isLinked ? _linkedAssembly : _otherAssembly,
            'status': 'shipped',
            'statusName': 'Отправлена',
            'trackCount': 0,
            'createdAt': '2026-11-14T12:00:00Z',
            'boxes': [
              {'id': 11, 'number': 1, 'weight': 1},
            ],
          },
        ],
        'total': 1,
        'nextSkip': 1,
        'hasMore': false,
      };
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: payload as T,
    );
  }
}

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  for (final startingCode in [_linkedClient, _otherClient]) {
    testWidgets(
      'manual selection wins after an assembly link opened from $startingCode',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({
          'active_client_code:client.test:7': startingCode,
        });
        final prefs = await SharedPreferences.getInstance();
        final api = _Api();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              staleDataCacheEnabledProvider.overrideWithValue(false),
              apiClientProvider.overrideWithValue(api),
              authProvider.overrideWith(_Auth.new),
              brandColorsProvider.overrideWithValue(BrandColors.defaultColors),
              trackStatusesProvider.overrideWith((_) async => []),
              assemblyStatusesProvider.overrideWith((_) async => []),
            ],
            child: const MaterialApp(
              locale: Locale('ru'),
              supportedLocales: [Locale('ru')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              home: Scaffold(
                body: TracksScreen(
                  initialAssemblyId: 6911,
                  initialClientCode: _linkedClient,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final container = ProviderScope.containerOf(
          tester.element(find.byType(TracksScreen)),
        );
        expect(container.read(activeClientCodeProvider), _linkedClient);
        expect(find.text(_linkedAssembly), findsOneWidget);
        expect(
          api.trackQueries.where(
            (q) => q['includeBoxOnlyAssemblies'] != 'true',
          ),
          isEmpty,
        );
        expect(find.text(_otherAssembly), findsNothing);

        await container
            .read(clientCodesControllerProvider.notifier)
            .selectClient(_otherClient);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump();
        expect(container.read(activeClientCodeProvider), _otherClient);
        expect(api.groupedCodes.last, _otherClient);
        expect(find.text(_otherAssembly), findsOneWidget);
        expect(find.text(_linkedAssembly), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      },
    );
  }
}
