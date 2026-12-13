import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_bottom_navigation.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';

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

class _NoCatalogApi implements ApiClient {
  final List<String> reads = [];
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    reads.add(path);
    throw StateError(
      'Fixed store sections must not start home/catalog requests',
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A stateful route probe isolates Navigator retention from supplier responses.
class _ProductSelectionProbe extends StatefulWidget {
  const _ProductSelectionProbe();
  @override
  State<_ProductSelectionProbe> createState() => _ProductSelectionProbeState();
}

class _ProductSelectionProbeState extends State<_ProductSelectionProbe> {
  String selection = 'Red';
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 120),
    child: SizedBox(
      width: double.infinity,
      child: Column(
        children: [
          Text('Selected SKU: $selection'),
          TextButton(
            key: const ValueKey('select-blue'),
            onPressed: () => setState(() => selection = 'Blue'),
            child: const Text('Select Blue'),
          ),
          TextButton(
            key: const ValueKey('product-back'),
            onPressed: () => context.pop(),
            child: const Text('Back to catalog'),
          ),
        ],
      ),
    ),
  );
}

Future<({GoRouter router, ProviderContainer container})> _mount(
  WidgetTester tester,
  _NoCatalogApi api, {
  String initial = '/shop',
  ScrollController? scroll,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('Cargo home')),
      ),
      GoRoute(
        path: '/shop',
        builder: (context, _) => AppScaffold(
          title: 'Store',
          child: Padding(
            padding: const EdgeInsets.only(top: 100),
            child: Column(
              children: [
                TextButton(
                  key: const ValueKey('open-product'),
                  onPressed: () => context.push('/shop/products/1688/123'),
                  child: const Text('Open product'),
                ),
                Expanded(
                  child: ListView.builder(
                    controller: scroll,
                    itemCount: 80,
                    itemExtent: 60,
                    itemBuilder: (_, index) => Text('Catalog item $index'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/shop/products/:provider/:itemId',
        builder: (_, _) => const AppScaffold(
          title: 'Product',
          child: _ProductSelectionProbe(),
        ),
      ),
      GoRoute(
        path: '/shop/favorites',
        builder: (_, _) => const AppScaffold(
          title: 'Favorites',
          child: OtcommerceShopScreen(section: OtcommerceStoreTab.favorites),
        ),
      ),
      GoRoute(
        path: '/shop/basket',
        builder: (_, _) => const AppScaffold(
          title: 'Basket',
          child: OtcommerceShopScreen(section: OtcommerceStoreTab.cart),
        ),
      ),
      GoRoute(
        path: '/shop/orders',
        builder: (_, _) => const Scaffold(body: Text('Order history')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        activeClientCodeProvider.overrideWithValue('2A-01'),
        notificationsControllerProvider.overrideWith(_Notifications.new),
        unreadNotificationsCountProvider.overrideWith(_Unread.new),
        otcommerceIdentityProvider.overrideWithValue('test:45'),
        otcommerceCartScopeProvider.overrideWithValue((
          identity: 'test:45',
          codeId: 84,
        )),
        otcommerceFavoritesProvider.overrideWithBuild((_, _) async => []),
        otcommerceCartProvider.overrideWith((ref) async => []),
      ],
      child: MaterialApp.router(routerConfig: router, theme: theme),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(AppScaffold).last),
  );
  return (router: router, container: container);
}

void main() {
  testWidgets('Bubble store footer keeps six destinations and selection', (
    tester,
  ) async {
    final mounted = await _mount(
      tester,
      _NoCatalogApi(),
      theme: AppTheme.darkWithColors(
        BrandColors.defaultColors,
        style: AppInterfaceStyle.bubble,
      ),
    );
    final footer = find.byKey(const ValueKey('store-bottom-navigation'));
    final items = find.descendant(
      of: footer,
      matching: find.byType(BubbleBottomNavItem),
    );
    expect(tester.getSize(footer), const Size(408, 62));
    expect(
      tester.widgetList<BubbleBottomNavItem>(items).map((item) => item.label),
      ['Магазин', 'Каталог', 'Избранное', 'Корзина', 'Помощь', 'Карго'],
    );
    expect(tester.widget<BubbleBottomNavItem>(items.first).selected, isTrue);

    await tester.tap(find.byKey(const ValueKey('store-nav-2')));
    await tester.pumpAndSettle();
    expect(mounted.router.state.uri.path, '/shop/favorites');
    expect(tester.widget<BubbleBottomNavItem>(items.at(2)).selected, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'order history opens from the empty store basket and returns to it',
    (tester) async {
      final mounted = await _mount(
        tester,
        _NoCatalogApi(),
        initial: '/shop/basket',
      );
      expect(find.text('В корзине пока пусто'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('store-orders')));
      await tester.pumpAndSettle();
      expect(find.text('Order history'), findsOneWidget);
      mounted.router.pop();
      await tester.pumpAndSettle();
      expect(find.text('В корзине пока пусто'), findsOneWidget);
    },
  );

  testWidgets('fixed favorites/cart skip home reads and root modal listeners', (
    tester,
  ) async {
    final api = _NoCatalogApi();
    final mounted = await _mount(tester, api, initial: '/shop/favorites');
    mounted.container
        .read(otcommerceStoreTabProvider.notifier)
        .select(OtcommerceStoreTab.catalog);
    mounted.container
        .read(otcommerceCatalogOpenRequestProvider.notifier)
        .open();
    await tester.pumpAndSettle();
    expect(find.text('Сохраните понравившееся'), findsOneWidget);
    expect(find.byType(OtcommerceCategorySheet), findsNothing);
    expect(
      api.reads.where(
        (path) => path.endsWith('/storefront') || path.endsWith('/feed'),
      ),
      isEmpty,
    );
    mounted.router.push('/shop/basket');
    await tester.pumpAndSettle();
    mounted.container
        .read(otcommerceCatalogOpenRequestProvider.notifier)
        .open();
    await tester.pumpAndSettle();
    expect(find.byType(OtcommerceCategorySheet), findsNothing);
    expect(
      api.reads.where(
        (path) => path.endsWith('/storefront') || path.endsWith('/feed'),
      ),
      isEmpty,
    );
    expect(
      mounted.container.read(otcommerceStoreTabProvider),
      OtcommerceStoreTab.catalog,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'product to favorites to cart Back retains selection and root catalog scroll',
    (tester) async {
      final api = _NoCatalogApi();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final mounted = await _mount(tester, api, scroll: scroll);
      mounted.container
          .read(otcommerceStoreTabProvider.notifier)
          .select(OtcommerceStoreTab.catalog);
      await tester.pumpAndSettle();
      scroll.jumpTo(420);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('open-product')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('select-blue')));
      await tester.pumpAndSettle();
      expect(find.text('Selected SKU: Blue'), findsOneWidget);
      Finder footerAction(int index) =>
          find.byKey(ValueKey('store-nav-$index'));
      await tester.tap(footerAction(2));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/shop/favorites');
      final back = find.byKey(const ValueKey('store-section-back'));
      final favoritesTitle = find.text('Избранное').first;
      expect(
        tester.getRect(favoritesTitle).center.dy,
        closeTo(tester.getRect(back).center.dy, 1),
      );
      expect(
        tester.getRect(favoritesTitle).left,
        greaterThan(tester.getRect(back).right),
      );
      await tester.tap(footerAction(3));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/shop/basket');
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/shop/favorites');
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/shop/products/1688/123');
      expect(find.text('Selected SKU: Blue'), findsOneWidget);
      expect(
        mounted.container.read(otcommerceStoreTabProvider),
        OtcommerceStoreTab.catalog,
      );
      await tester.tap(find.byKey(const ValueKey('product-back')));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/shop');
      expect(scroll.offset, closeTo(420, .1));
      expect(
        api.reads.where(
          (path) => path.endsWith('/storefront') || path.endsWith('/feed'),
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'direct favorites Back falls back to root store, Cargo exits to app',
    (tester) async {
      final mounted = await _mount(
        tester,
        _NoCatalogApi(),
        initial: '/shop/favorites',
      );
      expect(mounted.router.canPop(), false);
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/shop');
      expect(
        mounted.container.read(otcommerceStoreTabProvider),
        OtcommerceStoreTab.home,
      );
      await tester.tap(find.byKey(const ValueKey('store-nav-5')));
      await tester.pumpAndSettle();
      expect(mounted.router.state.uri.path, '/');
      expect(find.text('Cargo home'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('store-bottom-navigation')),
        findsNothing,
      );
    },
  );
}
