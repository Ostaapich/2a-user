import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/track_sheet_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dio/dio.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mocktail/mocktail.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/carriers/data/client_carrier_tracking.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/tracks_screen.dart';

class _AssemblySearchApi extends Mock implements ApiClient {}

Future<void> _pump(
  WidgetTester tester,
  TargetPlatform platform, {
  String? goodsDescription,
  ProductInfo? productInfo,
  List<ProductInfo> productInfos = const [],
  double width = 390,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final now = DateTime(2026, 11, 10);
  final assembly = TrackAssembly(
    id: 43,
    number: 'ASM-NOTE',
    status: 'ready_for_pickup',
    comment: 'Исходная заметка',
    goodsDescription: goodsDescription,
    trackCount: 1,
  );
  final track = TrackItem(
    code: 'NOTE-TRACK',
    status: 'В сборке',
    statusCode: 'in_assembly',
    date: now,
    createdAt: now,
    updatedAt: now,
    groupId: '43',
    assembly: assembly,
    productInfo: productInfo,
    productInfos: productInfos,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clientCarrierTrackingProvider((
          assemblyId: 43,
          invoiceId: null,
        )).overrideWith((ref) async => const ClientCarrierTracking()),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        trackStatusesProvider.overrideWith((_) async => []),
        assemblyStatusesProvider.overrideWith((_) async => []),
      ],
      child: MaterialApp(
        theme: ThemeData(platform: platform, fontFamily: 'Gilroy'),
        locale: const Locale('ru'),
        supportedLocales: const [Locale('ru')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(
          body: TracksScreen.embedded(tracks: [track], asAssembly: true),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpDirectory(
  WidgetTester tester,
  ApiClient api, {
  ViewMode mode = ViewMode.groups,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        staleDataCacheEnabledProvider.overrideWithValue(false),
        activeClientCodeProvider.overrideWithValue('2A-TEST'),
        trackStatusesProvider.overrideWith((_) async => []),
        assemblyStatusesProvider.overrideWith((_) async => []),
        photoRequestStatusesProvider.overrideWith((_) async => []),
        questionStatusesProvider.overrideWith((_) async => []),
        clientCarrierTrackingProvider((
          assemblyId: 43,
          invoiceId: null,
        )).overrideWith((_) async => const ClientCarrierTracking()),
      ],
      child: MaterialApp(
        home: Scaffold(body: TracksScreen(initialViewMode: mode)),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    await loadKeyboardAcceptanceFonts();
  });

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    testWidgets(
      'assembly hides its saved note in the list and details ${platform.name}',
      (tester) async {
        await _pump(tester, platform);

        expect(
          find.byKey(const ValueKey('client-track-action-Заметка')),
          findsNothing,
        );
        expect(find.text('Исходная заметка'), findsNothing);

        await tester.tap(
          find.byKey(const ValueKey('client-track-card-ASM-NOTE')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Основное'));
        await tester.pumpAndSettle();

        expect(
          find.byWidgetPredicate((widget) => widget is TrackSheetSurface),
          findsOneWidget,
        );
        expect(find.text('Название'), findsOneWidget);
        expect(find.text('Информация о товарах'), findsNothing);
        expect(find.text('Комментарий пользователя'), findsNothing);
        expect(find.text('Исходная заметка'), findsNothing);
        expect(find.text('Добавить комментарий'), findsNothing);
        expect(find.text('Изменить комментарий'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('assembly main tab shows its complete goods description', (
    tester,
  ) async {
    const description =
        'Джинсы, 12 шт.\nКомплектующие для швейных машин, 3 коробки.';
    await _pump(
      tester,
      TargetPlatform.iOS,
      goodsDescription: '  $description  ',
      width: 320,
    );
    expect(find.text(description), findsNothing);

    await tester.tap(find.byKey(const ValueKey('client-track-card-ASM-NOTE')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Основное'));
    await tester.pumpAndSettle();

    final title = find.text('Информация о товарах');
    final text = find.text(description);
    expect(title, findsOneWidget);
    expect(text, findsOneWidget);
    expect(tester.widget<Text>(text).maxLines, isNull);
    expect(
      tester.getTopLeft(title).dy,
      greaterThan(tester.getTopLeft(find.text('Тариф')).dy),
    );
    expect(find.text('Исходная заметка'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final (productInfo, productInfos, expected) in [
    (
      const ProductInfo(name: '  Переходник для швейной машины  '),
      const <ProductInfo>[],
      'Переходник для швейной машины',
    ),
    (
      null,
      const [
        ProductInfo(name: ' '),
        ProductInfo(name: 'Чехол для промышленной швейной машины'),
        ProductInfo(name: 'Набор игл'),
      ],
      'Чехол для промышленной швейной машины · Набор игл',
    ),
    (const ProductInfo(name: '  '), const <ProductInfo>[], null),
  ]) {
    testWidgets('assembly track row shows product details for $expected', (
      tester,
    ) async {
      await _pump(
        tester,
        TargetPlatform.iOS,
        productInfo: productInfo,
        productInfos: productInfos,
        width: 320,
      );
      await tester.tap(
        find.byKey(const ValueKey('client-track-card-ASM-NOTE')),
      );
      await tester.pumpAndSettle();
      final sheet = find.bySubtype<TrackSheetSurface>();
      await tester.tap(
        find.descendant(of: sheet, matching: find.text('Треки')),
      );
      await tester.pumpAndSettle();

      final row = find.byKey(const ValueKey('client-track-card-NOTE-TRACK'));
      expect(row, findsOneWidget);
      expect(
        find.descendant(of: row, matching: find.byType(Text)),
        findsNWidgets(expected == null ? 1 : 2),
      );
      if (expected != null) {
        final product = find.descendant(of: row, matching: find.text(expected));
        expect(product, findsOneWidget);
        expect(
          tester.getTopLeft(product).dy,
          greaterThan(tester.getTopLeft(row).dy),
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('assembly rows highlight only tracks matching the search', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 844);
    addTearDown(tester.view.reset);
    const assembly = {'id': 43, 'number': 'ASM-MATCH', 'status': 'delivered'};
    final api = _AssemblySearchApi();
    final requests = <Map<String, dynamic>>[];
    when(
      () => api.get('/tracks', queryParameters: any(named: 'queryParameters')),
    ).thenAnswer((call) async {
      requests.add(
        call.namedArguments[#queryParameters] as Map<String, dynamic>,
      );
      return Response<dynamic>(
        requestOptions: RequestOptions(path: '/tracks'),
        statusCode: 200,
        data: {
          'data': [
            for (final (id, code, products) in [
              (1, 'YT-FIRST', ['Куртка', 'Чехол для швейной машины']),
              (2, 'YT-SECOND', ['Ремень']),
              (3, 'YT-THIRD', ['Чехол']),
            ])
              {
                'id': id,
                'trackNumber': code,
                'status': 'in_assembly',
                'statusName': 'В сборке',
                'createdAt': '2026-11-10T00:00:00Z',
                'updatedAt': '2026-11-10T00:00:00Z',
                'assemblyId': 43,
                'assembly': assembly,
                'productInfo': [
                  for (final name in products) {'name': name, 'quantity': 1},
                ],
              },
          ],
          'total': 3,
        },
      );
    });
    await _pumpDirectory(tester, api);
    for (final (query, matchedCodes) in [
      (' yt-second ', ['YT-SECOND']),
      ('ЧЕХОЛ', ['YT-FIRST', 'YT-THIRD']),
      ('ASM-MATCH', <String>[]),
      ('', <String>[]),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pumpAndSettle();
      expect(requests.last['search'], query.isEmpty ? isNull : query);
      await tester.tap(
        find.byKey(const ValueKey('client-track-card-ASM-MATCH')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.bySubtype<TrackSheetSurface>(),
          matching: find.text('Треки'),
        ),
      );
      await tester.pumpAndSettle();

      for (final code in ['YT-FIRST', 'YT-SECOND', 'YT-THIRD']) {
        final row = find.byKey(ValueKey('client-track-card-$code'));
        expect(row, findsOneWidget);
        final tint = find.descendant(
          of: row,
          matching: find.byWidgetPredicate(
            (widget) => widget is Ink && widget.decoration is BoxDecoration,
          ),
        );
        expect(
          tint,
          matchedCodes.contains(code) ? findsOneWidget : findsNothing,
        );
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('appending groups updates the extent without another swipe', (
    tester,
  ) async {
    final api = _AssemblySearchApi();
    when(
      () => api.get('/tracks', queryParameters: any(named: 'queryParameters')),
    ).thenAnswer((call) async {
      final q = call.namedArguments[#queryParameters] as Map;
      final skip = q['skip'] as int;
      return Response<dynamic>(
        requestOptions: RequestOptions(path: '/tracks'),
        statusCode: 200,
        data: {
          'total': 100,
          'data': [
            for (int id = 100 - skip; id > 50 - skip; id--)
              {
                ..._track(id, 'TR-$id'),
                'assemblyId': id,
                'assembly': {
                  'id': id,
                  'number': 'ASM-$id',
                  'status': 'delivered',
                },
              },
          ],
        },
      );
    });
    await _pumpDirectory(tester, api);
    final first = find.byKey(const ValueKey('client-track-card-ASM-100'));
    final position = Scrollable.of(tester.element(first)).position;
    final container = ProviderScope.containerOf(
      tester.element(first),
      listen: false,
    );
    position.jumpTo(position.maxScrollExtent / 2);
    await tester.pumpAndSettle();
    final extent = position.maxScrollExtent;
    final offset = position.pixels;
    expect(first, findsNothing);
    await container.read(paginatedTracksProvider('2A-TEST')).loadMore();
    await tester.pumpAndSettle();
    expect(position.maxScrollExtent, greaterThan(extent * 1.5));
    expect(position.pixels, offset);
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('client-track-card-ASM-1')),
      findsOneWidget,
    );
  });

  testWidgets('ranked track matches keep server order on screen', (
    tester,
  ) async {
    final api = _AssemblySearchApi();
    when(
      () => api.get('/tracks', queryParameters: any(named: 'queryParameters')),
    ).thenAnswer((call) async {
      final q = call.namedArguments[#queryParameters] as Map;
      return Response<dynamic>(
        requestOptions: RequestOptions(path: '/tracks'),
        statusCode: 200,
        data: {
          'total': 2,
          'data': [
            for (final id in q['search'] == 'YT123' ? [1, 2] : [2, 1])
              _track(id, id == 1 ? 'YT123' : 'YT1234'),
          ],
        },
      );
    });
    await _pumpDirectory(tester, api, mode: ViewMode.singles);
    final exact = find.byKey(const ValueKey('client-track-card-YT123'));
    final prefix = find.byKey(const ValueKey('client-track-card-YT1234'));
    for (final query in ['YT123', '']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 550));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(exact).dy < tester.getTopLeft(prefix).dy,
        query.isNotEmpty,
      );
    }
  });

  testWidgets('search reaches the last track in a lazy, complete assembly', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.reset);
    final api = _AssemblySearchApi();
    final queries = <Map>[];
    when(
      () => api.get('/tracks', queryParameters: any(named: 'queryParameters')),
    ).thenAnswer((call) async {
      final q = call.namedArguments[#queryParameters] as Map;
      queries.add(q);
      final found = q['search'] == 'yt-001';
      return Response<dynamic>(
        requestOptions: RequestOptions(path: '/tracks'),
        statusCode: 200,
        data: {
          'total': found ? 80 : 0,
          'encoding': 'assemblies-v1',
          'assembliesById': {
            '43': {
              'id': 43,
              'number': 'ASM-BIG',
              'status': 'delivered',
              'trackCount': 80,
            },
          },
          'data': [
            if (found)
              for (int id = 80; id > 0; id--)
                {
                  ..._track(id, 'YT-${id.toString().padLeft(3, '0')}'),
                  'assemblyId': 43,
                  'assemblyRef': 43,
                },
          ],
        },
      );
    });
    await _pumpDirectory(tester, api);
    final card = find.byKey(const ValueKey('client-track-card-ASM-BIG'));
    expect(card, findsNothing);
    await tester.enterText(find.byType(TextField), 'yt-001');
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    expect(queries.last, containsPair('skip', 0));
    expect(queries.last, containsPair('hasAssembly', 'true'));
    await tester.tap(card);
    await tester.pumpAndSettle();
    final sheets = find.bySubtype<TrackSheetSurface>();
    await tester.tap(find.descendant(of: sheets, matching: find.text('Треки')));
    await tester.pumpAndSettle();
    final first = find.byKey(const ValueKey('client-track-card-YT-080'));
    final last = find.byKey(const ValueKey('client-track-card-YT-001'));
    expect(first, findsOneWidget);
    expect(last, findsNothing);
    final scroll = Scrollable.of(tester.element(first)).position;
    await tester.scrollUntilVisible(
      last,
      350,
      scrollable: find.descendant(
        of: sheets,
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: last,
        matching: find.byWidgetPredicate(
          (w) => w is Ink && w.decoration is BoxDecoration,
        ),
      ),
      findsOneWidget,
    );
    final offset = scroll.pixels;
    await tester.tap(last);
    await tester.pumpAndSettle();
    expect(sheets, findsNWidgets(2));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(scroll.pixels, closeTo(offset, 1));
    expect(last, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    expect(queries.last, isNot(contains('search')));
    expect(card, findsNothing);
  });
}

Map<String, dynamic> _track(int id, String code) => {
  'id': id,
  'trackNumber': code,
  'status': 'in_warehouse',
  'statusName': 'На складе',
  'createdAt': '2026-11-10T00:00:00Z',
  'updatedAt': '2026-11-10T00:00:00Z',
};
