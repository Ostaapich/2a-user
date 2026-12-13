import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_refresh_indicator.dart';
import '../../helpers/pixso_render.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_orders_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_store_widgets.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_seller_screen.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_page.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_gallery.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_store_design.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:image_picker/image_picker.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_image_search_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/desktop_side_nav.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';

import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_background.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_pricing.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';

const _storeDelegates = GlobalMaterialLocalizations.delegates;

Map<String, dynamic> product(String title, {String provider = '1688'}) => {
  'id': '123',
  'provider': provider == 'all' ? '1688' : provider,
  'title': title,
  'priceCny': 25,
  'imageUrls': <String>[],
  'configuredItems': <dynamic>[],
  'quantity': 100,
  'minOrderQuantity': 1,
};
Map<String, dynamic> page(String title, String provider) => {
  'items': [product(title, provider: provider)],
  'hasMore': false,
  'partial': false,
};

class _Call {
  _Call(this.query);
  final Map<String, dynamic> query;
  final result = Completer<Map<String, dynamic>>();
}

class _Identity extends Notifier<String?> {
  @override
  String? build() => 'site:1';
  void select(String? value) => state = value;
}

final _identity = NotifierProvider<_Identity, String?>(_Identity.new);

class _Api implements ApiClient {
  final searches = <_Call>[];
  final mutations = <String>[];
  List<Map<String, dynamic>> saved = [];
  int favoriteReads = 0;
  List<Map<String, dynamic>> sellerItems = [];
  Future<Map<String, dynamic>> Function(String id)? saveFavorite;
  bool confirmDelete = false;
  DioException? deleteFailure;
  List<Map<String, dynamic>> cartRows = [];
  bool failSearch = false;
  bool failPhoto = false;
  FormData? photoForm;
  Map<String, dynamic>? photoQuery;
  Completer<Map<String, dynamic>>? photoPending;
  bool categoryBranch = false;
  final feedCalls = <_Call>[];
  final allFeedCalls = <_Call>[];
  final storefrontProviders = <String>[];
  List<Map<String, dynamic>>? postProducts;
  final demoOrder = <String, dynamic>{
    'id': 2418,
    'number': 'ИМ-2418',
    'status': 'order_review',
    'serviceDirection': 'post',
    'clientCode': {'code': '2A-DEMO'},
    'createdAt': '2026-12-11T10:00:00Z',
    'totalRub': '4284.00',
    'totalCny': '319.00',
    'commissionRub': '0.00',
    'items': [
      {
        'provider': 'poizon',
        'title': 'Кроссовки ASICS',
        'quantity': 1,
        'totalRub': '4284.00',
        'options': [
          {'name': 'Размер', 'value': 'EU 42'},
        ],
      },
    ],
  };
  bool paginateAllFeed = false;
  bool paginateFeed = false;
  Map<String, dynamic>? productData;
  Map<String, dynamic>? lastAdded;

  Completer<Map<String, dynamic>>? favoritesPending;
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    Object data;
    if (path.endsWith('/orders') && postProducts != null) {
      expect(queryParameters?['serviceDirection'], 'post');
      data = {
        'items': [demoOrder],
        'hasMore': false,
      };
    } else if (path.endsWith('/orders')) {
      data = {'items': <dynamic>[], 'hasMore': false};
    } else if (path.endsWith('/orders/2418') && postProducts != null) {
      data = {'order': demoOrder};
    } else if (path.endsWith('/product-content')) {
      data = {
        'available': true,
        'partial': false,
        'items': <dynamic>[],
        'hasMore': false,
        'total': 0,
        'text': '',
        'imageUrls': <String>[],
        'categoryPath': <dynamic>[],
      };
    } else if (path.endsWith('/search') &&
        queryParameters?['provider'] == 'all' &&
        queryParameters?['q'] == '' &&
        queryParameters?['sort'] == 'default' &&
        queryParameters?['categoryId'] == null &&
        queryParameters?['photoToken'] == null &&
        queryParameters?['minPriceRub'] == null &&
        queryParameters?['maxPriceRub'] == null) {
      final call = _Call(queryParameters!);
      allFeedCalls.add(call);
      if (!paginateAllFeed) {
        call.result.complete({
          ...page('Popular fixture', '1688'),
          if (postProducts != null) 'items': postProducts,
        });
      }
      data = await call.result.future;
    } else if (path.endsWith('/feed')) {
      if (paginateFeed) {
        final call = _Call(queryParameters!);
        feedCalls.add(call);
        data = await call.result.future;
      } else {
        data = {'items': <dynamic>[], 'hasMore': false, 'partial': false};
      }
    } else if (path.endsWith('/discovery')) {
      data = {
        'items': queryParameters?['kind'] == 'seller'
            ? sellerItems
            : <dynamic>[],
        'hasMore': false,
        'partial': false,
      };
    } else if (path.endsWith('/categories')) {
      final provider = queryParameters!['provider'];
      data = {
        'categories': [
          {
            'id': '10',
            'name': 'Обувь',
            'provider': provider,
            'children': categoryBranch
                ? [
                    {
                      'id': '11',
                      'name': 'Кроссовки',
                      'provider': provider,
                      'children': <dynamic>[],
                    },
                  ]
                : <dynamic>[],
          },
        ],
        'version': 'a' * 64,
        'partial': false,
      };
    } else if (path.endsWith('/storefront')) {
      final provider = queryParameters!['provider'];
      storefrontProviders.add(provider as String);
      data = {
        'categories': [
          {
            'id': '10',
            'name': 'Обувь',
            'provider': provider,
            'children': categoryBranch
                ? [
                    {
                      'id': '11',
                      'name': 'Кроссовки',
                      'provider': provider,
                      'children': <dynamic>[],
                    },
                  ]
                : <dynamic>[],
          },
        ],
        'sections': [
          {
            'id': 'popular',
            'title': 'Популярное',
            'kind': 'popular',
            'items': [product('Popular fixture', provider: provider)],
          },
        ],
        'partial': false,
      };
    } else if (path.endsWith('/favorites')) {
      favoriteReads++;
      data = favoritesPending == null
          ? {'items': saved}
          : await favoritesPending!.future;
    } else if (path.endsWith('/cart')) {
      data = {'items': cartRows};
    } else if (queryParameters?['operation'] == 'product') {
      data = {
        'item':
            productData ??
            product('Product fixture', provider: queryParameters!['provider']),
        'partial': false,
      };
    } else {
      final call = _Call(queryParameters!);
      searches.add(call);
      if (failSearch) {
        failSearch = false;
        throw Exception('unavailable');
      }
      data = await call.result.future;
    }
    return Response<T>(
      data: data as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    mutations.add('PUT $path');
    if (saveFavorite case final save?) {
      final result = await save(data['itemId'] as String);
      return Response<T>(
        requestOptions: RequestOptions(path: path),
        statusCode: 200,
        data: result as T,
      );
    }
    saved = [product('Popular fixture')];
    return Response<T>(
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    mutations.add('DELETE $path');
    saved = [];
    if (deleteFailure case final failure?) throw failure;
    return Response<T>(
      data: confirmDelete ? {'deleted': true} as T : null,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    mutations.add('POST $path');
    Object result = {};
    if (path.endsWith('/photo') ||
        path.endsWith('/search') && data is FormData) {
      photoForm = data as FormData;
      photoQuery = queryParameters;
      if (failPhoto) {
        failPhoto = false;
        throw Exception('upload failed');
      }
      result = photoPending == null
          ? {
              ...page('Photo result', queryParameters!['provider']),
              'photoToken': 'signed-token',
            }
          : await photoPending!.future;
    } else if (path.endsWith('/cart')) {
      lastAdded = Map<String, dynamic>.from(data as Map);
      cartRows = [
        {
          'id': 'line-1',
          'product': product('Product fixture'),
          'configurationId': null,
          'quantity': data['quantity'],
          'selected': true,
          'revision': 1,
        },
      ];
    } else if (path.endsWith('/quote') && postProducts != null) {
      result = {
        'groups': [
          {
            'provider': 'poizon',
            'items': [
              for (final line in cartRows)
                {
                  ...line,
                  'pricing': {'totalRub': '4284.00'},
                },
            ],
          },
        ],
        'totalRub': '4284.00',
        'subtotalRub': '4284.00',
        'commissionRub': '0.00',
        'canSubmit': true,
        'quoteToken': 'test-token',
        'issues': <dynamic>[],
      };
    } else if (path.endsWith('/quote')) {
      result = {
        'groups': [
          {'provider': '1688', 'items': cartRows, 'subtotalCny': '25.00'},
        ],
        'totalCny': '25.00',
        'canSubmit': false,
        'issues': <dynamic>[],
        'reason': 'supplier_checkout_not_configured',
      };
    }
    return Response<T>(
      data: result as T,
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  Future<Response<T>> patch<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    mutations.add('PATCH $path');
    cartRows = cartRows
        .map(
          (line) => {
            ...line,
            if (data['quantity'] != null) 'quantity': data['quantity'],
            if (data['selected'] != null) 'selected': data['selected'],
            'revision': line['revision'] + 1,
          },
        )
        .toList();
    return Response<T>(
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _PreviewCodes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['2A-DEMO'], activeCode: '2A-DEMO');
}

class _PreviewNotifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
}

class _PreviewUnread extends UnreadNotificationsCountNotifier {
  @override
  int build() => 0;
}

Future<ProviderContainer> _mount(
  WidgetTester tester,
  _Api api, {
  double width = 320,
  double height = 1050,
  GlobalKey? boundary,
  OtcommercePickImage? picker,
  OtcommerceEditImage? editor,
  bool realPhotoEditor = false,
  bool fullShell = false,
  bool postDelivery = false,
  PostRecord postOverview = const {'enabled': true},
  Locale? locale,
  Brightness brightness = Brightness.light,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final router = GoRouter(
    initialLocation: '/shop',
    routes: [
      GoRoute(
        path: '/shop',
        builder: (context, _) => postDelivery
            ? const PostStorePage(
                child: OtcommerceAccessGate(
                  child: OtcommerceShopScreen(postDelivery: true),
                ),
              )
            : fullShell
            ? AppScaffold(
                title: tr(context, ru: 'Магазин', zh: '商城'),
                child: const OtcommerceShopScreen(),
              )
            : const Scaffold(
                body: Stack(
                  children: [
                    Positioned.fill(child: AppBackground()),
                    OtcommerceShopScreen(),
                  ],
                ),
              ),
        routes: [
          GoRoute(
            path: 'favorites',
            builder: (context, _) => AppScaffold(
              title: tr(context, ru: 'Избранное', zh: '收藏'),
              child: const OtcommerceShopScreen(
                section: OtcommerceStoreTab.favorites,
              ),
            ),
          ),
          GoRoute(
            path: 'basket',
            builder: (context, _) => AppScaffold(
              title: tr(context, ru: 'Корзина магазина', zh: '购物车'),
              child: const OtcommerceShopScreen(
                section: OtcommerceStoreTab.cart,
              ),
            ),
          ),
          GoRoute(
            path: 'orders',
            builder: (context, state) => fullShell
                ? AppScaffold(
                    title: tr(context, ru: 'Заказы магазина', zh: '商城订单'),
                    child: const OtcommerceOrdersScreen(),
                  )
                : api.postProducts == null
                ? Scaffold(
                    body: Text(
                      'orders-${state.uri.queryParameters['delivery']}',
                    ),
                  )
                : PostStorePage(
                    orders: true,
                    child: OtcommerceOrdersScreen(
                      postDelivery:
                          state.uri.queryParameters['delivery'] == 'post',
                    ),
                  ),
          ),
          GoRoute(
            path: 'orders/:id',
            builder: (_, state) => PostStorePage(
              orders: true,
              child: OtcommerceOrdersScreen(
                postDelivery: state.uri.queryParameters['delivery'] == 'post',
                orderId: int.parse(state.pathParameters['id']!),
              ),
            ),
          ),
          GoRoute(
            path: 'products/:provider/:itemId',
            name: 'otcommerce-product',
            builder: (_, state) {
              final page = OtcommerceProductPage(
                provider: OtcommerceMarketplace.parse(
                  state.pathParameters['provider'],
                ),
                itemId: state.pathParameters['itemId']!,
                preview: state.extra as OtcommerceProduct?,
                postDelivery: state.uri.queryParameters['delivery'] == 'post',
              );
              return postDelivery
                  ? PostStorePage(product: true, child: page)
                  : Scaffold(body: page);
            },
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        if (postDelivery)
          postOverviewProvider.overrideWithValue(AsyncData(postOverview)),
        if (postDelivery)
          shopAvailabilityProvider.overrideWithValue(
            const AsyncData(
              MarketplaceAvailability(
                available: true,
                reason: null,
                platforms: [],
                otcommerceAvailable: true,
                otcommerceProviders: {'1688', 'taobao', 'poizon'},
              ),
            ),
          ),
        if (postDelivery)
          notificationsControllerProvider.overrideWith(
            _PreviewNotifications.new,
          ),
        if (fullShell) ...[
          clientCodesControllerProvider.overrideWith(_PreviewCodes.new),
          notificationsControllerProvider.overrideWith(
            _PreviewNotifications.new,
          ),
          unreadNotificationsCountProvider.overrideWith(_PreviewUnread.new),
          activeClientCodeProvider.overrideWithValue('2A-DEMO'),
        ],
        otcommercePricingProvider.overrideWith(
          (ref) async => OtcommercePricingMetadata(
            policy: const OtcommerceCommissionPolicy(mode: 'none'),
            rateMicro: BigInt.from(
              api.postProducts == null ? 1000000 : 13429467,
            ),
            rateDate: DateTime(2026, 11, 20),
          ),
        ),
        currentCnyRateProvider.overrideWith(
          (ref) async =>
              CurrentCnyRate(date: DateTime(2026, 11, 20), rubPerCny: 1),
        ),
        if (picker != null)
          otcommerceImagePickerProvider.overrideWithValue(picker),
        if (!realPhotoEditor)
          otcommercePhotoEditorProvider.overrideWithValue(
            editor ?? (_, image) async => image,
          ),
        otcommerceIdentityProvider.overrideWith((ref) => ref.watch(_identity)),
        otcommerceCartScopeProvider.overrideWith((ref) {
          final id = ref.watch(otcommerceIdentityProvider);
          return id == null ? null : (identity: id, codeId: 7);
        }),
      ],
      child: RepaintBoundary(
        key: boundary,
        child: MaterialApp.router(
          routerConfig: router,
          locale: locale ?? (postDelivery ? const Locale('ru') : null),
          supportedLocales: const [Locale('en'), Locale('ru'), Locale('zh')],
          localizationsDelegates: _storeDelegates,
          debugShowCheckedModeBanner: false,
          theme:
              theme ??
              ThemeData(
                fontFamily: 'Gilroy',
                colorScheme:
                    ColorScheme.fromSeed(
                      seedColor: const Color(0xFFFA7139),
                      brightness: brightness,
                    ).copyWith(
                      primary: const Color(0xFFFA7139),
                      secondary: const Color(0xFFFF9956),
                      onPrimary: Colors.white,
                    ),
              ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return ProviderScope.containerOf(
    tester.element(find.byType(OtcommerceShopScreen)),
  );
}

Future<void> _capture(WidgetTester tester, GlobalKey key, String name) async {
  const directory = String.fromEnvironment('OTCOMMERCE_PREVIEW_DIR');
  if (directory.isEmpty) return;
  await tester.runAsync(() async {
    final font = FontLoader('Gilroy')
      ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Bold.ttf'));
    await font.load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  await tester.pump();
  final render =
      key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await render.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(directory).create(recursive: true);
    await File(
      '$directory/$name.png',
    ).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> finish(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 10));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    setUpAll(() async {
      await loadPixsoFonts();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
  }
  for (final zh in [false, true]) {
    testWidgets(
      'Post setup allows catalog, product and cart but no Post order (zh: $zh)',
      (tester) async {
        final item = product('ASICS', provider: 'poizon');
        final api = _Api()
          ..postProducts = [item]
          ..productData = item
          ..cartRows = [
            {
              'id': 'one',
              'product': item,
              'quantity': 1,
              'selected': true,
              'revision': 1,
            },
          ];
        await _mount(
          tester,
          api,
          postDelivery: true,
          postOverview: const {
            'companyEnabled': false,
            'enabled': false,
            'setupRequired': true,
          },
          locale: Locale(zh ? 'zh' : 'ru'),
          width: zh ? 1120 : 390,
          height: 900,
        );
        await tester.pumpAndSettle();
        final unavailable = find.textContaining(
          zh ? 'Post 配送暂不可用' : 'Доставка Post пока недоступна',
        );
        expect(api.allFeedCalls, hasLength(1));
        expect(unavailable, findsOneWidget);
        await tester.tap(find.text('ASICS'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<OtcommerceProductPage>(find.byType(OtcommerceProductPage))
              .postDelivery,
          isTrue,
        );
        expect(unavailable, findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text(zh ? '购物车' : 'Корзина'));
        await tester.pumpAndSettle();
        expect(unavailable, findsOneWidget);
        await tester.tap(find.text(zh ? '提交订单' : 'Оформить заказ'));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('otcommerce-submit-order')),
          findsNothing,
        );
        expect(find.text(zh ? '选择货运' : 'Выбрать Карго'), findsOneWidget);
        expect(api.mutations, ['POST /shop/otcommerce/quote']);
        expect(tester.takeException(), isNull);
        await finish(tester);
      },
    );
  }

  for (final style in AppInterfaceStyle.values) {
    for (final width in [390, 834, 1440]) {
      final desktop = width == 1440;
      final mobile = width == 390;
      testWidgets('Post ${style.name} catalog at $width', (tester) async {
        if (mobile) {
          tester.view.padding = const FakeViewPadding(top: 26, bottom: 15);
          addTearDown(tester.view.resetPadding);
        }
        final api = _Api()
          ..postProducts = [
            {
              ...product('Кроссовки ASICS', provider: 'poizon'),
              'priceCny': 319,
            },
            {
              ...product('Средство для стирки', provider: 'taobao'),
              'priceCny': 158,
            },
            {...product('Влажные салфетки'), 'priceCny': 5.37},
            {...product('Портативный терминал'), 'id': '124', 'priceCny': 112},
          ]
          ..cartRows = [
            {
              'id': 'line-1',
              'product': product('Кроссовки ASICS', provider: 'poizon'),
              'quantity': 1,
              'selected': true,
              'revision': 1,
            },
          ];
        final sizes = [
          for (final n in [41, 42, 43])
            {
              'propertyId': 'size',
              'valueId': '$n',
              'name': 'Размер',
              'value': 'EU $n',
            },
        ];
        api.productData = {
          ...api.postProducts!.first,
          'reviewCount': 0,
          'configuredItems': [
            for (final size in sizes)
              {
                'id': size['valueId'],
                'options': [size],
                'quantity': 10,
                'priceCny': 319,
              },
          ],
          'attributes': sizes,
          'availableFields': {'configuredItems': true},
        };
        api.cartRows.first.addAll({
          'product': api.productData,
          'configurationId': '42',
        });
        final boundary = GlobalKey();
        await _mount(
          tester,
          api,
          postDelivery: true,
          width: width.toDouble(),
          height: mobile
              ? 844
              : desktop
              ? 900
              : 1112,
          boundary: boundary,
          theme: AppTheme.lightWithColors(
            BrandColors.defaultColors,
            style: style,
          ),
        );
        await tester.pumpAndSettle();
        final cards = find.byType(OtcommerceProductCard);
        expect(cards, findsNWidgets(4));
        expect(
          tester.getRect(cards.first),
          mobile
              ? const Rect.fromLTWH(16, 333, 174, 197)
              : desktop
              ? const Rect.fromLTWH(252, 310, 277, 307)
              : const Rect.fromLTWH(92, 302, 351, 324),
        );
        expect(
          tester.getTopLeft(cards.last),
          mobile
              ? const Offset(200, 540)
              : desktop
              ? const Offset(1131, 310)
              : const Offset(459, 642),
        );
        expect(
          tester.getSize(find.byType(TextField)),
          Size(
            mobile
                ? 246
                : desktop
                ? 868
                : 430,
            44,
          ),
        );
        Future<void> capture(
          int desktopStrict,
          int tabletStrict,
          int desktopBubble,
          int tabletBubble,
          int mobileStrict,
          int mobileBubble,
        ) async {
          if (kIsWeb) return;
          final id = style == AppInterfaceStyle.strict
              ? (mobile
                    ? mobileStrict
                    : desktop
                    ? desktopStrict
                    : tabletStrict)
              : (mobile
                    ? mobileBubble
                    : desktop
                    ? desktopBubble
                    : tabletBubble);
          await savePixsoRender(
            tester,
            boundary,
            '$id',
            environmentKey: 'POST_WIDE_RENDER_DIR',
          );
        }

        Future<void> tap(String label) async {
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        Future<void> backToStore() async {
          if (mobile) {
            await tester.tap(find.byTooltip('Назад'));
            await tester.pumpAndSettle();
          } else {
            await tap('К каталогу');
          }
        }

        await capture(205884, 209483, 213120, 216719, 209661, 225740);
        await tap('Кроссовки ASICS');
        await tap('EU 42');
        expect(find.text('¥319,00'), findsOneWidget);
        expect(
          tester.getTopLeft(find.byType(OtcommerceProductGallery)),
          mobile
              ? const Offset(16, 173)
              : desktop
              ? const Offset(264, 275)
              : const Offset(104, 267),
        );
        if (mobile) {
          expect(
            tester.getRect(find.byKey(const ValueKey('post.store.size.42'))),
            const Rect.fromLTWH(137, 504, 116, 42),
          );
          expect(
            tester.getRect(
              find.byKey(const ValueKey('otcommerce-add-to-cart')),
            ),
            const Rect.fromLTWH(16, 702, 358, 48),
          );
        }
        await capture(206001, 209600, 213237, 216836, 209788, 225873);
        await backToStore();
        await tap('Корзина');
        expect(find.text('Оформить заказ'), findsOneWidget);
        if (mobile) {
          expect(
            tester.getRect(find.byType(PostStoreDelivery)),
            const Rect.fromLTWH(16, 293, 358, 86),
          );
        } else {
          expect(
            tester.getTopLeft(find.text('Итог по заказу')).dx,
            greaterThan(tester.getTopRight(find.text('Кроссовки ASICS')).dx),
          );
        }
        await capture(206104, 209703, 213340, 216939, 209889, 225980);
        await tap('Оформить заказ');
        expect(find.text('Подтвердить заказ'), findsOneWidget);
        if (mobile) {
          expect(
            tester.getRect(find.byType(PostStoreDelivery).last),
            const Rect.fromLTWH(16, 507, 358, 86),
          );
        } else {
          expect(
            tester.getSize(
              find.byKey(const ValueKey('otcommerce-submit-order')),
            ),
            const Size(239, 44),
          );
        }
        await capture(206209, 209808, 213445, 217044, 209997, 226094);
        await tap('Вернуться в корзину');
        expect(api.mutations, ['POST /shop/otcommerce/quote']);
        await backToStore();
        await tap('Заказы');
        expect(
          find.text('Заказ ИМ-2418'),
          desktop ? findsOneWidget : findsNothing,
        );
        await capture(206334, 209933, 213570, 217169, 210159, 226263);
        await tap('ИМ-2418');
        expect(find.text('Заказ ИМ-2418'), findsOneWidget);
        expect(
          find.text(mobile ? 'Все заказы' : 'Детали заказа'),
          findsOneWidget,
        );
        if (mobile) {
          expect(
            tester.getRect(find.byType(PostStoreDelivery)),
            const Rect.fromLTWH(16, 285, 358, 86),
          );
        }
        await capture(206455, 210035, 213691, 217271, 210371, 226483);
        if (mobile) {
          await tester.tap(find.byTooltip('Назад'));
          await tester.pumpAndSettle();
        } else {
          await tap('К списку заказов');
        }
        expect(find.text('Мои заказы'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await finish(tester);
      });
    }
    testWidgets(
      'Post ${style.name} keeps marketplace, cart and orders inside Post',
      (tester) async {
        final api = _Api()
          ..cartRows = [
            {
              'id': 'line-1',
              'product': product('Кроссовки', provider: 'poizon'),
              'quantity': 1,
              'selected': true,
              'revision': 1,
            },
          ];
        final boundary = GlobalKey();
        final container = await _mount(
          tester,
          api,
          postDelivery: true,
          width: 390,
          height: 844,
          boundary: boundary,
          theme: AppTheme.lightWithColors(
            BrandColors.defaultColors,
            style: style,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Доставка заказов через 2A Post'), findsOneWidget);
        expect(find.text('¥25,00'), findsOneWidget);
        if (!kIsWeb) {
          await savePixsoRender(tester, boundary, 'store-${style.name}');
        }
        await tester.tap(find.text('Заказы'));
        await tester.pumpAndSettle();
        expect(find.text('orders-post'), findsOneWidget);
        GoRouter.of(tester.element(find.text('orders-post'))).pop();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Корзина'));
        await tester.pumpAndSettle();
        expect(
          container.read(otcommerceStoreTabProvider),
          OtcommerceStoreTab.home,
        );
        expect(find.text('Доставка через 2A Post'), findsOneWidget);
        expect(find.text('Кроссовки'), findsOneWidget);
        expect(find.text('Оформить заказ'), findsOneWidget);
        expect(find.text('25,00 ₽'), findsNWidgets(2));
        if (!kIsWeb) {
          await savePixsoRender(tester, boundary, 'cart-${style.name}');
        }
        tester.view.physicalSize = const Size(320, 680);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Назад'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
        await tester.pumpAndSettle();
        expect(api.storefrontProviders.last, 'taobao');
        await tester.enterText(find.byType(TextField), 'носки');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        expect(api.searches.single.query['q'], 'носки');
        expect(api.searches.single.query['provider'], 'taobao');
        api.searches.single.result.complete(page('Носки', 'taobao'));
        await tester.pumpAndSettle();
        expect(find.text('Носки'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await finish(tester);
      },
    );
  }

  testWidgets(
    'home shows goods without category entry points or submitting search',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      expect(find.text('Категории'), findsNothing);
      expect(find.text('Обувь'), findsNothing);
      expect(find.text('Популярное'), findsNothing);
      expect(api.allFeedCalls.single.query['provider'], 'all');
      expect(api.allFeedCalls.single.query['q'], '');
      expect(api.storefrontProviders, isEmpty);
      expect(find.text('Popular fixture'), findsOneWidget);
      expect(api.searches, isEmpty);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );
  testWidgets('category selection sends server category ID', (tester) async {
    final api = _Api();
    final boundary = GlobalKey();
    final container = await _mount(tester, api, boundary: boundary);
    container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Обувь'));
    await tester.pump();
    expect(api.searches.single.query['categoryId'], '10');
    api.searches.single.result.complete(page('Category result', '1688'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Category result'), findsOneWidget);
    await _capture(tester, boundary, 'store-category-320');
    await finish(tester);
  });
  testWidgets(
    'modal category branches support all products and preserve results on cancel',
    (tester) async {
      final api = _Api()..categoryBranch = true;
      final boundary = GlobalKey();
      final container = await _mount(tester, api, boundary: boundary);
      container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Обувь'));
      await tester.pumpAndSettle();
      expect(api.searches, isEmpty);
      expect(find.text('Кроссовки'), findsOneWidget);
      await _capture(tester, boundary, 'store-catalog-modal-320');
      await tester.tap(find.byKey(const ValueKey('category-view-all')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.searches.single.query['categoryId'], '10');
      api.searches.single.result.complete(page('Branch goods', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Branch goods'), findsOneWidget);
      expect(find.text('› Обувь'), findsNothing);
      container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Обувь').last);
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.byType(OtcommerceCategorySheet))).pop();
      await tester.pumpAndSettle();
      expect(find.text('Branch goods'), findsOneWidget);
      expect(api.searches, hasLength(1));
      await finish(tester);
    },
  );
  testWidgets('modal category search returns the exact nested leaf ID', (
    tester,
  ) async {
    final api = _Api()..categoryBranch = true;
    final container = await _mount(tester, api);
    container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Найти категорию'),
      'Кроссовки',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('category-alibaba1688-11')));
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.searches.single.query['categoryId'], '11');
    api.searches.single.result.complete(page('Leaf result', '1688'));
    await tester.pumpAndSettle();
    expect(find.text('Leaf result'), findsOneWidget);
    expect(find.text('Кроссовки'), findsOneWidget);
    await finish(tester);
  });
  testWidgets(
    'text defaults all and filters clear category when scope changes',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.enterText(find.byType(TextField), 'shoes');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.single.query['provider'], 'all');
      expect(api.searches.single.query['cursor'], isNull);
      api.searches.single.result.complete(page('All shoes', 'all'));
      await tester.pumpAndSettle();
      expect(find.text('Поиск: все площадки'), findsNothing);
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-provider-taobao')));
      await tester.pump();
      await tester.tap(find.text('Показать'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.searches.last.query['provider'], 'taobao');
      expect(api.searches.last.query['categoryId'], isNull);
      expect(api.searches.last.query['cursor'], isNull);
      api.searches.last.result.complete(page('Taobao shoes', 'taobao'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сбросить'));
      await tester.pump();
      await tester.tap(find.text('Показать'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('All shoes'), findsOneWidget);
      expect(find.text('Поиск: все площадки'), findsNothing);
      await finish(tester);
    },
  );

  testWidgets(
    'catalog modal switches provider and filters release selected category',
    (tester) async {
      final api = _Api();
      final container = await _mount(tester, api);
      container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-provider-poizon')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-poizon-10')));
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.searches.single.query['provider'], 'poizon');
      expect(api.searches.single.query['categoryId'], '10');
      api.searches.single.result.complete(page('Poizon category', 'poizon'));
      await tester.pumpAndSettle();
      expect(find.text('Поиск: Poizon'), findsNothing);
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-provider-taobao')));
      await tester.pump();
      await tester.tap(find.text('Показать'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.searches.last.query['provider'], 'taobao');
      expect(api.searches.last.query['categoryId'], isNull);
      expect(api.searches.last.query['cursor'], isNull);
      api.searches.last.result.complete(page('Other marketplace', 'taobao'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('filter-provider-all')));
      await tester.pump();
      await tester.tap(find.text('Показать'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Поиск: все площадки'), findsNothing);
      expect(api.allFeedCalls.last.query['categoryId'], isNull);
      await tester.pumpAndSettle();
      container
          .read(otcommerceStoreTabProvider.notifier)
          .select(OtcommerceStoreTab.home);
      await tester.pumpAndSettle();
      final selected = find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.selected == true,
      );
      expect(
        find.descendant(of: selected, matching: find.text('Все')),
        findsOneWidget,
      );
      await finish(tester);
    },
  );

  Future<ProviderContainer> favoritesFor(_Api api) async {
    final container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        otcommerceIdentityProvider.overrideWith((ref) => ref.watch(_identity)),
      ],
    );
    addTearDown(container.dispose);
    await container.read(otcommerceFavoritesProvider.future);
    return container;
  }

  test(
    'confirmed hearts keep unrelated snapshots and use the returned product',
    () async {
      final api = _Api()
        ..saved = [product('Other market', provider: 'taobao')]
        ..confirmDelete = true
        ..saveFavorite = (_) async => {
          'item': {...product('Fresh'), 'priceCny': 42},
        };
      final container = await favoritesFor(api);
      final notifier = container.read(otcommerceFavoritesProvider.notifier);
      List<OtcommerceProduct> items() =>
          container.read(otcommerceFavoritesProvider).requireValue;
      final untouched = items().single;
      final preview = OtcommerceProduct.fromJson(product('Preview'));
      await notifier.setFavorite(preview, true);
      expect(items().first.title, 'Fresh');
      expect(items().first.priceCny, 42);
      expect(items().last, same(untouched));
      await notifier.setFavorite(preview, false);
      expect(items().single, same(untouched));
      expect(api.favoriteReads, 1);
      expect(api.mutations, [
        'PUT /shop/otcommerce/favorites',
        'DELETE /shop/otcommerce/favorites',
      ]);
    },
  );

  test(
    'parallel favorites merge server replies and guard the same product',
    () async {
      final reply = Completer<Map<String, dynamic>>();
      final other = {...product('Other'), 'id': '456'};
      final api = _Api()
        ..saveFavorite = (id) async =>
            id == '123' ? reply.future : {'item': other};
      final container = await favoritesFor(api);
      final notifier = container.read(otcommerceFavoritesProvider.notifier);
      final first = OtcommerceProduct.fromJson(product('First'));
      final pending = notifier.setFavorite(first, true);
      await notifier.setFavorite(first, true);
      await notifier.setFavorite(OtcommerceProduct.fromJson(other), true);
      reply.complete({'item': product('Latest')});
      await pending;
      expect(
        container
            .read(otcommerceFavoritesProvider)
            .requireValue
            .map((p) => p.id),
        ['123', '456'],
      );
      expect(api.favoriteReads, 1);
      expect(api.mutations, hasLength(2));
    },
  );

  test('a late favorite cannot leak to another account', () async {
    final reply = Completer<Map<String, dynamic>>();
    final api = _Api()..saveFavorite = (id) => reply.future;
    final container = await favoritesFor(api);
    final pending = container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(OtcommerceProduct.fromJson(product('Previous')), true);
    api.saved = [
      {...product('Current'), 'id': '456'},
    ];
    container.read(_identity.notifier).select('site:2');
    await container.read(otcommerceFavoritesProvider.future);
    reply.complete({'item': product('Previous')});
    await pending;
    expect(
      container.read(otcommerceFavoritesProvider).requireValue.single.title,
      'Current',
    );
    expect(api.favoriteReads, 2);
  });

  test('a refresh overlapping a write reconciles from the server', () async {
    final reply = Completer<Map<String, dynamic>>();
    final api = _Api()..saveFavorite = (id) => reply.future;
    final container = await favoritesFor(api);
    final pending = container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(OtcommerceProduct.fromJson(product('Previous')), true);
    await container.refresh(otcommerceFavoritesProvider.future);
    api.saved = [product('Current')];
    reply.complete({'item': product('Previous')});
    await pending;
    expect(
      (await container.read(otcommerceFavoritesProvider.future)).single.title,
      'Current',
    );
    expect(api.mutations, hasLength(1));
    expect(api.favoriteReads, 3);
  });

  DioException favoriteFailure(int status) {
    final request = RequestOptions(path: '/shop/otcommerce/favorites');
    return DioException.badResponse(
      statusCode: status,
      requestOptions: request,
      response: Response(requestOptions: request, statusCode: status),
    );
  }

  for (final status in [502, 503, 504]) {
    test(
      'HTTP $status reconciles a saved favorite without a second PUT',
      () async {
        final api = _Api();
        api.saveFavorite = (_) async {
          api.saved = [product('Saved')];
          throw favoriteFailure(status);
        };
        final container = await favoritesFor(api);
        await container
            .read(otcommerceFavoritesProvider.notifier)
            .setFavorite(OtcommerceProduct.fromJson(product('Preview')), true);
        expect(
          container.read(otcommerceFavoritesProvider).requireValue.single.title,
          'Saved',
        );
        expect(api.favoriteReads, 2);
        expect(api.mutations, ['PUT /shop/otcommerce/favorites']);
      },
    );
  }

  test('lost DELETE confirmation reconciles without another DELETE', () async {
    final api = _Api()
      ..saved = [product('Saved')]
      ..deleteFailure = favoriteFailure(503);
    final container = await favoritesFor(api);
    await container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(OtcommerceProduct.fromJson(product('Preview')), false);
    expect(container.read(otcommerceFavoritesProvider).requireValue, isEmpty);
    expect(api.favoriteReads, 2);
    expect(api.mutations, ['DELETE /shop/otcommerce/favorites']);
  });

  for (final status in [403, 503]) {
    test(
      'failed PUT $status preserves the failure and never retries',
      () async {
        final failure = favoriteFailure(status);
        final api = _Api()..saveFavorite = (_) async => throw failure;
        final container = await favoritesFor(api);
        await expectLater(
          container
              .read(otcommerceFavoritesProvider.notifier)
              .setFavorite(
                OtcommerceProduct.fromJson(product('Preview')),
                true,
              ),
          throwsA(same(failure)),
        );
        expect(
          await container.read(otcommerceFavoritesProvider.future),
          isEmpty,
        );
        expect(api.favoriteReads, status == 503 ? 2 : 1);
        expect(api.mutations, hasLength(1));
      },
    );
  }

  test('a second tap during reconciliation cannot repeat the PUT', () async {
    final api = _Api()..saveFavorite = (_) async => throw favoriteFailure(503);
    final container = await favoritesFor(api);
    api.favoritesPending = Completer<Map<String, dynamic>>();
    final notifier = container.read(otcommerceFavoritesProvider.notifier);
    final item = OtcommerceProduct.fromJson(product('Preview'));
    final pending = notifier.setFavorite(item, true);
    await container.pump();
    expect(api.favoriteReads, 2);
    await notifier.setFavorite(item, true);
    api.favoritesPending!.complete({
      'items': [product('Saved')],
    });
    await pending;
    expect(api.mutations, hasLength(1));
    expect(api.favoriteReads, 2);
  });

  test('a late 503 cannot refresh another account', () async {
    final reply = Completer<Map<String, dynamic>>();
    final api = _Api()..saveFavorite = (_) => reply.future;
    final container = await favoritesFor(api);
    final pending = container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(OtcommerceProduct.fromJson(product('Previous')), true);
    api.saved = [
      {...product('Current'), 'id': '456'},
    ];
    container.read(_identity.notifier).select('site:2');
    await container.read(otcommerceFavoritesProvider.future);
    reply.completeError(favoriteFailure(503));
    await pending;
    expect(
      container.read(otcommerceFavoritesProvider).requireValue.single.id,
      '456',
    );
    expect(api.favoriteReads, 2);
    expect(api.mutations, hasLength(1));
  });

  test('a lost reply checks favorites without sending another write', () async {
    final api = _Api();
    api.saveFavorite = (_) async {
      api.saved = [product('Saved')];
      throw DioException(
        requestOptions: RequestOptions(path: '/shop/otcommerce/favorites'),
        type: DioExceptionType.connectionError,
      );
    };
    final container = await favoritesFor(api);
    await container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(OtcommerceProduct.fromJson(product('Preview')), true);
    expect(
      (await container.read(otcommerceFavoritesProvider.future)).single.title,
      'Saved',
    );
    expect(api.mutations, hasLength(1));
    expect(api.favoriteReads, 2);
  });

  test(
    'a tap during the first read does not re-save an existing favorite',
    () async {
      final api = _Api()..favoritesPending = Completer<Map<String, dynamic>>();
      final container = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          otcommerceIdentityProvider.overrideWithValue('site:1'),
        ],
      );
      addTearDown(container.dispose);
      final pending = container
          .read(otcommerceFavoritesProvider.notifier)
          .setFavorite(OtcommerceProduct.fromJson(product('Preview')), true);
      expect(api.mutations, isEmpty);
      api.favoritesPending!.complete({
        'items': [product('Already saved')],
      });
      await pending;
      expect(
        container.read(otcommerceFavoritesProvider).requireValue.single.title,
        'Already saved',
      );
      expect(api.favoriteReads, 1);
      expect(api.mutations, isEmpty);
    },
  );

  test('a mismatched favorite response falls back to the saved list', () async {
    final api = _Api();
    api.saveFavorite = (_) async {
      api.saved = [product('Confirmed')];
      return {'item': product('Wrong platform', provider: 'taobao')};
    };
    final container = await favoritesFor(api);
    await container
        .read(otcommerceFavoritesProvider.notifier)
        .setFavorite(OtcommerceProduct.fromJson(product('Preview')), true);
    final saved = await container.read(otcommerceFavoritesProvider.future);
    expect(saved.single.title, 'Confirmed');
    expect(api.favoriteReads, 2);
    expect(api.mutations, hasLength(1));
  });

  testWidgets(
    'Post seller keeps product links and the return to the store in Post',
    (tester) async {
      final api = _Api()..sellerItems = [product('Носки')];
      final router = GoRouter(
        initialLocation: '/seller?delivery=post',
        routes: [
          GoRoute(
            path: '/seller',
            builder: (_, state) => Scaffold(
              body: OtcommerceSellerScreen(
                provider: OtcommerceMarketplace.alibaba1688,
                itemId: '123',
                postDelivery: state.uri.queryParameters['delivery'] == 'post',
              ),
            ),
          ),
          GoRoute(
            name: 'otcommerce-product',
            path: '/products/:provider/:itemId',
            builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
          ),
          GoRoute(
            path: '/post',
            builder: (_, state) => Scaffold(body: Text(state.uri.toString())),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(api),
            otcommerceIdentityProvider.overrideWithValue('site:1'),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OtcommerceProductCard>(find.byType(OtcommerceProductCard))
            .postDelivery,
        isTrue,
      );
      await tester.tap(find.text('Носки'));
      await tester.pumpAndSettle();
      expect(find.text('/products/1688/123?delivery=post'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(StoreBackButton));
      await tester.pumpAndSettle();
      expect(find.text('/post?tab=shop'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('seller favorite only replaces the selected card in Chinese', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = _Api()
      ..sellerItems = [
        product('商品一'),
        {...product('商品二'), 'id': '456'},
      ]
      ..saveFavorite = (_) async => {'item': product('商品一')};
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          otcommerceIdentityProvider.overrideWithValue('site:1'),
        ],
        child: const MaterialApp(
          locale: Locale('zh'),
          supportedLocales: [Locale('zh')],
          localizationsDelegates: _storeDelegates,
          home: Scaffold(
            body: OtcommerceSellerScreen(
              provider: OtcommerceMarketplace.alibaba1688,
              itemId: '123',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cards = find.byType(OtcommerceProductCard);
    expect(cards, findsNWidgets(2));
    final second = tester.widget<OtcommerceProductCard>(cards.last);
    await tester.tap(find.byTooltip('收藏商品').first);
    await tester.pumpAndSettle();
    expect(find.byTooltip('取消收藏'), findsOneWidget);
    expect(tester.widget<OtcommerceProductCard>(cards.last), same(second));
    expect(api.favoriteReads, 1);
    expect(api.mutations, hasLength(1));
  });

  testWidgets('saving a product only updates the matching visible card', (
    tester,
  ) async {
    final api = _Api();
    await _mount(tester, api, width: 390, height: 844);
    await tester.enterText(find.byType(TextField), 'обувь');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    api.searches.single.result.complete({
      'items': [
        product('Первый'),
        {...product('Второй'), 'id': '456'},
      ],
      'hasMore': false,
      'partial': false,
    });
    await tester.pumpAndSettle();
    OtcommerceProductCard card(String title) =>
        tester.widget<OtcommerceProductCard>(
          find.widgetWithText(OtcommerceProductCard, title),
        );
    final second = card('Второй');
    final first = card('Первый');
    expect(first.favorite, isFalse);
    first.onFavorite();
    first.onFavorite();
    await tester.pumpAndSettle();
    expect(api.mutations, ['PUT /shop/otcommerce/favorites']);
    expect(card('Первый').favorite, isTrue);
    expect(card('Второй'), same(second));
    card('Первый').onFavorite();
    await tester.pumpAndSettle();
    expect(api.mutations.last, 'DELETE /shop/otcommerce/favorites');
    expect(card('Первый').favorite, isFalse);
    expect(
      api.favoriteReads,
      3,
    ); // Empty mutation replies require a fresh list.
    expect(card('Второй'), same(second));
    await finish(tester);
  });

  testWidgets('scroll loads next page once, appends and stops at the end', (
    tester,
  ) async {
    final api = _Api();
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), 'обувь');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    api.searches.single.result.complete({
      'items': List.generate(
        24,
        (i) => {...product('Товар $i'), 'id': '${100 + i}'},
      ),
      'hasMore': true,
      'nextCursor': 'search-next',
      'partial': false,
    });
    await tester.pumpAndSettle();
    expect(api.searches, hasLength(1));
    expect(
      find.text('Товар 23'),
      findsNothing,
    ); // grid and image creation are lazy
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -10000));
    await tester.pump();
    await tester.pump();
    expect(api.searches, hasLength(2));
    expect(api.searches.last.query['cursor'], 'search-next');
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pump();
    expect(api.searches, hasLength(2));
    final unchanged = find.widgetWithText(
      OtcommerceProductCard,
      'Товар 22',
      skipOffstage: false,
    );
    final retained = tester.widget<OtcommerceProductCard>(unchanged);
    api.searches.last.result.complete({
      'items': [
        {...product('Новое название'), 'id': '123', 'priceCny': 32},
        {...product('Товар 24'), 'id': '124'},
      ],
      'hasMore': false,
      'partial': false,
    });
    await tester.pumpAndSettle();
    expect(tester.widget<OtcommerceProductCard>(unchanged), same(retained));
    final updated = tester.widget<OtcommerceProductCard>(
      find.widgetWithText(
        OtcommerceProductCard,
        'Новое название',
        skipOffstage: false,
      ),
    );
    expect(updated.product.priceCny, 32);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
    await tester.pumpAndSettle();
    expect(find.text('Товар 24'), findsOneWidget);
    expect(find.text('Показать ещё'), findsNothing);
    expect(api.searches, hasLength(2));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 10000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Сортировка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сначала дешевле'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.searches, hasLength(3));
    expect(api.searches.last.query['cursor'], isNull);
    expect(api.searches.last.query['sort'], 'price');
    api.searches.last.result.complete(page('Sorted first page', 'all'));
    await tester.pumpAndSettle();
    await finish(tester);
  });

  testWidgets(
    'same filters and sort keep pages, changed price restarts search',
    (tester) async {
      final api = _Api();
      await _mount(tester, api, width: 390, height: 844);
      await tester.enterText(find.byType(TextField), 'обувь');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [product('Первый')],
        'hasMore': true,
        'nextCursor': 'next',
      });
      await tester.pump();
      await tester.pump();
      expect(api.searches.last.query['cursor'], 'next');
      api.searches.last.result.complete({
        'items': [
          {...product('Второй'), 'id': '124'},
        ],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      OtcommerceProductCard second() => tester.widget<OtcommerceProductCard>(
        find.widgetWithText(OtcommerceProductCard, 'Второй'),
      );
      final retained = second();
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать'));
      await tester.pumpAndSettle();
      expect(second(), same(retained));

      await tester.tap(find.byTooltip('Сортировка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('По популярности').last);
      await tester.pumpAndSettle();
      expect(second(), same(retained));

      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.labelText == 'От',
        ),
        '125,50',
      );
      await tester.pump();
      await tester.tap(find.text('Показать'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.searches, hasLength(3));
      final request = api.searches.last;
      expect(request.query['minPriceRub'], '125.50');
      expect(request.query['q'], 'обувь');
      expect(request.query.containsKey('cursor'), isFalse);
      request.result.complete(page('После фильтра', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('После фильтра'), findsOneWidget);
      expect(find.text('Второй'), findsNothing);
      await finish(tester);
    },
  );

  testWidgets('unchanged filters retry partial search after late home feed', (
    tester,
  ) async {
    final api = _Api()..paginateAllFeed = true;
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), 'обувь');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    api.searches.single.result.complete({
      ...page('Неполная выдача', '1688'),
      'partial': true,
    });
    await tester.pump();
    api.allFeedCalls.single.result.complete(page('Витрина', '1688'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Показать'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(api.searches, hasLength(2));
    api.searches.last.result.complete(page('Полная выдача', '1688'));
    await tester.pumpAndSettle();
    expect(find.text('Полная выдача'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('search continues past expired-only pages', (tester) async {
    final api = _Api();
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), 'сумка');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    api.searches.single.result.complete({
      ...page('Просроченная сумка', '1688'),
      'items': [
        {...product('Просроченная сумка'), 'expired': true},
      ],
      'hasMore': true,
      'nextCursor': 'search-next',
    });
    await tester.pump();
    await tester.pump();
    expect(find.text('Просроченная сумка'), findsNothing);
    expect(api.searches, hasLength(2));
    expect(api.searches.last.query['cursor'], 'search-next');
    api.searches.last.result.complete({
      'items': [],
      'hasMore': true,
      'nextCursor': 'search-third',
    });
    await tester.pumpAndSettle();
    expect(api.searches, hasLength(2));
    expect(find.text('Товары не найдены'), findsNothing);
    await tester.tap(find.text('Показать ещё'));
    await tester.pump();
    expect(api.searches.last.query['cursor'], 'search-third');
    api.searches.last.result.complete(page('Доступная сумка', '1688'));
    await tester.pumpAndSettle();
    expect(find.text('Доступная сумка'), findsOneWidget);
    expect(find.text('Просроченная сумка'), findsNothing);
    await finish(tester);
  });

  testWidgets('expired favorites are hidden without deleting them', (
    tester,
  ) async {
    final api = _Api()
      ..saved = [
        {...product('Недоступный товар'), 'id': '321', 'expired': true},
        product('Доступный товар'),
      ];
    await _mount(tester, api);
    ProviderScope.containerOf(tester.element(find.byType(OtcommerceShopScreen)))
        .read(otcommerceStoreTabProvider.notifier)
        .select(OtcommerceStoreTab.favorites);
    await tester.pumpAndSettle();
    expect(find.text('Доступный товар'), findsOneWidget);
    expect(find.text('Недоступный товар'), findsNothing);
    expect(api.mutations, isEmpty);
    await finish(tester);
  });

  testWidgets(
    'home feed appends by cursor near scroll end and ignores old provider page',
    (tester) async {
      final api = _Api()..paginateFeed = true;
      await _mount(tester, api);
      await tester.tap(
        find.byKey(const ValueKey('store-provider-alibaba1688')),
      );
      await tester.pump();
      expect(api.feedCalls, hasLength(1));
      api.feedCalls.single.result.complete({
        'items': List.generate(
          24,
          (i) => {...product('Лента $i'), 'id': '${200 + i}'},
        ),
        'hasMore': true,
        'nextCursor': 'next-page',
        'partial': false,
      });
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -10000));
      await tester.pump();
      await tester.pump();
      expect(api.feedCalls, hasLength(2));
      expect(api.feedCalls.last.query['cursor'], 'next-page');
      api.feedCalls.last.result.complete({
        'items': [
          {...product('Продолжение ленты'), 'id': '224'},
        ],
        'hasMore': false,
        'nextCursor': null,
        'partial': false,
      });
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -1500));
      await tester.pumpAndSettle();
      expect(find.text('Продолжение ленты'), findsOneWidget);
      expect(api.feedCalls, hasLength(2));
      expect(api.searches, isEmpty);
      await finish(tester);
    },
  );
  testWidgets('favorites and cart both return to the store home', (
    tester,
  ) async {
    final api = _Api();
    final container = await _mount(tester, api);
    for (final tab in [OtcommerceStoreTab.favorites, OtcommerceStoreTab.cart]) {
      container.read(otcommerceStoreTabProvider.notifier).select(tab);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('store-return-home')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('store-return-home')));
      await tester.pumpAndSettle();
      expect(
        container.read(otcommerceStoreTabProvider),
        OtcommerceStoreTab.home,
      );
      expect(find.text('Категории'), findsNothing);
      expect(find.text('Popular fixture'), findsOneWidget);
    }
    await finish(tester);
  });
  testWidgets('sort and price filter use app sheets in same control row', (
    tester,
  ) async {
    final api = _Api();
    final boundary = GlobalKey();
    await _mount(tester, api, boundary: boundary);
    final photo = find.byTooltip('Поиск по фото');
    final sort = find.byTooltip('Сортировка');
    final filter = find.byTooltip('Фильтры');
    expect(
      tester.getRect(find.byType(TextField)).contains(tester.getCenter(photo)),
      isTrue,
    );
    expect(tester.getSize(sort).width, tester.getSize(sort).height);
    expect(tester.getSize(filter).width, tester.getSize(filter).height);
    expect(tester.getCenter(photo).dy, tester.getCenter(sort).dy);
    expect(tester.getCenter(filter).dy, tester.getCenter(sort).dy);
    await tester.tap(sort);
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    expect(find.text('Сначала дешевле'), findsOneWidget);
    await _capture(tester, boundary, 'store-sort-320');
    await tester.tap(find.text('Сначала дешевле'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(api.searches.single.query['sort'], 'price');
    api.searches.single.result.complete(page('Sorted result', '1688'));
    await tester.pumpAndSettle();
    await tester.tap(filter);
    await tester.pumpAndSettle();
    expect(find.text('Цена товара, ₽'), findsOneWidget);
    await finish(tester);
  });
  testWidgets(
    'gallery uploads bytes and failed upload retries without URL entry',
    (tester) async {
      final api = _Api()..failPhoto = true;
      final boundary = GlobalKey();
      ImageSource? pickedSource;
      await _mount(
        tester,
        api,
        boundary: boundary,
        picker: (source) async {
          pickedSource = source;
          return XFile.fromData(
            Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
            name: 'product.png',
            path: 'product.png',
            mimeType: 'image/png',
          );
        },
      );
      await tester.tap(find.byTooltip('Поиск по фото'));
      await tester.pumpAndSettle();
      expect(find.text('Сделать фото'), findsOneWidget);
      await _capture(tester, boundary, 'store-photo-320');
      expect(find.textContaining('HTTPS'), findsNothing);
      await tester.tap(find.text('Выбрать из галереи'));
      await tester.pumpAndSettle();
      expect(pickedSource, ImageSource.gallery);
      expect(api.photoForm!.files.single.key, 'image');
      expect(api.photoForm!.files.single.value.filename, 'product.png');
      expect(api.photoForm!.files.single.value.length, 8);
      expect(api.photoQuery, {
        'provider': 'all',
        'language': 'ru',
        'sort': 'default',
      });
      expect(find.text('Повторить поиск'), findsOneWidget);
      await tester.tap(find.text('Повторить поиск'));
      await tester.pumpAndSettle();
      expect(find.text('Photo result'), findsOneWidget);
      expect(api.searches, isEmpty);
      await tester.tap(find.byTooltip('Сортировка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сначала дороже'));
      await tester.pump();
      expect(api.searches.single.query['photoToken'], 'signed-token');
      expect(api.searches.single.query['sort'], '-price');
      api.searches.single.result.complete(page('Sorted photo', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Sorted photo'), findsOneWidget);
      await finish(tester);
    },
  );
  testWidgets(
    'photo search stays visible while pending and resets old result scroll',
    (tester) async {
      final pending = Completer<Map<String, dynamic>>();
      final api = _Api()..photoPending = pending;
      await _mount(
        tester,
        api,
        picker: (_) async => XFile.fromData(
          Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
          name: 'product.png',
          path: 'product.png',
          mimeType: 'image/png',
        ),
      );
      await tester.enterText(find.byType(TextField), 'bag');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': List.generate(
          20,
          (i) => {...product('Old item $i'), 'id': '$i'},
        ),
        'hasMore': false,
        'partial': false,
      });
      await tester.pumpAndSettle();
      final scroll = tester
          .widget<CustomScrollView>(find.byType(CustomScrollView))
          .controller!;
      scroll.jumpTo(900);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Поиск по фото').hitTestable(), findsNothing);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 180));
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      await tester.tap(find.byTooltip('Поиск по фото').hitTestable());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать из галереи'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Ищем похожие товары…'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      pending.complete({
        ...page('New photo result', '1688'),
        'photoToken': 'photo-token',
      });
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(find.text('New photo result').hitTestable(), findsOneWidget);
      expect(find.text('Поиск по изображению'), findsNothing);
      expect(find.byKey(const ValueKey('store-search-scope')), findsNothing);
      // The keyboard search action on an empty photo field must retain the photo.
      await tester.tap(find.byType(TextField));
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.last.query['photoToken'], 'photo-token');
      api.searches.last.result.complete({
        ...page('Refreshed photo result', '1688'),
        'photoToken': 'photo-token',
      });
      await tester.pumpAndSettle();
      expect(find.byTooltip('Отменить поиск по фото'), findsOneWidget);
      await tester.tap(find.byTooltip('Отменить поиск по фото'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('Popular fixture'), findsOneWidget);
      expect(find.text('New photo result'), findsNothing);
      expect(api.searches.length, 2); // Reuse the ordinary feed cache.
      expect(api.allFeedCalls.last.query['provider'], 'all');
      expect(api.allFeedCalls.last.query['photoToken'], isNull);
      expect(find.byTooltip('Отменить поиск по фото'), findsNothing);
      expect(find.byTooltip('Поиск по фото'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'native camera keeps search sheet until image returns then allows dismissal',
    (tester) async {
      final picked = Completer<XFile?>();
      final response = Completer<Map<String, dynamic>>();
      final api = _Api()..photoPending = response;
      await _mount(
        tester,
        api,
        picker: (source) {
          expect(source, ImageSource.camera);
          return picked.future;
        },
      );
      await tester.tap(find.byTooltip('Поиск по фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сделать фото'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final sheetContext = tester.element(
        find.byType(OtcommerceImageSearchSheet),
      );
      await Navigator.of(sheetContext).maybePop();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(OtcommerceImageSearchSheet), findsOneWidget);
      expect(api.photoForm, isNull);
      picked.complete(
        XFile.fromData(
          Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
          name: 'camera.png',
          path: 'camera.png',
          mimeType: 'image/png',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.photoForm, isNotNull);
      expect(find.text('Ищем похожие товары…'), findsOneWidget);
      await tester.drag(find.text('Поиск по фото'), const Offset(0, 500));
      response.complete({
        ...page('Closed camera result', '1688'),
        'photoToken': 'closed-camera',
      });
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceImageSearchSheet), findsNothing);
      expect(find.text('Closed camera result'), findsNothing);
      expect(find.byType(OtcommerceShopScreen), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'photo sheet swipes down while searching and ignores late completion',
    (tester) async {
      final pending = Completer<Map<String, dynamic>>();
      final api = _Api()..photoPending = pending;
      await _mount(
        tester,
        api,
        picker: (_) async => XFile.fromData(
          Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
          name: 'product.png',
          path: 'product.png',
          mimeType: 'image/png',
        ),
      );
      await tester.tap(find.byTooltip('Поиск по фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать из галереи'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Ищем похожие товары…'), findsOneWidget);
      await tester.drag(find.text('Поиск по фото'), const Offset(0, 500));
      pending.complete({
        ...page('Cancelled photo result', '1688'),
        'photoToken': 'cancelled',
      });
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceImageSearchSheet), findsNothing);
      expect(find.text('Cancelled photo result'), findsNothing);
      expect(find.byTooltip('Отменить поиск по фото'), findsNothing);
      expect(find.byType(OtcommerceShopScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'unavailable photo response retries the same crop without AI or text input',
    (tester) async {
      final pending = Completer<Map<String, dynamic>>();
      final api = _Api()..photoPending = pending;
      var picks = 0;
      await _mount(
        tester,
        api,
        picker: (_) async {
          picks++;
          return XFile.fromData(
            Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
            name: 'product.png',
            path: 'product.png',
            mimeType: 'image/png',
          );
        },
      );
      await tester.tap(find.byTooltip('Поиск по фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать из галереи'));
      await tester.pump();
      pending.complete({'items': [], 'hasMore': false, 'partial': true});
      await tester.pumpAndSettle();
      expect(
        find.text('Поиск по фото временно недоступен. Попробуйте ещё раз.'),
        findsOneWidget,
      );
      expect(find.text('Повторить поиск'), findsOneWidget);
      expect(find.text('Товары не найдены'), findsNothing);
      expect(find.byKey(const ValueKey('photo-subject-hint')), findsNothing);
      final firstFile = api.photoForm!.files.single.value;
      final retry = Completer<Map<String, dynamic>>();
      api.photoPending = retry;
      await tester.tap(find.text('Повторить поиск'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(api.photoQuery!.containsKey('q'), false);
      expect(picks, 1);
      expect(find.text('Повторить поиск'), findsNothing);
      expect(find.text('Ищем похожие товары…'), findsOneWidget);
      final retriedFile = api.photoForm!.files.single.value;
      expect(retriedFile.filename, firstFile.filename);
      expect(retriedFile.length, firstFile.length);
      retry.complete({
        ...page('Photo result', '1688'),
        'photoToken': 'retried-photo',
      });
      await tester.pumpAndSettle();
      expect(find.text('Photo result'), findsOneWidget);
      expect(find.byType(OtcommerceImageSearchSheet), findsNothing);
      await finish(tester);
    },
  );

  testWidgets('photo editor cancellation does not upload or search', (
    tester,
  ) async {
    final edited = Completer<XFile?>();
    final api = _Api();
    final source = XFile.fromData(
      Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      name: 'source.png',
    );
    await _mount(
      tester,
      api,
      picker: (_) async => source,
      editor: (_, image) {
        expect(image, same(source));
        return edited.future;
      },
    );
    await tester.tap(find.byTooltip('Поиск по фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выбрать из галереи'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(api.photoForm, isNull);
    edited.complete(null);
    await tester.pumpAndSettle();
    expect(api.photoForm, isNull);
    expect(find.text('Выбрать из галереи'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('photo editor sends only the confirmed crop', (tester) async {
    final edited = Completer<XFile?>();
    final api = _Api();
    await _mount(
      tester,
      api,
      picker: (_) async => XFile.fromData(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
        name: 'source.png',
      ),
      editor: (_, _) => edited.future,
    );
    await tester.tap(find.byTooltip('Поиск по фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выбрать из галереи'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(api.photoForm, isNull);
    edited.complete(
      XFile.fromData(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 99]),
        name: 'selected-crop.png',
        path: 'selected-crop.png',
      ),
    );
    await tester.pumpAndSettle();
    final file = api.photoForm!.files.single.value;
    expect(file.filename, 'selected-crop.png');
    expect(file.length, 9);
    expect(find.text('Photo result'), findsOneWidget);
    await finish(tester);
  });

  testWidgets(
    'real root photo editor closes on account switch without uploading',
    (tester) async {
      final api = _Api();
      final png = base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
      );
      final container = await _mount(
        tester,
        api,
        realPhotoEditor: true,
        picker: (_) async => XFile.fromData(png, name: 'source.png'),
      );
      await tester.tap(find.byTooltip('Поиск по фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сделать фото'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Выберите товар'), findsOneWidget);
      expect(api.photoForm, isNull);
      container.read(_identity.notifier).select('site:new');
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Выберите товар'), findsNothing);
      expect(find.byType(OtcommerceImageSearchSheet), findsNothing);
      expect(api.photoForm, isNull);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets('catalog owner changes before the first modal frame', (
    tester,
  ) async {
    final api = _Api();
    final container = await _mount(tester, api);
    container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
    container.read(_identity.notifier).select('site:2');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final tab = find.byKey(const ValueKey('category-provider-poizon'));
    expect(tab, findsNothing);
    container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
    await tester.pumpAndSettle();
    expect(tab, findsOneWidget);
    Navigator.of(tester.element(tab)).pop();
    await tester.pumpAndSettle();
    await finish(tester);
  });

  testWidgets('cancelled picker does not upload', (tester) async {
    final api = _Api();
    final container = await _mount(tester, api, picker: (_) async => null);
    await tester.tap(find.byTooltip('Поиск по фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Сделать фото'));
    await tester.pumpAndSettle();
    expect(api.photoForm, isNull);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    container.read(_identity.notifier).select('site:2');
    await tester.pumpAndSettle();
    expect(find.text('Photo result'), findsNothing);
    await finish(tester);
  });
  testWidgets('late photo upload after account change stays hidden', (
    tester,
  ) async {
    final pending = Completer<Map<String, dynamic>>();
    final api = _Api()..photoPending = pending;
    final container = await _mount(
      tester,
      api,
      picker: (_) async => XFile.fromData(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
        name: 'product.png',
        path: 'product.png',
      ),
    );
    await tester.tap(find.byTooltip('Поиск по фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выбрать из галереи'));
    await tester.pump();
    expect(api.photoForm, isNotNull);
    container.read(_identity.notifier).select('site:2');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    pending.complete({
      ...page('Old photo account', '1688'),
      'photoToken': 'old',
    });
    await tester.pumpAndSettle();
    expect(find.text('Old photo account'), findsNothing);
    expect(find.text('Выбрать из галереи'), findsNothing);
    await finish(tester);
  });
  testWidgets('provider change discards late previous-provider search', (
    tester,
  ) async {
    final api = _Api();
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), 'shoes');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(api.searches, hasLength(1));
    await tester.tap(find.byTooltip('Фильтры'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const ValueKey('filter-provider-taobao')));
    await tester.pump();
    await tester.tap(find.text('Показать'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(api.searches, hasLength(2));
    api.searches.last.result.complete(page('New result', 'taobao'));
    await tester.pump();
    await tester.pump();
    api.searches.first.result.complete(page('Stale result', '1688'));
    await tester.pump();
    await tester.pump();
    expect(find.text('New result'), findsOneWidget);
    expect(find.text('Stale result'), findsNothing);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });
  testWidgets('failed search exposes retry and recovers', (tester) async {
    final api = _Api()..failSearch = true;
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), 'shoes');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    await tester.pump();
    await tester.ensureVisible(find.text('Повторить'));
    await tester.tap(find.text('Повторить'));
    await tester.pump();
    api.searches.last.result.complete(page('Recovered', '1688'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Recovered'), findsOneWidget);
    await finish(tester);
  });
  testWidgets('favorite uses server state and opens saved products', (
    tester,
  ) async {
    final api = _Api();
    await _mount(tester, api);
    final heart = find.byTooltip('В избранное');
    await tester.ensureVisible(heart);
    await tester.tap(heart);
    await tester.pump();
    await tester.pump();
    expect(api.mutations, ['PUT /shop/otcommerce/favorites']);
    ProviderScope.containerOf(tester.element(find.byType(OtcommerceShopScreen)))
        .read(otcommerceStoreTabProvider.notifier)
        .select(OtcommerceStoreTab.favorites);
    await tester.pump();
    expect(find.text('Popular fixture'), findsOneWidget);
    await finish(tester);
  });
  testWidgets('store refresh keeps cards until the replacement page arrives', (
    tester,
  ) async {
    final api = _Api()..paginateAllFeed = true;
    await _mount(tester, api);
    api.allFeedCalls.single.result.complete(page('Old feed', '1688'));
    await tester.pumpAndSettle();
    final refresh = tester
        .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
        .onRefresh();
    await tester.pump();
    expect(api.allFeedCalls, hasLength(2));
    expect(find.text('Old feed'), findsOneWidget);
    api.allFeedCalls.last.result.complete(page('Fresh feed', '1688'));
    await refresh;
    await tester.pumpAndSettle();
    expect(find.text('Old feed'), findsNothing);
    expect(find.text('Fresh feed'), findsOneWidget);
    await finish(tester);
  });
  testWidgets('account switch clears saved products before next response', (
    tester,
  ) async {
    final api = _Api()..saved = [product('Old account item')];
    final container = await _mount(tester, api);
    ProviderScope.containerOf(tester.element(find.byType(OtcommerceShopScreen)))
        .read(otcommerceStoreTabProvider.notifier)
        .select(OtcommerceStoreTab.favorites);
    await tester.pump();
    expect(find.text('Old account item'), findsOneWidget);
    api.favoritesPending = Completer<Map<String, dynamic>>();
    container.read(_identity.notifier).select('site:2');
    await tester.pump();
    expect(find.text('Old account item'), findsNothing);
    api.favoritesPending!.complete({'items': <dynamic>[]});
    await tester.pump();
    await tester.pump();
    expect(find.text('Old account item'), findsNothing);
    await finish(tester);
  });
  testWidgets(
    'product adds to server cart and review never fabricates an order',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, width: 440, boundary: boundary);
      final add = find.byType(OtcommerceProductCard).first;
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Product fixture'), findsOneWidget);
      await _capture(tester, boundary, 'store-product-440');
      await tester.tap(find.byTooltip('Выбрать вариант и добавить в корзину'));
      await tester.pumpAndSettle();
      expect(api.mutations, isNot(contains('POST /shop/otcommerce/cart')));
      await tester.tap(find.byKey(const ValueKey('variant-confirm')));
      await tester.pumpAndSettle();
      expect(api.mutations, contains('POST /shop/otcommerce/cart'));
      expect(
        find.byTooltip('Выбрать вариант и добавить в корзину'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.byTooltip('Назад'));
      await tester.tap(find.byTooltip('Назад'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      ProviderScope.containerOf(
            tester.element(find.byType(OtcommerceShopScreen)),
          )
          .read(otcommerceStoreTabProvider.notifier)
          .select(OtcommerceStoreTab.cart);
      await tester.pump();
      await tester.pump();
      expect(find.text('Product fixture'), findsOneWidget);
      await _capture(tester, boundary, 'store-cart-440');
      await tester.ensureVisible(find.text('Оформить заказ'));
      await tester.tap(find.text('Оформить заказ'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.mutations, contains('POST /shop/otcommerce/quote'));
      expect(
        find.textContaining('Оформление заказа пока недоступно'),
        findsOneWidget,
      );
      expect(find.text('Оплатить'), findsNothing);
      await _capture(tester, boundary, 'store-review-440');
      await finish(tester);
    },
  );
  testWidgets('variant choices resolve exact SKU before adding to basket', (
    tester,
  ) async {
    Map<String, dynamic> option(
      String p,
      String v,
      String name,
      String value,
    ) => {'propertyId': p, 'valueId': v, 'name': name, 'value': value};
    final red = option('color', 'red', 'Цвет', 'Красный'),
        blue = option('color', 'blue', 'Цвет', 'Синий'),
        small = option('size', 'S', 'Размер', 'S'),
        medium = option('size', 'M', 'Размер', 'M');
    final api = _Api()
      ..productData = {
        ...product('Кроссовки · проверка вариантов'),
        'configuredItems': [
          {
            'id': 'red-s',
            'priceCny': 40,
            'quantity': 4,
            'options': [red, small],
          },
          {
            'id': 'blue-m',
            'priceCny': 50,
            'quantity': 0,
            'options': [blue, medium],
          },
        ],
        'attributes': [red, blue, small, medium],
        'availableFields': {'configuredItems': true},
      };
    final boundary = GlobalKey();
    await _mount(tester, api, width: 440, boundary: boundary);
    final add = find.byType(OtcommerceProductCard).first;
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byTooltip('Выбрать вариант и добавить в корзину'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('variant-choice-color-red')));
    await tester.pumpAndSettle();
    FilledButton done() => tester.widget<FilledButton>(
      find.byKey(const ValueKey('variant-confirm')),
    );
    expect(done().onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('variant-choice-size-S')));
    await tester.pump();
    expect(find.text('40,00 ₽'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('variant-choice-color-blue')));
    await tester.pump();
    expect(done().onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('variant-choice-size-M')));
    await tester.pump();
    expect(find.text('50,00 ₽'), findsOneWidget);
    expect(done().onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('variant-choice-color-red')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('variant-choice-size-S')));
    await tester.pump();
    expect(find.text('40,00 ₽'), findsOneWidget);
    await _capture(tester, boundary, 'store-product-variants-440');
    await tester.tap(find.byKey(const ValueKey('variant-confirm')));
    await tester.pumpAndSettle();
    expect(api.lastAdded?['configurationId'], 'red-s');
    expect(api.lastAdded?['quantity'], 1);
    await finish(tester);
  });
  for (final (width, height, columns, brightness, style) in [
    (320.0, 800.0, 2, Brightness.dark, AppInterfaceStyle.strict),
    (440.0, 956.0, 2, Brightness.light, AppInterfaceStyle.strict),
    (834.0, 1112.0, 4, Brightness.light, AppInterfaceStyle.strict),
    (1440.0, 900.0, 4, Brightness.light, AppInterfaceStyle.strict),
    (320.0, 800.0, 2, Brightness.dark, AppInterfaceStyle.bubble),
    (440.0, 956.0, 2, Brightness.light, AppInterfaceStyle.bubble),
    (834.0, 1112.0, 4, Brightness.light, AppInterfaceStyle.bubble),
    (1440.0, 900.0, 4, Brightness.dark, AppInterfaceStyle.bubble),
  ]) {
    testWidgets(
      'store shell navigation and controls at $width / $brightness / $style',
      (tester) async {
        final key = GlobalKey();
        final api = _Api()..paginateAllFeed = true;
        final bubble = style == AppInterfaceStyle.bubble;
        final themeForBrightness = brightness == Brightness.dark
            ? AppTheme.darkWithColors
            : AppTheme.lightWithColors;
        await _mount(
          tester,
          api,
          width: width,
          height: height,
          boundary: key,
          fullShell: true,
          brightness: brightness,
          theme: bubble
              ? themeForBrightness(
                  BrandColors.fromHex(null, null, themePreset: 4),
                  style: style,
                )
              : null,
        );
        await tester.pump();
        final placeholders = find.byWidgetPredicate(
          (w) => w is AppSkeleton && w.kind == SkeletonKind.product,
        );
        expect(placeholders, findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        final firstCard = tester.getRect(placeholders.first);
        expect(tester.getRect(placeholders.at(columns - 1)).top, firstCard.top);
        await _capture(
          tester,
          key,
          'store-loading-${width.toInt()}-${style.name}',
        );
        api.allFeedCalls.single.result.complete({
          'items': [
            for (final (i, title) in [
              'Портативный терминал',
              'Терминал со сканером',
              'Мобильный сканер',
              'Терминал для склада',
              'Сканер штрихкодов',
              'Терминал учёта',
            ].indexed)
              {...product(title), 'id': '${9000 + i}'},
          ],
          'hasMore': false,
          'partial': false,
        });
        await tester.pumpAndSettle();
        final navigation = tester.getRect(
          find.byKey(const ValueKey('store-bottom-navigation')),
        );
        final controls = tester.getRect(
          find.byKey(const ValueKey('otcommerce-controls')),
        );
        Rect item(int index) =>
            tester.getRect(find.byKey(ValueKey('1688:${9000 + index}')));
        expect(placeholders, findsNothing);
        expect(item(0), firstCard);
        expect(item(0).height, bubble ? 256 : 250);
        expect(item(columns - 1).top, item(0).top);
        expect(item(columns).top - item(0).bottom, 12);
        expect(item(columns - 1).right, controls.right);
        if (width >= 768) {
          expect(find.byKey(const ValueKey('store-nav-1')), findsOne);
          expect(find.byKey(const ValueKey('store-nav-3')), findsOne);
          expect(navigation.center.dy, lessThan(79));
          expect(navigation.bottom, lessThan(controls.top));
          expect(controls.left, greaterThan(16));
        } else {
          expect(find.byKey(const ValueKey('store-nav-0')), findsOne);
          expect(navigation.top, greaterThan(controls.bottom));
          expect(find.text('2A-DEMO'), findsOne);
        }
        expect(tester.takeException(), isNull);
        await _capture(
          tester,
          key,
          'store-shell-${width.toInt()}-${brightness.name}${bubble ? '-bubble' : ''}',
        );
        await finish(tester);
      },
    );
  }

  for (final width in [1512.0, 834.0, 768.0]) {
    testWidgets('wide store keeps one header across sections at $width', (
      tester,
    ) async {
      final key = GlobalKey();
      final zh = width == 834;
      final api = _Api()..saved = [product('Куртка')];
      if (zh) {
        api.cartRows = [
          {
            'id': 'line-1',
            'product': product('Куртка'),
            'quantity': 2,
            'selected': true,
            'revision': 1,
          },
        ];
      }
      final container = await _mount(
        tester,
        api,
        width: width,
        height: 815,
        boundary: key,
        fullShell: true,
        locale: Locale(zh ? 'zh' : 'ru'),
      );
      if (width == 768) {
        container
            .read(sideNavigationExpandedProvider.notifier)
            .setExpanded(true);
      }
      await tester.pumpAndSettle();
      final header = find.byType(WideNavigationHeader);
      Finder button(int index) => find.byKey(ValueKey('store-nav-$index'));
      final back = find.byKey(const ValueKey('store-section-back'));
      final orders = find.byKey(const ValueKey('store-orders'));
      final positions = [
        for (var i = 1; i <= 4; i++) tester.getCenter(button(i)),
      ];
      Future<void> open(Finder control) async {
        await tester.tap(control);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }

      void check(String title, int active) {
        expect(find.text(title), findsOneWidget);
        expect(find.descendant(of: header, matching: back), findsOneWidget);
        expect(find.byType(StorePageHeading), findsNothing);
        expect(button(0), findsNothing);
        expect(button(5), findsNothing);
        for (var i = 1; i <= 4; i++) {
          expect(
            find.descendant(of: header, matching: button(i)),
            findsOneWidget,
          );
          expect(tester.getCenter(button(i)), positions[i - 1]);
          expect(tester.widget<IconButton>(button(i)).isSelected, i == active);
        }
        expect(
          tester.widget<IconButton>(button(2)).tooltip,
          zh ? '收藏, 1' : 'Избранное, 1',
        );
        if (zh) expect(tester.widget<IconButton>(button(3)).tooltip, '购物车, 2');
      }

      final favorites = zh ? '收藏' : 'Избранное';
      final basket = zh ? '购物车' : 'Корзина магазина';
      await open(button(2));
      check(favorites, 2);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('1688:123'))).dy,
        lessThan(110),
      );
      await savePixsoRender(tester, key, 'favorites-${width.toInt()}');
      await open(button(3));
      check(basket, 3);
      expect(find.descendant(of: header, matching: orders), findsOneWidget);
      await savePixsoRender(tester, key, 'basket-${width.toInt()}');
      await open(orders);
      check(zh ? '商城订单' : 'Заказы магазина', 3);
      await open(back);
      check(basket, 3);
      await open(back);
      check(favorites, 2);
      await open(button(1));
      expect(find.byType(OtcommerceCategorySheet), findsOneWidget);
      await finish(tester);
    });
  }

  testWidgets(
    'focused catalog search stays on screen without losing its query',
    (tester) async {
      final api = _Api()..paginateAllFeed = true;
      await _mount(tester, api, width: 440, fullShell: true);
      api.allFeedCalls.single.result.complete({
        'items': [
          for (var index = 0; index < 20; index++)
            {...product('Товар $index'), 'id': '${10000 + index}'},
        ],
        'hasMore': false,
        'partial': false,
      });
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      await tester.enterText(field, 'Терминал');
      await tester.pumpAndSettle();
      final view = find.byType(CustomScrollView);
      await tester.drag(view, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CustomScrollView>(view).controller!.offset,
        greaterThan(0),
      );
      expect(field.hitTestable(), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, 'Терминал');
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );
  testWidgets('store chrome clearance and mobile preview', (tester) async {
    for (final width in [320.0, 440.0]) {
      final key = GlobalKey();
      await _mount(tester, _Api(), width: width, boundary: key);
      final heading = tester.getRect(find.text('Магазин').first);
      final controls = tester.getRect(
        find.byKey(const ValueKey('otcommerce-controls')),
      );
      expect(controls.top, greaterThan(heading.bottom));
      expect(controls.left, 16);
      expect(controls.right, width - 16);
      expect(tester.takeException(), isNull);
      await _capture(tester, key, 'store-home-${width.toInt()}');
      await finish(tester);
    }
  });
  testWidgets(
    'expired merged feed retries with a fresh session instead of the expired cursor',
    (tester) async {
      final api = _Api()..paginateAllFeed = true;
      await _mount(tester, api, width: 440);
      api.allFeedCalls.single.result.complete({
        'items': [
          for (var i = 0; i < 30; i++)
            {...product('Old item $i'), 'id': '${9000 + i}'},
        ],
        'hasMore': true,
        'nextCursor': 'expired-cursor',
        'partial': false,
      });
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -10000));
      await tester.pump();
      await tester.pump();
      expect(api.allFeedCalls, hasLength(2));
      expect(api.allFeedCalls.last.query['cursor'], 'expired-cursor');
      final request = RequestOptions(path: '/api/shop/otcommerce/search');
      api.allFeedCalls.last.result.completeError(
        DioException(
          requestOptions: request,
          response: Response<dynamic>(
            requestOptions: request,
            statusCode: 410,
            data: {'reason': 'search_cursor_expired'},
          ),
          type: DioExceptionType.badResponse,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Ленту нужно обновить'), findsOneWidget);
      await Scrollable.ensureVisible(
        tester.element(find.text('Повторить')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Повторить'));
      await tester.pump();
      expect(api.allFeedCalls, hasLength(3));
      expect(api.allFeedCalls.last.query['cursor'], isNull);
      api.allFeedCalls.last.result.complete(page('Fresh feed', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Fresh feed'), findsOneWidget);
      expect(find.text('Ленту нужно обновить'), findsNothing);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'All has a genuine merged cursor feed and floating controls return and stale scope pages stay hidden',
    (tester) async {
      final api = _Api()..paginateAllFeed = true;
      await _mount(tester, api, width: 440);
      expect(api.storefrontProviders, isEmpty);
      expect(api.allFeedCalls, hasLength(1));
      expect(api.allFeedCalls.single.query, containsPair('provider', 'all'));
      expect(api.allFeedCalls.single.query, containsPair('q', ''));
      final header = find.byKey(const ValueKey('otcommerce-controls'));
      api.allFeedCalls.single.result.complete({
        'items': [
          for (var i = 0; i < 30; i++)
            {
              ...product(
                'Merged item $i',
                provider: ['1688', 'taobao', 'poizon'][i % 3],
              ),
              'id': '${8000 + i}',
            },
        ],
        'hasMore': true,
        'nextCursor': 'merged-next',
        'partial': false,
      });
      await tester.pumpAndSettle();
      expect(find.text('Популярное'), findsNothing);
      expect(find.byKey(const ValueKey('1688:8000')), findsOneWidget);
      expect(find.byKey(const ValueKey('taobao:8001')), findsOneWidget);
      expect(find.byKey(const ValueKey('poizon:8002')), findsOneWidget);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -10000));
      await tester.pump();
      await tester.pump();
      expect(header.hitTestable(), findsNothing);
      expect(api.allFeedCalls, hasLength(2));
      expect(api.allFeedCalls.last.query['cursor'], 'merged-next');
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 180));
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        find.byKey(const ValueKey('store-provider-all')).hitTestable(),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pumpAndSettle();
      expect(api.storefrontProviders, ['taobao']);
      expect(find.text('Поиск: Taobao'), findsNothing);
      api.allFeedCalls.last.result.complete(
        page('Stale merged page', 'poizon'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stale merged page'), findsNothing);
      expect(find.byKey(const ValueKey('taobao:123')), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'selected top marketplace owns text search and changing it retains the query',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'bag');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.single.query['provider'], 'taobao');
      expect(api.searches.single.query['q'], 'bag');
      api.searches.single.result.complete(page('Taobao bags', 'taobao'));
      await tester.pumpAndSettle();
      final headerTop = tester
          .getTopLeft(find.byKey(const ValueKey('otcommerce-controls')))
          .dy;
      await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
      await tester.pump();
      expect(api.searches.last.query['provider'], 'poizon');
      expect(api.searches.last.query['q'], 'bag');
      expect(api.searches.last.query['cursor'], isNull);
      api.searches.last.result.complete(page('Poizon bags', 'poizon'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('store-provider-all')));
      await tester.pump();
      expect(api.searches.last.query['provider'], 'all');
      expect(api.searches.last.query['q'], 'bag');
      api.searches.last.result.complete(page('All bags', '1688'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'bag',
      );
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('otcommerce-controls'))).dy,
        headerTop,
      );
      await finish(tester);
    },
  );
  testWidgets(
    'photo upload uses selected marketplace and provider changes reuse its token',
    (tester) async {
      final api = _Api();
      await _mount(
        tester,
        api,
        picker: (_) async => XFile.fromData(
          Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
          name: 'photo.png',
          path: 'photo.png',
        ),
      );
      await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Поиск по фото'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Выбрать из галереи'));
      await tester.pumpAndSettle();
      expect(api.photoQuery?['provider'], 'poizon');
      final form = api.photoForm;
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pump();
      expect(api.searches.last.query['provider'], 'taobao');
      expect(api.searches.last.query['photoToken'], 'signed-token');
      expect(api.searches.last.query['q'], '');
      api.searches.last.result.complete(page('Taobao photo result', 'taobao'));
      await tester.pumpAndSettle();
      expect(identical(api.photoForm, form), true);
      expect(
        api.mutations.where((path) => path == 'POST /shop/otcommerce/search'),
        hasLength(1),
      );
      expect(find.text('Taobao photo result'), findsOneWidget);
      await finish(tester);
    },
  );
}
