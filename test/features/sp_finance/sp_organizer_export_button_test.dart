import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/branding/company_branding_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_garage_import_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_previous_purchase_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_purchase_blank_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_repository.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_track_import_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/presentation/sp_v2_purchase_detail_screen.dart';

const _purchase = SpV2Purchase(
  id: 17,
  title: 'Закупка июля',
  status: 'open',
  statusLabel: 'Принимает товары',
  isAcceptingItems: true,
);

const _capabilities = SpOrganizerCapabilities(
  contractVersion: 1,
  organizerV2: true,
  purchaseKinds: false,
  participants: false,
  products: false,
  purchaseBlankImport: true,
  previousPurchaseImport: true,
  calculationProfiles: false,
  fulfillmentOverview: false,
  selfBuyoutLinks: false,
  selfBuyout: SpOrganizerActionCapability.unavailable,
  garageImport: true,
  trackLinks: true,
  trackImport: true,
  assemblyLinks: false,
  invoiceLinks: false,
  analytics: false,
  purchaseExport: true,
);

class _EmptyImportRepository extends SpOrganizerRepository {
  _EmptyImportRepository() : super(ApiClient());

  @override
  Future<SpOrganizerTrackImportCandidatePage> getTrackImportCandidates({
    required int purchaseId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async => const SpOrganizerTrackImportCandidatePage(
    candidates: [],
    page: 1,
    limit: 20,
    total: 0,
    totalPages: 0,
  );

  @override
  Future<SpOrganizerPurchaseBlankCandidatePage>
  getPurchaseBlankImportCandidates({
    required int purchaseId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async => const SpOrganizerPurchaseBlankCandidatePage(
    candidates: [],
    page: 1,
    limit: 20,
    total: 0,
    totalPages: 0,
  );

  @override
  Future<SpOrganizerPreviousPurchaseCandidatePage>
  getPreviousPurchaseImportCandidates({
    required int purchaseId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async => const SpOrganizerPreviousPurchaseCandidatePage(
    candidates: [],
    page: 1,
    limit: 20,
    total: 0,
    totalPages: 0,
  );

  @override
  Future<SpOrganizerGarageImportCandidatePage> getGarageImportCandidates({
    required int purchaseId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async => const SpOrganizerGarageImportCandidatePage(
    candidates: [],
    page: 1,
    limit: 20,
    total: 0,
    totalPages: 0,
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  required Locale locale,
  SpOrganizerCapabilities capabilities = _capabilities,
  NavigatorObserver? observer,
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(size);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        companyNameProvider.overrideWithValue('Partner Cargo'),
        spV2PurchaseDetailProvider(17).overrideWith((ref) async => _purchase),
        spOrganizerCapabilitiesProvider.overrideWith(
          (ref) async => capabilities,
        ),
        spOrganizerRepositoryProvider.overrideWithValue(
          _EmptyImportRepository(),
        ),
        spOrganizerParticipantsProvider(
          17,
        ).overrideWith((ref) async => throw StateError('participants test')),
        spOrganizerCalculationPreviewProvider(
          17,
        ).overrideWith((ref) async => throw StateError('calculation test')),
        spOrganizerFulfillmentOverviewProvider(
          17,
        ).overrideWith((ref) async => throw StateError('fulfillment test')),
        spV2CustomersProvider.overrideWith(
          (ref) async => const [
            SpV2Customer(id: 31, fullName: 'Участник теста'),
          ],
        ),
      ],
      child: MaterialApp(
        navigatorObservers: [if (observer != null) observer],
        locale: locale,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ru'), Locale('zh')],
        home: const Scaffold(body: SpV2PurchaseDetailScreen(purchaseId: 17)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void _expectSharedHeaderActionStyle(WidgetTester tester, Finder finder) {
  expect(finder, findsOneWidget);
  expect(tester.getSize(finder), const Size(44, 44));
  final material = tester.widget<Material>(
    find.ancestor(of: finder, matching: find.byType(Material)).first,
  );
  expect(material.color, const Color(0xFFFFFDFA));
  final shape = material.shape as RoundedRectangleBorder;
  expect(shape.borderRadius, BorderRadius.circular(12));
}

void main() {
  testWidgets('Chinese SP add form localizes inputs, imports and validation', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(390, 1000),
      locale: const Locale('zh'),
    );
    await tester.tap(find.text('添加商品').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('添加商品'), findsWidgets);
    expect(find.text('参与者姓名 *'), findsOneWidget);
    expect(find.byTooltip('选择参与者'), findsOneWidget);
    expect(find.text('导入商品'), findsOneWidget);
    final save = find.descendant(
      of: find.byKey(const ValueKey('add-item-modal')),
      matching: find.widgetWithText(FilledButton, '添加商品'),
    );
    await tester.tap(save);
    await tester.pump();
    expect(find.text('请填写客户和商品'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('export action fits purchase header at 320 px', (tester) async {
    await _pump(
      tester,
      size: const Size(320, 1000),
      locale: const Locale('ru'),
    );

    await tester.tap(find.byKey(const ValueKey('sp-purchase-management')));
    await tester.pumpAndSettle();
    expect(find.text('Экспортировать закупку').hitTestable(), findsOneWidget);
    expect(find.text('Закупка июля'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('purchase header actions share the help button style', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(390, 1000),
      locale: const Locale('ru'),
    );

    _expectSharedHeaderActionStyle(
      tester,
      find.byKey(const ValueKey('sp-purchase-management')),
    );
  });

  testWidgets('detail keeps participants and settings inside their own tabs', (
    tester,
  ) async {
    const enabledCapabilities = SpOrganizerCapabilities(
      contractVersion: 1,
      organizerV2: true,
      purchaseKinds: true,
      participants: true,
      products: true,
      calculationProfiles: true,
      fulfillmentOverview: true,
      selfBuyoutLinks: false,
      selfBuyout: SpOrganizerActionCapability.unavailable,
      garageImport: false,
      trackLinks: false,
      assemblyLinks: false,
      invoiceLinks: false,
      analytics: false,
    );
    await _pump(
      tester,
      size: const Size(320, 1200),
      locale: const Locale('ru'),
      capabilities: enabledCapabilities,
    );

    expect(find.byKey(const ValueKey('sp-participants-heading')), findsNothing);
    expect(find.text('Параметры расчёта'), findsNothing);
    expect(find.text('Логистика Partner Cargo'), findsNothing);
    expect(find.text('Добавить товар'), findsOneWidget);
    expect(find.text('Закрыть приём'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('sp-purchase-management')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Закрыть приём'), findsOneWidget);
    await tester.tapAt(const Offset(10, 18));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final participants = find.descendant(
      of: find.byKey(const ValueKey('sp-purchase-section-navigation')),
      matching: find.text('Участники'),
    );
    await tester.ensureVisible(participants);
    await tester.pump();
    await tester.tap(participants);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const ValueKey('sp-participants-heading')),
      findsOneWidget,
    );
    expect(find.text('Добавить товар'), findsNothing);
    expect(find.byTooltip('Добавить товар из каталога'), findsNothing);
    final addParticipant = find.byKey(const ValueKey('sp-add-participant'));
    expect(addParticipant.hitTestable(), findsOneWidget);
    expect(tester.getSize(addParticipant).height, 42);

    await Scrollable.ensureVisible(tester.element(find.text('Настройки')));
    await tester.tap(find.text('Настройки'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final calculation = find.text('Расчёт закупки');
    final logistics = find.text('Связанные отправления');
    expect(find.text('Параметры расчёта'), findsNothing);
    await tester.ensureVisible(calculation);
    await tester.tap(calculation);
    await tester.pumpAndSettle();
    expect(find.text('Параметры расчёта'), findsOneWidget);
    for (final tooltip in ['Настроить профиль', 'Обновить расчёт']) {
      _expectSharedHeaderActionStyle(
        tester,
        find.descendant(
          of: find.byTooltip(tooltip),
          matching: find.byType(InkWell),
        ),
      );
    }
    Navigator.of(tester.element(find.text('Параметры расчёта'))).pop();
    await tester.pumpAndSettle();
    await tester.ensureVisible(logistics);
    await tester.tap(logistics);
    await tester.pumpAndSettle();
    expect(find.text('Логистика Partner Cargo'), findsOneWidget);
    _expectSharedHeaderActionStyle(
      tester,
      find.descendant(
        of: find.byTooltip('Обновить логистику'),
        matching: find.byType(InkWell),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('export action has Chinese semantics at 390 px', (tester) async {
    await _pump(
      tester,
      size: const Size(390, 1000),
      locale: const Locale('zh'),
    );

    final management = find.byTooltip('采购管理');
    expect(management, findsOneWidget);
    await tester.tap(management);
    await tester.pumpAndSettle();
    expect(find.text('导出采购').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add item sheet groups imports and hides the retired Garage', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(390, 1000),
      locale: const Locale('ru'),
    );

    await tester.tap(find.text('Добавить товар').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.byKey(const ValueKey('add-item-modal')), findsOneWidget);
    expect(find.byKey(const ValueKey('track-import-entry')), findsNothing);
    await tester.ensureVisible(find.text('Импорт товара'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Импорт товара'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('track-import-entry')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('purchase-blank-import-entry')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('previous-purchase-import-entry')),
      findsOneWidget,
    );
    expect(find.text('Добавить из трека'), findsOneWidget);
    expect(find.text('Из бланка выкупа'), findsOneWidget);
    expect(find.text('Из прошлой закупки'), findsOneWidget);
    expect(find.byKey(const ValueKey('garage-import-entry')), findsNothing);
    expect(find.text('Из Garage'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('all import sheets ignore same-frame double tap and reopen', (
    tester,
  ) async {
    final observer = _CountingNavigatorObserver();
    await _pump(
      tester,
      size: const Size(390, 1000),
      locale: const Locale('ru'),
      observer: observer,
    );
    await tester.tap(find.text('Добавить товар').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.ensureVisible(find.text('Импорт товара'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Импорт товара'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final cases = <(Key, String)>[
      (const ValueKey('track-import-entry'), 'Добавить из трека'),
      (
        const ValueKey('purchase-blank-import-entry'),
        'Импорт из бланка выкупа',
      ),
      (
        const ValueKey('previous-purchase-import-entry'),
        'Товар из прошлой закупки',
      ),
    ];

    for (final (entryKey, title) in cases) {
      final entry = find.byKey(entryKey);
      await tester.ensureVisible(entry);
      await tester.pump(const Duration(milliseconds: 250));
      final pushesBefore = observer.pushes;

      await tester.tap(entry);
      await tester.tap(entry, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(title), findsWidgets, reason: title);
      expect(observer.pushes, pushesBefore + 1, reason: title);

      Navigator.of(tester.element(find.text(title).last)).pop();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.ensureVisible(entry);
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(entry);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text(title), findsWidgets, reason: '$title reopen');
      expect(observer.pushes, pushesBefore + 2, reason: '$title reopen');
      Navigator.of(tester.element(find.text(title).last)).pop();
      await tester.pump(const Duration(milliseconds: 500));
    }
  });

  testWidgets('manual add item form is sectioned and compact at 320 px', (
    tester,
  ) async {
    const manualCapabilities = SpOrganizerCapabilities(
      contractVersion: 1,
      organizerV2: true,
      purchaseKinds: false,
      participants: false,
      products: false,
      purchaseBlankImport: false,
      previousPurchaseImport: false,
      calculationProfiles: false,
      fulfillmentOverview: false,
      selfBuyoutLinks: false,
      selfBuyout: SpOrganizerActionCapability.unavailable,
      garageImport: false,
      trackLinks: false,
      assemblyLinks: false,
      invoiceLinks: false,
      analytics: false,
      purchaseExport: false,
    );
    await _pump(
      tester,
      size: const Size(320, 1200),
      locale: const Locale('ru'),
      capabilities: manualCapabilities,
    );

    await tester.tap(find.text('Добавить товар').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));

    expect(
      find.byKey(const ValueKey('add-item-customer-section')),
      findsOneWidget,
    );
    expect(find.text('Контакты участника'), findsOneWidget);

    final chooseParticipant = find.byKey(
      const ValueKey('add-item-existing-customer-mode'),
    );
    await tester.ensureVisible(chooseParticipant);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(chooseParticipant);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('add-item-customer-picker-modal')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('add-item-customer-search')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey('add-item-customer-search')),
      'Участник',
    );
    await tester.pump();
    expect(find.text('Участник теста'), findsOneWidget);
    await tester.tap(find.byTooltip('Очистить поиск'));
    await tester.pump();
    final participantSearch = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const ValueKey('add-item-customer-search')),
        matching: find.byType(TextField),
      ),
    );
    expect(participantSearch.controller?.text, '');
    await tester.tap(find.byKey(const ValueKey('add-item-customer-result-31')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      find.byKey(const ValueKey('add-item-selected-customer')),
      findsOneWidget,
    );
    expect(find.text('Участник теста'), findsOneWidget);

    final newParticipant = find.byKey(
      const ValueKey('add-item-new-customer-mode'),
    );
    await tester.ensureVisible(newParticipant);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(newParticipant);
    await tester.pump();
    final contactsSection = find.byKey(
      const ValueKey('add-item-customer-contacts'),
    );
    expect(
      tester
          .widget<AnimatedCrossFade>(
            find.descendant(
              of: contactsSection,
              matching: find.byType(AnimatedCrossFade),
            ),
          )
          .crossFadeState,
      CrossFadeState.showFirst,
    );
    await tester.ensureVisible(find.text('Контакты участника'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.text('Контакты участника'));
    await tester.pump(const Duration(milliseconds: 220));
    expect(
      tester
          .widget<AnimatedCrossFade>(
            find.descendant(
              of: contactsSection,
              matching: find.byType(AnimatedCrossFade),
            ),
          )
          .crossFadeState,
      CrossFadeState.showSecond,
    );

    final characteristics = find.text('Характеристики');
    await tester.ensureVisible(characteristics);
    await tester.pump(const Duration(milliseconds: 250));
    expect(characteristics.hitTestable(), findsOneWidget);
    final prices = find.byKey(const ValueKey('add-item-prices-section'));
    await tester.ensureVisible(prices);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Цена участнику, ¥').hitTestable(), findsOneWidget);
    final deliveryHint = find.text('Можно заполнить позже');
    await tester.ensureVisible(deliveryHint);
    await tester.pump(const Duration(milliseconds: 250));
    expect(deliveryHint.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _CountingNavigatorObserver extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes += 1;
    super.didPush(route, previousRoute);
  }
}
