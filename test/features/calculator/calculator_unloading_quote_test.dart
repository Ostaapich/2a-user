import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import '../../helpers/keyboard_acceptance.dart';
import '../../helpers/pixso_render.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/profile/presentation/cargo_profile_ui.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart'
    show ClientProfile, clientProfileProvider;
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/calculator/presentation/calculator_screen.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(isLoading: false, clientId: 17);
}

class _Api implements ApiClient {
  _Api({this.density = false, this.packagingCost = 0, this.pixso = false});
  final bool pixso;
  final double packagingCost;
  final bool density;
  bool failNextQuote = false;
  String? quoteRejection;
  double? quotedPrice;
  List<Map<String, dynamic>>? tariffs;
  List<Map<String, dynamic>>? packagings;
  final requests = <Map<String, dynamic>>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final data = switch (path) {
      '/tariffs' when tariffs != null => {'tariffs': tariffs},
      '/tariffs' => {
        'tariffs': [
          if (pixso) ...[
            {'id': 1, 'name': 'Авто · Стандарт', 'baseCost': 3.8},
            {'id': 2, 'name': 'Авто · Экспресс', 'baseCost': 4.9},
            {
              'id': 3,
              'name': 'Авто · По плотности',
              'baseCost': 3.8,
              'pricingType': 'density',
            },
          ] else
            density
                ? {
                    'id': 1,
                    'name': 'Спец тариф',
                    'baseCost': 3,
                    'paidPhotoReport': false,
                    'pricingType': 'density',
                    'densityTiers': [
                      {'minDensity': 0, 'clientPricePerM3': 300},
                    ],
                    'packagingSurcharges': [
                      {'packagingTypeId': 10, 'amount': 0.1, 'isActive': true},
                    ],
                  }
                : {
                    'id': 1,
                    'name': 'Весовой',
                    'baseCost': 4,
                    'paidPhotoReport': false,
                  },
        ],
      },
      '/photo-report-coefficients' => {'coefficients': <dynamic>[]},
      '/packagings' when packagings != null => {'packagings': packagings},
      '/packagings' => {
        'packagings': [
          if (pixso) ...[
            {'id': 10, 'name': 'Картонная коробка', 'baseCost': 2.5},
            {'id': 11, 'name': 'Обрешётка', 'baseCost': 8},
            {
              'id': 12,
              'name': 'Пузырчатая плёнка',
              'baseCost': 1.5,
              'kind': 'addon',
            },
            {'id': 13, 'name': 'Стрейч-плёнка', 'baseCost': 1, 'kind': 'addon'},
            {'id': 14, 'name': 'Уголки', 'baseCost': 2, 'kind': 'addon'},
          ] else
            {'id': 10, 'name': 'Коробка', 'baseCost': packagingCost},
        ],
      },
      _ => throw StateError('Unexpected GET $path'),
    };
    return Response<T>(
      data: data as T,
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
    expect(path, '/client/unloading-quote');
    requests.add(Map<String, dynamic>.from(data as Map));
    if (quoteRejection case final code?) {
      final request = RequestOptions(path: path);
      throw DioException.badResponse(
        statusCode: 400,
        requestOptions: request,
        response: Response(
          requestOptions: request,
          statusCode: 400,
          data: {'code': code, 'message': 'internal diagnostics'},
        ),
      );
    }
    if (failNextQuote) {
      failNextQuote = false;
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.connectionError,
      );
    }
    return Response<T>(
      data:
          {
                'data': {'clientCostUsd': quotedPrice ?? (pixso ? 7.5 : 9.23)},
              }
              as T,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Finder _field(String label) => find.descendant(
  of: find.ancestor(of: find.text(label), matching: find.byType(Column)).first,
  matching: find.byType(TextFormField),
);

Future<void> _settleQuote(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 250));
}

void main() {
  setUpAll(loadPixsoFonts);
  const south = {'id': 401, 'name': 'Южные ворота (19 км)'};
  const east = {
    'id': 403,
    'name': 'Уссурийск',
    'nameZh': '乌苏里斯克',
    'disabledPackagingTypeIds': [11, 12],
  };
  Map<String, dynamic> route(int id, List<Object> markets) => {
    'id': id,
    'name': 'Тариф №$id',
    'baseCost': 4,
    'arrivalMarkets': markets,
    'defaultArrivalMarketId': 401,
  };

  Future<void> open(
    WidgetTester tester,
    _Api api, {
    int? preferred,
    bool zh = false,
  }) async {
    tester.view.physicalSize = zh ? const Size(320, 690) : const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          apiClientProvider.overrideWithValue(api),
          authProvider.overrideWith(_Auth.new),
          clientProfileProvider.overrideWith(
            (ref) async => ClientProfile.fromJson({
              'id': 17,
              'terminalMarketId': preferred,
            }),
          ),
        ],
        child: MaterialApp(
          locale: Locale(zh ? 'zh' : 'ru'),
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const Scaffold(body: CalculatorScreen()),
        ),
      ),
    );
    await _settleQuote(tester);
  }

  Future<void> choose(WidgetTester tester, String title) async {
    final item = find.text(title);
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
    await _settleQuote(tester);
  }

  testWidgets('market filters primary and addon packaging and keys the quote', (
    tester,
  ) async {
    final api = _Api()
      ..tariffs = [
        route(1, [south, east]),
      ]
      ..packagings = [
        {'id': 10, 'name': 'Коробка'},
        {'id': 11, 'name': 'Палета'},
        {'id': 12, 'name': 'Плёнка', 'kind': 'addon'},
      ];
    await open(tester, api);
    expect(find.text('Южные ворота (19 км)'), findsOneWidget);
    await choose(tester, 'Основная упаковка');
    await choose(tester, 'Палета');
    await choose(tester, 'Дополнительная защита');
    await choose(tester, 'Плёнка');
    await choose(tester, 'Применить');
    await tester.enterText(_field('Вес, кг'), '8');
    FocusManager.instance.primaryFocus?.unfocus();
    await _settleQuote(tester);
    expect(api.requests.single['arrivalMarketId'], 401);
    expect(api.requests.single['packagingTypeIds'], [11, 12]);
    await choose(tester, 'Южные ворота (19 км)');
    await choose(tester, 'Уссурийск');
    expect(find.text('Палета'), findsNothing);
    expect(find.text('Плёнка'), findsNothing);
    expect(api.requests.last['tariffId'], 1);
    expect(api.requests.last['arrivalMarketId'], 403);
    expect(api.requests.last['packagingTypeIds'], [10]);
    await choose(tester, 'Уссурийск');
    await choose(tester, 'Южные ворота (19 км)');
    expect(api.requests.last['arrivalMarketId'], 401);
    expect(api.requests.last['packagingTypeIds'], [10]);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a ZH client sees the updated quote for 20 kg after changing the market',
    (tester) async {
      final api = _Api()
        ..quotedPrice = 3
        ..tariffs = [
          route(1, [
            {...south, 'nameZh': '南门（19公里）'},
            east,
          ]),
        ];
      await open(tester, api, preferred: 403, zh: true);
      expect(find.text('乌苏里斯克'), findsOneWidget);
      await tester.enterText(_field('重量，公斤'), '20');
      await tester.enterText(_field('体积，m³'), '0.2');
      tester.view.viewInsets = const FakeViewPadding(bottom: 270);
      await _settleQuote(tester);
      tester.view.resetViewInsets();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text(r'$3.00'), findsOneWidget);
      api.quotedPrice = 5.2;
      await choose(tester, '乌苏里斯克');
      await choose(tester, '南门（19公里）');
      expect(find.text(r'$3.00'), findsNothing);
      expect(find.text(r'$5.20'), findsOneWidget);
      expect(api.requests.last['arrivalMarketId'], 401);
      expect(api.requests.last['weightKg'], 20);
      expect(api.requests.last['volumeM3'], .2);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('profile market and tariff invalidate identical cargo quotes', (
    tester,
  ) async {
    final api = _Api()
      ..tariffs = [
        route(1, [south, east]),
        route(2, [east]),
        route(3, []),
      ];
    await open(tester, api, preferred: 403);
    await choose(tester, 'Выбрать тариф');
    await choose(tester, 'Тариф №1');
    await tester.enterText(_field('Вес, кг'), '8');
    FocusManager.instance.primaryFocus?.unfocus();
    await _settleQuote(tester);
    expect(api.requests.single['arrivalMarketId'], 403);
    await choose(tester, 'Тариф №1');
    await choose(tester, 'Тариф №2');
    expect(api.requests.last['tariffId'], 2);
    expect(api.requests.last['arrivalMarketId'], 403);
    expect(
      tester
          .widget<CargoProfileRow>(
            find.byKey(const ValueKey('calculator.market')),
          )
          .onTap,
      isNull,
    );
    await choose(tester, 'Тариф №2');
    await choose(tester, 'Тариф №3');
    expect(find.text('Нет доступных рынков прибытия'), findsOneWidget);
    expect(api.requests, hasLength(2));
  });

  testWidgets('stale market restriction offers refresh without losing inputs', (
    tester,
  ) async {
    final api = _Api()
      ..tariffs = [
        route(1, [east]),
      ]
      ..quoteRejection = 'MARKET_PACKAGING_UNAVAILABLE';
    await open(tester, api);
    await tester.enterText(_field('Вес, кг'), '8');
    FocusManager.instance.primaryFocus?.unfocus();
    await _settleQuote(tester);
    expect(find.textContaining('Эта упаковка недоступна'), findsOneWidget);
    expect(find.textContaining('internal diagnostics'), findsNothing);
    api.quoteRejection = null;
    api.tariffs = [
      route(1, [south]),
    ];
    await choose(tester, 'Повторить');
    expect(api.requests.last['arrivalMarketId'], 401);
    expect(api.requests.last['weightKg'], 8);
    expect(api.requests, hasLength(2));
  });

  testWidgets('no request when all primary packaging is disabled', (
    tester,
  ) async {
    final api = _Api()
      ..tariffs = [
        route(1, [east]),
      ]
      ..packagings = [
        {'id': 11, 'name': 'Палета'},
      ];
    await open(tester, api);
    await tester.enterText(_field('Вес, кг'), '8');
    await _settleQuote(tester);
    expect(find.text('Палета'), findsNothing);
    expect(find.text('Нет доступных вариантов'), findsOneWidget);
    expect(api.requests, isEmpty);
  });

  testWidgets('Pixso calculator states and selectors at 440 dp', (
    tester,
  ) async {
    final api = _Api(pixso: true);
    final boundary = GlobalKey();
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          apiClientProvider.overrideWithValue(api),
          authProvider.overrideWith(_Auth.new),
        ],
        child: MaterialApp(
          theme: AppTheme.lightWithColors(
            BrandColors.fromHex('#FF6B35', '#FF955F'),
          ),
          builder: (_, child) => RepaintBoundary(key: boundary, child: child!),
          home: const Scaffold(
            backgroundColor: Color(0xFFF1EFE9),
            body: CalculatorScreen(),
          ),
        ),
      ),
    );
    await _settleQuote(tester);
    Future<void> capture(String frame) =>
        savePixsoRender(tester, boundary, frame);
    Future<void> tap(Finder item) async {
      await tester.ensureVisible(item);
      await tester.pumpAndSettle();
      expect(item.hitTestable(), findsOneWidget);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    Future<void> fill(Finder field, String text) async {
      await tester.ensureVisible(field);
      await tester.pump();
      await tester.enterText(field, text);
      await _settleQuote(tester);
    }

    Future<void> dismiss() async {
      await tester.tapAt(const Offset(220, 100));
      await tester.pumpAndSettle();
      expect(find.byType(CargoProfileSheet), findsNothing);
    }

    Finder svg(String name) =>
        find.byWidgetPredicate((w) => w is CargoIcon && w.name == name);
    await capture('10:33730');
    await tap(find.text('Выбрать тариф'));
    expect(tester.getSize(find.byType(CargoProfileCard).last).width, 408);
    await capture('10:34370');
    await dismiss();
    await tap(find.text('Основная упаковка'));
    await capture('10:34499');
    await tap(find.text('Картонная коробка'));
    await tap(find.text('Дополнительная защита'));
    expect(svg('helpMinus').hitTestable(), findsOneWidget);
    await tap(find.text('Пузырчатая плёнка'));
    await capture('10:34622');
    await tap(find.text('Применить'));
    expect(find.text('Пузырчатая плёнка'), findsOneWidget);
    await tap(find.text('Дополнительная защита'));
    await tap(find.text('Без дополнительной защиты'));
    await tap(find.text('Применить'));
    await tap(find.text('Выбрать тариф'));
    await tap(find.text('Авто · Стандарт'));
    await fill(_field('Вес, кг'), '15,5');
    await fill(_field('Мест для расчёта'), '2');
    await fill(_field('Треков'), '3');
    api.failNextQuote = true;
    await fill(_field('Объём, м³'), '0,15');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('Не удалось рассчитать разгрузку'), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(OutlinedButton, 'Повторить')),
      const Size(110, 42),
    );
    await capture('10:34233');
    await tap(find.text('Повторить'));
    await _settleQuote(tester);
    final goToResult = find.widgetWithText(FilledButton, 'К расчёту');
    expect(tester.getSize(goToResult), const Size(84, 42));
    await capture('10:49487');
    await tap(goToResult);
    expect(find.text('Предварительный расчёт').hitTestable(), findsOneWidget);
    await capture('10:49645');
    void showFromTop(double height) {
      tester.view.physicalSize = Size(440, height);
      tester
          .widget<ListView>(find.byType(ListView).first)
          .controller!
          .jumpTo(0);
    }

    showFromTop(1393);
    await tester.pumpAndSettle();
    await capture('10:33830');
    await tap(find.byKey(const ValueKey('calculator.insurance-switch')));
    await fill(_field('Стоимость товаров, CNY'), '680');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('Страховка'), findsWidgets);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    showFromTop(1533);
    await tester.pumpAndSettle();
    await capture('10:34097');
    tester.platformDispatcher.clearPlatformBrightnessTestValue();
    final mode = find.byKey(const ValueKey('calculator.advanced-mode'));
    await tap(mode);
    await tap(find.byKey(const ValueKey('cargo-place-add')));
    for (final (index, dimensions) in [
      (0, ['50', '40', '40', '8']),
      (1, ['50', '35', '40', '7,5']),
    ]) {
      for (final (part, value) in [
        'length',
        'width',
        'height',
        'weight',
      ].indexed) {
        await fill(
          find.byKey(ValueKey('cargo-place-$index-$value')),
          dimensions[part],
        );
      }
    }
    final remove = find.byKey(const ValueKey('cargo-place-remove-0'));
    FocusManager.instance.primaryFocus?.unfocus();
    showFromTop(1293);
    await tester.pumpAndSettle();
    expect(tester.getSize(remove).height, 42);
    await capture('10:33980');
    await tap(remove);
    await _settleQuote(tester);
    expect(remove, findsNothing);
    expect(api.requests.last['placesCount'], 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'mobile quote error keeps the draft and retries into the sticky result',
    (tester) async {
      final api = _Api(packagingCost: 7);
      tester.view.physicalSize = const Size(440, 904);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
          ],
          child: const MaterialApp(home: Scaffold(body: CalculatorScreen())),
        ),
      );
      await _settleQuote(tester);
      await tester.enterText(_field('Вес, кг'), '15,5');
      await tester.enterText(_field('Мест для расчёта'), '2');
      await _settleQuote(tester);
      api.failNextQuote = true;
      await tester.enterText(_field('Объём, м³'), '0,15');
      await _settleQuote(tester);
      expect(_field('Объём, м³'), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('Не удалось рассчитать разгрузку'), findsOneWidget);
      expect(find.text('15,5 кг'), findsOneWidget);
      expect(find.text('0,15 м³'), findsOneWidget);
      final failedDraft = api.requests.last;
      await tester.tap(find.text('Повторить'));
      await _settleQuote(tester);
      await tester.pumpAndSettle();
      expect(api.requests.last, failedDraft);
      expect(
        tester.widget<TextFormField>(_field('Вес, кг')).controller!.text,
        '15,5',
      );
      expect(find.text('Предварительно'), findsOneWidget);
      expect(find.text('\$85,23').hitTestable(), findsOneWidget);
      await tester.tap(find.text('К расчёту'));
      await tester.pumpAndSettle();
      expect(find.text('Предварительный расчёт').hitTestable(), findsOneWidget);
      expect(find.text('Предварительно'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'unloading quote uses weight and places before volume is entered',
    (tester) async {
      final api = _Api();
      await tester.binding.setSurfaceSize(const Size(1200, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
          ],
          child: const MaterialApp(home: Scaffold(body: CalculatorScreen())),
        ),
      );
      await _settleQuote(tester);
      await tester.enterText(_field('Вес, кг'), '8,5');
      await _settleQuote(tester);
      expect(api.requests.last, {
        'tariffId': 1,
        'weightKg': 8.5,
        'volumeM3': 0.0,
        'placesCount': 1,
        'packagingTypeIds': [10],
      });

      await tester.enterText(_field('Мест для расчёта'), '3');
      await _settleQuote(tester);
      expect(api.requests.last['placesCount'], 3);
      await tester.enterText(_field('Вес, кг'), '10.5');
      await _settleQuote(tester);
      expect(api.requests.last['weightKg'], 10.5);

      await tester.enterText(_field('Объём, м³'), '0.2');
      await tester.enterText(_field('Треков'), '1');
      await _settleQuote(tester);
      expect(api.requests.last['volumeM3'], 0.2);
      expect(find.text('Снятие упаковки'), findsNothing);
      expect(find.text('Снять коробку'), findsNothing);
      expect(find.text('Снять упаковку с сумки'), findsNothing);
      expect(find.text('Снять всю упаковку'), findsNothing);
      expect(find.text('\$9,23'), findsOneWidget);
      expect(find.text('по объёму, минимум \$5'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 10));
    },
  );
  testWidgets(
    'advanced mixed places drive quote and packaging cost and retain both modes',
    (tester) async {
      final api = _Api(packagingCost: 7);
      await tester.binding.setSurfaceSize(const Size(1200, 2200));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
          ],
          child: const MaterialApp(home: Scaffold(body: CalculatorScreen())),
        ),
      );
      await _settleQuote(tester);
      await tester.enterText(_field('Вес, кг'), '3');
      await tester.enterText(_field('Объём, м³'), '0.05');
      await _settleQuote(tester);
      final toggle = find.byKey(const ValueKey('calculator.advanced-mode'));
      await tester.ensureVisible(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await _settleQuote(tester);
      Future<void> fill(int id, List<String> values) async {
        final names = ['length', 'width', 'height', 'weight'];
        for (var i = 0; i < names.length; i++) {
          final field = find.byKey(ValueKey('cargo-place-$id-${names[i]}'));
          await tester.ensureVisible(field);
          await tester.enterText(field, values[i]);
        }
        await _settleQuote(tester);
      }

      await fill(0, ['100', '50', '20', '8,5']);
      expect(api.requests.last['placesCount'], 1);
      final add = find.byKey(const ValueKey('cargo-place-add'));
      await tester.ensureVisible(add);
      await tester.tap(add);
      await _settleQuote(tester);
      final previousCount = api.requests.length;
      expect(find.text('Соберём расчёт здесь'), findsOneWidget);
      await fill(1, ['40', '30', '20', '1.5']);
      expect(api.requests.length, greaterThan(previousCount));
      expect(api.requests.last['weightKg'], 10);
      expect(api.requests.last['volumeM3'], closeTo(.124, 1e-10));
      expect(api.requests.last['placesCount'], 2);
      expect(find.text('\$14,00'), findsOneWidget);
      expect(find.text('\$63,23'), findsOneWidget);
      await tester.ensureVisible(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await _settleQuote(tester);
      expect(api.requests.last['weightKg'], 3);
      expect(api.requests.last['volumeM3'], .05);
      expect(api.requests.last['placesCount'], 1);
      await tester.ensureVisible(toggle);
      await tester.pump();
      await tester.tap(toggle);
      await _settleQuote(tester);
      expect(api.requests.last['placesCount'], 2);
      expect(api.requests.last['weightKg'], 10);
      expect(find.text('\$14,00'), findsOneWidget);
      final remove = find.byKey(const ValueKey('cargo-place-remove-1'));
      await tester.ensureVisible(remove);
      await tester.pump();
      await tester.tap(remove);
      await _settleQuote(tester);
      expect(api.requests.last['placesCount'], 1);
      expect(api.requests.last['weightKg'], 8.5);
      expect(find.text('\$7,00'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 10));
    },
  );
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final width in [320.0, 390.0]) {
      testWidgets(
        'advanced actual calculator caret above keyboard ${platform.name} $width',
        (tester) async {
          tester.view.physicalSize = Size(width, width == 320 ? 640 : 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetViewInsets);
          final api = _Api();
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                apiClientProvider.overrideWithValue(api),
                authProvider.overrideWith(_Auth.new),
              ],
              child: MaterialApp(
                theme: ThemeData(platform: platform),
                builder: (_, child) => AppKeyboardDismissRegion(child: child!),
                home: const Scaffold(body: CalculatorScreen()),
              ),
            ),
          );
          await _settleQuote(tester);
          final toggle = find.byKey(const ValueKey('calculator.advanced-mode'));
          await tester.ensureVisible(toggle);
          await _settleQuote(tester);
          expect(toggle.hitTestable(), findsOneWidget);
          await tester.tap(toggle);
          await _settleQuote(tester);
          final add = find.byKey(const ValueKey('cargo-place-add'));
          await tester.ensureVisible(add);
          await _settleQuote(tester);
          expect(add.hitTestable(), findsOneWidget);
          await tester.tap(add);
          await _settleQuote(tester);
          for (final part in ['length', 'width', 'height', 'weight']) {
            final field = find.byKey(ValueKey('cargo-place-1-$part'));
            await tester.ensureVisible(field);
            await _settleQuote(tester);
            await tester.tap(field);
            await tester.enterText(field, '12,5');
            tester.view.viewInsets = const FakeViewPadding(bottom: 280);
            await _settleQuote(tester);
            final editable = find.descendant(
              of: field,
              matching: find.byType(EditableText),
            );
            expectFocusedCaretAboveIme(tester, editable);
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await tester.pump();
            expect(
              tester.widget<EditableText>(editable).focusNode.hasFocus,
              isFalse,
            );
            expect(
              tester.widget<EditableText>(editable).controller.text,
              '12,5',
            );
            tester.view.resetViewInsets();
            await _settleQuote(tester);
          }
          expect(
            api.requests,
            isEmpty,
            reason: 'Incomplete first place cannot quote partial totals',
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(const Duration(seconds: 10));
        },
      );
    }
  }
  testWidgets(
    'density surcharge shows kg addon while volume rate stays separate',
    (tester) async {
      final api = _Api(density: true);
      await tester.binding.setSurfaceSize(const Size(1200, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            authProvider.overrideWith(_Auth.new),
          ],
          child: const MaterialApp(home: Scaffold(body: CalculatorScreen())),
        ),
      );
      await _settleQuote(tester);
      await tester.enterText(_field('Вес, кг'), '20');
      await tester.enterText(_field('Объём, м³'), '0.2');
      await _settleQuote(tester);
      expect(find.text('Надбавка за упаковку к доставке'), findsOneWidget);
      expect(find.text('\$2,00'), findsOneWidget);
      expect(find.text('\$60,00'), findsOneWidget);
      expect(find.textContaining('× \$300,00 / м³'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 10));
    },
  );
}
