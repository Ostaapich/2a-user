import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_bottom_navigation.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:twoalogisticcabineuser/src/features/clients/presentation/client_switcher_button.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/presentation/notifications_bell_button.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import '../../helpers/keyboard_acceptance.dart';

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['2A-01'], activeCode: '2A-01');
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
}

class _Unread extends UnreadNotificationsCountNotifier {
  @override
  int build() => 0;
}

class _PreviewApi implements ApiClient {
  Completer<void>? homeGate;
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    if (path.endsWith('/pricing') || path == '/client/currency-rate') {
      final value = path.endsWith('/pricing')
          ? {
              'currency': 'RUB',
              'rate': {'date': '2026-11-20', 'cnyRub': '12.950000'},
              'policy': {'version': 1, 'mode': 'flat', 'percent': '5.00'},
              'includesDelivery': false,
            }
          : {
              'data': {
                'date': '2026-11-20T00:00:00Z',
                'clientCnyRubRate': 12.95,
              },
            };
      return Response<T>(
        data: value as T,
        statusCode: 200,
        requestOptions: RequestOptions(path: path),
      );
    }
    if (path.endsWith('/categories')) {
      return Response<T>(
        data:
            {
                  'categories': [
                    {
                      'id': '12',
                      'name': 'Одежда',
                      'provider': queryParameters!['provider'],
                      'children': <dynamic>[],
                    },
                  ],
                  'version': 'a' * 64,
                  'partial': false,
                }
                as T,
        statusCode: 200,
        requestOptions: RequestOptions(path: path),
      );
    }
    if (path.endsWith('/storefront') && homeGate != null) {
      await homeGate!.future;
    }
    final value = {
      'categories': [
        {
          'id': '12',
          'name': 'Одежда',
          'provider': '1688',
          'children': <dynamic>[],
        },
      ],
      'sections': [
        {
          'id': 'catalog',
          'title': 'Товары',
          'kind': 'catalog',
          'items': [
            {
              'id': '123',
              'provider': '1688',
              'title': 'Хлопковая футболка',
              'priceCny': 35,
              'imageUrls': <String>[],
            },
            {
              'id': '124',
              'provider': '1688',
              'title': 'Сумка через плечо',
              'priceCny': 58,
              'imageUrls': <String>[],
            },
          ],
        },
      ],
      'partial': false,
    };
    return Response<T>(
      data:
          ((path.endsWith('/feed') || path.endsWith('/search'))
                  ? {
                      'items':
                          ((value['sections'] as List).first as Map)['items'],
                      'hasMore': false,
                      'partial': false,
                    }
                  : value)
              as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  setUpAll(() async {
    await loadKeyboardAcceptanceFonts();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('packages/cupertino_icons/CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
  });
  for (final width in [320.0, 440.0]) {
    testWidgets(
      'actual store without global menu and category modal fits $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 956);
        addTearDown(tester.view.reset);
        final boundary = GlobalKey();
        final api = _PreviewApi()..homeGate = Completer<void>();
        final router = GoRouter(
          initialLocation: '/shop',
          routes: [
            GoRoute(
              path: '/shop',
              builder: (_, _) => const AppScaffold(
                title: 'Магазин',
                child: OtcommerceShopScreen(),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              clientCodesControllerProvider.overrideWith(_Codes.new),
              activeClientCodeProvider.overrideWithValue('2A-01'),
              notificationsControllerProvider.overrideWith(_Notifications.new),
              unreadNotificationsCountProvider.overrideWith(_Unread.new),
              otcommerceIdentityProvider.overrideWithValue('test:1'),

              otcommerceFavoritesProvider.overrideWith((ref) async => []),
              otcommerceCartProvider.overrideWith((ref) async => []),
              apiClientProvider.overrideWithValue(api),
            ],
            child: RepaintBoundary(
              key: boundary,
              child: MaterialApp.router(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(
                  fontFamily: 'Gilroy',
                  colorScheme:
                      ColorScheme.fromSeed(
                        seedColor: const Color(0xFFFA7139),
                      ).copyWith(
                        primary: const Color(0xFFFA7139),
                        secondary: const Color(0xFFFF9956),
                      ),
                ),
                routerConfig: router,
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(
          find.byKey(const ValueKey('store-bottom-navigation')),
          findsOneWidget,
        );
        api.homeGate!.complete();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('store-bottom-navigation')),
          findsOneWidget,
        );
        expect(
          find.text('Магазин'),
          findsOneWidget,
        ); // Only the footer label; no hero.
        expect(find.text('Хлопковая футболка'), findsOneWidget);
        expect(find.text('Категории'), findsNothing);
        expect(find.text('Одежда'), findsNothing);
        final search = find.byType(TextField);
        final photo = find.byTooltip('Поиск по фото').first;
        final sort = find.byTooltip('Сортировка').first;
        expect(
          (tester.getCenter(search).dy - tester.getCenter(photo).dy).abs(),
          lessThan(2),
        );
        expect(
          (tester.getCenter(search).dy - tester.getCenter(sort).dy).abs(),
          lessThan(2),
        );
        expect(tester.getTopLeft(search).dy, lessThan(50));
        expect(find.byType(AppFloatingTopBar), findsNothing);
        expect(find.byType(ClientSwitcherButton), findsNothing);
        expect(find.byType(NotificationsBellButton), findsNothing);
        expect(tester.takeException(), isNull);
        final menu = find.byKey(const ValueKey('store-bottom-navigation'));
        for (final label in [
          'Магазин',
          'Каталог',
          'Избранное',
          'Корзина',
          'Чат поддержки',
          'Карго',
        ]) {
          expect(
            find.descendant(of: menu, matching: find.byTooltip(label)),
            findsOneWidget,
          );
        }
        Future<void> capture(String name) async {
          const directory = String.fromEnvironment('OTCOMMERCE_PREVIEW_DIR');
          if (directory.isEmpty) return;
          final render =
              boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image = await render.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await Directory(directory).create(recursive: true);
            await File(
              '$directory/$name-${width.toInt()}.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }

        await capture('store-without-global-top-menu');
        await tester.tap(
          find.descendant(of: menu, matching: find.byTooltip('Каталог')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(OtcommerceCategorySheet), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(OtcommerceCategorySheet),
            matching: find.text('Одежда'),
          ),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await capture('store-modal-with-menu');
      },
    );
  }
  for (final width in [320.0, 440.0]) {
    testWidgets('six shop footer routes preserve history and fit $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 956);
      addTearDown(tester.view.reset);
      Widget page() => AppScaffold(
        title: 'Тест',
        child: Consumer(
          builder: (context, ref, _) => Center(
            child: Text(
              'section:${ref.watch(otcommerceStoreTabProvider).name} catalog:${ref.watch(otcommerceCatalogOpenRequestProvider)}',
            ),
          ),
        ),
      );
      final router = GoRouter(
        initialLocation: '/other',
        routes: [
          GoRoute(path: '/', builder: (_, _) => page()),
          GoRoute(path: '/other', builder: (_, _) => page()),
          GoRoute(path: '/support', builder: (_, _) => page()),
          GoRoute(path: '/shop/support', builder: (_, _) => page()),
          GoRoute(path: '/shop', builder: (_, _) => page()),
          GoRoute(
            path: '/shop/favorites',
            builder: (_, _) => const AppScaffold(
              title: 'Избранное',
              child: OtcommerceShopScreen(
                section: OtcommerceStoreTab.favorites,
              ),
            ),
          ),
          GoRoute(
            path: '/shop/basket',
            builder: (_, _) => const AppScaffold(
              title: 'Корзина',
              child: OtcommerceShopScreen(section: OtcommerceStoreTab.cart),
            ),
          ),
          GoRoute(
            path: '/shop/cart',
            builder: (_, _) => const AppScaffold(
              title: 'Legacy purchases',
              child: Center(child: Text('Legacy purchases')),
            ),
          ),
          GoRoute(path: '/shop/item/:id', builder: (_, _) => page()),
          GoRoute(
            name: 'pushed-store-item',
            path: '/shop/product/:id',
            builder: (_, _) => page(),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clientCodesControllerProvider.overrideWith(_Codes.new),
            activeClientCodeProvider.overrideWithValue('2A-01'),
            notificationsControllerProvider.overrideWith(_Notifications.new),
            unreadNotificationsCountProvider.overrideWith(_Unread.new),
            otcommerceIdentityProvider.overrideWithValue('test:1'),
            apiClientProvider.overrideWithValue(_PreviewApi()),
            otcommerceFavoritesProvider.overrideWith((ref) async => []),
            otcommerceCartProvider.overrideWith((ref) async => []),
            otcommerceCartScopeProvider.overrideWithValue((
              identity: 'test:1',
              codeId: 84,
            )),
          ],
          child: MaterialApp.router(
            theme: ThemeData(fontFamily: 'Gilroy'),
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Избранное'), findsNothing);
      expect(find.byTooltip('Корзина'), findsNothing);
      router.go('/shop');
      await tester.pumpAndSettle();
      final bottomMenu = find.byKey(const ValueKey('store-bottom-navigation'));
      Finder action(String label) =>
          find.descendant(of: bottomMenu, matching: find.byTooltip(label));
      final labels = [
        'Магазин',
        'Каталог',
        'Избранное',
        'Корзина',
        'Чат поддержки',
        'Карго',
      ];
      double previousX = -1;
      for (final label in labels) {
        expect(action(label), findsOneWidget);
        expect(tester.getSize(action(label)).width, greaterThanOrEqualTo(44));
        expect(tester.getSize(action(label)).height, greaterThanOrEqualTo(44));
        final x = tester.getCenter(action(label)).dx;
        expect(x, greaterThan(previousX));
        previousX = x;
      }
      final shopButton = tester.widget<OtcommerceStoreNavButton>(
        find.byKey(const ValueKey('store-nav-0')),
      );
      final cargoButton = tester.widget<OtcommerceStoreNavButton>(
        find.byKey(const ValueKey('store-nav-5')),
      );
      expect(shopButton.icon, CupertinoIcons.house_fill);
      expect(cargoButton.icon, Icons.local_shipping_outlined);
      final topMenu = find.byType(AppFloatingTopBar);
      expect(
        find.descendant(of: topMenu, matching: find.byTooltip('Избранное')),
        findsNothing,
      );
      expect(
        find.descendant(of: topMenu, matching: find.byTooltip('Корзина')),
        findsNothing,
      );
      await tester.tap(action('Каталог'));
      await tester.pumpAndSettle();
      expect(find.textContaining('catalog:1'), findsOneWidget);
      await tester.tap(action('Избранное'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/favorites');
      await tester.tap(action('Корзина'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/basket');
      final procurement = find.text('Список выкупа');
      await tester.ensureVisible(procurement);
      await tester.tap(procurement);
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/cart');
      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/basket');

      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/favorites');
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop');
      expect(find.textContaining('section:home'), findsOneWidget);
      router.go('/shop/item/123');
      await tester.pumpAndSettle();
      await tester.tap(action('Избранное'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/item/123');
      router.pushNamed('pushed-store-item', pathParameters: {'id': '123'});
      await tester.pumpAndSettle();
      await tester.tap(action('Избранное'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/product/123');
      expect(find.byType(AppFloatingTopBar), findsNothing);
      await tester.tap(action('Чат поддержки'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/support');
      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop/product/123');
      await tester.tap(action('Чат поддержки'));
      await tester.pumpAndSettle();
      final supportTopBar = find.byType(AppFloatingTopBar);
      expect(supportTopBar, findsOneWidget);
      expect(tester.widget<AppFloatingTopBar>(supportTopBar).cargo, isTrue);
      expect(
        tester
            .widget<OtcommerceStoreNavButton>(
              find.byKey(const ValueKey('store-nav-4')),
            )
            .isSelected,
        true,
      );
      await tester.tap(action('Магазин'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/shop');
      await tester.tap(action('Карго'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(bottomMenu, findsNothing);
      router.go('/shop/cart');
      await tester.pumpAndSettle();
      expect(find.text('Legacy purchases'), findsOneWidget);
      router.go('/other');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Избранное'), findsNothing);
      expect(find.byType(AppFloatingTopBar), findsOneWidget);
      expect(find.byType(ClientSwitcherButton), findsOneWidget);
      expect(find.byType(NotificationsBellButton), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    });
  }
}
