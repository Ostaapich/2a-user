import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:dio/dio.dart';
import 'package:excel/excel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_catalog_xlsx.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_repository.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_repository.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_workflow_repository.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/presentation/sp_purchase_workflow.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/presentation/sp_v2_purchase_detail_screen.dart';

import '../../helpers/pixso_render.dart';

const _purchase = SpV2Purchase(
  id: 126,
  kind: 'group',
  title: 'Осенняя закупка',
  status: 'collecting_payments',
  statusLabel: 'Доставка начислена',
  isAcceptingItems: false,
);

const _charges = [
  (id: 1, name: 'Анна Смирнова', grams: 20000, due: 40000, paid: 20000),
  (id: 2, name: 'Борис Иванов', grams: 50000, due: 100000, paid: 100000),
  (id: 3, name: 'Мария Ким', grams: 20000, due: 40000, paid: 0),
];

SpWorkflow _fixture({int extra = 0, Map<String, dynamic>? receipt}) =>
    SpWorkflow({
      'version': receipt == null ? 3 : 4,
      'assembly': {'id': 28, 'number': 'AC-208', 'received': true},
      'invoice': {'id': 42, 'number': '2A-126', 'cost': 100000, 'grossKg': 98},
      'posting': {
        'invoiceId': 42,
        'fingerprint': 'confirmed',
        'sourceCost': 100000,
        'cityCost': 50000,
      },
      'preview': {'fingerprint': 'confirmed'},
      'earnings': {'expected': 290000, 'actual': 230000 + extra},
      'customers': [
        for (final row in _charges)
          <String, dynamic>{
            'customerId': row.id,
            'name': row.name,
            'items': 1,
            'grams': row.grams,
            'goodsDue': 250000,
            'goodsPaid': 250000,
            'deliveryDue': row.due,
            'deliveryPaid': row.paid + (row.id == 1 ? extra : 0),
          },
      ],
      'receipts': [if (receipt != null) receipt],
    });

SpWorkflow _weighingFixture({bool weighed = false}) => SpWorkflow({
  'version': weighed ? 4 : 3,
  'assembly': {'id': 28, 'number': 'AC-208', 'received': true},
  'invoice': {'id': 42, 'number': '2A-126', 'cost': 100000, 'grossKg': 98},
  'weighed': weighed ? 4 : 3,
  'customers': [
    {'customerId': 1, 'name': 'Анна Смирнова', 'grams': 20000},
    {'customerId': 2, 'name': 'Борис Иванов', 'grams': 50000},
    {'customerId': 3, 'name': 'Мария Ким', 'grams': weighed ? 20000 : 8000},
  ],
  'tracks': [
    {
      'id': 7,
      'trackNumber': 'DEMO8801007',
      'grams': 20000,
      'customers': [
        {'customerId': 1, 'name': 'Анна Смирнова', 'grams': 12000},
        {'customerId': 3, 'name': 'Мария Ким', 'grams': 8000},
      ],
    },
    {
      'id': 8,
      'trackNumber': 'DEMO8801008',
      'grams': 8000,
      'customers': [
        {'customerId': 1, 'name': 'Анна Смирнова', 'grams': 8000},
      ],
    },
    {
      'id': 9,
      'trackNumber': 'DEMO8801009',
      'grams': 50000,
      'customers': [
        {'customerId': 2, 'name': 'Борис Иванов', 'grams': 50000},
      ],
    },
    {
      'id': 10,
      'trackNumber': 'DEMO8801010',
      'grams': weighed ? 12000 : null,
      'customers': [
        {'customerId': 3, 'name': 'Мария Ким', 'grams': weighed ? 12000 : null},
      ],
    },
  ],
});

const _anna = SpV2Customer(id: 1, fullName: 'Анна Смирнова');
const _shoes = SpV2Item(
  id: 23,
  title: 'Кроссовки',
  status: 'requested',
  statusLabel: 'Запрошен',
  customer: _anna,
  quantity: 2,
  clientPriceRub: 1800,
  comment: 'Существующая заметка по заказу',
);
const _groupOrder = SpV2Purchase(
  id: 126,
  title: 'Осенняя закупка',
  status: 'open',
  statusLabel: 'Открыта',
  currency: 'RUB',
  isAcceptingItems: true,
  items: [
    _shoes,
    SpV2Item(
      id: 24,
      title: 'Щётка для обуви',
      status: 'requested',
      statusLabel: 'Запрошен',
      customer: _anna,
      quantity: 1,
      clientPriceRub: 900,
    ),
  ],
);

SpWorkflow _orderProjection() => const SpWorkflow({
  'customers': [
    {
      'customerId': 1,
      'name': 'Анна Смирнова',
      'items': 2,
      'goodsDue': 450000,
      'goodsPaid': 0,
    },
  ],
});

class _CostApi extends ApiClient {
  final writes = <(String, Object?)>[];
  bool loseNextWriteResponse = false;
  int verificationReads = 0;
  Map<String, dynamic>? _committedItem;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/client/sp-v2/purchases/126') {
      verificationReads++;
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        data:
            {
                  'id': 126,
                  'items': [if (_committedItem != null) _committedItem],
                }
                as T,
      );
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: <dynamic>[] as T,
    );
  }

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    writes.add((path, data));
    if (loseNextWriteResponse) {
      loseNextWriteResponse = false;
      _committedItem = {'id': 23, ...data as Map<String, dynamic>};
      throw DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.connectionError,
      );
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'id': 23} as T,
    );
  }
}

class _WorkflowFixture extends SpWorkflowRepository {
  _WorkflowFixture() : super(ApiClient());

  SpWorkflow state = _fixture();
  final commands = <Map<String, dynamic>>[];
  bool loseFirstResponse = false;
  bool unavailable = false;

  @override
  Future<List<Map<String, dynamic>>> findAssemblies(
    int id,
    String query,
  ) async => [
    {
      'id': 28,
      'number': 'AC-208',
      'status': 'delivered',
      'invoices': [
        {'id': 42, 'invoiceNumber': '2A-126'},
        {'id': 43, 'invoiceNumber': '2A-127'},
      ],
    },
  ];

  @override
  Future<SpWorkflow> load(int id) async {
    if (unavailable) {
      final request = RequestOptions(path: '/workflow');
      throw DioException(
        requestOptions: request,
        response: Response<void>(requestOptions: request, statusCode: 404),
        type: DioExceptionType.badResponse,
      );
    }
    return state;
  }

  @override
  Future<SpWorkflow> update(int id, Map<String, dynamic> command) async {
    commands.add(command);
    if (command['action'] == 'link') {
      state = SpWorkflow({
        ...state.json,
        'version': state.version + 1,
        'invoice': {
          'id': command['invoiceId'],
          'number': '2A-127',
          'cost': 120000,
        },
      });
      return state;
    }
    if (command['action'] == 'weight') {
      state = _weighingFixture(weighed: true);
      return state;
    }
    state = _fixture(extra: command['amount'] as int, receipt: command);
    if (loseFirstResponse) {
      loseFirstResponse = false;
      throw DioException(
        requestOptions: RequestOptions(path: '/workflow'),
        type: DioExceptionType.receiveTimeout,
      );
    }
    return state;
  }
}

class _ArchiveFixture extends SpV2Repository {
  _ArchiveFixture() : super(ApiClient());

  final archivedIds = <int>[];

  @override
  Future<void> archivePurchase(int id) async => archivedIds.add(id);

  @override
  Future<SpV2PurchaseDirectoryPage> getPurchasesPage(
    SpV2PurchaseDirectoryQuery query,
  ) async => SpV2PurchaseDirectoryPage.fromResponse({'data': []});
}

class _TrackImportApi extends ApiClient {
  final requests = <String>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    requests.add(path);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data:
          {
                'clientCode': {'id': 2, 'code': 'TEST-02'},
                'candidates': <Object>[],
                'pagination': {
                  'page': 1,
                  'limit': 20,
                  'total': 0,
                  'totalPages': 1,
                },
              }
              as T,
    );
  }
}

Future<GlobalKey> _pump(
  WidgetTester tester,
  _WorkflowFixture fixture,
  Size size, {
  Locale locale = const Locale('ru'),
  SpPurchaseWorkflowTab tab = SpPurchaseWorkflowTab.payments,
  bool weighing = false,
  SpV2Purchase purchase = _purchase,
  ApiClient? costApi,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        spWorkflowRepositoryProvider.overrideWithValue(fixture),
        if (costApi != null)
          spV2RepositoryProvider.overrideWithValue(SpV2Repository(costApi)),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: locale,
          supportedLocales: const [Locale('ru'), Locale('zh')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: ThemeData(
            colorScheme: const ColorScheme.light(primary: Color(0xFFFF6B35)),
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFFF1EFE9),
            body: SpPurchaseWorkflowView(
              purchase: purchase,
              data: fixture.state,
              initialTab: tab,
              weighOnOpen: weighing,
              onReload: () {},
              onAddOrder: ({customer}) async {},
              onOrderSelected: (_, _) {},
              onSettings: () {},
              onExport: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

Future<GlobalKey> _pumpGroupOrder(
  WidgetTester tester,
  _WorkflowFixture repository, {
  SpV2Repository? purchaseRepository,
  SpOrganizerCapabilities capabilities = SpOrganizerCapabilities.unavailable,
  _TrackImportApi? trackImportApi,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(440, 956);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final router = GoRouter(
    initialLocation: '/sp-finance/purchases/126',
    routes: [
      GoRoute(path: '/sp-finance', builder: (_, _) => const SizedBox.shrink()),
      GoRoute(
        path: '/sp-finance/purchases/:id',
        builder: (_, state) => Scaffold(
          backgroundColor: const Color(0xFFF1EFE9),
          body: SpV2PurchaseDetailScreen(
            purchaseId: 126,
            workflow: true,
            workflowTab: state.uri.queryParameters['tab'] == 'delivery'
                ? SpPurchaseWorkflowTab.delivery
                : SpPurchaseWorkflowTab.orders,
            workflowCustomer: int.tryParse(
              state.uri.queryParameters['customer'] ?? '',
            ),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  final key = GlobalKey();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        spOrganizerCapabilitiesProvider.overrideWith(
          (ref) async => capabilities,
        ),
        spV2PurchaseDetailProvider(
          126,
        ).overrideWith((ref) async => _groupOrder),
        spWorkflowRepositoryProvider.overrideWithValue(repository),
        if (purchaseRepository != null)
          spV2RepositoryProvider.overrideWithValue(purchaseRepository),
        if (trackImportApi != null) ...[
          spV2CustomersProvider.overrideWith((ref) async => []),
          spOrganizerRepositoryProvider.overrideWithValue(
            SpOrganizerRepository(trackImportApi),
          ),
        ],
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp.router(
          routerConfig: router,
          locale: const Locale('ru'),
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: const ColorScheme.light(primary: Color(0xFFFF6B35)),
          ),
          supportedLocales: const [Locale('ru')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

void main() {
  setUpAll(loadPixsoFonts);

  testWidgets('track import is available before choosing a buyer', (
    tester,
  ) async {
    final api = _TrackImportApi();
    await _pumpGroupOrder(
      tester,
      _WorkflowFixture()..state = const SpWorkflow({'customers': []}),
      capabilities: SpOrganizerCapabilities.fromJson({'trackImport': true}),
      trackImportApi: api,
    );

    await tester.tap(find.text('Добавить заказ'));
    await tester.pumpAndSettle();

    expect(find.text('Добавить из трека'), findsOneWidget);
    expect(find.text('Создать новый товар'), findsOneWidget);
    await tester.tap(find.text('Добавить из трека'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('track-import-modal')), findsOneWidget);
    expect(api.requests, ['/client/sp-v2/purchases/126/items/import/track']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('organizer confirms moving the purchase to the archive', (
    tester,
  ) async {
    final archive = _ArchiveFixture();
    await _pumpGroupOrder(
      tester,
      _WorkflowFixture()..state = _orderProjection(),
      purchaseRepository: archive,
    );
    await tester.tap(find.byTooltip('Настройки этой СП'));
    await tester.pumpAndSettle();
    final remove = find.text('Удалить покупку');
    await tester.ensureVisible(remove);
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.text('Удалить покупку?'), findsOneWidget);
    expect(archive.archivedIds, isEmpty);
    await tester.tap(find.text('В архив'));
    await tester.pumpAndSettle();
    expect(archive.archivedIds, [126]);
    expect(find.byType(SpV2PurchaseDetailScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('organizer replaces a selected invoice at 320 px', (
    tester,
  ) async {
    final fixture = _WorkflowFixture();
    await _pump(
      tester,
      fixture,
      const Size(320, 700),
      tab: SpPurchaseWorkflowTab.delivery,
    );
    final change = find.text('Изменить накладную');
    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(change);
    await tester.pumpAndSettle();
    await tester.tap(find.text('AC-208').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('2A-127'));
    await tester.tap(find.text('2A-127'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сохранить накладную'));
    await tester.pumpAndSettle();
    expect(fixture.commands.single, {
      'action': 'link',
      'assemblyId': 28,
      'invoiceId': 43,
      'version': 3,
      'replace': true,
    });
    final charges = find.textContaining('Прежние начисления действуют');
    await tester.scrollUntilVisible(charges, 100);
    expect(charges, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Pixso 16:3265 and 16:3894 render and partial payment keeps the remainder',
    (tester) async {
      final fixture = _WorkflowFixture();
      final capture = await _pump(tester, fixture, const Size(440, 956));
      expect(find.text('600 ₽'), findsOneWidget);
      await savePixsoRender(
        tester,
        capture,
        '16:3265',
        environmentKey: 'PIXSO22_RENDER_DIR',
      );
      await tester.scrollUntilVisible(find.text('Записать оплату').first, 100);
      await tester.ensureVisible(find.text('Записать оплату').first);
      await tester.tap(find.text('Записать оплату').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '50,25');
      await tester.pumpAndSettle();
      expect(find.text('После записи останется 149,75 ₽.'), findsOneWidget);
      await savePixsoRender(
        tester,
        capture,
        '16:3894',
        environmentKey: 'PIXSO22_RENDER_DIR',
      );
      await tester.tap(find.text('Сохранить оплату'));
      await tester.pumpAndSettle();
      expect(fixture.commands.single['amount'], 5025);
      expect(fixture.commands.single['version'], 3);
      await tester.drag(find.byType(ListView), const Offset(0, 500));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('549,75 ₽'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a missing response resolves from history without recording again at 320 px',
    (tester) async {
      final fixture = _WorkflowFixture()..loseFirstResponse = true;
      final capture = await _pump(tester, fixture, const Size(320, 700));
      await tester.scrollUntilVisible(find.text('Записать оплату').first, 100);
      await tester.ensureVisible(find.text('Записать оплату').first);
      await tester.tap(find.text('Записать оплату').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить оплату'));
      await tester.pumpAndSettle();
      expect(find.text('Статус оплаты уточняется'), findsOneWidget);
      await savePixsoRender(
        tester,
        capture,
        '16:4096-320',
        environmentKey: 'PIXSO22_RENDER_DIR',
      );
      await tester.tap(find.text('Проверить историю'));
      await tester.pumpAndSettle();
      expect(fixture.commands, hasLength(1));
      expect(find.text('Проверить историю'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('payments remain readable in Chinese at 320 px', (tester) async {
    final capture = await _pump(
      tester,
      _WorkflowFixture(),
      const Size(320, 700),
      locale: const Locale('zh'),
    );
    expect(find.text('待收款'), findsOneWidget);
    expect(find.text('付款'), findsOneWidget);
    await savePixsoRender(
      tester,
      capture,
      '16:3265-zh-320',
      environmentKey: 'PIXSO22_RENDER_DIR',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'weighing four tracks sends grams and updates the customer total',
    (tester) async {
      final fixture = _WorkflowFixture()..state = _weighingFixture();
      final capture = await _pump(
        tester,
        fixture,
        const Size(440, 956),
        tab: SpPurchaseWorkflowTab.delivery,
        weighing: true,
      );
      expect(find.text('78 кг'), findsOneWidget);
      expect(find.text('Взвешено 3 из 4 треков'), findsOneWidget);
      final button = find.byTooltip('Найти трек');
      expect(button, findsOneWidget);
      await savePixsoRender(
        tester,
        capture,
        '16:14062',
        environmentKey: 'PIXSO22_RENDER_DIR',
      );
      await tester.tap(find.text('DEMO8801010'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сохранить вес 12 кг'));
      await tester.pumpAndSettle();
      expect(fixture.commands.single['allocations'], [
        {'customerId': 3, 'grams': 12000},
      ]);
      expect(find.text('90 кг'), findsOneWidget);
      expect(find.text('Взвешено 4 из 4 треков'), findsOneWidget);
      await savePixsoRender(
        tester,
        capture,
        '16:14165',
        environmentKey: 'PIXSO22_RENDER_DIR',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a group order opens a page with the goods payment and no legacy editor',
    (tester) async {
      final capture = await _pumpGroupOrder(
        tester,
        _WorkflowFixture()..state = _orderProjection(),
      );
      await tester.tap(find.text(_anna.fullName));
      await tester.pumpAndSettle();
      expect(find.text('Кроссовки'), findsOneWidget);
      expect(find.text('Стоимость товаров'), findsOneWidget);
      expect(find.textContaining(RegExp(r'4[   ]500 ₽')), findsOneWidget);
      await savePixsoRender(
        tester,
        capture,
        '16:629',
        environmentKey: 'PIXSO22_FOLLOWUP_RENDER_DIR',
      );
      await tester.tap(find.text('Кроссовки'));
      await tester.pumpAndSettle();
      expect(find.text('Редактировать товар'), findsNothing);
      expect(find.text('Перенести товар на клиента'), findsNothing);
      await tester.tap(find.text('Записать оплату товара'));
      await tester.pumpAndSettle();
      expect(find.text('Сохранить оплату'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the organizer edits a product and recovers a lost save response',
    (tester) async {
      final api = _CostApi()..loseNextWriteResponse = true;
      await _pumpGroupOrder(
        tester,
        _WorkflowFixture()..state = _orderProjection(),
        purchaseRepository: SpV2Repository(api),
      );
      await tester.tap(find.text(_anna.fullName));
      await tester.pumpAndSettle();

      final edit = find.byTooltip('Редактировать товар');
      expect(edit, findsNWidgets(2));
      await tester.tap(edit.first);
      await tester.pumpAndSettle();
      expect(find.text('Редактировать товар'), findsOneWidget);
      final title = find.widgetWithText(TextField, 'Что купить');
      expect(tester.widget<TextField>(title).controller?.text, 'Кроссовки');
      await tester.enterText(title, 'Кроссовки белые');
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();

      expect(api.writes.single.$1, '/client/sp-v2/items/23');
      expect(api.writes.single.$2, {'title': 'Кроссовки белые'});
      expect(api.verificationReads, 1);
      expect(find.text('Редактировать товар'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the workflow editor validates title and edits metadata only', (
    tester,
  ) async {
    final api = _CostApi();
    await _pumpGroupOrder(
      tester,
      _WorkflowFixture()..state = _orderProjection(),
      purchaseRepository: SpV2Repository(api),
    );
    await tester.tap(find.text(_anna.fullName));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Редактировать товар').first);
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNWidgets(4));
    final title = find.widgetWithText(TextField, 'Что купить');
    await tester.enterText(title, '');
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();
    expect(api.writes, isEmpty);
    expect(
      find.text('Укажите название товара до 240 символов.'),
      findsOneWidget,
    );

    await tester.enterText(title, 'Кроссовки');
    await tester.enterText(
      find.widgetWithText(TextField, 'Ссылка на товар'),
      'https://example.test/shoes',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Данные продавца'),
      'Поставщик A',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Описание товара'),
      'Белые',
    );
    await tester.tap(find.text('Сохранить'));
    await tester.pumpAndSettle();

    expect(api.writes.single.$1, '/client/sp-v2/items/23');
    expect(api.writes.single.$2, {
      'sourceUrl': 'https://example.test/shoes',
      'sellerInfo': 'Поставщик A',
      'description': 'Белые',
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'a 404 shows saved orders without opening the old procurement editor',
    (tester) async {
      await _pumpGroupOrder(tester, _WorkflowFixture()..unavailable = true);
      expect(find.text('Расчёты по СП временно недоступны'), findsOneWidget);
      await tester.tap(find.text(_anna.fullName));
      await tester.pumpAndSettle();
      expect(find.text('Кроссовки'), findsOneWidget);
      expect(find.text('Записать оплату товара'), findsNothing);
      expect(find.byTooltip('Редактировать товар'), findsNothing);
      await tester.tap(find.text('Кроссовки'));
      await tester.pumpAndSettle();
      expect(find.text('Редактировать товар'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'missing buyout price opens a single-field form and patches only the buyout price',
    (tester) async {
      final costApi = _CostApi();
      final fixture = _WorkflowFixture();
      fixture.state = SpWorkflow({
        ...fixture.state.json,
        'earnings': {
          'missingCosts': [
            {
              'itemId': 23,
              'customerId': 1,
              'quantity': 2,
              'title': 'Кроссовки',
            },
          ],
        },
      });
      final capture = await _pump(
        tester,
        fixture,
        const Size(320, 700),
        purchase: _groupOrder,
        costApi: costApi,
      );
      await tester.tap(find.text('Расчётный заработок'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Кроссовки'));
      await tester.pumpAndSettle();
      expect(find.text('Себестоимость товара'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Редактировать товар'), findsNothing);
      await tester.enterText(find.byType(TextField), '1500,25');
      await tester.pumpAndSettle();
      await savePixsoRender(
        tester,
        capture,
        '16:26711-320',
        environmentKey: 'PIXSO22_FOLLOWUP_RENDER_DIR',
      );
      await tester.tap(find.text('Сохранить'));
      await tester.pumpAndSettle();
      expect(costApi.writes.single.$1, '/client/sp-v2/items/23');
      expect(costApi.writes.single.$2, {'purchasePriceRub': 1500.25});
      expect(find.text('Себестоимость товара'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('delivery stages lead to the workflow delivery tab', (
    tester,
  ) async {
    await _pumpGroupOrder(
      tester,
      _WorkflowFixture()..state = _orderProjection(),
    );
    await tester.tap(find.byTooltip('Настройки этой СП'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Дополнительные параметры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Этапы доставки'));
    await tester.pumpAndSettle();
    expect(find.text('Ожидается выкуп'), findsOneWidget);
    expect(find.text('Сборка ещё не привязана'), findsOneWidget);
    await tester.tap(find.text('Получение сборки'));
    await tester.pumpAndSettle();
    expect(find.text('Привяжите одну сборку'), findsOneWidget);
    expect(find.text('Параметры расчёта'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('catalog workbook preserves distinct photo and QR cells', () {
    final photo = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]);
    const product = SpOrganizerProduct(
      id: 1,
      title: 'Щётка',
      categoryName: 'Обувь',
    );
    final bytes = buildSpCatalogXlsx(
      [product],
      [
        (row: 1, column: 0, bytes: photo),
        (row: 1, column: 12, bytes: photo),
        (row: 1, column: 13, bytes: photo),
      ],
      chinese: false,
    );
    final zip = ZipDecoder().decodeBytes(bytes);
    String xml(String path) =>
        utf8.decode(zip.findFile(path)!.content as List<int>);
    final drawing = xml('xl/drawings/drawing1.xml');
    expect(drawing, contains('<xdr:col>0</xdr:col>'));
    expect(drawing, contains('<xdr:col>13</xdr:col>'));
    expect(drawing, contains('<xdr:col>12</xdr:col>'));
    expect(xml('xl/worksheets/sheet1.xml'), contains('<drawing'));
    expect(
      zip.files.where((part) => part.name.startsWith('xl/media/')),
      hasLength(3),
    );
    final workbook = Excel.decodeBytes(bytes);
    expect(workbook['Товары'].rows[1][1]?.value.toString(), 'Щётка');
    expect(workbook['Товары'].rows[1][2]?.value.toString(), 'Обувь');
  });
}
