import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_appearance_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_interface_style_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_theme_mode_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_screen.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/initial_appearance_picker.dart';
import 'package:twoalogisticcabineuser/src/features/news/data/news_provider.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/rules/data/client_terms_provider.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() =>
      const AuthState(isLoading: false, isLoggedIn: true, clientId: 17);
  void switchClient(int id) =>
      state = AuthState(isLoading: false, isLoggedIn: true, clientId: id);
}

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: [], activeCode: null);
}

class _Server extends ApiClient {
  String revision = List.filled(64, 'a').join();
  String content = 'Exact original published text';
  bool accepted = false;
  int gets = 0, posts = 0;
  bool failNextAccept = false;
  bool loseNextAcceptanceResponse = false;
  bool legacyResponse = false;
  Completer<void>? acceptBarrier;
  int currentClientId = 17;
  final bodies = <Map<String, dynamic>>[];
  Map<String, dynamic> bundle() => {
    'clientId': currentClientId,
    'agentId': 9,
    if (!legacyResponse) 'acceptanceVersion': 2,
    'available': true,
    'revision': revision,
    'accepted': accepted,
    'acceptedAt': accepted ? '2026-11-10T01:00:00.000Z' : null,
    'rules': [
      {
        'id': 1,
        'agentId': 9,
        'title': 'Published document',
        'content': content,
        'sortOrder': 1,
        'updatedAt': '2026-11-10T00:00:00.000Z',
      },
      {
        'id': 2,
        'agentId': 9,
        'title': 'Публичная оферта',
        'content': 'Published offer',
        'sortOrder': 2,
        'updatedAt': '2026-11-10T00:00:00.000Z',
      },
    ],
  };
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/client/terms') throw StateError('Unexpected $path');
    expect(queryParameters, {'acceptanceVersion': 2});
    gets++;
    return Response<T>(
      data: bundle() as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path != '/client/terms/accept') throw StateError('Unexpected $path');
    posts++;
    final body = Map<String, dynamic>.from(data as Map);
    bodies.add(body);
    final request = RequestOptions(path: path);
    if (failNextAccept) {
      failNextAccept = false;
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.connectionError,
      );
    }
    if (acceptBarrier != null) {
      await acceptBarrier!.future;
    }
    final code = body['expectedClientId'] != currentClientId
        ? 'ACCOUNT_CHANGED'
        : body['revision'] != revision
        ? 'TERMS_VERSION_CHANGED'
        : null;
    if (code != null) {
      throw DioException(
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: 409,
          data: {'code': code},
        ),
        type: DioExceptionType.badResponse,
      );
    }
    accepted = true;
    if (loseNextAcceptanceResponse) {
      loseNextAcceptanceResponse = false;
      throw DioException(
        requestOptions: request,
        type: DioExceptionType.receiveTimeout,
      );
    }
    return Response<T>(
      data:
          {
                'clientId': currentClientId,
                'agentId': 9,
                'acceptanceVersion': 2,
                'revision': revision,
                'accepted': true,
                'acceptedAt': '2026-11-10T01:00:00.000Z',
              }
              as T,
      statusCode: 200,
      requestOptions: request,
    );
  }
}

Future<ProviderContainer> _pump(WidgetTester tester, _Server server) async {
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      hadClientAccountAtLaunchProvider.overrideWithValue(
        hasPreviouslySignedIn(prefs),
      ),
      authProvider.overrideWith(_Auth.new),
      clientAgentIdProvider.overrideWithValue(9),
      activeClientCodeProvider.overrideWithValue(null),
      clientCodesControllerProvider.overrideWith(_Codes.new),
      clientProfileProvider.overrideWith((_) async => null),
      apiClientProvider.overrideWithValue(server),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: Scaffold(body: HomeScreen())),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({'terms_accepted': true}));

  testWidgets('offers appearance once after an existing client updates', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'is_logged_in': true,
      'app_appearance': 'strict:light:true',
    });
    final server = _Server()..accepted = true;
    var container = await _pump(tester, server);
    final picker = find.byType(InitialAppearancePicker);
    expect(picker, findsOneWidget);
    expect(find.text('Стиль и тему можно изменить в профиле.'), findsOneWidget);
    expect(find.text('Строгий'), findsOneWidget);
    expect(find.text('Светлая'), findsOneWidget);
    expect(find.text('Авто'), findsOneWidget);
    await _tapText(tester, 'Бабл');
    await _tapText(tester, 'Тёмная');
    await _tapText(tester, 'Продолжить');
    expect(picker, findsNothing);
    expect(container.read(appInterfaceStyleProvider), AppInterfaceStyle.bubble);
    expect(container.read(appThemeModeProvider), ThemeMode.dark);
    expect(server.posts, 0);

    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await (await SharedPreferences.getInstance()).reload();
    container = await _pump(tester, server);
    expect(picker, findsNothing);
    expect(container.read(appInterfaceStyleProvider), AppInterfaceStyle.bubble);
    expect(container.read(appThemeModeProvider), ThemeMode.dark);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets('an updated client can keep the existing appearance', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'last_company_domain': 'cargo.test',
      'app_interface_style': 'bubble',
      'app_theme_mode': 'dark',
    });
    final server = _Server()..accepted = true;
    var container = await _pump(tester, server);
    final picker = find.byType(InitialAppearancePicker);
    expect(picker, findsOneWidget);
    await _tapText(tester, 'Строгий');
    await _tapText(tester, 'Авто');
    await _tapText(tester, 'Оставить как есть');
    expect(picker, findsNothing);
    expect(container.read(appInterfaceStyleProvider), AppInterfaceStyle.bubble);
    expect(container.read(appThemeModeProvider), ThemeMode.dark);

    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    await (await SharedPreferences.getInstance()).reload();
    container = await _pump(tester, server);
    expect(picker, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets('a new installation does not offer an update on its second run', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final server = _Server()..accepted = true;
    var container = await _pump(tester, server);
    expect(find.byType(InitialAppearancePicker), findsNothing);
    await (await SharedPreferences.getInstance()).setBool('is_logged_in', true);

    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    container = await _pump(tester, server);
    expect(find.byType(InitialAppearancePicker), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'reads exact server bundle, conflicts refresh explicitly, offline never accepts, next device sees server audit',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final server = _Server();
      var container = await _pump(tester, server);
      expect(
        find.text('Принять'),
        findsOneWidget,
      ); // Legacy local true is ignored.
      expect(find.text('Правила и оферта'), findsOneWidget);
      expect(
        find.text('Перед началом работы ознакомьтесь с офертой и правилами.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Нажимая «Принять», вы подтверждаете, что ознакомились и согласны с правилами оказания услуг и офертой.',
        ),
        findsOneWidget,
      );
      await _tapText(tester, 'Открыть правила');
      await tester.pumpAndSettle();
      server.revision = List.filled(64, 'b').join();
      server.content = 'New published source text';
      expect(find.text('Exact original published text'), findsOneWidget);
      expect(find.text('Published offer'), findsOneWidget);
      expect(find.text('New published source text'), findsNothing);
      expect(server.gets, 1);
      await tester.tap(find.byTooltip('Закрыть правила'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Принять'));
      await _tapText(tester, 'Принять');
      await tester.pumpAndSettle();
      expect(server.accepted, false);
      expect(find.text('Обновить документы'), findsOneWidget);
      await _tapText(tester, 'Обновить документы');
      await tester.pumpAndSettle();
      expect(server.gets, 2);
      expect(find.text('Принять'), findsOneWidget);
      await _tapText(tester, 'Открыть правила');
      expect(find.text('New published source text'), findsOneWidget);
      expect(find.text('Exact original published text'), findsNothing);
      await tester.tap(find.byTooltip('Закрыть правила'));
      await tester.pumpAndSettle();

      server.failNextAccept = true;
      await _tapText(tester, 'Принять');
      await tester.pumpAndSettle();
      expect(
        find.textContaining('на сервере. Проверьте соединение'),
        findsOneWidget,
      );
      expect(server.accepted, false);
      expect(find.byType(InitialAppearancePicker), findsNothing);
      await _tapText(tester, 'Принять');
      await tester.pumpAndSettle();
      expect(server.accepted, true);
      expect(find.text('Принять'), findsNothing);
      expect(find.byType(InitialAppearancePicker), findsOneWidget);
      await _tapText(tester, 'Бабл');
      await _tapText(tester, 'Тёмная');
      await _tapText(tester, 'Продолжить');
      expect(find.byType(InitialAppearancePicker), findsNothing);
      expect(
        container.read(appInterfaceStyleProvider),
        AppInterfaceStyle.bubble,
      );
      expect(container.read(appThemeModeProvider), ThemeMode.dark);
      expect(server.bodies.last, {
        'revision': server.revision,
        'expectedClientId': 17,
        'expectedAgentId': 9,
        'acceptanceVersion': 2,
      });
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      container = await _pump(tester, server);
      expect(find.byType(InitialAppearancePicker), findsNothing);
      expect(
        container.read(appInterfaceStyleProvider),
        AppInterfaceStyle.bubble,
      );
      expect(container.read(appThemeModeProvider), ThemeMode.dark);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();

      SharedPreferences.setMockInitialValues(
        {},
      ); // A different device has no local audit.
      container = await _pump(tester, server);
      expect(find.text('Принять'), findsNothing);
      expect(find.byType(InitialAppearancePicker), findsNothing);
      expect(find.text('Повторить проверку правил'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );
  testWidgets('checks the saved date if the acceptance response is lost', (
    tester,
  ) async {
    final server = _Server()..loseNextAcceptanceResponse = true;
    var container = await _pump(tester, server);
    await _tapText(tester, 'Принять');
    expect(server.posts, 1);
    expect(server.gets, 2);
    expect(server.accepted, isTrue);
    expect(find.text('Принять'), findsNothing);
    expect(find.byType(InitialAppearancePicker), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
    container = await _pump(tester, server);
    expect(find.byType(InitialAppearancePicker), findsOneWidget);
    expect(find.text('Принять'), findsNothing);
    await _tapText(tester, 'Продолжить');
    expect(find.byType(InitialAppearancePicker), findsNothing);
    expect(container.read(appInterfaceStyleProvider), AppInterfaceStyle.strict);
    expect(container.read(appThemeModeProvider), ThemeMode.system);
    expect(server.posts, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  test('a legacy server response cannot count as offer acceptance', () async {
    final server = _Server()
      ..legacyResponse = true
      ..accepted = true;
    await expectLater(
      ClientTermsService(server).fetch(clientId: 17, agentId: 9),
      throwsFormatException,
    );
    expect(server.posts, 0);
  });
  testWidgets(
    'account switch while acceptance is in flight cannot accept for the new owner',
    (tester) async {
      final server = _Server()..acceptBarrier = Completer<void>();
      final container = await _pump(tester, server);
      await _tapText(tester, 'Принять');
      await tester.pump();
      server.currentClientId = 18;
      (container.read(authProvider.notifier) as _Auth).switchClient(18);
      server.acceptBarrier!.complete();
      await tester.pumpAndSettle();
      expect(server.posts, 1);
      expect(server.bodies.single['expectedClientId'], 17);
      expect(server.accepted, false);
      expect(find.text('Принять'), findsOneWidget);
      expect(find.byType(InitialAppearancePicker), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  test(
    'old modal with new same-agent account token is rejected by optimistic owner guard',
    () async {
      final server = _Server();
      final service = ClientTermsService(server);
      final old = await service.fetch(clientId: 17, agentId: 9);
      server.currentClientId = 18;
      await expectLater(
        service.accept(old),
        throwsA(isA<TermsAccountChanged>()),
      );
      expect(server.accepted, false);
      await expectLater(
        service.fetch(clientId: 17, agentId: 9),
        throwsA(isA<TermsAccountChanged>()),
      );
    },
  );

  testWidgets('switching accounts pauses an unconfirmed appearance choice', (
    tester,
  ) async {
    final server = _Server();
    final container = await _pump(tester, server);
    final auth = container.read(authProvider.notifier) as _Auth;
    final picker = find.byType(InitialAppearancePicker);
    await _tapText(tester, 'Принять');
    expect(picker, findsOneWidget);

    server.currentClientId = 18;
    auth.switchClient(18);
    await tester.pumpAndSettle();
    expect(picker, findsNothing);
    expect(find.text('Принять'), findsNothing);

    server.currentClientId = 17;
    auth.switchClient(17);
    await tester.pumpAndSettle();
    expect(picker, findsOneWidget);
    expect(server.posts, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });
}
