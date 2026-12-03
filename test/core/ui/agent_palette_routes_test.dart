import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/router.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/agent_palette.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';

class _Auth extends AuthNotifier {
  _Auth(this.preset);

  final int preset;

  @override
  AuthState build() => AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 14,
    clientData: {
      'agent': {
        'id': 6,
        'colorPrimary': '#AA5511',
        'colorSecondary': '#102030',
        'clientThemePreset': preset,
      },
    },
  );
}

class _OfflineApi extends ApiClient {
  @override
  Future<bool> hasTokenAsync() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    throw _offline(path);
  }

  @override
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => throw _offline(path);

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async => throw _offline(path);

  DioException _offline(String path) => DioException(
    requestOptions: RequestOptions(path: path),
    type: DioExceptionType.connectionError,
  );
}

const _sections = [
  '/',
  '/photos',
  '/tracks',
  '/invoices',
  '/support',
  '/payment-chat',
  '/profile',
  '/profile/notifications',
  '/profile/loyalty',
  '/news',
  '/rules',
  '/training',
  '/tariffs',
  '/calculator',
  '/search-nocode',
  '/self-buyout',
  '/purchase-blanks',
  '/shop',
  '/shop/favorites',
  '/shop/basket',
  '/shop/orders',
  '/shop/support',
  '/shop/cart',
  '/shop/purchases',
  '/shop/purchases/14',
  '/shop/products/1688/1234',
  '/shop/orders/14',
  '/referral',
  '/partner-program',
  '/sp-finance',
  '/sp-finance/purchases/14',
  '/sp-finance/customers',
  '/sp-finance/products',
  '/sp-finance/analytics',
  '/sp-finance/defaults',
  '/purchase-blanks/14',
  '/news/test-article',
  '/rules/test-article',
];

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
  });

  for (var id = 1; id <= 6; id++) {
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      for (final style in AppInterfaceStyle.values) {
        testWidgets(
          '${style.name} preset $id $mode opens every client section offline',
          (tester) async {
            SharedPreferences.setMockInitialValues({});
            final preferences = await SharedPreferences.getInstance();
            final dark = mode == ThemeMode.dark;
            tester.view.physicalSize = Size(dark ? 320 : 440, 956);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            final container = ProviderContainer(
              retry: (_, _) => null,
              overrides: [
                authProvider.overrideWith(() => _Auth(id)),
                sharedPreferencesProvider.overrideWithValue(preferences),
                apiClientProvider.overrideWithValue(_OfflineApi()),
                clientProfileProvider.overrideWithValue(const AsyncData(null)),
              ],
            );
            final router = container.read(routerProvider);
            addTearDown(container.dispose);
            final appearance = container.read(brandColorsProvider);
            expect(appearance.themePreset, id);
            final background = switch ((style, id)) {
              (AppInterfaceStyle.bubble, 6) => Color(
                dark ? 0xFF08172B : 0xFFEAF2FF,
              ),
              (AppInterfaceStyle.bubble, _) => Color(
                dark ? 0xFF111B2B : 0xFFEAF0F8,
              ),
              _ => AgentPalette.forPreset(
                id,
                dark ? Brightness.dark : Brightness.light,
              )!.background,
            };

            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: MaterialApp.router(
                  routerConfig: router,
                  locale: Locale(dark ? 'zh' : 'ru'),
                  supportedLocales: const [Locale('ru'), Locale('zh')],
                  localizationsDelegates: GlobalMaterialLocalizations.delegates,
                  theme: AppTheme.lightWithColors(appearance, style: style),
                  darkTheme: AppTheme.darkWithColors(appearance, style: style),
                  themeMode: mode,
                ),
              ),
            );
            for (final route in _sections) {
              router.go(route);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 600));
              await tester.pump();
              expect(router.routeInformationProvider.value.uri.path, route);
              final screen = find.byType(Scaffold).hitTestable().first;
              expect(screen, findsOneWidget, reason: route);
              final context = tester.element(screen);
              expect(
                AgentPalette.of(context)?.background,
                background,
                reason: route,
              );
              expect(AppInterfaceStyle.of(context), style, reason: route);
              expect(tester.takeException(), isNull, reason: route);
            }
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump(const Duration(seconds: 30));
          },
        );
      }
    }
  }
}
