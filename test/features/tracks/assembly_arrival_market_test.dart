import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/agent_palette.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/domain/assembly_item.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/carriers/data/client_carrier_tracking.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart'
    show clientProfileProvider, ClientProfile;
import 'package:twoalogisticcabineuser/src/features/tracks/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/cargo_assembly_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import 'package:twoalogisticcabineuser/src/features/training/data/assembly_training_session.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

import '../../helpers/keyboard_acceptance.dart';
import '../../helpers/pixso_render.dart';

// Cargo, light agent preset 6 (Navy / Orange / Blue, Pixso 32:203558).
ThemeData _cargoTheme(AppInterfaceStyle style) {
  final theme = AppTheme.lightWithColors(
    BrandColors.fromHex(null, null, themePreset: 6),
    style: style,
  );
  final palette = theme.extension<AgentPalette>()!;
  expect(theme.brightness, Brightness.light);
  expect(palette.primary, const Color(0xFFC45200));
  expect(palette.ink, const Color(0xFF0B1F3B));
  return theme.copyWith(
    platform: TargetPlatform.iOS,
    textTheme: theme.textTheme.apply(
      fontFamilyFallback: const ['Test Chinese'],
    ),
  );
}

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: assemblyTrainingClientId,
    userDomain: 'training.invalid',
  );
}

const _south = {
  'id': 401,
  'name': 'Южные ворота (19 км)',
  'nameZh': '南门（19公里）',
};
const _north = {'id': 402, 'name': 'Люблино', 'nameZh': '柳布利诺'};
const _east = {'id': 403, 'name': 'Восточный терминал', 'nameZh': '东站'};
const _both = [_south, _north];

Map<String, dynamic> _tariff(
  Object? markets, {
  int carrier = 41,
  int id = assemblyTrainingTariffId,
}) => {
  'id': id,
  'name': 'Авто №$id',
  'nameZh': '汽运 $id',
  'baseCost': 2.50,
  'isActive': true,
  'requiresProductInfo': true,
  if (markets != null) 'cargoCarrierId': carrier,
  'arrivalMarkets': markets,
};

class _MarketApi extends ApiClient {
  _MarketApi(this.delegate);
  final ApiClient delegate;
  final attempts = <Map<String, dynamic>>[];
  List<Map<String, dynamic>> rows = [_tariff(_both)];
  int reads = 0;
  bool failRead = false;
  bool loseResponse = false;
  bool overallTimeout = false;
  bool failCheck = false;
  bool committed = false;
  bool firstCommitsOnRetry = false;
  int checkStatus = 200;
  Completer<void>? checkGate;
  final checks = <Map<String, dynamic>>[];
  final operations = <String>[];
  int get checkReads => checks.length;
  int trackReads = 0;
  String? rejection;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/tracks') trackReads++;
    if (path == '/tariffs') {
      if (queryParameters?['activeOnly'] != 'true') {
        throw StateError('Missing activeOnly');
      }
      reads++;
      final request = RequestOptions(path: path);
      if (failRead) {
        failRead = false;
        throw DioException.connectionError(
          requestOptions: request,
          reason: 'offline',
        );
      }
      return Response<T>(
        data: {'tariffs': rows} as T,
        statusCode: 200,
        requestOptions: request,
      );
    }
    return delegate.get<T>(
      path,
      queryParameters: queryParameters,
      options: options,
    );
  }

  @override
  Future<Response<T>> postOnce<T>(
    String path, {
    dynamic data,
    Options? options,
  }) async {
    if (path == '/assemblies/resolve') {
      operations.add('resolve');
      checks.add(Map<String, dynamic>.from(data as Map));
      await checkGate?.future;
      if (failCheck) throw TimeoutException('unavailable');
      final request = RequestOptions(path: path);
      if (checkStatus != 200) {
        throw DioException.badResponse(
          statusCode: checkStatus,
          requestOptions: request,
          response: Response(
            requestOptions: request,
            statusCode: checkStatus,
            data: {'found': false, 'message': 'raw server diagnostics'},
          ),
        );
      }
      final found =
          committed ||
          (firstCommitsOnRetry &&
              attempts.length >= 2 &&
              data['assemblyRequestId'] == attempts.first['assemblyRequestId']);
      return Response<T>(
        data:
            {
                  'found': found,
                  if (found) 'assembly': {'id': '991', 'number': 'SB-2026-991'},
                }
                as T,
        statusCode: 200,
        requestOptions: request,
      );
    }
    if (path == '/assemblies') {
      operations.add('create');
      attempts.add(Map<String, dynamic>.from(data as Map));
      if (loseResponse) {
        loseResponse = false;
        if (committed) {
          await delegate.postOnce<T>(path, data: data, options: options);
        }
        if (overallTimeout) throw TimeoutException('deadline exceeded');
        throw DioException(
          requestOptions: RequestOptions(path: path),
          type: DioExceptionType.receiveTimeout,
        );
      }
      if (rejection case final code?) {
        rejection = null;
        final request = RequestOptions(path: path);
        throw DioException.badResponse(
          statusCode: 409,
          requestOptions: request,
          response: Response(
            statusCode: 409,
            requestOptions: request,
            data: {
              'code': code,
              'message': 'raw server diagnostics',
              if (code == 'ASSEMBLY_TRACKS_UNAVAILABLE')
                'details': {
                  'tracks': [
                    for (final id in data['trackIds'] as List)
                      {'id': id, 'assemblyId': assemblyTrainingAssemblyId},
                  ],
                },
            },
          ),
        );
      }
    }
    return delegate.postOnce<T>(path, data: data, options: options);
  }
}

ClientProfile _profile(
  int? market, {
  int clientId = assemblyTrainingClientId,
}) => ClientProfile.fromJson({'id': clientId, 'terminalMarketId': market});

class _Wizard {
  _Wizard(this.tester);
  final WidgetTester tester;
  final registry = TrainingTargetRegistry();
  final key = GlobalKey();
  late _MarketApi api;
  late String description;
  late AssemblyTrainingSession sandbox;
  Future<void> open({
    bool zh = false,
    bool fromHome = false,
    int? preferred = 402,
    Future<ClientProfile?> Function()? loadProfile,
    AppInterfaceStyle style = AppInterfaceStyle.bubble,
    List<Map<String, dynamic>>? tariffs,
  }) async {
    description = zh ? '牛仔裤两条' : 'Джинсы, 2 шт.';
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await initializeDateFormatting(zh ? 'zh' : 'ru');
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = zh ? const Size(320, 690) : const Size(390, 844);
    addTearDown(tester.view.reset);

    sandbox = AssemblyTrainingSession(registry: registry);
    addTearDown(sandbox.dispose);
    api = _MarketApi(sandbox.container.read(apiClientProvider));
    if (tariffs != null) api.rows = tariffs;
    final container = ProviderContainer(
      retry: (retryCount, error) => null,
      overrides: [
        apiClientProvider.overrideWithValue(api),
        clientProfileProvider.overrideWith(
          (ref) async =>
              loadProfile == null ? _profile(preferred) : await loadProfile(),
        ),
        authProvider.overrideWith(_Auth.new),
        activeClientCodeProvider.overrideWithValue(assemblyTrainingClientCode),
        activeClientCodeIdProvider.overrideWithValue(
          assemblyTrainingClientCodeId,
        ),
        staleDataCacheEnabledProvider.overrideWithValue(false),
        sharedPreferencesProvider.overrideWithValue(prefs),
        trainingTargetRegistryProvider.overrideWithValue(registry),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _cargoTheme(style),
          locale: Locale(zh ? 'zh' : 'ru'),
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          builder: (context, child) => RepaintBoundary(
            key: key,
            child: MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(padding: const EdgeInsets.only(top: 35, bottom: 18)),
              child: AppKeyboardDismissRegion(child: child!),
            ),
          ),
          home: Scaffold(
            body: TracksScreen(
              openAssemblyPicker: fromHome,
              initialStatusCode: fromHome ? 'in_warehouse' : null,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (fromHome) return;
    for (final code in assemblyTrainingTrackCodes.take(2)) {
      final card = find.byWidgetPredicate(
        (widget) =>
            widget is ClientTrackCompactCard && widget.trackNumber == code,
      );
      final checkbox = find.descendant(
        of: card,
        matching: find.byKey(const ValueKey('client-track-selection')),
      );
      await tester.ensureVisible(checkbox);
      await tester.tap(checkbox);
      await tester.pumpAndSettle();
    }
    await tapTarget('assembly.submit');
  }

  Future<void> capture(String name) =>
      savePixsoRender(tester, key, name, environmentKey: 'MARKET_RENDER_DIR');
  Future<void> tapTarget(String id) async {
    var targetContext = registry.contextFor(id);
    if (targetContext == null) {
      final target = find.byWidgetPredicate(
        (widget) => widget is TrainingTarget && widget.id == id,
      );
      final surface = find.bySubtype<TrackSheetSurface>().last;
      await tester.scrollUntilVisible(
        target,
        180,
        scrollable: find
            .descendant(of: surface, matching: find.byType(Scrollable))
            .first,
      );
      await tester.pumpAndSettle();
      targetContext = registry.contextFor(id);
    }
    expect(targetContext, isNotNull, reason: id);
    final finder = find.byWidget(targetContext!.widget, skipOffstage: false);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder market(int id) => find.byKey(ValueKey('assembly-market-$id'));
  void expectSelection(int? selected, {List<int> options = const [401, 402]}) {
    for (final id in options) {
      final row = tester.widget<Semantics>(market(id));
      expect(row.properties.inMutuallyExclusiveGroup, isTrue);
      expect(row.properties.checked, id == selected, reason: 'market $id');
    }
    expect(find.textContaining('В вашем профиле'), findsNothing);
    expect(find.textContaining('个人资料中的提货站'), findsNothing);
    expect(
      registry.contextFor(
        selected == null
            ? 'assembly.wizard.waiting.0'
            : 'assembly.wizard.ready.0',
      ),
      isNotNull,
    );
  }

  Future<void> tap(Finder target) async {
    if (target.hitTestable().evaluate().isEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
    }
    expect(target.hitTestable(), findsOneWidget);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> fill() async {
    final field = find.descendant(
      of: find.byWidget(
        registry.contextFor('assembly.goods-description')!.widget,
      ),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, description);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
  }

  Future<void> reopen({bool throughPicker = false}) async {
    final form = find.bySubtype<TrackSheetSurface>();
    final bounds = tester.getRect(form);
    await tester.tapAt(Offset(bounds.center.dx, bounds.top / 2));
    await tester.pumpAndSettle();
    expect(form, findsNothing);
    if (throughPicker) {
      await tapTarget('tracks.view.groups');
      await tapTarget('assembly.create');
      expect(find.text('Выбор треков'), findsOneWidget);
      await tap(find.text('Далее'));
    } else {
      await tapTarget('assembly.submit');
    }
  }

  Future<void> review() async {
    await tapTarget('assembly.wizard.next.0');
    await tapTarget('assembly.places.single_if_possible');
    await tapTarget('assembly.wizard.next.1');
    await tapTarget('assembly.packaging');
    await tapTarget('assembly.wizard.next.2');
  }

  Future<void> send(int? id) async {
    await tapTarget('assembly.review');
    final body = api.attempts.last;
    expect(body['arrivalMarketId'], id);
    expect(body.containsKey('arrivalMarketId'), id != null);
    expect(body.containsKey('terminalMarketId'), isFalse);
    expect(body['goodsDescription'], description);
    expect(sandbox.assemblyCreated, isTrue);
    expect(api.checkReads, 0);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 4));
  }
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    if (kIsWeb) return;
    final font = Platform.environment['ASSEMBLY_ZH_FONT'];
    if (font != null) {
      final bytes = await File(font).readAsBytes();
      await (FontLoader(
        'Test Chinese',
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });
  for (final zh in [false, true]) {
    testWidgets(
      'goods field stays above the wizard footer as IME opens, zh=$zh',
      (tester) async {
        final w = _Wizard(tester);
        await w.open(zh: zh);
        await w.tap(find.text(zh ? '填写商品描述' : 'Описать товары'));
        final field = find.descendant(
          of: find.byWidgetPredicate(
            (w) => w is TrainingTarget && w.id == 'assembly.goods-description',
          ),
          matching: find.byType(TextField),
        );
        for (final inset in [100.0, 190.0, zh ? 275.0 : 337.0]) {
          tester.view.viewInsets = FakeViewPadding(bottom: inset);
          await tester.pump(const Duration(milliseconds: 40));
        }
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(field).focusNode?.hasFocus, isTrue);
        final actions = tester.getRect(find.byType(CargoAssemblyActions));
        final viewport = tester.getRect(
          find
              .ancestor(of: field, matching: find.byType(SingleChildScrollView))
              .first,
        );
        final bounds = tester.getRect(field);
        expect(bounds.top, greaterThanOrEqualTo(viewport.top));
        expect(bounds.bottom, lessThanOrEqualTo(viewport.bottom));
        expect(bounds.bottom, lessThan(actions.top));
        expect(
          actions.bottom,
          lessThanOrEqualTo(
            tester.view.physicalSize.height - tester.view.viewInsets.bottom,
          ),
        );
        await tester.enterText(field, 'A\nB\nC\nD');
        await tester.pumpAndSettle();
        expect(
          tester.getBottomLeft(field).dy,
          lessThanOrEqualTo(viewport.bottom),
        );
        expect(tester.getTopLeft(field).dy, greaterThanOrEqualTo(viewport.top));
        expect(w.api.attempts, isEmpty);
      },
    );
  }
  for (final scenario in ['single', 'keep other', 'clear all']) {
    testWidgets('home picker respects deselection after Back: $scenario', (
      tester,
    ) async {
      final w = _Wizard(tester);
      await w.open(fromHome: true);
      final first = assemblyTrainingTrackCodes.first;
      final second = assemblyTrainingTrackCodes[1];
      Finder tile(String code) => find.widgetWithText(CheckboxListTile, code);
      await w.tap(tile(first));
      if (scenario != 'single') await w.tap(tile(second));
      await w.tap(find.text('Далее'));
      expect(find.text('Тариф и страховка'), findsOneWidget);
      await w.tap(find.text('Назад'));
      expect(tester.widget<CheckboxListTile>(tile(first)).value, isTrue);
      final keepOther = scenario == 'keep other';
      if (keepOther) {
        await w.tap(tile(second));
        await w.tap(tile(second));
      }
      await w.tap(
        scenario == 'clear all' ? find.text('Выбрать все') : tile(first),
      );
      expect(tester.widget<CheckboxListTile>(tile(first)).value, isFalse);
      await w.tap(find.text('Закрыть'));
      final selected = tester
          .widgetList<ClientTrackCompactCard>(
            find.byType(ClientTrackCompactCard),
          )
          .where((card) => card.selected)
          .map((card) => card.trackNumber);
      expect(selected, [if (keepOther) second]);
      expect(w.registry.contextFor('assembly.submit') != null, keepOther);
      expect(w.api.attempts, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }
  const forwarding = {
    'mode': 'transport_company',
    'companyIds': [8],
    'allowCustom': false,
    'destination': 'warehouse',
    'warehouseAddress': 'Минск, склад №12',
    'companies': [
      {'id': 8, 'name': 'РБ'},
    ],
  };
  test('invalid forwarding revisions never disable the precondition', () {
    for (final invalid in [null, 17, '', 'a' * 63, 'x' * 64]) {
      expect(
        () =>
            Tariff.fromJson({..._tariff(_both), 'forwardingRevision': invalid}),
        throwsFormatException,
      );
    }
  });
  testWidgets('a warehouse change on the same tariff requires a new review', (
    tester,
  ) async {
    final initial = 'a' * 64;
    final updated = 'b' * 64;
    final w = _Wizard(tester);
    await w.open(
      tariffs: [
        {
          ..._tariff(_both),
          'forwardingPolicy': forwarding,
          'forwardingRevision': initial,
        },
      ],
    );
    await w.fill();
    await w.review();
    expect(find.textContaining('Минск, склад №12'), findsOneWidget);
    w.api.rejection = 'FORWARDING_DELIVERY_CHANGED';
    w.api.rows = [
      {
        ..._tariff(_both),
        'forwardingPolicy': {
          ...forwarding,
          'warehouseAddress': 'Минск, склад №33',
        },
        'forwardingRevision': updated,
      },
    ];
    await w.tapTarget('assembly.review');
    expect(w.api.attempts.single['expectedForwardingRevision'], initial);
    expect(w.api.reads, 2);
    expect(w.sandbox.assemblyCreated, isFalse);
    expect(find.text(w.description), findsOneWidget);
    expect(find.textContaining('Минск, склад №12'), findsNothing);
    expect(find.textContaining('Минск, склад №33'), findsOneWidget);
    await w.tapTarget('assembly.wizard.next.0');
    expect(find.textContaining('Минск, склад №33'), findsOneWidget);
    await w.send(402);
    expect(w.api.attempts, hasLength(2));
    expect(w.api.attempts.last['expectedForwardingRevision'], updated);
    expect(
      w.api.attempts.last['assemblyRequestId'],
      isNot(w.api.attempts.first['assemblyRequestId']),
    );
  });
  testWidgets('unrestricted delivery also sends its forwarding revision', (
    tester,
  ) async {
    final revision = 'c' * 64;
    final w = _Wizard(tester);
    await w.open(
      tariffs: [
        {
          ..._tariff(null),
          'forwardingPolicy': null,
          'forwardingRevision': revision,
        },
      ],
    );
    await w.fill();
    await w.review();
    await w.send(null);
    expect(w.api.attempts.single['expectedForwardingRevision'], revision);
  });
  testWidgets('unavailable forwarding blocks until tariff reload', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(
      tariffs: [
        {
          ..._tariff(_both),
          'forwardingPolicy': {...forwarding, 'companies': []},
        },
      ],
    );
    expect(
      find.textContaining('Доставка по тарифу недоступна'),
      findsOneWidget,
    );
    expect(w.api.attempts, isEmpty);
    w.api.rows = [
      {..._tariff(_both), 'forwardingPolicy': forwarding},
    ];
    await w.tap(find.byKey(const ValueKey('assembly-market-refresh')));
    expect(find.textContaining('Минск, склад №12'), findsOneWidget);
    await w.fill();
    await w.review();
    expect(find.textContaining('Минск, склад №12'), findsOneWidget);
    await w.send(402);
  });
  testWidgets('changing tariff replaces warehouse in the form and review', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(
      zh: true,
      tariffs: [
        {..._tariff(_both), 'forwardingPolicy': forwarding},
        {
          ..._tariff(_both, id: 999),
          'forwardingPolicy': {
            ...forwarding,
            'destination': 'address',
            'warehouseAddress': null,
          },
        },
      ],
    );
    await w.tapTarget('assembly.tariff');
    await w.tapTarget('assembly.tariff.$assemblyTrainingTariffId');
    expect(find.textContaining('配送到仓库'), findsOneWidget);
    expect(find.textContaining('Минск, склад №12'), findsOneWidget);
    await w.tapTarget('assembly.tariff');
    await w.tapTarget('assembly.tariff.999');
    expect(find.textContaining('Минск, склад №12'), findsNothing);
    expect(find.textContaining('配送到门'), findsOneWidget);
    await w.fill();
    await w.review();
    expect(find.textContaining('配送到门'), findsOneWidget);
    expect(find.textContaining('Минск, склад №12'), findsNothing);
  });
  for (final zh in [false, true]) {
    final language = zh ? 'zh' : 'ru';
    testWidgets(
      'Cargo $language selects the profile, restores a manual override and submits it',
      (tester) async {
        final w = _Wizard(tester);
        await w.open(zh: zh);
        final label = zh ? '南门（19公里）' : 'Южные ворота (19 км)';
        await w.fill();
        w.expectSelection(402);
        await w.capture('pick-$language');
        await w.tap(w.market(401));
        w.expectSelection(401);
        await w.reopen();
        expect(find.text(w.description), findsOneWidget);
        w.expectSelection(401);
        await w.review();
        expect(find.text(label), findsOneWidget);
        await w.capture('review-$language');
        await w.send(401);
      },
    );
    testWidgets('Cargo $language displays the assembly market from the API', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(zh ? 320 : 390, 844);
      addTearDown(tester.view.reset);
      await initializeDateFormatting(language);
      final now = DateTime(2026, 11, 10);
      final json = <String, dynamic>{
        'id': 43,
        'number': 'ASM-NOTE',
        'status': 'ready_for_pickup',
        'statusName': zh ? '待取件' : 'Готова к выдаче',
        'trackCount': 1,
        'tariffName': zh ? '汽运' : 'Авто',
        'arrivalMarketId': 401,
        'arrivalMarket': 'Южные ворота (19 км)',
        'arrivalMarketZh': '南门（19公里）',
      };
      final assembly = TrackAssembly.fromJson(json);
      expect(assembly.arrivalMarketId, 401);
      final listItem = AssemblyItem.fromJson(json);
      expect(listItem.arrivalMarketId, 401);
      expect(listItem.arrivalMarket, assembly.arrivalMarket);
      expect(listItem.arrivalMarketZh, assembly.arrivalMarketZh);
      final created = Assembly.fromJson(json);
      expect(created.arrivalMarketId, 401);
      expect(created.arrivalMarket, assembly.arrivalMarket);
      expect(created.arrivalMarketZh, assembly.arrivalMarketZh);
      final track = TrackItem(
        code: 'NOTE-TRACK',
        status: zh ? '集运中' : 'В сборке',
        statusCode: 'in_assembly',
        date: now,
        createdAt: now,
        updatedAt: now,
        groupId: '43',
        assembly: assembly,
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authProvider.overrideWith(_Auth.new),
            clientProfileProvider.overrideWith((_) async => _profile(402)),
            clientCarrierTrackingProvider((
              assemblyId: 43,
              invoiceId: null,
            )).overrideWith((ref) async => const ClientCarrierTracking()),
            activeClientCodeProvider.overrideWithValue('2A-TEST'),
            trackStatusesProvider.overrideWith((_) async => []),
            assemblyStatusesProvider.overrideWith((_) async => []),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: _cargoTheme(AppInterfaceStyle.bubble),
            locale: Locale(language),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) =>
                RepaintBoundary(key: key, child: child!),
            home: Scaffold(
              body: TracksScreen.embedded(tracks: [track], asAssembly: true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey('client-track-card-ASM-NOTE')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(zh ? '基本' : 'Основное'));
      await tester.pumpAndSettle();
      expect(find.text(zh ? '到货市场' : 'Рынок прибытия'), findsOneWidget);
      expect(
        find.text(zh ? '南门（19公里）' : 'Южные ворота (19 км)'),
        findsOneWidget,
      );
      await savePixsoRender(
        tester,
        key,
        'details-$language',
        environmentKey: 'MARKET_RENDER_DIR',
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'a matching profile outranks the carrier default without a manual tap',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        tariffs: [
          {..._tariff(_both), 'defaultArrivalMarketId': 401},
        ],
        style: AppInterfaceStyle.strict,
      );
      await w.fill();
      w.expectSelection(402);
      await w.capture('strict');
      await w.review();
      expect(find.text('Люблино'), findsOneWidget);
      await w.send(402);
    },
  );

  testWidgets(
    'an empty profile selects the carrier default by ID even after a rename',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        preferred: null,
        tariffs: [
          {
            ..._tariff([
              _north,
              {..._south, 'name': 'Переименованный рынок', 'nameZh': null},
            ]),
            'defaultArrivalMarketId': 401,
          },
        ],
      );
      await w.fill();
      w.expectSelection(401);
      await w.review();
      expect(find.text('Переименованный рынок'), findsOneWidget);
      await w.send(401);
    },
  );

  testWidgets(
    'an empty profile falls back to South Gates on an older tariff, until overridden',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        preferred: null,
        tariffs: [
          _tariff([_north, _south]),
        ],
      );
      await w.fill();
      w.expectSelection(401);
      await w.capture('default-south');
      await w.tap(w.market(402));
      await w.reopen();
      w.expectSelection(402);
      expect(find.text(w.description), findsOneWidget);
      await w.review();
      await w.send(402);
    },
  );

  for (final row in [
    (
      reason: 'the carrier explicitly has no default',
      tariff: {..._tariff(_both), 'defaultArrivalMarketId': null},
    ),
    (
      reason: 'the default is outside the carrier list',
      tariff: {..._tariff(_both), 'defaultArrivalMarketId': 999},
    ),
    (reason: 'South Gates is unavailable', tariff: _tariff([_east, _north])),
    (
      reason: 'a different market name merely contains South Gates',
      tariff: _tariff([
        {..._south, 'name': 'Южные ворота — склад 2', 'nameZh': null},
        _north,
      ]),
    ),
  ]) {
    testWidgets(
      'requires a choice when the profile is empty and ${row.reason}',
      (tester) async {
        final w = _Wizard(tester);
        await w.open(preferred: null, tariffs: [row.tariff]);
        await w.fill();
        w.expectSelection(
          null,
          options: [
            for (final market in row.tariff['arrivalMarkets'] as List)
              market['id'] as int,
          ],
        );
        expect(w.api.attempts, isEmpty);
        await w.tap(w.market(402));
        await w.review();
        await w.send(402);
      },
    );
  }

  testWidgets('an incompatible profile never falls through to South Gates', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(
      preferred: 505,
      tariffs: [
        {..._tariff(_both), 'defaultArrivalMarketId': 401},
      ],
    );
    await w.fill();
    w.expectSelection(null);
    await w.capture('manual');
    expect(w.api.attempts, isEmpty);
    await w.tap(w.market(402));
    await w.review();
    await w.send(402);
  });

  for (final manual in [false, true]) {
    testWidgets(
      'a delayed profile respects the current manual choice ($manual)',
      (tester) async {
        final w = _Wizard(tester);
        final profile = Completer<ClientProfile?>();
        await w.open(loadProfile: () => profile.future);
        await w.fill();
        w.expectSelection(null);
        if (manual) await w.tap(w.market(401));
        profile.complete(_profile(402));
        await tester.pumpAndSettle();
        final selected = manual ? 401 : 402;
        w.expectSelection(selected);
        expect(find.text(w.description), findsOneWidget);
        await w.review();
        await w.send(selected);
      },
    );
  }

  for (final source in ['missing', 'offline', 'other client']) {
    testWidgets('a $source profile cannot choose a destination automatically', (
      tester,
    ) async {
      final w = _Wizard(tester);
      await w.open(
        loadProfile: () async => switch (source) {
          'missing' => null,
          'offline' => throw TimeoutException('missing profile'),
          _ => _profile(402, clientId: assemblyTrainingClientId + 1),
        },
      );
      await w.fill();
      w.expectSelection(null);
      expect(find.textContaining('missing profile'), findsNothing);
      await w.tap(w.market(401));
      await w.review();
      await w.send(401);
    });
  }

  testWidgets('a new tariff list recalculates automatic choices in a draft', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(
      preferred: null,
      tariffs: [
        _tariff([_north]),
      ],
    );
    await w.fill();
    w.api.rows = [
      {..._tariff(_both), 'defaultArrivalMarketId': 401},
    ];
    await w.reopen();
    w.expectSelection(401);
    expect(find.text(w.description), findsOneWidget);
    await w.review();
    await w.send(401);
  });

  testWidgets(
    'a rejected profile market cannot be auto-selected from a stale refresh',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      w.expectSelection(402);
      await w.review();
      w.api.rejection = 'ARRIVAL_MARKET_UNAVAILABLE';
      w.api.rows = [
        _tariff([_north, _south, _east]),
      ];
      await w.tapTarget('assembly.review');
      expect(w.api.reads, 2);
      expect(w.api.attempts.single['arrivalMarketId'], 402);
      expect(w.market(402), findsNothing);
      expect(find.text(w.description), findsOneWidget);
      w.expectSelection(null, options: [401, 403]);
      await w.tap(w.market(403));
      await w.tapTarget('assembly.wizard.next.0');
      await w.send(403);
    },
  );

  testWidgets(
    'opening from the assembly tab retains a long market and allows keyboard input',
    (tester) async {
      const name =
          'Южные ворота (19 км) · грузовой терминал международной доставки, склад № 12';
      final w = _Wizard(tester);
      await w.open(
        tariffs: [
          _tariff([
            {..._south, 'name': name},
            _north,
          ]),
        ],
        preferred: 505,
      );
      tester.view.physicalSize = const Size(320, 844);
      await tester.pumpAndSettle();
      expect(find.text('В вашем профиле'), findsNothing);
      expect(find.bySemanticsLabel(RegExp('Южные ворота')), findsWidgets);
      await w.tap(w.market(401));
      await w.fill();
      await w.reopen(throughPicker: true);
      expect(w.registry.contextFor('assembly.wizard.ready.0'), isNotNull);
      expect(await exerciseCurrentRouteEditors(tester), 1);
      await w.capture('picker');
      await w.review();
      expect(find.text(name), findsOneWidget);
      await w.send(401);
    },
  );

  testWidgets(
    'an unavailable market stays blocked across tariffs with the same carrier',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.tap(w.market(401));
      await w.review();
      w.api.rows = [_tariff(_both), _tariff(_both, id: 999)];
      w.api.rejection = 'ARRIVAL_MARKET_UNAVAILABLE';
      await w.tapTarget('assembly.review');
      expect(find.text('Люблино'), findsOneWidget);
      expect(find.text('Южные ворота (19 км)'), findsNothing);
      await w.tapTarget('assembly.tariff');
      await w.tapTarget('assembly.tariff.999');
      expect(find.text('Южные ворота (19 км)'), findsNothing);
      expect(find.text(w.description), findsOneWidget);
      expect(w.api.attempts, hasLength(1));
    },
  );

  test('legacy tariffs accept only one exact known name for South Gates', () {
    for (final name in [
      'Южные ворота (19 км)',
      'Южные ворота',
      '19 километр',
      '19 км',
      '19км',
    ]) {
      final tariff = Tariff.fromJson(
        _tariff([
          _north,
          {..._south, 'name': name},
        ]),
      );
      expect(tariff.defaultArrivalMarketId, 401, reason: name);
    }
    final ambiguous = Tariff.fromJson(
      _tariff([
        _south,
        {..._east, 'name': '19 км'},
      ]),
    );
    expect(ambiguous.defaultArrivalMarketId, isNull);
  });

  testWidgets(
    'a legacy Lyublino preference overrides the default for an empty ID',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        loadProfile: () async => ClientProfile.fromJson({
          'id': assemblyTrainingClientId,
          'terminal': 'lyublino',
        }),
      );
      await w.fill();
      w.expectSelection(402);
      await w.review();
      await w.send(402);
    },
  );

  test('tariff parser distinguishes legacy, missing and duplicate markets', () {
    expect(
      Tariff.fromJson(_tariff(null)..remove('arrivalMarkets')).arrivalMarkets,
      isNull,
    );
    expect(Tariff.fromJson(_tariff(null)).arrivalMarkets, isNull);
    expect(Tariff.fromJson(_tariff([])).arrivalMarkets, isEmpty);
    final parsed = Tariff.fromJson(
      _tariff([
        _north,
        _north,
        {'id': 0, 'name': 'invalid'},
        {'id': 2, 'name': '  '},
        {'id': 1, 'name': ' Ворота ', 'nameZh': ' '},
      ]),
    );
    expect(parsed.cargoCarrierId, 41);
    expect(parsed.arrivalMarkets, [
      (id: 402, name: 'Люблино', nameZh: '柳布利诺'),
      (id: 1, name: 'Ворота', nameZh: null),
    ]);
  });

  const noBox = {
    ..._east,
    'disabledPackagingTypeIds': [assemblyTrainingPackagingId],
  };
  const noAddon = {
    ..._north,
    'disabledPackagingTypeIds': [910302],
  };

  testWidgets(
    'a market change removes a forbidden primary and prevents sending',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        tariffs: [
          _tariff([_north, noBox]),
        ],
      );
      await w.fill();
      await w.review();
      for (var i = 0; i < 3; i++) {
        await w.tap(find.text('Назад'));
      }
      await w.tap(w.market(403));
      await w.tapTarget('assembly.wizard.next.0');
      await w.tapTarget('assembly.wizard.next.1');
      expect(find.text('TRAINING — Box'), findsNothing);
      expect(find.text('Нет доступной упаковки'), findsOneWidget);
      expect(w.registry.contextFor('assembly.wizard.waiting.2'), isNotNull);
      expect(w.api.attempts, isEmpty);
    },
  );

  testWidgets(
    'a stale review draft returns to packing before removing an addon',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.review();
      await w.tap(find.text('Назад'));
      await w.tap(find.text('TRAINING — Protection'));
      await w.tapTarget('assembly.wizard.next.2');
      w.api.rows = [
        _tariff([_south, noAddon]),
      ];
      await w.reopen();
      expect(find.textContaining('Эта упаковка недоступна'), findsOneWidget);
      expect(find.text('TRAINING — Protection'), findsNothing);
      expect(w.registry.contextFor('assembly.wizard.ready.2'), isNotNull);
      await w.tapTarget('assembly.wizard.next.2');
      await w.send(402);
      expect(w.api.attempts.single['packagingTypeIds'], [
        assemblyTrainingPackagingId,
      ]);
    },
  );

  testWidgets(
    'a rejected packaging refreshes restrictions and preserves the selected market',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(zh: true, preferred: 401);
      await w.fill();
      await w.tap(w.market(402));
      await w.review();
      w.api.rows = [
        _tariff([_south, noAddon]),
      ];
      w.api.rejection = 'MARKET_PACKAGING_UNAVAILABLE';
      await w.tapTarget('assembly.review');
      expect(find.textContaining('所选市场不支持此包装'), findsOneWidget);
      expect(find.textContaining('raw server diagnostics'), findsNothing);
      w.expectSelection(402);
      await w.tapTarget('assembly.wizard.next.0');
      await w.tapTarget('assembly.wizard.next.1');
      expect(find.text('TRAINING — Protection'), findsNothing);
      expect(w.api.attempts, hasLength(1));
    },
  );

  test(
    'market restrictions ignore invalid IDs and are scoped to each market',
    () {
      final tariff = Tariff.fromJson(
        _tariff([
          _south,
          {
            ..._north,
            'disabledPackagingTypeIds': [100, 100, 0, -1, null],
          },
          {
            ..._north,
            'disabledPackagingTypeIds': [101],
          },
          noBox,
        ]),
      );
      expect(tariff.disabledPackagingByMarket, {
        402: {100, 101},
        403: {assemblyTrainingPackagingId},
      });
      expect(Tariff.fromJson(_tariff(null)).disabledPackagingByMarket, isEmpty);
    },
  );

  testWidgets(
    'unloading conflict blocks the same combination but keeps other options',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.review();
      await w.tap(find.text('Назад'));
      await w.tap(find.text('TRAINING — Protection'));
      await w.tapTarget('assembly.wizard.next.2');
      w.api.rejection = 'UNLOADING_RULE_CONFLICT';
      await w.tapTarget('assembly.review');
      expect(find.textContaining('разные условия разгрузки'), findsOneWidget);
      await w.tapTarget('assembly.wizard.next.0');
      await w.tapTarget('assembly.wizard.next.1');
      expect(w.registry.contextFor('assembly.wizard.waiting.2'), isNotNull);
      await w.tap(find.text('TRAINING — Protection'));
      await w.tapTarget('assembly.wizard.next.2');
      await w.send(402);
      expect(w.api.attempts.last['packagingTypeIds'], [
        assemblyTrainingPackagingId,
      ]);
    },
  );

  for (final found in [false, true]) {
    testWidgets(
      'a pending request is checked before validating a newly banned packing (found $found)',
      (tester) async {
        final w = _Wizard(tester);
        await w.open();
        await w.fill();
        await w.review();
        w.api
          ..loseResponse = true
          ..failCheck = true
          ..committed = found;
        await w.tapTarget('assembly.review');
        w.api.rows = [
          _tariff([
            _south,
            {
              ..._north,
              'disabledPackagingTypeIds': [assemblyTrainingPackagingId],
            },
          ]),
        ];
        await w.reopen();
        w.api.failCheck = false;
        await w.tapTarget('assembly.review');
        expect(w.api.operations, ['create', 'resolve', 'resolve']);
        expect(w.api.checks.last, w.api.attempts.single);
        if (found) {
          expect(find.text('Сборка SB-2026-991 создана'), findsOneWidget);
        } else {
          expect(find.text('Нет доступной упаковки'), findsOneWidget);
          expect(w.registry.contextFor('assembly.wizard.waiting.2'), isNotNull);
        }
      },
    );
  }

  testWidgets('a removed market in a review draft returns to tariff choice', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open();
    await w.fill();
    await w.tap(w.market(402));
    await w.review();
    w.api.rows = [
      _tariff([_east, _south]),
    ];
    await w.reopen();
    expect(find.text(w.description), findsOneWidget);
    expect(
      find.textContaining('Выбранный рынок больше недоступен'),
      findsOneWidget,
    );
    expect(w.registry.contextFor('assembly.wizard.waiting.0'), isNotNull);
    expect(w.market(402), findsNothing);
    await w.tap(w.market(403));
    await w.review();
    await w.send(403);
  });
  testWidgets(
    'a formerly unique market does not override an incompatible profile',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        preferred: 505,
        tariffs: [
          _tariff([_north]),
        ],
      );
      await w.fill();
      w.api.rows = [_tariff(_both)];
      await w.reopen();
      expect(w.market(402), findsOneWidget);
      expect(find.textContaining('больше недоступен'), findsNothing);
      expect(w.registry.contextFor('assembly.wizard.waiting.0'), isNotNull);
      await w.tap(w.market(401));
      await w.review();
      await w.send(401);
    },
  );
  testWidgets(
    'one market is shown immediately and sent even when the profile differs',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(
        tariffs: [
          _tariff([_east]),
        ],
      );
      expect(find.text('Восточный терминал'), findsOneWidget);
      expect(find.text('В вашем профиле'), findsNothing);
      await w.capture('only');
      await w.fill();
      await w.review();
      expect(find.text('Восточный терминал'), findsOneWidget);
      await w.send(403);
    },
  );
  testWidgets('a tariff without a carrier uses the original payload', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(tariffs: [_tariff(null)]);
    expect(find.text('Рынок прибытия'), findsNothing);
    await w.fill();
    await w.review();
    await w.send(null);
    expect(
      w.api.attempts.single.containsKey('expectedForwardingRevision'),
      isFalse,
    );
  });
  testWidgets('no destination disables the tariff until refresh succeeds', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(tariffs: [_tariff([])]);
    await w.fill();
    expect(w.registry.contextFor('assembly.wizard.waiting.0'), isNotNull);
    await w.capture('empty');
    const button = ValueKey('assembly-market-refresh');
    w.api.failRead = true;
    await w.tap(find.byKey(button));
    expect(find.textContaining('Не удалось обновить тарифы'), findsOneWidget);
    expect(w.api.attempts, isEmpty);
    expect(find.text(w.description), findsOneWidget);
    w.api.rows = [
      _tariff([_south]),
    ];
    await w.tap(find.byKey(button));
    expect(find.textContaining('Не удалось обновить тарифы'), findsNothing);
    await w.review();
    await w.send(401);
  });
  testWidgets('changing tariffs clears a market that cannot be served', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open(
      tariffs: [
        _tariff(_both),
        _tariff([_east, _south], id: 999, carrier: 66),
      ],
    );
    Future<void> tariff(int id) async {
      await w.tapTarget('assembly.tariff');
      await w.tapTarget('assembly.tariff.$id');
    }

    await tariff(assemblyTrainingTariffId);
    await w.fill();
    await w.tap(w.market(402));
    await tariff(999);
    expect(w.market(402), findsNothing);
    expect(w.registry.contextFor('assembly.wizard.waiting.0'), isNotNull);
    await w.tap(w.market(401));
    await tariff(assemblyTrainingTariffId);
    expect(w.registry.contextFor('assembly.wizard.ready.0'), isNotNull);
    await w.review();
    await w.send(401);
  });
  testWidgets(
    'carrier removed during checkout restores legacy rules on first refresh',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.tap(w.market(401));
      await w.review();
      w.api.rejection = 'ARRIVAL_MARKET_UNAVAILABLE';
      w.api.rows = [_tariff(null)];
      await w.tapTarget('assembly.review');
      expect(w.api.reads, 2);
      expect(w.api.attempts, hasLength(1));
      expect(find.text('Обновить список'), findsNothing);
      expect(find.text(w.description), findsOneWidget);
      expect(w.registry.contextFor('assembly.wizard.ready.0'), isNotNull);
      await w.capture('removed');
      await w.tapTarget('assembly.wizard.next.0');
      expect(find.text('Южные ворота (19 км)'), findsNothing);
      expect(find.text('Рынок прибытия'), findsNothing);
      await w.send(null);
      expect(w.api.reads, 2);
    },
  );

  testWidgets(
    'a recovered carrier offers fresh markets after a single reload',
    (tester) async {
      final w = _Wizard(tester);
      await w.open(zh: true);
      await w.fill();
      await w.tap(w.market(401));
      await w.review();
      w.api.rejection = 'CARRIER_UNAVAILABLE';
      w.api.rows = [
        _tariff([_east, _north]),
      ];
      await w.tapTarget('assembly.review');
      expect(w.api.reads, 2);
      expect(w.api.attempts, hasLength(1));
      expect(find.text('刷新列表'), findsNothing);
      expect(find.textContaining('承运商不可用'), findsNothing);
      expect(w.market(401), findsNothing);
      expect(w.market(402), findsOneWidget);
      expect(w.market(403), findsOneWidget);
      expect(find.text(w.description), findsOneWidget);
      w.expectSelection(402, options: [402, 403]);
      await w.capture('recovered');
      await w.tap(w.market(403));
      await w.tapTarget('assembly.wizard.next.0');
      expect(find.text('东站'), findsOneWidget);
      await w.send(403);
      expect(w.api.reads, 2);
    },
  );

  for (final zh in [false, true]) {
    final language = zh ? 'zh' : 'ru';
    final send = zh ? '提交打包' : 'Отправить на сборку';
    final success = zh ? '集运单 SB-2026-991 已创建' : 'Сборка SB-2026-991 создана';
    final unavailable = zh ? '暂时无法核对集运单' : 'Не удалось проверить сборку';
    final missing = zh ? '暂未找到集运单' : 'Сборка пока не найдена';

    testWidgets(
      'an immediate $language check confirms the actual request and prevents resubmission',
      (tester) async {
        final w = _Wizard(tester);
        await w.open(zh: zh);
        await w.fill();
        await w.review();
        w.api
          ..loseResponse = true
          ..committed = true;
        await w.tapTarget('assembly.review');
        expect(w.sandbox.assemblyCreated, isTrue);
        expect(w.api.operations, ['create', 'resolve']);
        expect(w.api.checks.single, w.api.attempts.single);
        expect(find.text(success).hitTestable(), findsOneWidget);
        expect(find.text(send), findsNothing);
        await w.capture('found-$language');
        final before = w.api.trackReads;
        await w.tap(find.text(zh ? '关闭' : 'Закрыть'));
        expect(find.bySubtype<TrackSheetSurface>(), findsNothing);
        expect(w.api.trackReads, greaterThan(before));
        expect(w.api.attempts, hasLength(1));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'a $language retry after an explicit negative rechecks and creates exactly once',
      (tester) async {
        final w = _Wizard(tester);
        await w.open(zh: zh);
        await w.fill();
        await w.tap(w.market(401));
        await w.review();
        w.api.loseResponse = true;
        await w.tapTarget('assembly.review');
        expect(w.sandbox.assemblyCreated, isFalse);
        expect(find.textContaining(missing).hitTestable(), findsOneWidget);
        expect(find.text(send).hitTestable(), findsOneWidget);
        expect(find.text(w.description), findsOneWidget);
        expect(w.api.operations, ['create', 'resolve']);
        await w.capture('missing-$language');
        await w.tapTarget('assembly.review');
        expect(w.api.operations, ['create', 'resolve', 'resolve', 'create']);
        expect(w.api.checks, [w.api.attempts.first, w.api.attempts.first]);
        expect(w.api.attempts.last, w.api.attempts.first);
        expect(w.sandbox.assemblyCreated, isTrue);
        expect(find.bySubtype<TrackSheetSurface>(), findsNothing);
        await tester.pump(const Duration(seconds: 4));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'an offline $language retry preserves the form, then finds the committed request',
      (tester) async {
        final w = _Wizard(tester);
        await w.open(zh: zh);
        await w.fill();
        await w.tap(w.market(401));
        await w.review();
        w.api
          ..loseResponse = true
          ..overallTimeout = true
          ..committed = true
          ..failCheck = true;
        await w.tapTarget('assembly.review');
        await w.tapTarget('assembly.review');
        expect(w.api.operations, ['create', 'resolve', 'resolve']);
        expect(find.textContaining(unavailable).hitTestable(), findsOneWidget);
        expect(find.textContaining(zh ? '“集运单”' : '«Сборки»'), findsNothing);
        expect(find.textContaining('deadline exceeded'), findsNothing);
        expect(find.text(w.description), findsOneWidget);
        expect(
          find.text(zh ? '南门（19公里）' : 'Южные ворота (19 км)'),
          findsOneWidget,
        );
        expect(find.text(send).hitTestable(), findsOneWidget);
        await w.capture('unchecked-$language');
        w.api.failCheck = false;
        await w.tapTarget('assembly.review');
        expect(find.text(success).hitTestable(), findsOneWidget);
        expect(find.text(send), findsNothing);
        expect(w.api.operations, ['create', 'resolve', 'resolve', 'resolve']);
        expect(w.api.checks, everyElement(w.api.attempts.single));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final secondTimeout in [false, true]) {
    testWidgets(
      'resolves a late first write after the edited request ${secondTimeout ? "times out" : "loses its tracks"}',
      (tester) async {
        final w = _Wizard(tester);
        await w.open();
        await w.fill();
        await w.review();
        w.api
          ..loseResponse = true
          ..firstCommitsOnRetry = true;
        await w.tapTarget('assembly.review');
        expect(w.api.operations, ['create', 'resolve']);
        for (var i = 0; i < 3; i++) {
          await w.tap(find.text('Назад'));
        }
        await w.tap(w.market(401));
        for (var i = 0; i < 3; i++) {
          await w.tapTarget('assembly.wizard.next.$i');
        }
        if (secondTimeout) {
          w.api.loseResponse = true;
        } else {
          w.api.rejection = 'ASSEMBLY_TRACKS_UNAVAILABLE';
        }
        await w.tapTarget('assembly.review');
        expect(w.api.attempts, hasLength(2));
        final first = w.api.attempts.first;
        final second = w.api.attempts.last;
        expect(first['arrivalMarketId'], 402);
        expect(second['arrivalMarketId'], 401);
        expect(second['assemblyRequestId'], isNot(first['assemblyRequestId']));
        expect(w.api.checks, [first, first, if (secondTimeout) second, first]);
        expect(find.text('Сборка SB-2026-991 создана'), findsOneWidget);
        expect(find.text('Треки недоступны'), findsNothing);
        expect(find.text('Южные ворота (19 км)'), findsNothing);
        expect(find.text('Отправить на сборку'), findsNothing);
        await w.tap(find.text('Закрыть'));
        expect(w.api.attempts, hasLength(2));
      },
    );
  }

  testWidgets('two unknown writes share one five-second verification window', (
    tester,
  ) async {
    final w = _Wizard(tester);
    await w.open();
    await w.fill();
    await w.review();
    w.api.loseResponse = true;
    await w.tapTarget('assembly.review');
    for (var i = 0; i < 3; i++) {
      await w.tap(find.text('Назад'));
    }
    await w.tap(w.market(401));
    for (var i = 0; i < 3; i++) {
      await w.tapTarget('assembly.wizard.next.$i');
    }
    w.api.loseResponse = true;
    await w.tapTarget('assembly.review');
    expect(w.api.attempts, hasLength(2));
    w.api.checks.clear();
    final gate = Completer<void>();
    w.api.checkGate = gate;
    await tester.tap(find.text('Отправить на сборку'));
    await tester.pump();
    expect(w.api.checks, [w.api.attempts.last, w.api.attempts.first]);
    await tester.pump(const Duration(seconds: 5, milliseconds: 100));
    await tester.pump();
    expect(find.textContaining('Не удалось проверить сборку'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(w.api.attempts, hasLength(2));
  });

  for (final found in [false, true]) {
    testWidgets(
      'editing the market checks the original payload before any new write (found $found)',
      (tester) async {
        final w = _Wizard(tester);
        await w.open();
        await w.fill();
        await w.review();
        w.api
          ..loseResponse = true
          ..committed = found
          ..failCheck = true;
        await w.tapTarget('assembly.review');
        for (var i = 0; i < 3; i++) {
          await w.tap(find.text('Назад'));
        }
        await w.tap(w.market(401));
        await w.tapTarget('assembly.wizard.next.0');
        await w.tapTarget('assembly.wizard.next.1');
        await w.tapTarget('assembly.wizard.next.2');
        await w.tapTarget('assembly.review');
        expect(w.api.attempts, hasLength(1));
        expect(w.api.attempts.first['arrivalMarketId'], 402);
        expect(find.text('Южные ворота (19 км)'), findsOneWidget);
        w.api.failCheck = false;
        await w.tapTarget('assembly.review');
        expect(w.api.checks, hasLength(3));
        expect(w.api.checks, everyElement(w.api.attempts.first));
        if (found) {
          expect(w.api.attempts, hasLength(1));
          expect(find.text('Сборка SB-2026-991 создана'), findsOneWidget);
          expect(find.text('Южные ворота (19 км)'), findsNothing);
        } else {
          expect(w.api.attempts, hasLength(2));
          expect(w.api.attempts.last['arrivalMarketId'], 401);
          expect(
            w.api.attempts.last['assemblyRequestId'],
            isNot(w.api.attempts.first['assemblyRequestId']),
          );
          expect(w.api.attempts.last['goodsDescription'], w.description);
          expect(w.sandbox.assemblyCreated, isTrue);
          await tester.pump(const Duration(seconds: 4));
        }
      },
    );
  }

  testWidgets(
    'an unresolved draft survives dismissal and a stale server, duplicate taps cannot submit',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.review();
      w.api
        ..loseResponse = true
        ..checkStatus = 404;
      await w.tapTarget('assembly.review');
      final reads = w.api.trackReads;
      await w.reopen();
      expect(w.api.trackReads, reads);
      expect(find.text(w.description), findsOneWidget);
      await w.tapTarget('assembly.review');
      expect(w.api.attempts, hasLength(1));
      expect(find.textContaining('raw server diagnostics'), findsNothing);
      w.api.checkStatus = 409;
      await w.tapTarget('assembly.review');
      expect(find.textContaining('Обратитесь в поддержку'), findsOneWidget);
      await w.capture('conflict');
      expect(w.api.attempts, hasLength(1));
      final gate = Completer<void>();
      w.api
        ..checkStatus = 200
        ..checkGate = gate;
      final button = find.text('Отправить на сборку');
      await tester.tap(button);
      await tester.tap(button);
      await tester.pump();
      expect(find.text('Проверяем сборку…'), findsOneWidget);
      expect(w.api.operations, [
        'create',
        'resolve',
        'resolve',
        'resolve',
        'resolve',
      ]);
      await tester.pump(const Duration(milliseconds: 230));
      await w.capture('checking');
      gate.complete();
      await tester.pumpAndSettle();
      expect(w.api.attempts, hasLength(2));
      expect(w.api.attempts.last, w.api.attempts.first);
      expect(w.sandbox.assemblyCreated, isTrue);
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'a delayed resolve never writes in the background after timeout',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.review();
      final gate = Completer<void>();
      w.api
        ..loseResponse = true
        ..checkGate = gate;
      await tester.tap(find.text('Отправить на сборку'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      gate.complete();
      await tester.pumpAndSettle();
      expect(w.api.operations, ['create', 'resolve']);
      expect(
        find.textContaining('Не удалось проверить сборку'),
        findsOneWidget,
      );
      expect(find.text(w.description), findsOneWidget);
      await w.tapTarget('assembly.review');
      expect(w.api.operations, ['create', 'resolve', 'resolve', 'create']);
      expect(w.api.attempts.first, w.api.attempts.last);
      await tester.pump(const Duration(seconds: 4));
    },
  );

  testWidgets(
    'after a confirmed absence a track conflict preserves details without a third send',
    (tester) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.review();
      w.api.loseResponse = true;
      await w.tapTarget('assembly.review');
      w.api.rejection = 'ASSEMBLY_TRACKS_UNAVAILABLE';
      await w.tapTarget('assembly.review');
      expect(find.text('Треки недоступны'), findsOneWidget);
      expect(w.api.attempts, hasLength(2));
      expect(w.api.attempts.first, w.api.attempts.last);
      await tester.tapAt(const Offset(90, 40));
      await tester.pumpAndSettle();
      expect(find.text('Треки недоступны'), findsNothing);
      expect(find.text('Проверьте сборку'), findsOneWidget);
      expect(find.text(w.description), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      expect(w.api.attempts, hasLength(2));
      expect(tester.takeException(), isNull);
    },
  );

  for (final code in [
    'ASSEMBLY_REQUEST_CONFLICT',
    'ASSEMBLY_REQUEST_UNAVAILABLE',
  ]) {
    testWidgets('$code retains its key for resolution, without a new write', (
      tester,
    ) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.review();
      w.api
        ..rejection = code
        ..checkStatus = 409;
      await w.tapTarget('assembly.review');
      expect(find.textContaining('Обратитесь в поддержку'), findsOneWidget);
      expect(find.textContaining('raw server diagnostics'), findsNothing);
      w.api
        ..checkStatus = 200
        ..committed = true;
      await w.tapTarget('assembly.review');
      expect(find.text('Сборка SB-2026-991 создана'), findsOneWidget);
      expect(w.api.operations, ['create', 'resolve', 'resolve']);
      expect(w.api.checks, everyElement(w.api.attempts.single));
    });
  }

  for (final code in [
    'CARGO_MARKET_CONFLICT',
    'CARGO_MARKET_REQUIRED',
    'ARRIVAL_MARKET_REQUIRED',
    'ARRIVAL_MARKET_INVALID',
    'ARRIVAL_MARKET_UNAVAILABLE',
    'CARRIER_UNAVAILABLE',
  ]) {
    testWidgets('$code refreshes only tariffs and keeps the draft', (
      tester,
    ) async {
      final w = _Wizard(tester);
      await w.open();
      await w.fill();
      await w.tap(w.market(401));
      await w.review();
      w.api.rejection = code;
      w.api.rows = [
        _tariff([_east, _north], carrier: 56),
      ];
      await w.tapTarget('assembly.review');
      expect(w.api.reads, 2);
      expect(w.api.attempts, hasLength(1));
      expect(w.market(401), findsNothing);
      expect(find.textContaining('raw server diagnostics'), findsNothing);
      expect(find.text(w.description), findsOneWidget);
      w.expectSelection(402, options: [402, 403]);
      if (code == 'ARRIVAL_MARKET_UNAVAILABLE') await w.capture('changed');
      await w.tap(w.market(403));
      await w.tapTarget('assembly.wizard.next.0');
      expect(find.text('Восточный терминал'), findsOneWidget);
      await w.send(403);
      expect(
        w.api.attempts[0]['assemblyRequestId'],
        isNot(w.api.attempts[1]['assemblyRequestId']),
      );
    });
  }
}
