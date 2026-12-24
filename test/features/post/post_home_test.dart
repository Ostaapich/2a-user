import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/cargo_post_entry.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_forms.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_widgets.dart';
import '../../helpers/pixso_render.dart';
import 'post_store_fixture.dart';

const _delegates = GlobalMaterialLocalizations.delegates;
const _overview = {
  'enabled': true,
  'tariff': '10.0000',
  'warehouse': {
    'address': '中国浙江省义乌市 · Тестовый адрес склада 2A POST',
    'contact': 'Склад',
    'phone': '+8610000000000',
  },
  'codes': [
    {'id': 12, 'code': '2A-1000'},
    {'id': 15, 'code': '2A-01'},
  ],
  'passport': {
    'maskedNumber': '•••• ••••01',
    'maskedInn': '••••••••9012',
    'status': 'approved',
  },
};

class _PostApiClient extends Fake implements ApiClient {
  final writes = <PostRecord>[];

  Response<T> _response<T>(String path, PostRecord data) => Response<T>(
    requestOptions: RequestOptions(path: path),
    data: {'data': data} as T,
  );

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post');
    if (queryParameters?['view'] == 'shipments') {
      return _response<T>(path, {
        'items': [
          {'id': '1', 'reference': 'POST-00001', 'state': 'preparing'},
        ],
      });
    }
    expect(queryParameters?['view'], 'tracks');
    return _response<T>(path, {'items': <PostRecord>[]});
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path == '/translate') throw StateError('unavailable');
    expect(path, '/client/post');
    writes.add(data as PostRecord);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return _response<T>(path, {'id': 1});
  }
}

Widget _testApp(
  Widget screen,
  AppInterfaceStyle style,
  Locale locale, {
  ApiClient? api,
  PostRecord overview = _overview,
  Future<PostRecord>? pending,
}) => ProviderScope(
  overrides: [
    postOverviewProvider.overrideWith((_) => pending ?? Future.value(overview)),
    postAccountProvider.overrideWithValue(null),
    if (api != null) apiClientProvider.overrideWithValue(api),
  ],
  child: MaterialApp(
    theme: ThemeData(extensions: [AppInterfaceTheme(style)]),
    locale: locale,
    supportedLocales: const [Locale('ru'), Locale('zh')],
    localizationsDelegates: _delegates,
    home: screen,
  ),
);

class _CargoEntries extends ConsumerWidget {
  const _CargoEntries();
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: Column(
      children: [
        if (ref.watch(cargoPostVisibleProvider)) const CargoPostEntry(),
        const PostPassportEntry(),
      ],
    ),
  );
}

void main() {
  for (final width in [390.0, 834.0, 1440.0]) {
    testWidgets(
      'POST reserves the home layout until access is known at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final pending = Completer<PostRecord>();
        final boundary = GlobalKey();
        await tester.runAsync(loadPixsoFonts);
        await tester.pumpWidget(
          _testApp(
            RepaintBoundary(key: boundary, child: const PostScreen()),
            AppInterfaceStyle.strict,
            const Locale('ru'),
            pending: pending.future,
          ),
        );
        await tester.pump();
        final header = find.byType(PostHeader);
        final headerPosition = tester.getTopLeft(header);
        expect(find.byType(AppSkeleton), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byKey(const ValueKey('post.nav.tracks')), findsNothing);
        expect(find.text('Скопировать адрес'), findsNothing);
        await savePixsoRender(
          tester,
          boundary,
          'post-loading-${width.toInt()}',
        );
        pending.complete(_overview);
        await tester.pumpAndSettle();
        expect(find.byType(AppSkeleton), findsNothing);
        expect(find.text('Скопировать адрес'), findsOneWidget);
        expect(tester.getTopLeft(header), headerPosition);
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('POST keeps legacy clientCodes but respects an empty current list', () {
    final legacy = {'clientCodes': _overview['codes']};
    expect(postClientCodes(legacy), _overview['codes']);
    expect(postClientCodes({...legacy, 'codes': []}), isEmpty);
  });

  testWidgets('POST sends the selected code id with the track declaration', (
    tester,
  ) async {
    final api = _PostApiClient();
    await tester.pumpWidget(
      _testApp(
        const PostScreen(),
        AppInterfaceStyle.strict,
        const Locale('ru'),
        api: api,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Треки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить трек'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2A-01').last);
    await tester.pumpAndSettle();
    for (final (key, value) in [
      ('post.track.number', 'CN123456789'),
      ('post.track.name.0', 'Футболка'),
      ('post.track.price.0', '12,50'),
    ]) {
      final input = find.byKey(ValueKey(key));
      await tester.ensureVisible(input);
      await tester.enterText(input, value);
      await tester.pumpAndSettle();
    }
    final submit = find.byKey(const ValueKey('post.track.submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(api.writes.single, {
      'action': 'track',
      'track': {
        'clientCodeId': 15,
        'trackNumber': 'CN123456789',
        'declaration': [
          {
            'name': 'Футболка',
            'nativeName': '',
            'originCountry': 'CN',
            'quantity': 1,
            'unitValueCny': 12.5,
          },
        ],
      },
    });
    expect(submit, findsNothing);
    expect(find.text('Трек-номера'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'POST preview opens the shop and allows tracks after activation',
    (tester) async {
      final api = _PostApiClient();
      PostRecord overview = {'enabled': false, 'setupRequired': true};
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const _CargoEntries()),
          GoRoute(path: '/post', builder: (_, _) => const PostScreen()),
          postStoreRoute(),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            ...postStoreOverrides,
            shopAvailabilityProvider.overrideWithValue(
              const AsyncData(MarketplaceAvailability.unavailable),
            ),
            postOverviewProvider.overrideWith((_) async => overview),
            postAccountProvider.overrideWithValue(null),
          ],
          child: MaterialApp.router(
            routerConfig: router,
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: _delegates,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Паспортные данные 2A POST'), findsNothing);
      await tester.tap(find.text('Post'));
      await tester.pumpAndSettle();
      expect(find.text('Post в разработке'), findsOneWidget);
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
      await tester.scrollUntilVisible(
        find.text('Будут доступны после настройки'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Паспортные данные'));
      await tester.pumpAndSettle();
      expect(find.byType(PostPassportScreen), findsNothing);
      await tester.tap(find.byTooltip('Магазин'));
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceAccessGate), findsOneWidget);
      expect(find.text('Не удалось проверить доступность'), findsOneWidget);
      expect(find.text('Ваш агент пока не включил магазин.'), findsNothing);
      expect(find.byType(PostSetupNotice), findsNothing);
      await returnToPost(tester);
      await tester.tap(find.byTooltip('Треки'));
      await tester.pumpAndSettle();
      expect(find.text('Добавить трек'), findsNothing);
      expect(
        find.text('Добавлять треки можно будет после запуска Post.'),
        findsOneWidget,
      );
      expect(find.text('Треков пока нет'), findsOneWidget);
      await tester.tap(find.byTooltip('Отправки'));
      await tester.pumpAndSettle();
      expect(find.text('Оформить отправку'), findsNothing);
      expect(find.text('POST-00001'), findsOneWidget);
      await tester.tap(find.byTooltip('Главная'));
      await tester.pumpAndSettle();
      overview = _overview;
      await tester.scrollUntilVisible(
        find.text('Обновить'),
        150,
        scrollable: homeScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Обновить'));
      await tester.pumpAndSettle();
      expect(find.text('2A POST ещё не настроен'), findsNothing);
      expect(find.text('Post в разработке'), findsNothing);
      expect(find.byTooltip('Магазин'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Паспортные данные'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Заполнены'), findsOneWidget);
      await tester.tap(find.byTooltip('Треки'));
      await tester.pumpAndSettle();
      expect(find.text('Добавить трек'), findsOneWidget);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('direct passport route is read-only before setup in Chinese', (
    tester,
  ) async {
    final api = _PostApiClient();
    await tester.pumpWidget(
      _testApp(
        const PostPassportScreen(),
        AppInterfaceStyle.bubble,
        const Locale('zh'),
        api: api,
        overview: const {'enabled': false, 'setupRequired': true},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2A POST 尚未配置完成'), findsOneWidget);
    expect(find.text('刷新'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('保存资料'), findsNothing);
    expect(api.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final history in [true, false]) {
    testWidgets('legacy disabled POST entry follows hasHistory=$history', (
      tester,
    ) async {
      await tester.pumpWidget(
        _testApp(
          const _CargoEntries(),
          AppInterfaceStyle.strict,
          const Locale('ru'),
          overview: {'enabled': false, 'hasHistory': history},
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Post'), history ? findsOneWidget : findsNothing);
      expect(
        find.text('Паспортные данные 2A POST'),
        history ? findsOneWidget : findsNothing,
      );
    });
  }

  for (final style in AppInterfaceStyle.values) {
    testWidgets('POST home fits a compact screen in ${style.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        _testApp(const PostScreen(), style, const Locale('ru')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Из Китая\nдо вашей двери'), findsOneWidget);
      final copy = find.text('Скопировать адрес');
      await tester.ensureVisible(copy);
      await tester.tap(copy);
      await tester.pumpAndSettle();
      expect(find.text('Скопировать с кодом 2A-1000'), findsOneWidget);
      expect(find.text('Скопировать с кодом 2A-01'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Карго'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Карго'), findsOneWidget);
      expect(find.text('Отправки'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'POST passport overview displays only masked identity in Chinese',
    (tester) async {
      await tester.pumpWidget(
        _testApp(
          const PostPassportScreen(),
          AppInterfaceStyle.bubble,
          const Locale('zh'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('护照资料'), findsOneWidget);
      expect(find.textContaining('•••• ••••01'), findsOneWidget);
      expect(find.textContaining('••••••••9012'), findsOneWidget);
      expect(find.textContaining('000001'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
