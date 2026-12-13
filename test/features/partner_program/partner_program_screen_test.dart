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
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/demo_mode_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/data/client_partner_program_provider.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/presentation/partner_program_screen.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/presentation/partner_program_sections.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  setUp(() {
    SharedPreferences.setMockInitialValues({'tutorial_partner_program': true});
  });

  test('разбирает статистику и выплаты без потери валюты', () {
    final program = ClientPartnerProgramData.fromJson(_programJson);

    expect(program.registeredCount, 9);
    expect(program.awaitingWeightKg, 45.75);
    expect(program.paidWeightKg, 18.25);
    expect(program.availableUsd, 12.5);
    expect(program.payableUsd, 17.5);
    expect(program.paidUsd, 20);
    expect(program.payouts.single.paidAmountUsd, 20);
  });

  test('считает доступную выплату как available плюс reserved без payable', () {
    final json = Map<String, dynamic>.from(_programJson);
    json['totals'] = Map<String, dynamic>.from(
      _programJson['totals'] as Map<String, dynamic>,
    )..remove('payableUsd');

    final program = ClientPartnerProgramData.fromJson(json);

    expect(program.availableUsd, 12.5);
    expect(program.reservedUsd, 5);
    expect(program.payableUsd, 17.5);
  });

  for (final active in [false, true]) {
    testWidgets('Pixso 21 at 440 px with invite=$active', (tester) async {
      final boundary = GlobalKey();
      final router = await _pumpProgram(
        tester,
        () async => _referenceProgram(active),
        boundary: boundary,
      );
      await tester.pumpAndSettle();

      final topBar = find.byType(AppFloatingTopBar);
      expect(tester.widget<AppFloatingTopBar>(topBar).cargo, isTrue);
      expect(find.text('2A-DEMO'), findsOneWidget);
      expect(find.byTooltip('Назад'), findsOneWidget);
      final summary = find.byType(PartnerProgramSummary);
      expect(tester.getTopLeft(summary), const Offset(16, 120));
      expect(tester.getSize(summary), Size(408, active ? 209 : 167));
      expect(
        tester.getTopLeft(find.byType(PartnerProgramResults)),
        Offset(16, active ? 342 : 300),
      );
      expect(
        tester.getTopLeft(find.byType(PartnerProgramHistory)),
        Offset(16, active ? 562 : 520),
      );

      expect(
        tester.getBottomLeft(find.byType(PartnerProgramHistory)).dy,
        active ? 630 : 620,
      );

      if (active) {
        expect(find.text(r'$42,00 · ожидает выплаты'), findsOneWidget);
        expect(find.text('2a-demo.example/partner/DEMO'), findsOneWidget);
        final inviteTarget = find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'partner.invite',
        );
        final copy = find.widgetWithText(OutlinedButton, 'Скопировать');
        final share = find.widgetWithText(OutlinedButton, 'Поделиться');
        expect(tester.getRect(inviteTarget), tester.getRect(copy));
        expect(tester.getRect(copy), const Rect.fromLTWH(28, 271, 188, 48));
        expect(tester.getRect(share), const Rect.fromLTWH(224, 271, 188, 48));
        expect(find.textContaining('Ноябрь 2026'), findsOneWidget);
      } else {
        expect(find.text(r'$0,00'), findsNWidgets(2));
        expect(find.text('Ссылка пока не сформирована'), findsOneWidget);
        expect(find.text('Не назначен'), findsOneWidget);
        expect(find.text('Уточните у менеджера'), findsOneWidget);
        expect(find.text('Выплат пока нет'), findsOneWidget);
        expect(find.text('Поделиться'), findsNothing);
      }
      expect(tester.takeException(), isNull);
      await savePixsoRender(
        tester,
        boundary,
        active ? '4:3629316' : '4:43988',
        environmentKey: 'PIXSO21_RENDER_DIR',
      );
      if (!active) {
        await tester.tap(find.text('Ссылка пока не сформирована'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/support');
      } else {
        await tester.tap(find.text('Ноябрь 2026'));
        await tester.pumpAndSettle();
        expect(find.text('Выплата за период'), findsOneWidget);
        expect(find.text('Ожидает выплаты'), findsOneWidget);
        await tester.tap(find.text('Понятно'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Назад'));
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/');
      }
    });
  }

  testWidgets('копирует полный URL и передаёт его в системное меню iPad', (
    tester,
  ) async {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final shares = <Map>[];
    String? copied;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      shares.add(call.arguments as Map);
      return 'dev.fluttercommunity.plus/share/unavailable';
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(SystemChannels.platform, null);
      messenger.setMockMethodCallHandler(shareChannel, null);
    });
    await _pumpProgram(
      tester,
      () async => _referenceProgram(true),
      size: const Size(768, 1000),
    );
    await tester.pumpAndSettle();

    const fullUrl = 'https://2a-demo.example/partner/DEMO';
    await tester.tap(find.text('Скопировать'));
    await tester.pumpAndSettle();
    expect(copied, fullUrl);
    expect(find.text('Ссылка скопирована'), findsOneWidget);

    copied = null;
    await tester.tap(find.text('Поделиться'));
    await tester.pumpAndSettle();
    expect(
      shares.single['text'],
      'Зарегистрируйтесь по моей партнёрской ссылке.\n$fullUrl',
    );
    expect(shares.single['subject'], 'Приглашение в приложение');
    expect(shares.single['originWidth'], greaterThan(0));
    expect(shares.single['originHeight'], greaterThan(0));
    expect(copied, fullUrl);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('адаптирует длинные данные и несколько выплат на 320 px', (
    tester,
  ) async {
    final program = ClientPartnerProgramData.fromJson({
      ..._programJson,
      'invite': {
        'url':
            'https://cabinet.example/partner/${List.filled(12, 'LONGCODE').join()}',
      },
      'rule': {'rateUsdPerKg': '0.2535'},
      'settlements': [
        ..._programJson['settlements'] as List,
        {
          'id': 8,
          'periodFrom': '2026-07-04T00:00:00.000Z',
          'periodTo': '2026-07-09T00:00:00.000Z',
          'status': 'voided',
          'payableAmountUsd': '11.25',
        },
      ],
    });
    await _pumpProgram(
      tester,
      () async => program,
      size: const Size(320, 690),
      theme: ThemeMode.dark,
      locale: const Locale('zh'),
      textScale: 1.35,
    );
    await tester.pumpAndSettle();
    expect(find.text('合作伙伴计划'), findsOneWidget);
    expect(find.text('可提现金额'), findsOneWidget);
    expect(find.text(r'$17.50'), findsOneWidget);
    expect(find.text('分享'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(r'$11.25'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('已支付'), findsNWidgets(2));
    expect(find.text('已取消'), findsOneWidget);
    expect(find.text(r'$0.2535 / 公斤'), findsOneWidget);
    expect(find.text('7月4–8日'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('история и все четыре состояния выплаты из Pixso', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final program = _historyProgram();
    await _pumpProgram(tester, () async => program, boundary: boundary);
    await tester.pumpAndSettle();
    await savePixsoRender(
      tester,
      boundary,
      '10:126476',
      environmentKey: 'PIXSO21_RENDER_DIR',
    );

    for (final (period, status, dateRange, frame) in [
      (
        'Ноябрь 2026',
        'Ожидает выплаты',
        '01.11.2026 — 30.11.2026',
        '10:127789',
      ),
      ('Октябрь 2026', 'Выплачено', '01.10.2026 — 31.10.2026', '10:127977'),
      ('18–30 сентября', 'Отменено', '18.09.2026 — 30.09.2026', '10:128165'),
      (
        '1–17 сентября',
        'Статус уточняется',
        '01.09.2026 — 17.09.2026',
        '10:128350',
      ),
    ]) {
      final row = find.text(period);
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Выплата за период'), findsOneWidget);
      expect(find.text(status), findsWidgets);
      expect(find.text(dateRange), findsOneWidget);
      expect(
        find.text('Дата выплаты'),
        status == 'Выплачено' ? findsOneWidget : findsNothing,
      );
      if (status == 'Выплачено') {
        expect(find.text('05.11.2026'), findsOneWidget);
      }
      await savePixsoRender(
        tester,
        boundary,
        frame,
        environmentKey: 'PIXSO21_RENDER_DIR',
      );
      if (status == 'Отменено') {
        await tester.tapAt(const Offset(220, 100));
      } else {
        await tester.tap(find.text('Понятно'));
      }
      await tester.pumpAndSettle();
      expect(find.text('Выплата за период'), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('деморежим показывает три подсказки и запоминает просмотр', (
    tester,
  ) async {
    final boundary = GlobalKey();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('tutorial_partner_program');
    await _pumpProgram(
      tester,
      () async => _referenceProgram(true),
      boundary: boundary,
      demo: true,
    );
    await tester.pumpAndSettle();
    for (final (index, frame) in [
      '10:128504',
      '10:128600',
      '10:128696',
    ].indexed) {
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pumpAndSettle();
      expect(find.text('${index + 1} из 3'), findsOneWidget);
      await savePixsoRender(
        tester,
        boundary,
        frame,
        environmentKey: 'PIXSO21_RENDER_DIR',
      );
      await tester.tap(find.text(index == 2 ? 'Понятно' : 'Далее'));
      await tester.pumpAndSettle();
    }
    expect(prefs.getBool('tutorial_partner_program'), isTrue);
    expect(find.text('3 из 3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'нет ссылки, история по-прежнему открывается и доступна поддержка',
    (tester) async {
      final boundary = GlobalKey();
      final router = await _pumpProgram(
        tester,
        () async => _historyProgram(withLink: false),
        boundary: boundary,
      );
      await tester.pumpAndSettle();
      expect(find.text('Ссылка приглашения недоступна'), findsOneWidget);
      expect(find.text('Скопировать'), findsNothing);
      expect(find.text('Ноябрь 2026'), findsOneWidget);
      await savePixsoRender(
        tester,
        boundary,
        '10:127177',
        environmentKey: 'PIXSO21_RENDER_DIR',
      );
      await tester.tap(find.text('Ссылка приглашения недоступна'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/support');
    },
  );

  for (final (type, status, description, frame) in [
    (
      DioExceptionType.connectionError,
      null,
      'Проверьте подключение к интернету и попробуйте снова.',
      '10:126779',
    ),
    (
      DioExceptionType.badResponse,
      500,
      'Попробуйте ещё раз чуть позже.',
      '10:126872',
    ),
    (
      DioExceptionType.receiveTimeout,
      null,
      'Сервер не ответил вовремя. Попробуйте ещё раз.',
      '10:126965',
    ),
  ]) {
    testWidgets('Pixso $frame — загрузка, ошибка и повтор', (tester) async {
      final boundary = GlobalKey();
      final first = Completer<ClientPartnerProgramData?>();
      var attempts = 0;
      await _pumpProgram(tester, () {
        attempts++;
        return attempts == 1
            ? first.future
            : Future.value(_referenceProgram(true));
      }, boundary: boundary);
      expect(find.text('Партнёрская программа'), findsOneWidget);
      expect(find.byType(AppSkeleton), findsWidgets);
      expect(
        tester.widget<AppSkeleton>(find.byType(AppSkeleton).first).label,
        'Загружаем данные…',
      );
      await _capture(tester, boundary, '10:126692');
      final request = RequestOptions(path: '/client/partner');
      first.completeError(
        DioException(
          requestOptions: request,
          type: type,
          response: status == null
              ? null
              : Response(requestOptions: request, statusCode: status),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить программу'), findsOneWidget);
      expect(find.text(description), findsOneWidget);
      await _capture(tester, boundary, frame);
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text(r'$42,00 · ожидает выплаты'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Pixso 10:126600 — ссылка есть, выплат пока нет', (tester) async {
    final boundary = GlobalKey();
    await _pumpProgram(
      tester,
      () async => _referenceProgram(true, noPayouts: true),
      boundary: boundary,
    );
    await tester.pumpAndSettle();
    expect(find.text(r'$0,00'), findsNWidgets(2));
    expect(find.text('Скопировать'), findsOneWidget);
    expect(find.text('Поделиться'), findsOneWidget);
    expect(find.text('Выплат пока нет'), findsOneWidget);
    await _capture(tester, boundary, '10:126600');
  });

  testWidgets('Pixso 10:127058 — ночная тема с четырьмя статусами', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await _pumpProgram(
      tester,
      () async => _historyProgram(),
      boundary: boundary,
      theme: ThemeMode.dark,
    );
    await tester.pumpAndSettle();
    for (final label in [
      'Ожидает выплаты',
      'Выплачено',
      'Отменено',
      'Статус уточняется',
    ]) {
      expect(find.text(label).hitTestable(), findsWidgets);
    }
    await _capture(tester, boundary, '10:127058');
    expect(tester.takeException(), isNull);
  });

  testWidgets('копирование показывает оба уведомления Pixso внизу экрана', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await _pumpProgram(
      tester,
      () async => _historyProgram(),
      boundary: boundary,
    );
    await tester.pumpAndSettle();
    final messenger = tester.binding.defaultBinaryMessenger;
    var fail = false;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData' && fail) {
        throw PlatformException(code: 'clipboard_unavailable');
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await tester.tap(find.text('Скопировать'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Ссылка скопирована')).dy,
      greaterThan(880),
    );
    await _capture(tester, boundary, '10:127504');
    AppToast.hide();
    fail = true;
    await tester.tap(find.text('Скопировать'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Не удалось скопировать ссылку')).dy,
      greaterThan(870),
    );
    expect(find.text('Попробуйте ещё раз.'), findsOneWidget);
    await _capture(tester, boundary, '10:127630');
    AppToast.hide();
  });

  testWidgets('обновляет сводку и приглашение свайпом', (tester) async {
    var requests = 0;
    await _pumpProgram(tester, () async => _referenceProgram(requests++ > 0));
    await tester.pumpAndSettle();
    expect(find.text('Ссылка пока не сформирована'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, 340));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text(r'$42,00 · ожидает выплаты'), findsOneWidget);
    expect(find.text('Поделиться'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'прямая ссылка без профиля показывает состояние без приглашения',
    (tester) async {
      await _pumpProgram(tester, () async => null);
      await tester.pumpAndSettle();
      expect(find.text('Ссылка пока не сформирована'), findsOneWidget);
      expect(find.text('Выплат пока нет'), findsOneWidget);
    },
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String frame) =>
    savePixsoRender(tester, key, frame, environmentKey: 'PIXSO21_RENDER_DIR');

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

Future<GoRouter> _pumpProgram(
  WidgetTester tester,
  Future<ClientPartnerProgramData?> Function() load, {
  GlobalKey? boundary,
  Size size = const Size(440, 956),
  Locale locale = const Locale('ru'),
  ThemeMode theme = ThemeMode.light,
  double textScale = 1,
  bool demo = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final preferences = await SharedPreferences.getInstance();
  final router = GoRouter(
    initialLocation: '/partner-program',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/support', builder: (_, _) => const Scaffold()),
      GoRoute(
        path: '/partner-program',
        builder: (_, _) => const AppScaffold(
          title: 'Партнёрская программа',
          child: PartnerProgramScreen(),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(preferences),
        if (demo) demoModeProvider.overrideWith(_Demo.new),
        clientPartnerProgramProvider.overrideWith((ref) => load()),
        notificationsControllerProvider.overrideWith(_Notifications.new),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        companyNameProvider.overrideWithValue('2A Demo'),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.light(),
        darkTheme: AppTheme.darkWithColors(BrandColors.defaultColors),
        themeMode: theme,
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

ClientPartnerProgramData _referenceProgram(
  bool active, {
  bool noPayouts = false,
}) => ClientPartnerProgramData.fromJson({
  'active': active,
  'partner': {'id': 1, 'code': 'CP-10'},
  'invite': active ? {'url': 'https://2a-demo.example/partner/DEMO'} : null,
  'prefix': active ? {'prefix': 'DEMO'} : null,
  'rule': active ? {'rateUsdPerKg': '1.00'} : null,
  'stats': {
    'registeredCount': active && !noPayouts ? 4 : 0,
    'awaitingWeightKg': active && !noPayouts ? '12.5' : '0',
    'paidWeightKg': active && !noPayouts ? '100.0' : '0',
  },
  'totals': {
    'payableUsd': active && !noPayouts ? '42.00' : '0',
    'paidUsd': active && !noPayouts ? '58.00' : '0',
  },
  'settlements': [
    if (active && !noPayouts)
      {
        'id': 1,
        'status': 'draft',
        'periodFrom': '2026-11-01T00:00:00.000Z',
        'periodTo': '2026-12-01T00:00:00.000Z',
        'payableAmountUsd': '42.00',
      },
  ],
});

ClientPartnerProgramData _historyProgram({bool withLink = true}) =>
    ClientPartnerProgramData.fromJson({
      'active': true,
      'partner': {'id': 1, 'code': 'CP-10'},
      'invite': withLink
          ? {'url': 'https://2a-demo.example/partner/DEMO'}
          : null,
      'prefix': {'prefix': 'DEMO'},
      'rule': {'rateUsdPerKg': '1.00'},
      'stats': {
        'registeredCount': 4,
        'awaitingWeightKg': '12.5',
        'paidWeightKg': '100',
      },
      'totals': {'payableUsd': '42.00', 'paidUsd': '58.00'},
      'settlements': [
        for (final (index, (status, from, to, amount)) in [
          ('draft', '2026-11-01', '2026-12-01', '42.00'),
          ('paid', '2026-10-01', '2026-11-01', '58.00'),
          ('voided', '2026-09-18', '2026-10-01', '12.00'),
          ('unknown', '2026-09-01', '2026-09-18', '5.50'),
        ].indexed)
          {
            'id': index + 1,
            'status': status,
            'periodFrom': '${from}T00:00:00.000Z',
            'periodTo': '${to}T00:00:00.000Z',
            'payableAmountUsd': amount,
            if (status == 'paid') 'paidAt': '2026-11-05T10:30:00.000Z',
          },
      ],
    });

final _programJson = <String, dynamic>{
  'active': true,
  'partner': {'id': 1, 'code': 'CP-10', 'name': 'Partner'},
  'invite': {
    'url': 'https://api.test/client-partner/invite/token',
    'shortCode': 'ABCDEFGH',
  },
  'prefix': {'id': 2, 'prefix': 'PA'},
  'rule': {'id': 3, 'rateUsdPerKg': '0.2500'},
  'stats': {
    'registeredCount': 9,
    'awaitingWeightKg': '45.750',
    'paidWeightKg': '18.250',
    'paidClientsCount': 4,
    'conversionPercent': '44.44',
  },
  'totals': {
    'availableUsd': '12.50',
    'reservedUsd': '5.00',
    'payableUsd': '17.50',
    'paidUsd': '20.00',
    'lifetimeEarnedUsd': '37.50',
  },
  'settlements': [
    {
      'id': 7,
      'status': 'paid',
      'periodFrom': '2026-08-01T00:00:00.000Z',
      'periodTo': '2026-09-01T00:00:00.000Z',
      'payableAmountUsd': '20.00',
      'paidAmountUsd': '20.00',
      'paidAt': '2026-09-03T00:00:00.000Z',
    },
  ],
};
