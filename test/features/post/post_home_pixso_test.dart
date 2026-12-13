import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_home.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';

import '../../helpers/pixso_render.dart';

const _overview = <String, dynamic>{
  'enabled': true,
  'codes': [
    {'id': 15, 'code': '2A-01'},
  ],
  'warehouse': {
    'address': 'Китай, провинция Чжэцзян, г. Иу',
    'contact': 'Район Футянь, склад 2A Post',
  },
};

List<PostRecentEvent> _events() {
  final now = DateTime.now();
  return [
    PostRecentEvent(
      isTrack: true,
      reference: 'YT7420186359218',
      state: 'received',
      occurredAt: DateTime(now.year, now.month, now.day, 10, 20),
      shipmentId: null,
    ),
    PostRecentEvent(
      isTrack: false,
      reference: 'Кроссовки ASICS',
      state: 'photo_ready',
      occurredAt: DateTime(now.year, now.month, now.day - 1, 16, 45),
      shipmentId: '10',
    ),
    PostRecentEvent(
      isTrack: false,
      reference: 'POST-0237',
      state: 'manifested',
      occurredAt: DateTime(now.year, now.month, now.day - 1, 9, 40),
      shipmentId: '11',
    ),
  ];
}

Widget _app(
  AppInterfaceStyle style, {
  GlobalKey? page,
  PostRecord data = _overview,
  String lang = 'ru',
  VoidCallback? onTracks,
  VoidCallback? onCalculator,
  VoidCallback? onCargo,
}) => ProviderScope(
  overrides: [
    postOverviewProvider.overrideWith((_) async => data),
    postAccountProvider.overrideWithValue((15, 'test')),
    postRecentEventsProvider.overrideWith((_) async => _events()),
    currentCnyRateProvider.overrideWith(
      (_) async => CurrentCnyRate(
        date: DateTime.now(),
        rubPerCny: 12.4,
        rubPerUsd: 92.4,
      ),
    ),
  ],
  child: MaterialApp(
    theme: ThemeData(
      extensions: [AppInterfaceTheme(style)],
      fontFamily: 'Gilroy',
    ),
    locale: Locale(lang),
    supportedLocales: const [Locale('ru'), Locale('zh')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: page != null
        ? RepaintBoundary(key: page, child: const PostScreen())
        : Builder(
            builder: (context) {
              final design = PostDesign(context);
              return Theme(
                data: design.theme,
                child: Scaffold(
                  body: Padding(
                    padding: const EdgeInsets.only(top: 80, bottom: 78),
                    child: PostHome(
                      data: data,
                      changed: () {},
                      onCargo: onCargo ?? () {},
                      onShop: () {},
                      onCalculator: onCalculator ?? () {},
                      onTracks: onTracks ?? () {},
                      onShipments: () {},
                    ),
                  ),
                ),
              );
            },
          ),
  ),
);

Future<void> _render(WidgetTester tester, GlobalKey key, int frame) async {
  expect(tester.takeException(), isNull);
  await savePixsoRender(
    tester,
    key,
    '34:$frame',
    environmentKey: 'POST_HOME_RENDER_DIR',
  );
}

void main() {
  setUpAll(loadPixsoFonts);
  test('Event dates only describe the actual current state', () {
    final events = postRecentEvents(
      {
        'items': [
          {
            'trackNumber': 'CN123',
            'createdAt': '2025-11-04T12:00:00Z',
            'receivedAt': '2025-11-06T11:00:00Z',
          },
        ],
      },
      {
        'items': [
          {
            'reference': 'POST-77',
            'state': 'invoiced',
            'createdAt': '2025-11-04T15:00:00Z',
            'packedAt': '2025-11-05T15:00:00Z',
            'id': '77',
          },
        ],
      },
    );
    expect(events.first.reference, 'CN123');
    expect(events.first.occurredAt?.toUtc(), DateTime.utc(2025, 11, 6, 11));
    expect(events.last.state, 'invoiced');
    expect(events.last.occurredAt, isNull);
    expect(events.last.shipmentId, '77');
  });

  test('A paid or reviewed invoice has no inferred payment time', () {
    final events = postRecentEvents({}, {
      'items': [
        {
          'reference': 'POST-01',
          'state': 'invoiced',
          'invoiceStatus': 'payment_review',
          'createdAt': '2025-12-11T10:00:00Z',
        },
        {
          'reference': 'POST-02',
          'state': 'invoiced',
          'paid': true,
          'createdAt': '2025-12-11T11:00:00Z',
        },
        {
          'reference': 'POST-03',
          'state': 'preparing',
          'packedAt': '2025-12-11T12:00:00Z',
        },
      ],
    });
    expect(events.map((e) => e.state), ['packed', 'paid', 'payment_review']);
    expect(events.first.occurredAt?.toUtc(), DateTime.utc(2025, 12, 11, 12));
    expect(events.skip(1).map((e) => e.occurredAt), [null, null]);
  });

  testWidgets('A long address and larger text keep the mobile feed reachable', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 740);
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final address = List.filled(
      3,
      'Китай, провинция Чжэцзян, г. Иу',
    ).join(', ');
    await tester.pumpWidget(
      _app(
        AppInterfaceStyle.strict,
        page: GlobalKey(),
        data: {
          ..._overview,
          'warehouse': {
            'address': address,
            'contact': 'Район Футянь, склад 2A Post',
          },
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(address), findsOneWidget);
    final events = find.text('Последние события');
    await tester.scrollUntilVisible(
      events,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(events);
    await tester.pumpAndSettle();
    expect(find.text('Сегодня, 10:20'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final style in AppInterfaceStyle.values) {
    final bubble = style == AppInterfaceStyle.bubble;
    for (final (width, approved, frame) in [
      (320.0, false, bubble ? 220424 : 208100),
      (390.0, false, bubble ? 219798 : 207628),
      (390.0, true, bubble ? 220111 : 207864),
    ]) {
      testWidgets(
        'Pixso $frame renders the complete POST home and navigation',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 1053);
          tester.view.padding = const FakeViewPadding(top: 26, bottom: 15);
          addTearDown(tester.view.reset);
          final key = GlobalKey();
          await tester.pumpWidget(
            _app(
              style,
              page: key,
              data: {
                ..._overview,
                if (approved) 'passport': {'status': 'approved'},
              },
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(approved ? 'Заполнены' : 'Нужно заполнить для отправки'),
            findsOneWidget,
          );
          expect(find.text('YT7420186359218'), findsOneWidget);
          if (kIsWeb) {
            // The fallback test font can put the last item below the viewport.
            await tester.drag(
              find.byKey(const PageStorageKey('post.home')),
              const Offset(0, -420),
            );
            await tester.pumpAndSettle();
          }
          expect(find.text('Карго').hitTestable(), findsOneWidget);
          expect(
            tester.getSize(find.byType(PostModeSwitch)),
            Size(width == 320 ? 136 : 148, 44),
          );
          if (!kIsWeb) {
            expect(
              tester.getRect(find.byType(PostModeBanner)),
              Rect.fromLTWH(16, 818, width - 32, 72),
            );
            expect(
              tester.getRect(find.byType(ShopBanner)),
              Rect.fromLTWH(16, 287, width - 32, 72),
            );
            for (final (label, origin) in const [
              ('Китай  →  Россия', Offset(32, 109)),
              ('Адрес склада 2A Post', Offset(60, 386)),
              ('Курс валют', Offset(16, 632)),
              ('Тарифы и калькулятор', Offset(74, 751)),
              ('Последние события', Offset(16, 907)),
              ('YT7420186359218', Offset(68, 969)),
            ]) {
              expect(
                tester.getTopLeft(find.text(label)),
                offsetMoreOrLessEquals(origin, epsilon: 0.51),
                reason: label,
              );
            }
          }
          await _render(tester, key, frame);
          if (width < 390 || approved) return;
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            (call) async => null,
          );
          await tester.ensureVisible(find.text('Скопировать адрес'));
          await tester.tap(find.text('Скопировать адрес'));
          await tester.pumpAndSettle();
          expect(find.text('Адрес скопирован'), findsOneWidget);
          await _render(tester, key, bubble ? 221133 : 209325);
          await tester.pump(const Duration(seconds: 2));
          await tester.ensureVisible(find.text('Последние события'));
          await tester.tap(find.text('Последние события'));
          tester.view.physicalSize = const Size(390, 844);
          await tester.pumpAndSettle();
          expect(find.text('Вчера, 09:40'), findsOneWidget);
          await _render(tester, key, bubble ? 221449 : 209435);
        },
      );
    }

    testWidgets(
      'Home $style shows rates, copies the warehouse and opens recent events',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 1053);
        addTearDown(tester.view.reset);
        String? copied;
        var tracks = 0;
        var calc = 0;
        var cargo = 0;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = call.arguments['text'] as String;
            }
            return null;
          },
        );
        await tester.pumpWidget(
          _app(
            style,
            onTracks: () => tracks++,
            onCalculator: () => calc++,
            onCargo: () => cargo++,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1 ¥ = 12,40 ₽'), findsOneWidget);
        expect(find.text(r'1 $ = 92,40 ₽'), findsOneWidget);
        expect(find.text('YT7420186359218'), findsOneWidget);
        expect(find.text('POST-0237'), findsNothing);
        await tester.tap(find.text('Скопировать адрес'));
        await tester.pumpAndSettle();
        expect(
          copied,
          'Китай, провинция Чжэцзян, г. Иу\nРайон Футянь, склад 2A Post 2A-01',
        );
        expect(find.text('Адрес скопирован'), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        expect(find.text('Скопировать адрес'), findsOneWidget);
        await tester.tap(find.text('Тарифы и калькулятор'));
        expect(calc, 1);
        await tester.scrollUntilVisible(
          find.text('Карго'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Карго'));
        expect(cargo, 1);
        await tester.tap(find.text('Последние события'));
        await tester.pumpAndSettle();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(find.text('Сегодня, 10:20'), findsOneWidget);
        expect(find.text('POST-0237'), findsOneWidget);
        await tester.tap(find.text('YT7420186359218'));
        expect(tracks, 1);
        await tester.tap(find.byTooltip('Назад'));
        await tester.pumpAndSettle();
        expect(find.text('POST-0237'), findsNothing);
      },
    );

    testWidgets(
      'Small $style home keeps addresses selectable and uses the chosen code',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 1053);
        addTearDown(tester.view.reset);
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = call.arguments['text'] as String;
            }
            return null;
          },
        );
        await tester.pumpWidget(
          _app(
            style,
            data: {
              ..._overview,
              'codes': [
                {'id': 15, 'code': '2A-01'},
                {'id': 42, 'code': '2A-42'},
              ],
            },
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Скопировать адрес'));
        await tester.pumpAndSettle();
        expect(copied, isNull);
        await tester.tap(find.text('Скопировать с кодом 2A-42'));
        await tester.pumpAndSettle();
        expect(copied, endsWith('2A-42'));
        await tester.pump(const Duration(seconds: 2));
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Chinese $style setup keeps history and disables copy, passport and calculator',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 1053);
        addTearDown(tester.view.reset);
        var calc = 0;
        await tester.pumpWidget(
          _app(
            style,
            lang: 'zh',
            onCalculator: () => calc++,
            data: {..._overview, 'enabled': false, 'setupRequired': true},
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Post 功能开发中'), findsOneWidget);
        expect(find.text('2A POST 尚未配置完成'), findsOneWidget);
        expect(find.text('复制地址'), findsNothing);
        await tester.tap(find.text('护照资料'));
        await tester.tap(find.text('运费与计算器'));
        expect(calc, 0);
        expect(find.text('YT7420186359218'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
