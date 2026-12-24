import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/app_shell.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import '../../helpers/pixso_render.dart';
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
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import '../../helpers/shop_availability.dart';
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
  GlobalKey? compareMenu,
}) async {
  tester.view.physicalSize = const Size(440, 956);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // The same contrasting content makes the transition at the menu edge visible.
  const sample = Row(
    children: [
      SizedBox(width: 16),
      Expanded(
        child: ColoredBox(color: Color(0xff2160bd), child: SizedBox.expand()),
      ),
      SizedBox(width: 12),
      Expanded(
        child: ColoredBox(color: Color(0xffd25827), child: SizedBox.expand()),
      ),
      SizedBox(width: 16),
    ],
  );
  final router = GoRouter(
    initialLocation: initial,
    routes: [
      if (compareMenu != null)
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => AppShell(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  builder: (context, _) => Padding(
                    // Mirror the fixed viewport on the strict Cargo home screen.
                    padding: EdgeInsets.only(
                      top:
                          AppLayout.topBarTotalHeight(context) -
                          3 +
                          (AppInterfaceStyle.isBubble(context) ? 8 : 0),
                      bottom: AppInterfaceStyle.isBubble(context)
                          ? 0
                          : AppLayout.bottomBarObstruction(context) + 8,
                    ),
                    child: sample,
                  ),
                ),
              ],
            ),
          ],
        )
      else
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Cargo home')),
        ),
      GoRoute(
        path: '/shop',
        builder: (context, _) => AppScaffold(
          title: 'Store',
          child: compareMenu != null
              ? sample
              : Padding(
                  padding: const EdgeInsets.only(top: 100),
                  child: Column(
                    children: [
                      TextButton(
                        key: const ValueKey('open-product'),
                        onPressed: () =>
                            context.push('/shop/products/1688/123'),
                        child: const Text('Open product'),
                      ),
                      Expanded(
                        child: ListView.builder(
                          controller: scroll,
                          itemCount: 80,
                          itemExtent: 60,
                          itemBuilder: (_, index) =>
                              Text('Catalog item $index'),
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
        authProvider.overrideWithBuild(
          (_, _) => const AuthState(isLoggedIn: true, isLoading: false),
        ),
        if (compareMenu != null)
          postOverviewProvider.overrideWithValue(
            const AsyncData({'visible': true, 'enabled': true}),
          ),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        activeClientCodeProvider.overrideWithValue('2A-01'),
        notificationsControllerProvider.overrideWith(_Notifications.new),
        unreadNotificationsCountProvider.overrideWith(_Unread.new),
        shopAvailabilityProvider.overrideWithValue(
          const AsyncData(allShopMarkets),
        ),
        otcommerceIdentityProvider.overrideWithValue('test:45'),
        otcommerceCartScopeProvider.overrideWithValue((
          identity: 'test:45',
          codeId: 84,
        )),
        otcommerceFavoritesProvider.overrideWithBuild((_, _) async => []),
        otcommerceCartProvider.overrideWith((ref) async => []),
      ],
      child: RepaintBoundary(
        key: compareMenu,
        child: MaterialApp.router(
          routerConfig: router,
          theme: theme,
          debugShowCheckedModeBanner: false,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(AppScaffold).last),
  );
  return (router: router, container: container);
}

// Compare the strip outside the buttons, including the safe area. Using
// identical content behind both real navigators catches an extra translucent
// layer even if the icon labels and positions still look right.
Future<List<int>> _background(WidgetTester tester, GlobalKey key) async {
  await tester.pump();
  final boundary =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  return (await tester.runAsync(() async {
    final image = await boundary.toImage();
    try {
      final data = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      return [
        for (int y = image.height - 120; y < image.height; y++)
          for (final x in [8, 18, 220, 421, 431])
            if (y >= image.height - 44 || x < 20 || x > 420)
              data.getUint32((y * image.width + x) * 4),
      ];
    } finally {
      image.dispose();
    }
  }))!;
}

void main() {
  if (!kIsWeb) usePixsoFonts();

  for (final width in [390, 1440]) {
    testWidgets('Store exits to Cargo under the truck at $width', (
      tester,
    ) async {
      final key = GlobalKey();
      final mounted = await _mount(tester, _NoCatalogApi(), compareMenu: key);
      tester.view.physicalSize = Size(width.toDouble(), 844);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('store-nav-2')));
      await tester.pumpAndSettle();
      expect(mounted.router.canPop(), isTrue);
      expect(find.byKey(const ValueKey('post.mode.transition')), findsNothing);
      final home = width == 390
          ? find.byKey(const ValueKey('store-nav-5'))
          : find.text('Главная');
      await tester.tap(home);
      await tester.tap(home);
      await tester.pump();
      final scene = find.byKey(const ValueKey('post.mode.transition'));
      expect(scene, findsOneWidget);
      expect(find.bySemanticsLabel('КАРГО'), findsOneWidget);
      expect(mounted.router.state.uri.path, '/shop/favorites');
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump();
      expect(mounted.router.state.uri.path, '/');
      expect(scene, findsOneWidget);
      await savePixsoRender(tester, key, 'shop-to-cargo-$width');
      await tester.pumpAndSettle();
      expect(scene, findsNothing);
      expect(mounted.router.canPop(), isFalse);
      expect(tester.takeException(), isNull);
    });
  }

  for (final style in AppInterfaceStyle.values) {
    testWidgets('shop uses the Cargo home menu background in ${style.name}', (
      tester,
    ) async {
      tester.view.padding = const FakeViewPadding(bottom: 34);
      tester.view.viewPadding = tester.view.padding;
      final key = GlobalKey();
      final mounted = await _mount(
        tester,
        _NoCatalogApi(),
        theme: AppTheme.lightWithColors(
          BrandColors.fromHex(null, null, themePreset: 4),
          style: style,
        ),
        compareMenu: key,
      );
      tester.view.physicalSize = const Size(440, 342);
      await tester.pumpAndSettle();
      final shop = tester.getRect(
        find.byKey(const ValueKey('store-bottom-navigation')),
      );
      await savePixsoRender(
        tester,
        key,
        'shop-${style.name}',
        environmentKey: 'MENU_COMPARE_DIR',
      );
      final storePixels = kIsWeb ? null : await _background(tester, key);
      await tester.tap(find.byKey(const ValueKey('store-nav-5')));
      await tester.pumpAndSettle();
      final cargo = tester.getRect(
        find.byKey(const ValueKey('cargo-bottom-nav-surface')),
      );
      await savePixsoRender(
        tester,
        key,
        'home-${style.name}',
        environmentKey: 'MENU_COMPARE_DIR',
      );
      expect(shop, cargo);
      if (!kIsWeb) {
        final homePixels = await _background(tester, key);
        final different = [
          for (int i = 0; i < homePixels.length; i++)
            if (homePixels[i] != storePixels![i]) i,
        ];
        expect(
          different.length,
          0,
          reason: 'Background samples differ between Cargo and the store',
        );
      }
      expect(mounted.router.state.uri.path, '/');
      expect(tester.takeException(), isNull);
    });
  }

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
    'direct favorites Back stays in store, reduced motion exits immediately',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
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
      await tester.pump();
      expect(find.byKey(const ValueKey('post.mode.transition')), findsNothing);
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
