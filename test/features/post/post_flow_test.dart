import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_calculator.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_forms.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';

import 'package:twoalogisticcabineuser/src/features/shell/presentation/wide_navigation_icon.dart';

import '../../helpers/pixso_render.dart';

const _data = <String, dynamic>{
  'enabled': true,
  'tariff': '10.00',
  'photoUsd': '3.00',
  'insurancePercent': '2',
  'phone': '+79000000001',
  'email': 'anna@example.com',
  'codes': [
    {'id': 15, 'code': '2A-01'},
  ],
  'passport': {'status': 'approved'},
  'warehouse': {
    'address': 'Китай, провинция Чжэцзян, г. Иу',
    'contact': 'Район Футянь, склад 2A Post',
  },
};

class _Api extends Fake implements ApiClient {
  PostRecord? estimate;
  Completer<void>? pendingEstimate;
  String? total = '3456.00';
  final writes = <PostRecord>[];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post');
    if (queryParameters?['view'] == 'estimate') {
      estimate = queryParameters;
      if (pendingEstimate != null) await pendingEstimate!.future;
    }
    final value = switch (queryParameters?['view']) {
      'estimate' => {
        'cityCode': queryParameters?['cityCode'],
        'mode': queryParameters?['mode'],
        'totalRub': total,
      },
      'tracks' => {
        'items': [
          {
            'trackNumber': 'YT7420186359218',
            'id': 12,
            'clientCodeId': 15,
            'weightGrams': 780,
            'declaration': [
              {
                'name': 'Кроссовки ASICS',
                'nativeName': 'ASICS 跑鞋',
                'quantity': 1,
                'unitValueCny': 319,
                'productUrl': 'https://item.example.com/60812',
                'originCountry': 'CN',
              },
            ],
          },
        ],
      },
      'cities' => [
        if (queryParameters?['search'] == 'Каз')
          {'code': 424, 'city': 'Казань', 'region': 'Республика Татарстан'}
        else
          {'code': 44, 'city': 'Москва', 'region': 'Москва'},
      ],
      'offices' => [
        {
          'code': 'MSC001',
          'location': {'address': 'ул. Лесная, д. 5'},
        },
      ],
      'submission' => {'id': 'existing'},
      'shipments' => {
        'items': [
          {
            'id': 's',
            'reference': 'POST-0248',
            'cityName': 'Москва',
            'state': 'invoiced',
            'invoiceId': 'i',
            'invoiceStatus': 'unpaid',
            'clientCode': '2A-01',
            'quote': {'totalRub': '1490.00'},
            'tracks': [
              {'trackNumber': 'YT7420186359218'},
            ],
          },
        ],
      },
      _ => throw StateError('Unexpected read'),
    };
    if (queryParameters?['view'] == 'submission') {
      expect(
        queryParameters?['requestId'],
        postRecord(writes.single['shipment'])['requestId'],
      );
    }
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'data': value} as T,
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post');
    writes.add(data as PostRecord);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    throw DioException(
      requestOptions: RequestOptions(path: path),
      type: DioExceptionType.receiveTimeout,
    );
  }
}

Future<void> _mount(
  WidgetTester tester,
  GlobalKey key,
  _Api api,
  Widget child, {
  AppInterfaceStyle style = AppInterfaceStyle.strict,
  String language = 'ru',
  Size size = const Size(390, 844),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        postApiProvider.overrideWithValue(PostApi(api)),
        postOverviewProvider.overrideWith((_) async => _data),
        postAccountProvider.overrideWithValue((15, 'test')),
        postRecentEventsProvider.overrideWith((_) async => []),
        otcommercePricingProvider.overrideWithValue(const AsyncLoading()),
        currentCnyRateProvider.overrideWith(
          (_) async => CurrentCnyRate(
            date: DateTime(2026),
            rubPerCny: 12.4,
            rubPerUsd: 92.4,
          ),
        ),
      ],
      child: MaterialApp(
        locale: Locale(language),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        theme: ThemeData(
          fontFamily: 'Gilroy',
          extensions: [AppInterfaceTheme(style)],
        ),
        builder: (context, nav) => RepaintBoundary(
          key: key,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: MediaQuery.sizeOf(context).width >= 760
                  ? EdgeInsets.zero
                  : const EdgeInsets.only(top: 26, bottom: 15),
            ),
            child: nav!,
          ),
        ),
        home: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  expect(tester.takeException(), isNull);
  if (!kIsWeb) {
    await savePixsoRender(tester, key, name, environmentKey: 'POST_FLOW_DIR');
  }
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _city(WidgetTester tester, String label) async {
  await _tap(tester, find.text(label));
  await tester.enterText(find.byKey(const ValueKey('post.city.search')), 'Мос');
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('Москва').first);
}

void main() {
  for (final valid in [false, true]) {
    testWidgets(
      'Declaration review checks origin and warns about missing links, valid=$valid',
      (tester) async {
        final api = _Api();
        await _mount(
          tester,
          GlobalKey(),
          api,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPostShipmentForm(
                  context,
                  _data,
                  photoTrack: {
                    'id': 12,
                    'trackNumber': 'YT123',
                    'clientCodeId': 15,
                    'receivedAt': '2026-12-09T10:20:00Z',
                    'declaration': [
                      {
                        'name': 'Чашка',
                        'unitValueCny': 15,
                        'quantity': 1,
                        if (valid) 'originCountry': 'CN',
                      },
                    ],
                  },
                ),
                child: const Text('start'),
              ),
            ),
          ),
        );
        await _tap(tester, find.text('start'));
        await _city(tester, 'Выбрать город');
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.postcode')),
          '125047',
        );
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.address')),
          'ул. Лесная, д. 5',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final next = find.byKey(const ValueKey('post.checkout.next'));
        await _tap(tester, next);
        if (valid) {
          expect(find.textContaining('Ссылка не указана'), findsOneWidget);
          await _tap(tester, next);
          expect(find.text('Проверьте отправку'), findsOneWidget);
        } else {
          expect(find.text('Исправить декларацию'), findsOneWidget);
          await _tap(tester, next);
          expect(find.text('Проверьте отправку'), findsNothing);
        }
        expect(api.writes, isEmpty);
      },
    );
  }
  testWidgets('City total ignores a late result and keeps fields for a retry', (
    tester,
  ) async {
    final api = _Api()..pendingEstimate = Completer<void>();
    await _mount(tester, GlobalKey(), api, const PostCalculator(data: _data));
    for (final (index, v) in ['1,5', '25', '20', '12'].indexed) {
      await tester.enterText(find.byKey(ValueKey('post.measure.$index')), v);
    }
    await _city(tester, 'Выберите город');
    final calculate = find.text('Рассчитать');
    await tester.tap(calculate);
    await tester.pump();
    expect(api.estimate?['mode'], 'pickup');
    await tester.ensureVisible(find.text('До двери'));
    await tester.tap(find.text('До двери'));
    api.pendingEstimate!.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('456 ₽'), findsNothing);
    api.total = null;
    await _tap(tester, calculate);
    expect(api.estimate?['mode'], 'door');
    expect(
      find.textContaining('Стоимость до города пока недоступна'),
      findsOneWidget,
    );
    expect(find.textContaining('USD'), findsNothing);
    expect(find.text('1,5'), findsOneWidget);
    api.total = '4250';
    await _tap(tester, calculate);
    expect(find.textContaining('250 ₽'), findsOneWidget);
    expect(api.writes, isEmpty);
  });
  if (!kIsWeb) setUpAll(loadPixsoFonts);
  testWidgets(
    'More keeps track search and detail through repeat tap and Back',
    (tester) async {
      await _mount(
        tester,
        GlobalKey(),
        _Api(),
        const PostScreen(initialTab: 'tracks'),
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      final haptics = <Object?>[];
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') {
          haptics.add(call.arguments);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final more = find.descendant(
        of: find.byType(PostNavigationBar),
        matching: find.text('Ещё'),
      );
      final menu = find.byKey(const ValueKey('post.more.sections'));
      await _tap(tester, find.text('Поиск по трек-номеру'));
      await tester.enterText(
        find.byKey(const ValueKey('post.tracks.query')),
        'YT742',
      );
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await _tap(tester, more);
      expect(menu, findsOneWidget);
      expect(
        tester.widget<PostNavigationBar>(find.byType(PostNavigationBar)).tab,
        PostTab.more,
      );
      expect(haptics.last, 'HapticFeedbackType.lightImpact');
      await _tap(tester, more);
      expect(menu, findsNothing);
      expect(find.text('YT742'), findsOneWidget);
      await _tap(tester, find.text('Кроссовки ASICS'));
      await _tap(tester, more);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(find.text('Карточка трека'), findsOneWidget);
      await _tap(tester, more);
      await _tap(tester, find.text('Отправки'));
      expect(menu, findsNothing);
      expect(find.text('Оплатить'), findsOneWidget);
    },
  );

  testWidgets('More deep link closes to Home and Back preserves events', (
    tester,
  ) async {
    await _mount(
      tester,
      GlobalKey(),
      _Api(),
      const PostScreen(initialTab: 'more'),
    );
    final menu = find.byKey(const ValueKey('post.more.sections'));
    final events = find.byKey(const PageStorageKey('post.events'));
    expect(menu, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(
      tester.widget<PostNavigationBar>(find.byType(PostNavigationBar)).tab,
      PostTab.home,
    );
    await _tap(tester, find.text('Ещё'));
    await _tap(tester, find.text('Последние события'));
    expect(menu, findsNothing);
    expect(events, findsOneWidget);
    await _tap(tester, find.text('Ещё'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(events, findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(events, findsNothing);
  });

  for (final passport in [true, false]) {
    testWidgets(
      'More restores a ${passport ? "passport" : "store"} page in Chinese',
      (tester) async {
        await _mount(
          tester,
          GlobalKey(),
          _Api(),
          passport
              ? const PostPassportScreen()
              : const PostStorePage(child: Text('store item')),
          language: 'zh',
          size: const Size(320, 680),
        );
        final original = find.text(passport ? '护照资料' : 'store item');
        final before = tester.element(original);
        await _tap(tester, find.text('更多'));
        expect(original, findsNothing);
        expect(
          find.byKey(const ValueKey('post.more.sections')),
          findsOneWidget,
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.element(original), same(before));
      },
    );
  }

  for (final style in AppInterfaceStyle.values) {
    final light = style == AppInterfaceStyle.bubble;
    for (final desktop in [true, false]) {
      final size = desktop ? const Size(1440, 900) : const Size(834, 1112);
      final frames = desktop
          ? (light
                ? [214232, 211499, 211721, 211610, 211856, 212743]
                : [206996, 204263, 204485, 204374, 204620, 205507])
          : (light
                ? [217787, 215152, 215374, 215263, 215509, 216342]
                : [210551, 207916, 208138, 208027, 208273, 209106]);
      testWidgets('Post sidebar and direct links $style $size', (tester) async {
        final key = GlobalKey();
        await _mount(
          tester,
          key,
          _Api(),
          const PostScreen(initialTab: 'more'),
          size: size,
          style: style,
        );
        expect(
          tester.getSize(find.byKey(const ValueKey('post.rail'))).width,
          desktop ? 220 : 68,
        );
        final logo = find.byType(WideNavigationLogo);
        final rail = find.byKey(const ValueKey('post.rail'));
        final toggle = find.byKey(const ValueKey('side-navigation-toggle'));
        final home = find.byKey(const ValueKey('post.nav.home'));
        expect(tester.getSize(logo), const Size.square(38));
        expect(tester.getTopLeft(home).dy, desktop ? 98 : 79);
        expect(tester.getTopLeft(logo).dy, 22);
        if (desktop) {
          final title = find.descendant(of: rail, matching: find.text('Post'));
          expect(tester.getTopLeft(logo).dx, 13);
          expect(tester.getTopLeft(title).dx, 59);
        }
        void expectIconOnly() {
          expect(tester.getSize(rail).width, 68);
          expect(
            find.descendant(of: rail, matching: find.byType(Text)),
            findsNothing,
          );
          for (final label in [
            'Главная',
            'Треки',
            'Отправки',
            'Магазин',
            'Профиль',
            'Последние действия',
            'Поддержка',
          ]) {
            expect(
              find.descendant(of: rail, matching: find.byTooltip(label)),
              findsOneWidget,
            );
            expect(find.bySemanticsLabel(label), findsWidgets);
          }
        }

        if (!desktop) expectIconOnly();
        expect(find.text('Ещё'), findsNothing);
        expect(find.byKey(const ValueKey('post.more.sections')), findsNothing);
        for (final name in ['profile', 'events', 'support']) {
          expect(find.byKey(ValueKey('post.nav.$name')), findsOneWidget);
        }
        final origin = tester.getTopLeft(find.byType(PostModeSwitch));
        expect(origin.dx, desktop ? 13 : 92);
        expect(origin.dy, closeTo(desktop ? 20 : 17, 1));
        await _capture(tester, key, frames[0].toString());
        final events = find.byKey(const PageStorageKey('post.events'));
        await _tap(tester, find.byKey(const ValueKey('post.nav.events')));
        expect(tester.getRect(events).left, desktop ? 252 : 92);
        await _tap(tester, toggle);
        expect(
          tester
              .getRect(toggle)
              .overlaps(tester.getRect(find.byType(PostModeSwitch))),
          isFalse,
        );
        if (desktop) {
          expectIconOnly();
          expect(tester.getRect(events).left, 100);
          await _capture(tester, key, 'post-compact-${style.name}');
        } else {
          expect(tester.getSize(rail).width, 220);
          expect(tester.getRect(events).left, 244);
          expect(find.text('Последние действия'), findsOneWidget);
          await _capture(tester, key, 'post-tablet-expanded-${style.name}');
        }
        await _tap(tester, toggle);
        expect(tester.getSize(rail).width, desktop ? 220 : 68);
        expect(tester.getRect(events).left, desktop ? 252 : 92);
        await _tap(tester, find.byKey(const ValueKey('post.nav.shipments')));
        expect(find.text('POST-0248'), findsWidgets);
      });
      testWidgets('Calculator keeps city and measurements $style $size', (
        tester,
      ) async {
        final key = GlobalKey();
        await _mount(
          tester,
          key,
          _Api(),
          const PostCalculator(data: _data),
          size: size,
          style: style,
        );
        await _capture(tester, key, frames[1].toString());
        for (final (index, v) in ['1,5', '25', '20', '12'].indexed) {
          await tester.enterText(
            find.byKey(ValueKey('post.measure.$index')),
            v,
          );
        }
        await _tap(tester, find.byKey(const ValueKey('post.calc.city')));
        await tester.enterText(
          find.byKey(const ValueKey('post.city.search')),
          'Каз',
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        await _capture(tester, key, frames[2].toString());
        await _tap(tester, find.text('Казань').first);
        await _capture(tester, key, frames[3].toString());
        await _tap(tester, find.text('Рассчитать'));
        await _capture(tester, key, frames[4].toString());
        expect(find.textContaining('456 ₽'), findsWidgets);
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(find.textContaining('456 ₽'), findsOneWidget);
        await _tap(tester, find.text('Изменить параметры'));
        expect(find.text('1,5'), findsOneWidget);
        expect(find.text('Казань'), findsWidgets);
      });
      testWidgets('Shipment keeps selection and address $style $size', (
        tester,
      ) async {
        final key = GlobalKey();
        final api = _Api();
        await _mount(
          tester,
          key,
          api,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showPostShipmentForm(context, _data),
                child: const Text('start'),
              ),
            ),
          ),
          size: size,
          style: style,
        );
        await _tap(tester, find.text('start'));
        final next = find.byKey(const ValueKey('post.checkout.next'));
        await _tap(tester, find.text('Кроссовки ASICS'));
        await _tap(tester, next);
        await _city(tester, 'Выбрать город');
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.postcode')),
          '125047',
        );
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.address')),
          'ул. Лесная, д. 5',
        );
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.unit')),
          '24',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        await _capture(tester, key, frames[5].toString());
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpAndSettle();
        expect(find.text('ул. Лесная, д. 5'), findsOneWidget);
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        expect(find.text('125047'), findsOneWidget);
        await _tap(tester, next);
        expect(find.text('¥319,00'), findsWidgets);
        expect(find.text('Страна производства'), findsOneWidget);
        expect(find.text('CN'), findsOneWidget);
        expect(api.writes, isEmpty);
      });
    }
    testWidgets('Post calculator mobile steps $style', (tester) async {
      final key = GlobalKey();
      final api = _Api();
      await _mount(
        tester,
        key,
        api,
        const PostCalculator(data: _data),
        style: style,
      );
      Future<void> capture(int strict, int bubble) => _capture(
        tester,
        key,
        (style == AppInterfaceStyle.strict ? strict : bubble).toString(),
      );
      Future<void> citySearch(int strict, int bubble) async {
        await _tap(tester, find.byKey(const ValueKey('post.calc.city')));
        await tester.enterText(
          find.byKey(const ValueKey('post.city.search')),
          'Каз',
        );
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        await capture(strict, bubble);
        await _tap(tester, find.text('Казань').first);
      }

      if (!kIsWeb) {
        expect(
          tester.getRect(find.byKey(const ValueKey('post.calc.city'))),
          const Rect.fromLTWH(16, 466, 358, 61),
        );
      }
      await capture(230355, 230991);
      await citySearch(230424, 231060);
      await capture(230520, 231156);
      await tester.pumpWidget(const SizedBox.shrink());
      await _mount(
        tester,
        key,
        api,
        const PostCalculator(data: _data),
        style: style,
      );
      for (final (index, value) in ['1,20', '30', '20', '15'].indexed) {
        await tester.enterText(
          find.byKey(ValueKey('post.measure.$index')),
          value,
        );
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await capture(230590, 231226);
      await citySearch(230659, 231295);
      await capture(230755, 231391);
      await _tap(tester, find.text('Рассчитать'));
      expect(api.estimate, {
        'view': 'estimate',
        'cityCode': 424,
        'mode': 'pickup',
        'weightGrams': 1200,
        'lengthCm': 30,
        'widthCm': 20,
        'heightCm': 15,
      });
      expect(find.textContaining('Владивосток'), findsNothing);
      expect(find.textContaining('456 ₽'), findsOneWidget);
      await capture(230824, 231460);
      tester.view.physicalSize = const Size(320, 844);
      await tester.pumpAndSettle();
      await capture(230879, 231515);
      await _tap(tester, find.text('Изменить параметры'));
      expect(find.text('1,20'), findsOneWidget);
      expect(find.text('Казань'), findsOneWidget);
      expect(api.writes, isEmpty);
    });
    testWidgets('Post navigation and layout $style', (tester) async {
      final key = GlobalKey();
      await _mount(
        tester,
        key,
        _Api(),
        const PostScreen(),
        style: style,
        size: const Size(390, 1053),
      );
      await _capture(tester, key, '$style-home');
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Отправки').last);
      await _capture(tester, key, '$style-shipments');
      expect(find.text('Оплатить'), findsOneWidget);
      await _tap(tester, find.text('Ещё').last);
      expect(
        tester.getRect(find.byKey(const ValueKey('post.more.sections'))),
        const Rect.fromLTWH(16, 225, 358, 180),
      );
      await _capture(tester, key, '$style-more');
      tester.view.physicalSize = const Size(1280, 850);
      await tester.pumpAndSettle();
      expect(find.text('Ещё'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('post.nav.home')));
      await _capture(tester, key, '$style-wide');
    });
    testWidgets(
      'Post checkout $style validates, keeps edits and reconciles a lost response',
      (tester) async {
        final key = GlobalKey();
        final api = _Api();
        String? shipment;
        await _mount(
          tester,
          key,
          api,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async =>
                    shipment = await showPostShipmentForm(context, _data),
                child: const Text('start'),
              ),
            ),
          ),
          style: style,
        );
        await _tap(tester, find.text('start'));
        final next = find.byKey(const ValueKey('post.checkout.next'));
        await _tap(tester, find.text('Кроссовки ASICS'));
        await _capture(tester, key, '$style-select');
        await _tap(tester, next);
        await _city(tester, 'Выбрать город');
        final door = style == AppInterfaceStyle.strict;
        await _tap(tester, next);
        expect(find.text('Нужно 6 цифр'), findsOneWidget);
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.postcode')),
          '125047',
        );
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.address')),
          'ул. Лесная, д. 5',
        );
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.unit')),
          '24',
        );
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        expect(find.text('Нужно 6 цифр'), findsNothing);
        expect(find.text('Заполните поле'), findsNothing);
        expect(find.text('Москва'), findsNWidgets(2));
        expect(find.text('+7 900 000-00-01'), findsOneWidget);
        await _capture(tester, key, '$style-delivery');
        if (!door) {
          await _tap(tester, find.text('ПВЗ СДЭК'));
          await _tap(tester, find.byType(DropdownButtonFormField<String>));
          await _tap(tester, find.text('ул. Лесная, д. 5').last);
        }
        await _tap(tester, next);
        await _capture(tester, key, '$style-declaration');
        expect(find.text('¥319,00'), findsNWidgets(2));
        await _tap(tester, find.byTooltip('Назад').first);
        expect(find.text('ул. Лесная, д. 5'), findsWidgets);
        await _tap(tester, next);
        await _tap(tester, next);
        await _capture(tester, key, '$style-review');
        expect(api.writes, isEmpty);
        await tester.tap(next);
        await tester.tap(next);
        await tester.pumpAndSettle();
        expect(shipment, 'existing');
        final payload = postRecord(api.writes.single['shipment']);
        expect(payload['trackIds'], [12]);
        expect(postRecord(payload['delivery']), {
          'cityCode': 44,
          'phone': '+79000000001',
          'email': 'anna@example.com',
          if (door) ...{
            'mode': 'door',
            'address': 'ул. Лесная, д. 5, 24',
            'postcode': '125047',
          } else ...{
            'mode': 'pickup',
            'officeCode': 'MSC001',
          },
        });
      },
    );
  }
  for (final keep in [true, false]) {
    testWidgets(
      'Photo report is only submitted with the reviewed shipment, selected $keep',
      (tester) async {
        final api = _Api();
        final data = await PostApi(
          api,
        ).page('tracks', codeId: 15, available: true, page: 1);
        final track = {
          ...postRows(data['items']).single,
          'receivedAt': '2026-12-11T01:30:00Z',
        };
        await _mount(
          tester,
          GlobalKey(),
          api,
          Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () =>
                    showPostShipmentForm(context, _data, photoTrack: track),
                child: const Text('start'),
              ),
            ),
          ),
        );
        await _tap(tester, find.text('start'));
        final next = find.byKey(const ValueKey('post.checkout.next'));
        if (!keep) {
          await _tap(tester, find.byTooltip('Назад').first);
          await _tap(tester, find.text('Кроссовки ASICS'));
          await _tap(tester, find.text('Кроссовки ASICS'));
          await _tap(tester, next);
        }
        await _city(tester, 'Выбрать город');
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.postcode')),
          '125047',
        );
        await tester.enterText(
          find.byKey(const ValueKey('post.checkout.address')),
          'ул. Лесная, д. 5',
        );
        await tester.pumpAndSettle();
        await _tap(tester, next);
        await _tap(tester, next);
        final option = find.byKey(const ValueKey('post.checkout.photo'));
        expect(tester.widget<SwitchListTile>(option).value, keep);
        await _tap(tester, option);
        expect(tester.widget<SwitchListTile>(option).value, !keep);
        await _tap(tester, option);
        expect(api.writes, isEmpty);
        await _tap(tester, next);
        final shipment = postRecord(api.writes.single['shipment']);
        expect(shipment['photo'], keep);
        expect(shipment['trackIds'], [12]);
      },
    );
  }
  for (final lang in ['ru', 'zh']) {
    testWidgets('Calculator total to city, $lang, width 320', (tester) async {
      final key = GlobalKey();
      final api = _Api();
      await _mount(
        tester,
        key,
        api,
        const PostCalculator(data: _data),
        size: const Size(320, 740),
        language: lang,
      );
      for (final (index, v) in ['1,5', '25', '20', '12'].indexed) {
        await tester.enterText(find.byKey(ValueKey('post.measure.$index')), v);
      }
      await _city(tester, lang == 'ru' ? 'Выберите город' : '请选择城市');
      await _capture(tester, key, '$lang-calculator');
      await _tap(tester, find.text(lang == 'ru' ? 'Рассчитать' : '计算'));
      await _capture(tester, key, '$lang-estimate');
      expect(find.textContaining('456 ₽'), findsOneWidget);
      expect(api.writes, isEmpty);
    });
  }
}
