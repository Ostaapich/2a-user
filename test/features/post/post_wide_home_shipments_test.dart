import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_shipment.dart';

import '../../helpers/pixso_render.dart';
import 'post_store_fixture.dart';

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

class _Shipments extends Fake implements ApiClient {
  final due = <String, dynamic>{
    'id': '248',
    'clientCode': '2A-01',
    'reference': 'POST-0248',
    'cityName': 'Москва',
    'deliveryMode': 'door',
    'state': 'invoiced',
    'invoiceId': '61',
    'invoiceStatus': 'unpaid',
    'quote': {'totalRub': '1490.00', 'totalUsd': '15.00', 'totalCny': '105.00'},
    'tracks': [
      {'trackNumber': 'YT7420186359218'},
    ],
  };
  final moving = <String, dynamic>{
    'id': '217',
    'clientCode': '2A-01',
    'reference': 'POST-0217',
    'cityName': 'Казань',
    'deliveryMode': 'door',
    'state': 'cdek_registered',
    'paid': true,
    'invoiceId': '58',
    'invoiceStatus': 'paid',
    'etowerTrackingNumber': 'RU204867519CN',
    'tracks': [
      {'trackNumber': 'YT7420186352485'},
    ],
  };
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    final data = switch (path) {
      '/client/post' when queryParameters?['view'] == 'shipments' => {
        'items': [due, moving],
      },
      '/client/post/shipments/217' => {
        ...moving,
        'events': [
          {
            'code': 'SENT_TO_RECIPIENT_CITY',
            'source': 'cdek',
            'occurredAt': '2026-12-10T15:13:00Z',
          },
          {
            'code': 'ACCEPTED',
            'source': 'cdek',
            'occurredAt': '2026-12-08T07:20:00Z',
          },
          {
            'code': 'manifested',
            'source': 'post',
            'occurredAt': '2026-12-04T10:47:00Z',
          },
        ],
      },
      '/client/post/shipments/248' => due,
      _ => throw StateError(path),
    };
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'data': data} as T,
    );
  }
}

Future<GlobalKey> _open(
  WidgetTester tester,
  AppInterfaceStyle style,
  Size size, {
  bool shipments = false,
  bool setup = false,
  bool shopUnavailable = false,
  bool eventHistory = false,
  String lang = 'ru',
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  final now = DateTime.now();
  final api = _Shipments();
  final router = GoRouter(
    initialLocation: '/post',
    routes: [
      GoRoute(
        path: '/post',
        builder: (_, _) =>
            PostScreen(initialTab: shipments ? 'shipments' : 'home'),
      ),
      postStoreRoute(),
      GoRoute(
        path: '/post/shipments/:id',
        builder: (_, s) =>
            PostShipmentScreen(shipmentId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/post/invoices',
        builder: (context, s) => Scaffold(
          body: TextButton(
            onPressed: () {
              api.due.addAll({'paid': true, 'invoiceStatus': 'paid'});
              context.pop();
            },
            child: Text(
              'Invoice ${s.uri.queryParameters["invoiceId"]} ${s.uri.queryParameters["clientCode"]}',
            ),
          ),
        ),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...postStoreOverrides,
        shopAvailabilityProvider.overrideWithValue(
          shopUnavailable
              ? const AsyncData(
                  MarketplaceAvailability(
                    available: false,
                    reason: null,
                    otcommerceReason: 'agent_marketplaces_disabled',
                    platforms: [],
                  ),
                )
              : const AsyncLoading(),
        ),
        apiClientProvider.overrideWithValue(api),
        postOverviewProvider.overrideWith(
          (_) async => setup
              ? {'enabled': false, 'setupRequired': true, 'hasHistory': true}
              : _overview,
        ),
        postAccountProvider.overrideWithValue((15, 'test')),
        currentCnyRateProvider.overrideWith(
          (_) async =>
              CurrentCnyRate(date: now, rubPerCny: 12.4, rubPerUsd: 92.4),
        ),
        postRecentEventsProvider.overrideWith(
          (_) async => [
            PostRecentEvent(
              isTrack: true,
              reference: 'YT7420186359218',
              state: 'received',
              occurredAt: DateTime(now.year, now.month, now.day, 10, 20),
              shipmentId: null,
            ),
            PostRecentEvent(
              isTrack: false,
              reference: eventHistory ? 'Кроссовки ASICS' : 'POST-0237',
              state: eventHistory ? 'photo_ready' : 'manifested',
              occurredAt: DateTime(now.year, now.month, now.day - 1, 16, 45),
              shipmentId: eventHistory ? '248' : '237',
            ),
            PostRecentEvent(
              isTrack: false,
              reference: eventHistory ? 'POST-0217' : 'Кроссовки ASICS',
              state: eventHistory ? 'manifested' : 'photo_ready',
              occurredAt: DateTime(now.year, now.month, now.day - 1, 9, 40),
              shipmentId: eventHistory ? '217' : '248',
            ),
          ],
        ),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: ThemeData(
          extensions: [AppInterfaceTheme(style)],
          fontFamily: 'Gilroy',
        ),
        locale: Locale(lang),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => RepaintBoundary(key: key, child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return key;
}

Future<void> _save(WidgetTester tester, GlobalKey key, int frame) async {
  expect(tester.takeException(), isNull);
  await savePixsoRender(
    tester,
    key,
    frame.toString(),
    environmentKey: 'POST_WIDE_RENDER_DIR',
  );
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label).first;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(() async {
    await loadPixsoFonts();
    // The headless engine has no system fallback for the Chinese shop sign.
    if (kIsWeb || !Platform.environment.containsKey('PIXSO09_RENDER_DIR')) {
      return;
    }
    final font = File('/System/Library/Fonts/STHeiti Medium.ttc');
    if (await font.exists()) {
      await (FontLoader(
        'STHeiti',
      )..addFont(font.readAsBytes().then(ByteData.sublistView))).load();
    }
  });
  for (final (size, lang) in const [
    (Size(320, 640), 'zh'),
    (Size(390, 844), 'ru'),
    (Size(1440, 900), 'ru'),
  ]) {
    testWidgets('Shop banner keeps Post delivery at ${size.width}', (
      tester,
    ) async {
      final key = await _open(
        tester,
        AppInterfaceStyle.bubble,
        size,
        lang: lang,
      );
      final shopLabel = lang == 'zh' ? '商城' : 'Магазин';
      final banner = find.byType(ShopBanner);
      await tester.scrollUntilVisible(
        banner,
        160,
        scrollable: find
            .descendant(
              of: find.byKey(const PageStorageKey('post.home')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(banner);
      await tester.pump();
      final scene = find.byKey(const ValueKey('shop.mode.transition'));
      expect(scene, findsOneWidget);
      expect(
        find.descendant(
          of: scene,
          matching: find.bySemanticsLabel(shopLabel.toUpperCase()),
        ),
        findsOneWidget,
      );
      expect(find.byType(OtcommerceAccessGate), findsNothing);
      await tester.pump(const Duration(milliseconds: 640));
      await savePixsoRender(tester, key, 'shop-night-${size.width.toInt()}');
      await tester.pumpAndSettle();
      final gate = tester.widget<OtcommerceAccessGate>(
        find.byType(OtcommerceAccessGate),
      );
      expect((gate.child as OtcommerceShopScreen).postDelivery, isTrue);
      expect(scene, findsNothing);
      await returnToPost(tester, capture: key);
      expect(scene, findsNothing);
    });
  }
  testWidgets('Chinese home and shipment history at desktop threshold', (
    tester,
  ) async {
    await _open(
      tester,
      AppInterfaceStyle.bubble,
      const Size(1120, 720),
      lang: 'zh',
    );
    expect(find.text('从中国送到您家'), findsOneWidget);
    expect(find.text('计算运费'), findsOneWidget);
    await _tap(tester, '包裹');
    expect(find.text('创建包裹'), findsOneWidget);
    await _tap(tester, 'POST-0217');
    await _tap(tester, '查看包裹');
    expect(find.text('物流历史'), findsOneWidget);
    expect(find.text('莫斯科时间'), findsOneWidget);
  });
  testWidgets('disabled catalogue keeps Post order history in the shop', (
    tester,
  ) async {
    await _open(
      tester,
      AppInterfaceStyle.bubble,
      const Size(390, 844),
      shopUnavailable: true,
    );
    await tester.tap(find.text('Магазин').last);
    await tester.pumpAndSettle();
    expect(find.text('Магазин недоступен'), findsOneWidget);
    expect(find.text('Ваш агент пока не включил магазин.'), findsOneWidget);
    await tester.tap(find.text('Мои заказы'));
    await tester.pumpAndSettle();
    expect(find.text('Orders post'), findsOneWidget);
  });
  for (final width in [390.0, 760.0, 800.0, 1120.0]) {
    testWidgets('Read-only setup at width $width', (tester) async {
      final key = await _open(
        tester,
        AppInterfaceStyle.strict,
        Size(width, 600),
        setup: true,
        shopUnavailable: true,
      );
      expect(find.text('Post в разработке'), findsOneWidget);
      await savePixsoRender(
        tester,
        key,
        'preview-$width',
        environmentKey: 'POST_WIDE_RENDER_DIR',
      );
      final first = find.textContaining('Из Китая').first;
      expect(
        tester.getBottomLeft(find.byKey(const ValueKey('post.development'))).dy,
        lessThan(tester.getTopLeft(first).dy),
      );
      final homeScroll = find
          .descendant(
            of: find.byKey(const PageStorageKey('post.home')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('2A POST ещё не настроен'),
        150,
        scrollable: homeScroll,
      );
      expect(find.text('2A POST ещё не настроен'), findsOneWidget);
      expect(find.text('Скопировать адрес'), findsNothing);
      if (width < 760) {
        await tester.tap(find.text('Ещё'));
        await tester.pumpAndSettle();
        expect(find.text('Заказы магазина с доставкой POST'), findsNothing);
        await tester.tap(find.text('Магазин').last);
      } else {
        await tester.tap(find.byTooltip('Магазин'));
      }
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceAccessGate), findsOneWidget);
      await _tap(tester, 'Мои заказы');
      expect(find.text('Orders post'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await returnToPost(tester);
      await tester.tap(
        width < 760 ? find.text('Отправки').last : find.byTooltip('Отправки'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Оплатить'), findsNothing);
      expect(find.text('Оформить отправку'), findsNothing);
      expect(find.text('POST-0217'), findsOneWidget);
    });
  }
  testWidgets('Post sidebar can expand at 760 and open events', (tester) async {
    await _open(tester, AppInterfaceStyle.strict, const Size(760, 880));
    final toggle = find.byKey(const ValueKey('side-navigation-toggle'));
    final rail = find.byKey(const ValueKey('post.rail'));
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(rail).width, 220);
    expect(find.text('Рассчитать доставку'), findsOneWidget);
    await _tap(tester, 'Последние действия');
    expect(find.text('POST-0237'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(rail).width, 68);
    expect(find.text('Последние действия'), findsNothing);
    expect(find.byTooltip('Последние действия'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final style in AppInterfaceStyle.values) {
    final bubble = style == AppInterfaceStyle.bubble;
    for (final desktop in [true, false]) {
      final size = desktop ? const Size(1440, 900) : const Size(834, 1112);
      testWidgets('Wide home ${style.name} ${size.width}', (tester) async {
        final key = await _open(tester, style, size);
        expect(find.text('Из Китая до вашей двери'), findsOneWidget);
        expect(find.text('1 ¥ = 12,40 ₽'), findsOneWidget);
        expect(find.text('Рассчитать доставку'), findsOneWidget);
        expect(find.text('POST-0237'), findsOneWidget);
        if (!kIsWeb) {
          expect(
            tester.getRect(find.byType(PostModeBanner)),
            desktop
                ? const Rect.fromLTWH(252, 674, 1156, 72)
                : const Rect.fromLTWH(92, 806, 718, 72),
          );
          expect(
            tester.getRect(find.byType(ShopBanner)),
            desktop
                ? const Rect.fromLTWH(252, 405, 1156, 72)
                : const Rect.fromLTWH(92, 387, 718, 72),
          );
          for (final (label, large, tablet) in const [
            ('Китай  →  Россия', Offset(275, 205), Offset(115, 197)),
            ('Курсы валют', Offset(1106, 200), Offset(110, 669)),
            ('Тарифы и калькулятор', Offset(1084, 514), Offset(508, 669)),
            ('Последние события', Offset(252, 780), Offset(92, 911)),
            ('YT7420186359218', Offset(302, 854), Offset(142, 985)),
          ]) {
            expect(
              tester.getTopLeft(find.text(label)),
              offsetMoreOrLessEquals(desktop ? large : tablet, epsilon: 0.51),
              reason: label,
            );
          }
        }
        await _save(
          tester,
          key,
          desktop ? (bubble ? 210794 : 203558) : (bubble ? 214475 : 207239),
        );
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
        // Already visible. ensureVisible would scroll the taller page to the top of the button.
        await tester.tap(find.text('Скопировать адрес').hitTestable());
        await tester.pumpAndSettle();
        expect(copied, endsWith('2A-01'));
        expect(find.text('Адрес скопирован'), findsOneWidget);
        if (!kIsWeb) {
          expect(
            tester.getTopLeft(find.text('Адрес скопирован')),
            desktop ? const Offset(300, 614) : const Offset(140, 594),
          );
        }
        await _save(
          tester,
          key,
          desktop ? (bubble ? 211148 : 203912) : (bubble ? 214815 : 207579),
        );
        await tester.pump(const Duration(seconds: 2));
        await _tap(tester, 'Все события');
        expect(find.text('POST-0237'), findsOneWidget);
      });
      // The full feed in Pixso uses a different example and event order.
      testWidgets('Wide events ${style.name} ${size.width}', (tester) async {
        final key = await _open(tester, style, size, eventHistory: true);
        await _tap(tester, 'Все события');
        expect(find.text('Последние события'), findsOneWidget);
        expect(find.text('Вчера, 16:45'), findsOneWidget);
        expect(find.text('POST-0217'), findsOneWidget);
        await _save(
          tester,
          key,
          desktop ? (bubble ? 214347 : 207111) : (bubble ? 217902 : 210666),
        );
        await tester.tap(find.byTooltip('Главная'));
        await tester.pumpAndSettle();
        expect(find.text('Все события'), findsOneWidget);
      });
      testWidgets('Wide shipments ${style.name} ${size.width}', (tester) async {
        final key = await _open(tester, style, size, shipments: true);
        expect(find.text('Оформить отправку'), findsOneWidget);
        expect(
          find.text('POST-0248'),
          desktop ? findsNWidgets(2) : findsOneWidget,
        );
        await _save(
          tester,
          key,
          desktop ? (bubble ? 212483 : 205247) : (bubble ? 216102 : 208866),
        );
        await _tap(tester, 'К оплате');
        expect(find.text('POST-0217'), findsNothing);
        await _tap(tester, 'Все');
        await _tap(tester, 'POST-0217');
        if (desktop) {
          expect(find.text('POST-0217'), findsNWidgets(2));
          expect(find.text('Оплатить'), findsNothing);
          await _tap(tester, 'POST-0217');
        }
        expect(find.text('История доставки'), findsOneWidget);
        expect(find.textContaining('RU204867519CN'), findsOneWidget);
        await _save(
          tester,
          key,
          desktop ? (bubble ? 212616 : 205380) : (bubble ? 216215 : 208979),
        );
        await _tap(tester, 'Назад');
        if (desktop) {
          await _tap(tester, 'POST-0248');
        }
        await _tap(tester, 'Оплатить');
        await _tap(tester, 'Invoice 61 2A-01');
        expect(find.text('Оплатить'), findsNothing);
      });
    }
  }
}
