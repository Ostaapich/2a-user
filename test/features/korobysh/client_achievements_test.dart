import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/client_achievements.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_album.dart';
import 'package:twoalogisticcabineuser/src/features/loyalty/data/client_loyalty_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/profile_screen.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 1,
    clientData: {
      'agentId': 4,
      'codes': [
        {'id': 11, 'code': 'A'},
        {'id': 22, 'code': 'B'},
      ],
    },
  );

  void changeAccount() => state = state.copyWith(clientId: 2);
  void signOut() => state = const AuthState(isLoading: false);
}

class _Codes extends ClientCodesController {
  @override
  ClientCodesState build() =>
      const ClientCodesState(codes: ['A', 'B'], activeCode: 'A');

  void change(String code) =>
      state = AsyncData(build().copyWith(activeCode: code));
}

class _Api extends Fake implements ApiClient {
  final calls = <int>[];
  final requests = <Completer<Object>>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expectSync(path, '/client/korobysh/stats');
    expectSync(queryParameters?.keys, ['clientCodeId']);
    calls.add(queryParameters!['clientCodeId'] as int);
    final request = Completer<Object>();
    requests.add(request);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: await request.future as T,
    );
  }

  void complete(int index, int grams, {int? id}) => requests[index].complete({
    'clientCodeId': id ?? calls[index],
    'shippedGrams': grams,
    'shipments': 1,
    'tracks': 2,
    'received': 3,
    'photos': 1,
  });
}

Future<ProviderContainer> _open(
  WidgetTester tester,
  _Api api, {
  bool profile = false,
  bool zh = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(320, 568);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        authProvider.overrideWith(_Auth.new),
        sharedPreferencesProvider.overrideWithValue(preferences),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        clientProfileProvider.overrideWith(
          (_) async => ClientProfile.fromJson({'id': 1, 'fullName': 'Test'}),
        ),
        clientLoyaltyProvider.overrideWith((_) async => null),
        postOverviewProvider.overrideWith((_) async => {}),
      ],
      child: MaterialApp(
        locale: Locale(zh ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: profile
              ? const ProfileScreen()
              : const ClientAchievementsSheet(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
}

void main() {
  testWidgets(
    'Stats deadline leaves all goals usable and a late response cannot replace a retry',
    (tester) async {
      final api = _Api();
      await _open(tester, api);
      expect(find.byType(FreightGoals), findsOneWidget);
      await tester.pump(const Duration(seconds: 11));
      await tester.pumpAndSettle();
      expect(find.text('Превышено время ожидания'), findsOneWidget);
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      api.complete(1, 10000);
      await tester.pumpAndSettle();
      api.complete(0, 20000);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FreightAlbum>(find.byType(FreightAlbum))
            .progress
            .shippedGrams,
        10000,
      );
      expect(api.calls, [11, 11]);
    },
  );
  for (final (status, title, retry) in [
    (401, 'Ошибка авторизации', false),
    (403, 'Нет доступа к достижениям', false),
    (404, 'Достижения пока недоступны', true),
    (500, 'Ошибка сервера', true),
  ]) {
    testWidgets('HTTP $status has an appropriate localized recovery', (
      tester,
    ) async {
      final api = _Api();
      await _open(tester, api);
      final request = RequestOptions(path: '/client/korobysh/stats');
      api.requests.single.completeError(
        DioException(
          type: DioExceptionType.badResponse,
          requestOptions: request,
          response: Response<Object>(
            requestOptions: request,
            statusCode: status,
            data: {'error': 'internal detail'},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(title), findsOneWidget);
      if (status == 404) {
        expect(find.textContaining('выберите доступный код'), findsNothing);
        expect(find.textContaining('Статистика по грузам'), findsOneWidget);
        expect(find.byType(FreightGoals), findsOneWidget);
        await tester.tap(find.text('Вес отправок'));
        await tester.pumpAndSettle();
        expect(find.text('Центнер мелочей'), findsOneWidget);
        expect(find.text('100 кг'), findsOneWidget);
        expect(find.textContaining('0 /'), findsNothing);
        expect(find.textContaining('Получено'), findsNothing);
      }
      expect(find.text('Повторить'), retry ? findsOneWidget : findsNothing);
      expect(find.byType(FreightAlbum), findsNothing);
      expect(find.textContaining('internal detail'), findsNothing);
      expect(api.calls, [11]);
    });
  }

  testWidgets('Only a code-specific 404 asks to change the selected code', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api);
    final request = RequestOptions(path: '/client/korobysh/stats');
    api.requests.single.completeError(
      DioException(
        type: DioExceptionType.badResponse,
        requestOptions: request,
        response: Response<Object>(
          requestOptions: request,
          statusCode: 404,
          data: {'code': 'client_code_not_found'},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('выберите доступный код'), findsOneWidget);
    expect(find.text('Повторить'), findsNothing);
    expect(find.byType(FreightAlbum), findsNothing);
  });

  testWidgets('Profile loads no achievements before opt-in and a tap', (
    tester,
  ) async {
    final api = _Api();
    await _open(tester, api, profile: true);
    expect(find.text('Мой склад'), findsOneWidget);
    final link = find.text('Достижения');
    expect(api.calls, isEmpty);
    if (!const bool.fromEnvironment('KOROBYSH_ACHIEVEMENTS')) {
      expect(link, findsNothing);
      return;
    }
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(api.calls, [11]);
    api.complete(0, 10000);
    await tester.pumpAndSettle();
    expect(find.byType(FreightAlbum), findsOneWidget);
    expect(find.text('Код клиента · A'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(FreightAlbum), findsNothing);
  });

  testWidgets(
    'Switch and logout hide stale values, even if an old GET completes last',
    (tester) async {
      final api = _Api();
      final scope = await _open(tester, api);
      final auth = scope.read(authProvider.notifier) as _Auth;
      final codes =
          scope.read(clientCodesControllerProvider.notifier) as _Codes;
      final album = find.byType(FreightAlbum);
      expect(api.calls, [11]);
      api.complete(0, 9999);
      await tester.pumpAndSettle();
      expect(tester.widget<FreightAlbum>(album).progress.shippedGrams, 9999);
      codes.change('B');
      await tester.pumpAndSettle();
      expect(album, findsNothing);
      expect(find.byType(FreightGoals), findsOneWidget);
      auth.changeAccount();
      await tester.pumpAndSettle();
      expect(api.calls, [11, 22, 22]);
      api.complete(2, 150000);
      await tester.pumpAndSettle();
      api.complete(1, 10);
      await tester.pumpAndSettle();
      expect(tester.widget<FreightAlbum>(album).progress.shippedGrams, 150000);
      expect(find.text('Код клиента · B'), findsOneWidget);
      await tester.tap(find.byTooltip('Обновить'));
      await tester.pumpAndSettle();
      expect(album, findsNothing);
      expect(api.calls, [11, 22, 22, 22]);
      auth.signOut();
      api.complete(3, 200000);
      await tester.pumpAndSettle();
      expect(album, findsNothing);
      expect(api.calls, hasLength(4));
    },
  );

  testWidgets(
    'Wrong code and offline responses never become demo or zero progress',
    (tester) async {
      final api = _Api();
      await _open(tester, api, zh: true);
      api.complete(0, 10, id: 22);
      await tester.pumpAndSettle();
      expect(find.text('成就暂不可用'), findsOneWidget);
      expect(find.byType(FreightAlbum), findsNothing);
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();
      api.requests[1].completeError(
        DioException(
          type: DioExceptionType.connectionError,
          requestOptions: RequestOptions(path: '/client/korobysh/stats'),
          message: 'private transport detail',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('无网络连接'), findsOneWidget);
      expect(find.textContaining('private transport detail'), findsNothing);
      expect(api.calls, [11, 11]);
      await tester.tap(find.text('重试'));
      await tester.pumpAndSettle();
      api.complete(2, 200000);
      await tester.pumpAndSettle();
      expect(find.text('已获得'), findsOneWidget);
      expect(find.byType(FreightAlbum), findsOneWidget);
    },
  );
}
