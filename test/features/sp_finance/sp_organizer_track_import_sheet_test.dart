import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import '../keyboard/keyboard_form_probe.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_cached_media_image.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_repository.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_organizer_track_import_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/presentation/sp_organizer_track_import_sheet.dart';

const _customer = SpV2Customer(id: 31, fullName: 'Участник трека');
const _customerOutsideDirectory = SpV2Customer(
  id: 32,
  fullName: 'Участник из текущего заказа',
);
const _purchaseCode = SpOrganizerTrackImportClientCode(id: 7, code: 'E12');
const _otherCode = SpOrganizerTrackImportClientCode(id: 9, code: 'E21');

const _candidate = SpOrganizerTrackImportCandidate(
  id: 701,
  trackNumber: 'YT-SP-701-CN',
  status: 'in_warehouse',
  clientCode: 'E12',
  title: 'Куртка из трека',
  quantity: 2,
  photoUrls: ['https://example.test/track-701.jpg'],
);

const _linkedCandidate = SpOrganizerTrackImportCandidate(
  id: 702,
  trackNumber: 'YT-SP-702-CN',
  status: 'received',
  clientCode: 'E12',
  title: 'Уже добавленный товар',
  quantity: 1,
  linkedItemIds: [991],
  linkedCustomerIds: [31],
  linkedToSelf: true,
);

const _secondCandidate = SpOrganizerTrackImportCandidate(
  id: 703,
  trackNumber: 'YT-SP-703-CN',
  status: 'shipped',
  clientCode: 'E12',
  title: 'Сумка из другого трека',
  quantity: 1,
);

class _FakeRepository extends SpOrganizerRepository {
  _FakeRepository({this.currentCode = _purchaseCode, this.paginated = false})
    : super(ApiClient());

  SpOrganizerTrackImportClientCode? currentCode;
  final bool paginated;
  final requests = <(int, String?)>[];

  int? importedPurchaseId;
  List<int>? importedTrackIds;
  int? importedCustomerId;
  int? boundCodeId;
  int importCalls = 0;

  @override
  Future<SpOrganizerTrackImportCandidatePage> getTrackImportCandidates({
    required int purchaseId,
    String? query,
    int page = 1,
    int limit = 20,
  }) async {
    requests.add((page, query));
    final candidates = currentCode == null
        ? const <SpOrganizerTrackImportCandidate>[]
        : paginated && (page == 2 || query == 'Сумка')
        ? const [_secondCandidate]
        : const [_candidate, _linkedCandidate];
    return SpOrganizerTrackImportCandidatePage(
      candidates: candidates,
      clientCode: currentCode,
      availableClientCodes: currentCode == null
          ? const [_purchaseCode, _otherCode]
          : const [],
      page: page,
      limit: 20,
      total: 2,
      totalPages: paginated && (query == null || query.isEmpty) ? 2 : 1,
    );
  }

  @override
  Future<SpOrganizerTrackImportClientCode> setTrackImportClientCode({
    required int purchaseId,
    required int clientCodeId,
  }) async {
    boundCodeId = clientCodeId;
    return currentCode = clientCodeId == _purchaseCode.id
        ? _purchaseCode
        : _otherCode;
  }

  @override
  Future<void> importTrackItems({
    required int purchaseId,
    required List<int> trackIds,
    required int? customerId,
  }) async {
    importCalls += 1;
    importedPurchaseId = purchaseId;
    importedTrackIds = trackIds;
    importedCustomerId = customerId;
  }
}

class _TrackImportAdapter implements HttpClientAdapter {
  final requests = <(String, String, dynamic)>[];
  final queries = <Map<String, dynamic>>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? body,
    Future<void>? cancelFuture,
  ) async {
    final bytes = await body?.expand((chunk) => chunk).toList();
    requests.add((
      options.method,
      options.path,
      bytes == null ? null : jsonDecode(utf8.decode(bytes)),
    ));
    queries.add(options.queryParameters);
    return ResponseBody.fromString(
      options.method == 'PATCH'
          ? '{"clientCode":{"id":7,"code":"E12"}}'
          : '{"items":[],"importedCount":0}',
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<_FakeRepository> _pumpSheet(
  WidgetTester tester, {
  required Size size,
  TargetPlatform platform = TargetPlatform.android,
  Locale locale = const Locale('ru'),
  _FakeRepository? fakeRepository,
  SpV2Customer? initialCustomer,
  bool initiallyForOrganizer = false,
}) async {
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.binding.setSurfaceSize(size);
  final repository = fakeRepository ?? _FakeRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        trackStatusesProvider.overrideWith(
          (ref) async => const [
            TrackStatus(
              id: 1,
              type: 'track',
              code: 'in_warehouse',
              nameRu: 'На складе',
              nameZh: '已入库',
              sortOrder: 1,
              isActive: true,
            ),
          ],
        ),
        spOrganizerRepositoryProvider.overrideWithValue(repository),
        spV2CustomersProvider.overrideWith((ref) async => const [_customer]),
      ],
      child: MaterialApp(
        theme: ThemeData(platform: platform),
        builder: (_, child) => AppKeyboardDismissRegion(child: child!),
        locale: locale,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ru'), Locale('zh')],
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => showSpOrganizerTrackImportSheet(
                  context: context,
                  purchaseId: 17,
                  initialCustomer: initialCustomer,
                  initiallyForOrganizer: initiallyForOrganizer,
                ),
                child: const Text('Открыть треки'),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  await tester.tap(find.text('Открыть треки'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pump(const Duration(milliseconds: 500));
  return repository;
}

Future<void> _tapInTrackList(WidgetTester tester, Finder target) async {
  final scrollable = find
      .descendant(
        of: find.byKey(const ValueKey('track-import-list')),
        matching: find.byType(Scrollable),
      )
      .first;
  await tester.scrollUntilVisible(target, 110, scrollable: scrollable);
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Finder _trackTile(int id) => find.byKey(ValueKey('track-import-candidate-$id'));

void main() {
  setUpAll(loadKeyboardAcceptanceFonts);
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets('$platform import search automatic caret320height', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await _pumpSheet(tester, size: const Size(390, 640), platform: platform);
      expect(await probeCurrentFormEditors(tester), 1);
    });
  }

  test('track import page parses safe snapshot fields', () {
    final page = SpOrganizerTrackImportCandidatePage.fromJson({
      'candidates': [
        {
          'id': '701',
          'trackNumber': ' YT-SP-701-CN ',
          'status': 'in_warehouse',
          'clientCode': ' E12 ',
          'title': ' Куртка из трека ',
          'quantity': '2',
          'photoUrls': [' track.jpg ', '', 7],
          'linkedItemIds': ['991', 992],
          'linkedCustomerIds': [31, '32'],
          'linkedToSelf': true,
        },
      ],
      'clientCode': {'id': '7', 'code': ' E12 '},
      'pagination': {'page': '2', 'limit': 20, 'total': '41', 'totalPages': 3},
    });

    expect(page.page, 2);
    expect(page.hasMore, isTrue);
    expect(page.total, 41);
    expect(page.candidates.single.trackNumber, 'YT-SP-701-CN');
    expect(page.candidates.single.title, 'Куртка из трека');
    expect(page.candidates.single.photoUrls, ['track.jpg']);
    expect(page.candidates.single.linkedItemIds, [991, 992]);
    expect(page.candidates.single.isLinkedToCustomer(32), isTrue);
    expect(page.candidates.single.linkedToSelf, isTrue);
    expect(page.clientCode?.code, 'E12');
  });

  test('repository binds one code and sends explicit null for self', () async {
    SharedPreferences.setMockInitialValues({});
    final adapter = _TrackImportAdapter();
    final repository = SpOrganizerRepository(
      ApiClient(
        adapterFactory: () => adapter,
        runtimeHeaders: () async => const {},
      ),
    );

    final code = await repository.setTrackImportClientCode(
      purchaseId: 17,
      clientCodeId: 7,
    );
    await repository.importTrackItems(
      purchaseId: 17,
      trackIds: [701, 703],
      customerId: null,
    );

    const path = '/client/sp-v2/purchases/17/items/import/track';
    expect(code.code, 'E12');
    expect(adapter.requests.map((request) => request.$1), ['PATCH', 'POST']);
    expect(adapter.requests.map((request) => request.$2), [path, path]);
    expect(adapter.requests.first.$3, {'clientCodeId': 7});
    expect(adapter.requests.last.$3, {
      'trackIds': [701, 703],
      'spCustomerId': null,
    });
  });

  test(
    'repository requests the purchase code scope for track candidates',
    () async {
      SharedPreferences.setMockInitialValues({});
      final adapter = _TrackImportAdapter();
      final repository = SpOrganizerRepository(
        ApiClient(
          adapterFactory: () => adapter,
          runtimeHeaders: () async => const {},
        ),
      );

      await repository.getTrackImportCandidates(
        purchaseId: 17,
        query: ' Сумка ',
        page: 2,
      );

      expect(adapter.requests.single.$1, 'GET');
      expect(adapter.queries.single, {
        'scope': 'purchase-code',
        'q': 'Сумка',
        'page': 2,
        'limit': 20,
      });
    },
  );

  testWidgets('imports a track snapshot at 320 px', (tester) async {
    final repository = await _pumpSheet(tester, size: const Size(320, 800));

    expect(find.text('Добавить из трека'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _tapInTrackList(
      tester,
      find.byKey(const ValueKey('track-import-customer-selector')),
    );
    await tester.tap(find.text('Участник трека').last);
    await tester.pumpAndSettle();
    await _tapInTrackList(tester, _trackTile(701));
    expect(find.text('Куртка из трека'), findsOneWidget);
    expect(find.text('YT-SP-701-CN'), findsOneWidget);

    expect(find.text('Уже у участника'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('track-import-submit')));
    await tester.tap(
      find.byKey(const ValueKey('track-import-submit')),
      warnIfMissed: false,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(repository.importedPurchaseId, 17);
    expect(repository.importedTrackIds, [701]);
    expect(repository.importedCustomerId, 31);
    expect(repository.importCalls, 1);
    expect(find.text('Добавить из трека'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('track card shows photo title and number at 390 px', (
    tester,
  ) async {
    await _pumpSheet(tester, size: const Size(390, 800));
    await tester.drag(
      find.byKey(const ValueKey('track-import-list')),
      const Offset(0, -300),
    );
    await tester.pump();

    expect(find.text('Куртка из трека'), findsOneWidget);
    expect(find.text('YT-SP-701-CN'), findsOneWidget);
    expect(find.text('2 шт.'), findsOneWidget);
    expect(find.byType(AppCachedMediaImage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('organizer is a distinct recipient in the track picker', (
    tester,
  ) async {
    await _pumpSheet(tester, size: const Size(390, 800));
    await tester.tap(
      find.byKey(const ValueKey('track-import-customer-selector')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Я'), findsOneWidget);
    expect(find.text('Участник трека'), findsOneWidget);
  });

  testWidgets('organizer imports several tracks across pages in one request', (
    tester,
  ) async {
    final repository = await _pumpSheet(
      tester,
      size: const Size(390, 840),
      fakeRepository: _FakeRepository(paginated: true),
    );
    await tester.tap(
      find.byKey(const ValueKey('track-import-customer-selector')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Я').last);
    await tester.pumpAndSettle();

    await _tapInTrackList(tester, _trackTile(701));
    final alreadyLinkedInk = find.descendant(
      of: _trackTile(702),
      matching: find.byType(InkWell),
    );
    expect(tester.widget<InkWell>(alreadyLinkedInk).onTap, isNull);
    expect(find.text('Добавить (1)'), findsOneWidget);
    await _tapInTrackList(tester, find.text('Показать ещё'));
    await _tapInTrackList(tester, _trackTile(703));
    expect(find.text('Добавить (2)'), findsOneWidget);
    expect(repository.requests.map((request) => request.$1), [1, 2]);

    await tester.tap(find.byKey(const ValueKey('track-import-submit')));
    await tester.pumpAndSettle();
    expect(repository.importCalls, 1);
    expect(repository.importedTrackIds, [701, 703]);
    expect(repository.importedCustomerId, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('search keeps selected tracks for the preselected purchaser', (
    tester,
  ) async {
    final repository = await _pumpSheet(
      tester,
      size: const Size(390, 840),
      fakeRepository: _FakeRepository(paginated: true),
      initialCustomer: _customerOutsideDirectory,
    );
    expect(find.text(_customerOutsideDirectory.fullName), findsOneWidget);
    await _tapInTrackList(tester, _trackTile(701));
    final search = find.descendant(
      of: find.byKey(const ValueKey('track-import-search')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(search);
    await tester.enterText(search, 'Сумка');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await _tapInTrackList(tester, _trackTile(703));
    expect(find.text('Добавить (2)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('track-import-submit')));
    await tester.pumpAndSettle();
    expect(repository.importedTrackIds, [701, 703]);
    expect(repository.importedCustomerId, _customerOutsideDirectory.id);
  });

  testWidgets(
    'changing organizer to a participant clears the selection in Chinese',
    (tester) async {
      await _pumpSheet(
        tester,
        size: const Size(320, 700),
        locale: const Locale('zh'),
        initiallyForOrganizer: true,
      );
      expect(find.text('我'), findsOneWidget);
      await _tapInTrackList(tester, _trackTile(701));
      expect(find.text('添加（1）'), findsOneWidget);

      final selector = find.byKey(
        const ValueKey('track-import-customer-selector'),
      );
      await tester.ensureVisible(selector);
      await tester.pumpAndSettle();
      await tester.tap(selector);
      await tester.pumpAndSettle();
      await tester.tap(find.text(_customer.fullName).last);
      await tester.pumpAndSettle();

      expect(find.text('添加（1）'), findsNothing);
      final submit = find.byKey(const ValueKey('track-import-submit'));
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('unscoped purchase asks for one confirmed code before import', (
    tester,
  ) async {
    final repository = await _pumpSheet(
      tester,
      size: const Size(320, 700),
      fakeRepository: _FakeRepository(currentCode: null),
    );
    final submit = find.byKey(const ValueKey('track-import-submit'));
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    expect(_trackTile(701), findsNothing);
    await tester.tap(find.byKey(const ValueKey('track-import-code-selector')));
    await tester.pumpAndSettle();
    expect(find.text(_purchaseCode.code), findsWidgets);
    await tester.tap(find.text(_otherCode.code).last);
    await tester.pumpAndSettle();
    expect(repository.boundCodeId, isNull);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(repository.boundCodeId, _otherCode.id);
    expect(repository.requests.length, 2);
    expect(
      find.byKey(const ValueKey('track-import-code-selector')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('track-import-customer-selector')),
      findsOneWidget,
    );
    expect(
      find.text(
        'Код закупки E21. Показаны треки из сборок без подтверждения получения.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
