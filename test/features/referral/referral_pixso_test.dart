import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/branding/company_branding_provider.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/demo_mode_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/partner_registration_codes.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/referral/data/referral_provider.dart';
import 'package:twoalogisticcabineuser/src/features/referral/presentation/referral_panels.dart';
import 'package:twoalogisticcabineuser/src/features/referral/presentation/referral_screen.dart';

import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(AppToast.hide);

  testWidgets('440 px: код, баланс, списки и правила стоят по сетке Pixso', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final router = await _pump(tester, boundary, _ReferralApi());
    await tester.pumpAndSettle();

    expect(
      tester.widget<AppFloatingTopBar>(find.byType(AppFloatingTopBar)).cargo,
      isTrue,
    );
    expect(find.text('2A-DEMO'), findsOneWidget);
    expect(
      tester.getRect(find.byType(ReferralTicket)),
      const Rect.fromLTWH(16, 120, 408, 147),
    );
    expect(
      tester.getRect(find.byType(ReferralBalance)),
      const Rect.fromLTWH(16, 315, 408, 58),
    );
    expect(
      tester.getTopLeft(find.byType(ReferralClients)),
      const Offset(16, 528),
    );
    expect(
      tester.getTopLeft(find.byType(ReferralHistory)),
      const Offset(16, 632),
    );
    await _save(tester, boundary, '4:43906');
    await tester.tap(find.text('Как это работает'));
    await tester.pumpAndSettle();
    expect(find.text('Спишите бонусы'), findsOneWidget);
    expect(
      tester.getRect(find.widgetWithText(OutlinedButton, 'Понятно')),
      const Rect.fromLTWH(16, 882, 408, 52),
    );
    await _save(tester, boundary, '10:125540');
    await tester.tapAt(const Offset(220, 100));
    await tester.pumpAndSettle();
    expect(find.text('Спишите бонусы'), findsNothing);
    await tester.tap(find.byTooltip('Назад'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/');
    expect(tester.takeException(), isNull);
  });

  testWidgets('обмен монет показывает начисление в истории бонусов', (
    tester,
  ) async {
    final api = _ReferralApi()
      ..data = <String, dynamic>{
        ..._populated,
        'transactions': [
          {
            'id': 41,
            'type': 'korobysh_exchange',
            'kgAmount': 1.0,
            'createdAt': '2026-11-26T12:00:00',
          },
        ],
      };
    await _pump(tester, GlobalKey(), api);
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Обмен монет Коробыша'), findsOneWidget);
    expect(find.text('+1 кг'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('заполненные карточки, восемь типов и прокрутка', (tester) async {
    final boundary = GlobalKey();
    final api = _ReferralApi()..data = _populated;
    await _pump(tester, boundary, api);
    await tester.pumpAndSettle();
    expect(find.text('Елена Волкова · VK7MN3'), findsOneWidget);
    expect(find.text('2 оплаченных счёта'), findsOneWidget);
    await _save(tester, boundary, '10:122024');
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(find.text('Бонус за раннюю оплату'), findsOneWidget);
    expect(find.text('Списано администратором'), findsOneWidget);
    expect(find.text('Истёк срок действия'), findsOneWidget);
    expect(find.text('−0,4 кг'), findsNWidgets(2));
    await _save(tester, boundary, '10:122257');
    expect(tester.takeException(), isNull);
  });

  testWidgets('ночная тема и узкая ширина с локалью ZH', (tester) async {
    final boundary = GlobalKey();
    final api = _ReferralApi()..data = _populated;
    await _pump(tester, boundary, api, dark: true);
    await tester.pumpAndSettle();
    await _save(tester, boundary, '10:125918');
    await _pump(
      tester,
      boundary,
      api,
      dark: true,
      width: 320,
      locale: const Locale('zh'),
      textScale: 1.3,
    );
    await tester.pumpAndSettle();
    expect(find.text('推荐计划'), findsOneWidget);
    expect(find.text('3.5 公斤'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'копирование использует реальный код и показывает оба уведомления',
    (tester) async {
      final boundary = GlobalKey();
      await _pump(tester, boundary, _ReferralApi());
      await tester.pumpAndSettle();
      var reject = false;
      Object? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            if (reject) throw PlatformException(code: 'failed');
            copied = (call.arguments as Map)['text'];
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await tester.tap(find.text('Скопировать код'));
      await tester.pumpAndSettle();
      expect(copied, 'K7M4NX');
      expect(find.text('Код скопирован'), findsOneWidget);
      await _save(tester, boundary, '10:125687');
      reject = true;
      AppToast.hide();
      await tester.pump();
      await tester.tap(find.text('Скопировать код'));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось скопировать код'), findsOneWidget);
      await _save(tester, boundary, '10:125802');
      AppToast.hide();
    },
  );

  for (final (error, label, frame) in [
    (
      _failure(DioExceptionType.connectionError),
      'Проверьте подключение к интернету и попробуйте снова.',
      '10:122558',
    ),
    (
      _failure(DioExceptionType.badResponse, status: 500),
      'Попробуйте ещё раз чуть позже.',
      '10:122679',
    ),
    (
      _failure(DioExceptionType.receiveTimeout),
      'Сервер не ответил вовремя. Попробуйте ещё раз.',
      '10:122800',
    ),
  ]) {
    testWidgets('загрузка, ошибка $frame, повтор и недоступный код', (
      tester,
    ) async {
      final boundary = GlobalKey();
      final first = Completer<ReferralData>();
      var reads = 0;
      await _pump(
        tester,
        boundary,
        _ReferralApi(),
        load: () async {
          if (reads++ == 0) return first.future;
          return ReferralData.fromJson({..._empty, 'referralCode': null});
        },
      );
      expect(find.byType(AppSkeleton), findsWidgets);
      expect(
        tester.widget<AppSkeleton>(find.byType(AppSkeleton).first).label,
        'Загружаем данные…',
      );
      await _save(tester, boundary, '10:122443');
      first.completeError(error);
      await tester.pumpAndSettle();
      expect(find.text(label), findsOneWidget);
      await _save(tester, boundary, frame);
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(reads, 2);
      expect(find.text('Код пока недоступен'), findsOneWidget);
      expect(find.text('Скопировать код'), findsNothing);
      await _save(tester, boundary, '10:122921');
    });
  }

  testWidgets('модалка привязки: пустая, фокус, ввод и проверка своего кода', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final api = _ReferralApi();
    await _pump(tester, boundary, api);
    await tester.pumpAndSettle();
    await _openBinding(tester);
    expect(tester.getRect(_bindButton), const Rect.fromLTWH(16, 882, 408, 52));
    expect(tester.widget<FilledButton>(_bindButton).onPressed, isNull);
    await _save(tester, boundary, '10:123584');
    await tester.enterText(find.byType(TextField), 'VK7MN3');
    await tester.pumpAndSettle();
    await _save(tester, boundary, '10:123724');
    tester.view.viewInsets = const FakeViewPadding(bottom: 290);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(_bindButton).dy, lessThanOrEqualTo(666));
    await _save(tester, boundary, '10:123866');
    tester.view.resetViewInsets();
    await tester.enterText(find.byType(TextField), 'k7m4nx');
    await tester.pump();
    await tester.tap(_bindButton);
    await tester.pumpAndSettle();
    expect(find.textContaining('Это ваш код.'), findsOneWidget);
    expect(api.posts, isEmpty);
    await _save(tester, boundary, '10:124363');
    await tester.drag(find.text('Привязать код').first, const Offset(0, 650));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (error, label, frame, dark) in [
    (
      _failure(
        DioExceptionType.badResponse,
        status: 404,
        error: 'Referral code not found',
      ),
      'Код не найден.',
      '10:124219',
      false,
    ),
    (
      _failure(
        DioExceptionType.badResponse,
        status: 404,
        error: 'Referral code not found',
      ),
      'Код не найден.',
      '10:125376',
      true,
    ),
    (
      _failure(DioExceptionType.connectionError),
      'Нет подключения',
      '10:124514',
      false,
    ),
    (
      _failure(DioExceptionType.badResponse, status: 500),
      'Не удалось привязать код',
      '10:125050',
      false,
    ),
  ]) {
    testWidgets('ошибка $frame сохраняет код', (tester) async {
      final boundary = GlobalKey();
      final api = _ReferralApi()..send = () async => throw error;
      await _pump(tester, boundary, api, dark: dark);
      await tester.pumpAndSettle();
      await _openBinding(tester);
      await tester.enterText(find.byType(TextField), 'VK8MN3');
      await tester.pump();
      await tester.tap(_bindButton);
      await tester.pumpAndSettle();
      expect(api.posts, ['VK8MN3']);
      expect(find.textContaining(label), findsOneWidget);
      expect(find.text('VK8MN3'), findsOneWidget);
      await _save(tester, boundary, frame);
    });
  }

  testWidgets(
    'потеря ответа, закрытие и повторное открытие, затем подтверждение без POST',
    (tester) async {
      final boundary = GlobalKey();
      final api = _ReferralApi();
      final response = Completer<void>();
      api.send = () => response.future;
      await _pump(tester, boundary, api);
      await tester.pumpAndSettle();
      await _openBinding(tester);
      await tester.enterText(find.byType(TextField), ' vk7mn3 ');
      await tester.pump();
      await tester.tap(_bindButton);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Привязываем…'), findsOneWidget);
      await _save(tester, boundary, '10:124076');

      response.completeError(_failure(DioExceptionType.receiveTimeout));
      await tester.pumpAndSettle();
      expect(find.text('Проверить статус'), findsOneWidget);
      expect(api.posts, ['VK7MN3']);
      await _save(tester, boundary, '10:124672');
      await tester.tapAt(const Offset(220, 150));
      await tester.pumpAndSettle();
      await _openBinding(tester);
      expect(find.text('Проверить статус'), findsOneWidget);

      api.data = _populated;
      await tester.tap(find.text('Проверить статус'));
      await tester.pumpAndSettle();
      expect(find.text('Реферальный код привязан'), findsOneWidget);
      expect(find.text('Елена Волкова · VK7MN3'), findsOneWidget);
      expect(api.posts, ['VK7MN3']);
      await _save(tester, boundary, '10:125184');
      AppToast.hide();
    },
  );

  testWidgets('уже привязанный код показывает подтверждённое имя и код', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final api = _ReferralApi();
    api.send = () async {
      api.data = _populated;
      throw _failure(
        DioExceptionType.badResponse,
        status: 400,
        error: 'You already have a referrer',
      );
    };
    await _pump(tester, boundary, api);
    await tester.pumpAndSettle();
    await _openBinding(tester);
    await tester.enterText(find.byType(TextField), 'VK7MN3');
    await tester.pump();
    await tester.tap(_bindButton);
    await tester.pumpAndSettle();
    expect(find.text('Код уже привязан'), findsOneWidget);
    await _save(tester, boundary, '10:124822');
    await tester.tap(find.text('Понятно'));
    await tester.pumpAndSettle();
    expect(find.text('Елена Волкова · VK7MN3'), findsOneWidget);
    expect(api.posts.length, 1);
  });

  testWidgets('три шага обучения Pixso', (tester) async {
    final boundary = GlobalKey();
    await _pump(tester, boundary, _ReferralApi(), demo: true);
    for (final (index, frame) in [
      '10:126103',
      '10:126227',
      '10:126352',
    ].indexed) {
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pumpAndSettle();
      expect(find.text('${index + 1} из 3'), findsOneWidget);
      await _save(tester, boundary, frame);
      await tester.tap(find.text(index == 2 ? 'Понятно' : 'Далее'));
      await tester.pumpAndSettle();
    }
    expect(find.text('3 из 3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('регистрация с опциональным кодом по сетке Pixso', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final agent = TextEditingController();
    final referral = TextEditingController(text: 'K7M4NX');
    var submitted = 0;
    var previous = 0;
    addTearDown(agent.dispose);
    addTearDown(referral.dispose);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 956);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => RepaintBoundary(key: boundary, child: child!),
        home: ReferralRegistrationCodes(
          agentCode: agent,
          referralCode: referral,
          partnerLocked: false,
          submitting: false,
          onBack: () => previous++,
          onSubmit: () => submitted++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(TextField).first),
      const Rect.fromLTWH(29, 302, 382, 48),
    );
    expect(
      tester.getRect(find.byType(TextField).last),
      const Rect.fromLTWH(29, 384, 382, 48),
    );
    expect(
      tester.getRect(find.widgetWithText(FilledButton, 'Зарегистрироваться')),
      const Rect.fromLTWH(111, 489, 313, 52),
    );
    await _save(tester, boundary, '10:130934');
    await tester.tap(find.text('Назад'));
    expect(previous, 1);
    await tester.tap(find.text('Зарегистрироваться'));
    expect(submitted, 1);
    expect(referral.text, 'K7M4NX');
  });
}

final _bindButton = find.widgetWithText(FilledButton, 'Привязать код');

Future<void> _openBinding(WidgetTester tester) async {
  await tester.tap(find.text('Вас пригласили?'));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester, GlobalKey key, String frame) =>
    savePixsoRender(tester, key, frame, environmentKey: 'PIXSO20_RENDER_DIR');

DioException _failure(DioExceptionType type, {int? status, String? error}) {
  final options = RequestOptions(path: '/client/referral/link');
  return DioException(
    requestOptions: options,
    type: type,
    response: status == null
        ? null
        : Response(
            requestOptions: options,
            statusCode: status,
            data: {'error': error},
          ),
  );
}

class _ReferralApi extends ApiClient {
  Map<String, dynamic> data = _empty;
  final posts = <String>[];
  Future<void> Function()? send;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/referral');
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: <String, dynamic>{'data': data} as T,
    );
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    expect(path, '/client/referral/link');
    posts.add((data as Map)['code'] as String);
    await send?.call();
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
    );
  }
}

Future<GoRouter> _pump(
  WidgetTester tester,
  GlobalKey boundary,
  _ReferralApi api, {
  Future<ReferralData> Function()? load,
  bool dark = false,
  bool demo = false,
  double width = 440,
  Locale locale = const Locale('ru'),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 956);
  addTearDown(tester.view.reset);
  final preferences = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/referral',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(
        path: '/referral',
        builder: (_, _) => const AppScaffold(
          title: 'Реферальная программа',
          child: ReferralScreen(),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        apiClientProvider.overrideWithValue(api),
        if (demo) demoModeProvider.overrideWith(_Demo.new),
        referralProvider.overrideWith(
          (_) => load?.call() ?? Future.value(ReferralData.fromJson(api.data)),
        ),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        notificationsControllerProvider.overrideWith(_Notifications.new),
        companyNameProvider.overrideWithValue('2A Demo'),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light(),
        darkTheme: AppTheme.darkWithColors(BrandColors.defaultColors),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => RepaintBoundary(
          key: boundary,
          child: MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return router;
}

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['2A-DEMO'], activeCode: '2A-DEMO');
}

class _Demo extends DemoModeNotifier {
  @override
  bool build() => true;
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
}

const _empty = <String, dynamic>{
  'referralCode': 'K7M4NX',
  'referralKgBalance': 0.0,
};

final _populated = <String, dynamic>{
  'referralCode': 'K7M4NX',
  'referralKgBalance': 3.5,
  'referredBy': {
    'id': 71,
    'fullName': 'Елена Волкова',
    'referralCode': 'VK7MN3',
  },
  'referrals': [
    {'id': 1, 'fullName': 'Мария Соколова', 'paidInvoicesCount': 2},
    {'id': 2, 'fullName': 'Илья Котов', 'paidInvoicesCount': 0},
    {'id': 3, 'fullName': 'Анна Морозова', 'paidInvoicesCount': 1},
  ],
  'transactions': [
    for (final (index, (type, amount, day, description, expiry)) in [
      (
        'earned',
        1.5,
        26,
        'Реферал оплатил счёт #СЧ-602',
        '2027-05-26T12:00:00',
      ),
      ('used', 0.5, 24, 'Применено к счёту #СЧ-590', null),
      ('referee_bonus', 0.5, 20, null, '2027-05-20T12:00:00'),
      ('expired', -1, 19, null, null),
      ('admin_credit', 3.4, 18, null, null),
      ('admin_credit', -0.4, 16, null, null),
      ('early_payment_reversal', -0.4, 15, '#СЧ-553', null),
      ('early_payment_bonus', 0.4, 14, '#СЧ-553', null),
    ].indexed)
      {
        'id': index + 1,
        'type': type,
        'kgAmount': amount,
        'description': description,
        'createdAt': '2026-11-${day}T12:00:00',
        'expiresAt': expiry,
      },
  ],
};
