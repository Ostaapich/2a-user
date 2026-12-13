import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_shipment.dart';

import '../../helpers/pixso_render.dart';

const _packed = {
  'id': '17',
  'reference': 'POST-0217',
  'clientCode': '2A-01',
  'state': 'preparing',
  'deliveryMode': 'door',
  'cityName': 'Казань',
  'weightGrams': 2500,
  'heightCm': 15,
  'widthCm': 20,
  'lengthCm': 30,
  'packedAt': '2025-12-01T22:00:00Z',
  'tracks': [
    {'trackNumber': 'YT7420186352485'},
  ],
};
const _quote = {
  'totalRub': '3600.00',
  'totalUsd': '36.00',
  'totalCny': '252.00',
  'lines': [
    {'code': 'freight', 'amountUsd': '25.00'},
    {'code': 'clearance', 'amountUsd': '1.00'},
    {'code': 'packaging', 'amountUsd': '2.00'},
    {'code': 'cdek', 'amountUsd': '6.00'},
    {'code': 'duty', 'amountUsd': '2.00'},
  ],
};

class _ShipmentClient extends Fake implements ApiClient {
  final writes = <PostRecord>[];
  PostRecord row = {..._packed};
  bool blockRead = false;
  bool loseConfirmation = false;

  Response<T> _response<T>(String path) => Response<T>(
    requestOptions: RequestOptions(path: path),
    data: {'data': Map.of(row)} as T,
  );

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post/shipments/17');
    if (blockRead) throw StateError('Lost connection');
    return _response(path);
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post/shipments/17');
    writes.add(data as PostRecord);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    switch (data['action']) {
      case 'quote':
        row.addAll({
          'quote': _quote,
          'quoteExpiresAt': DateTime.now()
              .add(const Duration(minutes: 30))
              .toIso8601String(),
          'quoteVersion': 9,
        });
      case 'invoice':
        row.addAll({
          'invoiceId': '22',
          'invoiceStatus': 'unpaid',
          'state': 'invoiced',
        });
        blockRead = loseConfirmation;
        throw StateError('Lost response');
      case 'tracking':
        row.addAll({
          'events': [
            {
              'source': 'cdek',
              'code': 'DELIVERED',
              'occurredAt': '2025-12-06T12:30:00Z',
            },
          ],
        });
      case 'cancel':
        row.addAll({'state': 'cancelled'});
      default:
        fail('Unexpected write');
    }
    return _response(path);
  }
}

Future<GlobalKey> _pump(
  WidgetTester tester,
  _ShipmentClient api, {
  AppInterfaceStyle style = AppInterfaceStyle.strict,
  bool setup = false,
  double width = 390,
  String lang = 'ru',
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  if (width < 760) tester.view.padding = const FakeViewPadding(top: 26);
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => RepaintBoundary(
          key: key,
          child: const PostShipmentScreen(shipmentId: '17'),
        ),
      ),
      GoRoute(
        path: '/post/invoices',
        builder: (ctx, state) => Scaffold(
          body: TextButton(
            onPressed: () => ctx.pop(),
            child: Text(
              'Invoice ${state.uri.queryParameters["invoiceId"]} ${state.uri.queryParameters["clientCode"]}',
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/support',
        builder: (_, _) => const Scaffold(body: Text('Help desk')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        postOverviewProvider.overrideWith(
          (_) async => {'enabled': !setup, 'setupRequired': setup},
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
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  return key;
}

Future<void> _tap(
  WidgetTester tester,
  String name, {
  bool twice = false,
}) async {
  final target = find.text(name);
  await tester.scrollUntilVisible(
    target,
    190,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.tap(target);
  if (twice) await tester.tap(target);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

void main() {
  setUpAll(loadPixsoFonts);
  for (final loseConfirmation in [false, true]) {
    testWidgets(
      'Quote and invoice use the server amount and safely recover a lost response, offline=$loseConfirmation',
      (tester) async {
        final api = _ShipmentClient()..loseConfirmation = loseConfirmation;
        await _pump(tester, api, width: 320);
        await _tap(tester, 'Рассчитать со СДЭК', twice: true);
        expect(find.text('25.00 USD'), findsOneWidget);
        expect(find.text('36.00 USD · 252.00 CNY'), findsOneWidget);
        expect(find.textContaining(RegExp(r'3\s600 ₽')), findsOneWidget);
        await _tap(tester, 'Подтвердить и выставить счёт', twice: true);
        expect(api.writes, [
          {'action': 'quote'},
          {'action': 'invoice', 'version': 9},
        ]);
        if (loseConfirmation) {
          expect(find.text('Подтвердить и выставить счёт'), findsNothing);
          expect(find.text('Перейти к оплате'), findsNothing);
          api.blockRead = false;
          await _tap(tester, 'Обновить');
        }
        await _tap(tester, 'Перейти к оплате', twice: true);
        expect(find.text('Invoice 22 2A-01'), findsOneWidget);
        api.row['invoiceStatus'] = 'payment_review';
        await tester.tap(find.text('Invoice 22 2A-01'));
        await tester.pumpAndSettle();
        expect(find.text('Проверяем оплату'), findsOneWidget);
        expect(find.text('Перейти к оплате'), findsNothing);
        api.row.addAll({'paid': true, 'invoiceStatus': 'paid'});
        await _tap(tester, 'Проверить статус');
        expect(find.text('Оплачен'), findsOneWidget);
        expect(api.writes, hasLength(2));
      },
    );
  }

  testWidgets('Cancel requires confirmation and reflects the returned state', (
    tester,
  ) async {
    final api = _ShipmentClient();
    await _pump(tester, api);
    await _tap(tester, 'Отменить подготовку');
    await tester.tap(find.text('Оставить'));
    await tester.pumpAndSettle();
    expect(api.writes, isEmpty);
    await _tap(tester, 'Отменить подготовку');
    await tester.tap(find.text('Отменить отправку'));
    await tester.pumpAndSettle();
    expect(find.text('Отменена'), findsOneWidget);
    expect(api.writes.single, {'action': 'cancel'});
    expect(find.text('Рассчитать со СДЭК'), findsNothing);
  });

  for (final style in AppInterfaceStyle.values) {
    testWidgets(
      'Real carrier data, copy controls and history update in $style',
      (tester) async {
        final api = _ShipmentClient();
        api.row.addAll({
          'state': 'manifested',
          'paid': true,
          'invoiceId': '22',
          'invoiceStatus': 'paid',
          'quote': _quote,
          'etowerTrackingNumber': 'RU204867519CN',
          'cdekTrackingNumber': 'XY123456789',
          'events': [
            {
              'source': 'etower',
              'code': 'CCD',
              'occurredAt': '2025-12-05T07:20:00Z',
            },
            {
              'source': 'post',
              'code': 'registered',
              'occurredAt': '2025-12-04T10:47:00Z',
            },
          ],
        });
        final key = await _pump(tester, api, style: style);
        expect(find.text('Таможня пройдена'), findsOneWidget);
        expect(find.textContaining('10:20 · eTower'), findsOneWidget);
        expect(find.byTooltip('Скопировать трек СДЭК'), findsOneWidget);
        expect(find.byTooltip('Скопировать трек eTower'), findsOneWidget);
        await savePixsoRender(
          tester,
          key,
          style == AppInterfaceStyle.bubble ? '34:225672' : '34:214491',
          environmentKey: 'POST_HOME_RENDER_DIR',
        );
        await _tap(tester, 'Оплачен');
        expect(find.text('25.00 USD'), findsOneWidget);
        await _tap(tester, 'Обновить отслеживание');
        expect(api.writes.single, {'action': 'tracking'});
        expect(find.text('Доставлена'), findsOneWidget);
      },
    );
  }

  testWidgets(
    'Waiting for first carrier event offers the existing support route',
    (tester) async {
      final api = _ShipmentClient();
      api.row.addAll({
        'state': 'registered',
        'etowerTrackingNumber': 'RU204867519CN',
      });
      await _pump(tester, api, width: 320);
      expect(find.text('Трек доставки'), findsOneWidget);
      expect(find.text('Ждём первое событие'), findsOneWidget);
      await _tap(tester, 'Связаться с поддержкой');
      expect(find.text('Help desk'), findsOneWidget);
    },
  );

  testWidgets('Setup keeps history without writes on a direct shipment route', (
    tester,
  ) async {
    final api = _ShipmentClient();
    api.row.addAll({
      'events': [
        {
          'source': 'post',
          'code': 'packed',
          'occurredAt': '2025-12-03T06:10:00Z',
        },
      ],
    });
    await _pump(tester, api, setup: true, lang: 'zh', width: 320);
    expect(find.text('2A POST 尚未配置完成'), findsOneWidget);
    expect(find.text('包裹已打包称重'), findsOneWidget);
    expect(find.text('计算含 СДЭК 费用'), findsNothing);
    expect(find.text('取消备货'), findsNothing);
    expect(api.writes, isEmpty);
  });
}
