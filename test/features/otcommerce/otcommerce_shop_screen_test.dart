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
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_media.dart';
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
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_bottom_navigation.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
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

// Avoid browser FileReader events outside the widget test's fake clock.
class _PhotoFixture extends XFile {
  _PhotoFixture(this.bytes)
    : super.fromData(bytes, name: 'photo.png', mimeType: 'image/png');
  final Uint8List bytes;
  @override
  Future<Uint8List> readAsBytes() async => bytes;
}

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
  final categoryCalls = <String>[];
  Completer<void>? firstCategory;
  final feedCalls = <_Call>[];
  final allFeedCalls = <_Call>[];
  final storefrontProviders = <String>[];
  bool emptyStorefront = false;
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
      categoryCalls.add(provider as String);
      if (categoryCalls.length == 1) await firstCategory?.future;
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
          if (!emptyStorefront)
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

Widget _section(
  BuildContext context,
  GoRouterState state,
  OtcommerceStoreTab tab,
) {
  final title = tab == OtcommerceStoreTab.cart
      ? tr(context, ru: 'Корзина магазина', zh: '购物车')
      : tr(context, ru: 'Избранное', zh: '收藏');
  final post = state.uri.queryParameters['delivery'] == 'post';
  final page = OtcommerceShopScreen(section: tab, postDelivery: post);
  return post
      ? PostStorePage(title: title, child: page)
      : AppScaffold(title: title, child: page);
}

Future<ProviderContainer> _mount(
  WidgetTester tester,
  _Api api, {
  double width = 320,
  double height = 1050,
  GlobalKey? boundary,
  OtcommercePickImage? picker,
  OtcommerceEditImage? editor,
  OtcommerceCollection? collection,
  bool realPhotoEditor = false,
  bool fullShell = false,
  bool postDelivery = false,
  Set<String>? availableProviders,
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
    initialLocation: postDelivery ? '/shop?delivery=post' : '/shop',
    routes: [
      GoRoute(path: '/post', builder: (_, _) => const Text('Post home')),
      GoRoute(
        path: '/shop',
        builder: (context, _) => postDelivery
            ? PostStorePage(
                child: OtcommerceAccessGate(
                  child: OtcommerceShopScreen(
                    postDelivery: true,
                    collection: collection,
                  ),
                ),
              )
            : fullShell
            ? AppScaffold(
                title: tr(context, ru: 'Магазин', zh: '商城'),
                child: const OtcommerceShopScreen(),
              )
            : Scaffold(
                body: Stack(
                  children: [
                    const Positioned.fill(child: AppBackground()),
                    OtcommerceShopScreen(collection: collection),
                  ],
                ),
              ),
        routes: [
          GoRoute(
            path: 'favorites',
            builder: (context, state) =>
                _section(context, state, OtcommerceStoreTab.favorites),
          ),
          GoRoute(
            path: 'basket',
            builder: (context, state) =>
                _section(context, state, OtcommerceStoreTab.cart),
          ),
          GoRoute(
            path: 'support',
            builder: (_, state) => Scaffold(
              body: Text('support-${state.uri.queryParameters['delivery']}'),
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
              final page = OtcommerceProductPage.fromRoute(
                provider: OtcommerceMarketplace.parse(
                  state.pathParameters['provider'],
                ),
                itemId: state.pathParameters['itemId']!,
                extra: state.extra,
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
        shopAvailabilityProvider.overrideWithValue(
          AsyncData(
            MarketplaceAvailability(
              available: true,
              reason: null,
              platforms: const [],
              otcommerceAvailable: true,
              otcommerceProviders:
                  availableProviders ?? const {'1688', 'taobao', 'poizon'},
            ),
          ),
        ),
        if (fullShell || postDelivery) ...[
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
          builder: (context, child) => AppKeyboardDismissRegion(child: child!),
          locale: locale ?? (postDelivery ? const Locale('ru') : null),
          supportedLocales: const [Locale('en'), Locale('ru'), Locale('zh')],
          localizationsDelegates: _storeDelegates,
          debugShowCheckedModeBanner: false,
          theme:
              theme ??
              ThemeData(
                fontFamily: 'Gilroy',
                fontFamilyFallback: locale?.languageCode == 'zh'
                    ? const ['StoreTestCJK']
                    : null,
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
  const preview = String.fromEnvironment('OTCOMMERCE_PREVIEW_DIR');
  final directory =
      preview.isEmpty && !kIsWeb && name.startsWith('maintenance-')
      ? Platform.environment['PIXSO09_RENDER_DIR'] ?? ''
      : preview;
  if (directory.isEmpty) return;
  await tester.runAsync(() async {
    final font = FontLoader('Gilroy')
      ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Regular.ttf'))
      ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Bold.ttf'));
    await font.load();
    // The headless test engine has no system fallback for Chinese glyphs.
    if (!kIsWeb && Platform.isMacOS && name.contains('-zh-')) {
      final cjk = File('/System/Library/Fonts/STHeiti Medium.ttc');
      if (await cjk.exists()) {
        await (FontLoader(
          'StoreTestCJK',
        )..addFont(cjk.readAsBytes().then(ByteData.sublistView))).load();
      }
    }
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
  const categories = [
    {'provider': 'taobao', 'id': '50005050', 'name': 'Bluetooth-наушники'},
    {'provider': '1688', 'id': '82', 'name': 'Наушники'},
  ];
  const suggestion = ValueKey('search-category-taobao-50005050');
  const secondSuggestion = ValueKey('search-category-1688-82');
  const facets = [
    {
      'provider': 'taobao',
      'brands': [
        {'id': 'jbl-id', 'name': 'JBL'},
        {'id': 'sony-id', 'name': 'Sony'},
      ],
      'properties': [
        {
          'id': 'color',
          'name': 'Цвет',
          'values': [
            {'id': 'v_black', 'name': 'Чёрный'},
            {'id': 'v_white', 'name': 'Белый'},
          ],
        },
        {
          'id': 'style',
          'name': 'Конструкция',
          'values': [
            {'id': 'v_full', 'name': 'Полноразмерные'},
            {'id': 'v_in', 'name': 'Внутриканальные'},
          ],
        },
      ],
    },
  ];
  usePixsoFonts();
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
        await tester.tap(find.byKey(const ValueKey('store-nav-3')));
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
    for (final post in [false, true]) {
      testWidgets(
        'store scrolls behind menu and reaches IME in ${style.name} (Post $post)',
        (tester) async {
          final boundary = GlobalKey();
          final api = _Api()
            ..postProducts = [
              for (var i = 0; i < 10; i++)
                {
                  ...product('Товар ${i + 1}'),
                  'id': '${500 + i}',
                  'salesCount': 124,
                },
            ];
          tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
          tester.view.viewPadding = tester.view.padding;
          addTearDown(tester.view.resetViewInsets);
          addTearDown(tester.view.resetViewPadding);
          addTearDown(tester.view.resetPadding);
          await _mount(
            tester,
            api,
            fullShell: !post,
            postDelivery: post,
            width: 440,
            height: 956,
            locale: const Locale('ru'),
            boundary: boundary,
            theme: AppTheme.lightWithColors(
              BrandColors.fromHex(null, null, themePreset: 4),
              style: style,
            ),
          );
          await tester.pumpAndSettle();
          final viewport = find.byKey(const PageStorageKey('otcommerce-store'));
          final footer = find.byKey(const ValueKey('store-bottom-navigation'));
          final backdrop = find.byType(CargoBottomNavFrame);
          final context = tester.element(viewport);
          final name = '${post ? 'post' : 'cargo'}-${style.name}';
          Future<void> capture(String stage) async {
            if (!kIsWeb) {
              await savePixsoRender(
                tester,
                boundary,
                '$name-$stage',
                environmentKey: 'STORE_MENU_RENDER_DIR',
              );
            }
          }

          expect(tester.getRect(viewport).bottom, 956);
          expect(tester.getRect(footer).bottom, 956 - 34 - 10);
          expect(storeNavigationInset(context), 62 + 34 + 10);
          expect(tester.widget(footer), isA<CargoBottomNavSurface>());
          expect(tester.getRect(backdrop).top, tester.getRect(footer).top);
          await capture('menu');
          await tester.tap(find.byType(TextField));
          tester.view.padding = const FakeViewPadding(top: 62);
          tester.view.viewInsets = const FakeViewPadding(bottom: 353);
          await tester.pumpAndSettle();
          expect(footer, findsNothing);
          expect(backdrop, findsNothing);
          expect(tester.getRect(viewport).bottom, 956 - 353);
          expect(storeNavigationInset(context), 0);
          await capture('ime');
          FocusManager.instance.primaryFocus?.unfocus();
          tester.view.resetViewInsets();
          tester.view.padding = const FakeViewPadding(top: 62, bottom: 34);
          await tester.pumpAndSettle();
          expect(footer, findsOneWidget);
          final position = tester
              .widget<CustomScrollView>(viewport)
              .controller!
              .position;
          position.jumpTo(position.maxScrollExtent);
          await tester.pumpAndSettle();
          final last = find.byKey(const ValueKey('1688:509'));
          expect(
            tester.getRect(last).bottom,
            closeTo(tester.getRect(footer).top - 20, 1),
          );
          expect(last.hitTestable(), findsOneWidget);
          await capture('end');
          expect(tester.takeException(), isNull);
          await finish(tester);
        },
      );
    }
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
        Future<void> mountStore(GlobalKey boundary, bool post) async {
          await _mount(
            tester,
            api,
            postDelivery: post,
            fullShell: !post,
            locale: const Locale('ru'),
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
        }

        final cards = find.byType(OtcommerceProductCard);
        List<Rect> geometry() => [
          tester.getRect(find.byType(TextField)),
          tester.getRect(find.byKey(const ValueKey('store-provider-poizon'))),
          tester.getRect(find.byKey(const ValueKey('store-bottom-navigation'))),
          for (var i = 0; i < 4; ++i) tester.getRect(cards.at(i)),
        ];
        final cargo = GlobalKey();
        await mountStore(cargo, false);
        expect(cards, findsNWidgets(4));
        final expected = geometry();
        final cargoAccent = CargoDesign(tester.element(cards.first)).accent;
        if (!kIsWeb) {
          await savePixsoRender(
            tester,
            cargo,
            'cargo-${style.name}-$width',
            environmentKey: 'POST_WIDE_RENDER_DIR',
          );
        }
        await finish(tester);
        final boundary = GlobalKey();
        await mountStore(boundary, true);
        expect(cards, findsNWidgets(4));
        final search = tester.element(find.byType(TextField));
        final design = CargoDesign(search);
        expect(
          Theme.of(search).inputDecorationTheme.fillColor,
          design.inputSurface,
        );
        expect(geometry(), expected);
        expect(
          CargoDesign(tester.element(cards.first)).accent,
          isNot(cargoAccent),
        );
        expect(find.byType(StoreTicket), findsNWidgets(4));
        if (!kIsWeb) {
          await savePixsoRender(
            tester,
            boundary,
            'post-${style.name}-$width',
            environmentKey: 'POST_WIDE_RENDER_DIR',
          );
        }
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

        Future<void> tapKey(String key) async {
          final target = find.byKey(ValueKey(key));
          await tester.ensureVisible(target);
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }

        Future<void> back() async {
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }

        await capture(205884, 209483, 213120, 216719, 209661, 225740);
        await tap('Кроссовки ASICS');
        expect(find.byType(OtcommerceProductGallery), findsOneWidget);
        expect(
          find.byKey(const ValueKey('otcommerce-product-price')),
          findsOneWidget,
        );
        await tapKey('otcommerce-add-to-cart');
        await tapKey('variant-choice-size-42');
        expect(find.byKey(const ValueKey('variant-confirm')), findsOneWidget);
        await back();
        await capture(206001, 209600, 213237, 216836, 209788, 225873);
        await back();
        await tapKey('store-nav-3');
        expect(find.text('Оформить заказ'), findsOneWidget);
        expect(find.byKey(const ValueKey('cart-line-line-1')), findsOneWidget);
        if (!mobile) {
          expect(
            tester.getTopLeft(find.text('Расчёт заказа')).dx,
            greaterThan(tester.getTopRight(find.text('Кроссовки ASICS')).dx),
          );
        }
        await capture(206104, 209703, 213340, 216939, 209889, 225980);
        await tester.ensureVisible(find.text('Оформить заказ'));
        await tap('Оформить заказ');
        expect(find.text('Проверка заказа'), findsOneWidget);
        expect(
          tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
          isTrue,
        );
        expect(
          find.byKey(const ValueKey('otcommerce-submit-order')).hitTestable(),
          findsOneWidget,
        );
        await capture(206209, 209808, 213445, 217044, 209997, 226094);
        await tap('Вернуться в корзину');
        expect(api.mutations, ['POST /shop/otcommerce/quote']);
        await tapKey('store-orders');
        expect(find.text('Заказ ИМ-2418'), findsNothing);
        await capture(206334, 209933, 213570, 217169, 210159, 226263);
        await tap('ИМ-2418');
        expect(find.text('Заказ ИМ-2418'), findsOneWidget);
        expect(find.text('Ваш заказ на проверке'), findsOneWidget);
        expect(find.text('Склад 2A POST'), findsOneWidget);
        await capture(206455, 210035, 213691, 217271, 210371, 226483);
        await back();
        expect(find.text('ИМ-2418'), findsOneWidget);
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
        expect(
          find.byKey(const ValueKey('store-bottom-navigation')),
          findsOneWidget,
        );
        expect(find.textContaining('25,00 ₽'), findsWidgets);
        await tester.tap(find.byKey(const ValueKey('store-nav-4')));
        await tester.pumpAndSettle();
        expect(find.text('support-post'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('store-nav-2')));
        await tester.pumpAndSettle();
        expect(
          GoRouterState.of(
            tester.element(find.byType(OtcommerceShopScreen)),
          ).uri.toString(),
          '/shop/favorites?delivery=post',
        );
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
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
        expect(
          GoRouterState.of(
            tester.element(find.byType(OtcommerceShopScreen)),
          ).uri.toString(),
          '/shop/basket?delivery=post',
        );
        expect(find.text('Кроссовки'), findsOneWidget);
        expect(find.text('Оформить заказ'), findsOneWidget);
        expect(find.text('25,00 ₽'), findsNWidgets(3));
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
    api.searches.single.result.complete({
      ...page('Category result', '1688'),
      'categorySuggestions': categories,
    });
    await tester.pump();
    await tester.pump();
    expect(find.text('Category result'), findsOneWidget);
    expect(find.byKey(secondSuggestion), findsNothing);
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
            path: '/shop',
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
      expect(find.byType(OtcommerceProductCard), findsOneWidget);
      await tester.tap(find.text('Носки'));
      await tester.pumpAndSettle();
      expect(find.text('/products/1688/123?delivery=post'), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.tap(find.byType(StoreBackButton));
      await tester.pumpAndSettle();
      expect(find.text('/shop?delivery=post'), findsOneWidget);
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

  DioException expiredSearch(String reason) {
    final request = RequestOptions(path: '/shop/otcommerce/search');
    return DioException(
      requestOptions: request,
      type: DioExceptionType.badResponse,
      response: Response<Object?>(
        requestOptions: request,
        statusCode: 410,
        data: {'reason': reason},
      ),
    );
  }

  testWidgets(
    'expired cursor restarts once with the selected provider and no retry loop',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'сумка');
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
      final first = api.searches.single.query;
      expect(first['provider'], 'taobao');
      expect(first['minPriceRub'], '125.50');
      for (final token in ['old', 'new']) {
        api.searches.last.result.complete({
          ...page('Сумка', 'taobao'),
          'hasMore': true,
          'nextCursor': token,
        });
        await tester.pump();
        await tester.pump();
        expect(api.searches.last.query['cursor'], token);
        api.searches.last.result.completeError(
          expiredSearch('search_cursor_expired'),
        );
        await tester.pump();
        await tester.pump();
        if (token == 'old') {
          expect(api.searches, hasLength(3));
          expect(api.searches.last.query, first);
        }
      }
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(4));
      expect(find.text('Результаты поиска устарели'), findsNothing);
      expect(find.text('Сумка'), findsOneWidget);
      await tester.ensureVisible(find.text('Показать ещё'));
      await tester.tap(find.text('Показать ещё'));
      await tester.pump();
      expect(api.searches.last.query, first);
      api.searches.last.result.complete(page('Снова доступно', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Снова доступно'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'clearing a running search supersedes it without a stale cursor',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.enterText(find.byType(TextField), 'рюкзак');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.tap(find.byTooltip('Очистить поиск'));
      await tester.pumpAndSettle();
      api.searches.single.result.complete({
        ...page('Старое', '1688'),
        'hasMore': true,
        'nextCursor': 'stale',
      });
      await tester.pumpAndSettle();
      expect(find.text('Старое'), findsNothing);
      expect(find.text('Popular fixture'), findsOneWidget);
      expect(api.searches, hasLength(1));
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pump();
      expect(api.searches.last.query['q'], '');
      expect(api.searches.last.query['cursor'], isNull);
      api.searches.last.result.complete(page('Новый каталог', 'taobao'));
      await tester.pumpAndSettle();
      await finish(tester);
    },
  );

  testWidgets(
    'a slow category warm-up does not occupy all lanes or continue during search',
    (tester) async {
      final api = _Api()..firstCategory = Completer<void>();
      await _mount(tester, api);
      await tester.pump(const Duration(milliseconds: 10));
      expect(api.categoryCalls, hasLength(1));
      await tester.enterText(find.byType(TextField), 'сумка');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.single.query['q'], 'сумка');
      api.firstCategory!.complete();
      api.searches.single.result.complete(page('Сумка', 'taobao'));
      await tester.pumpAndSettle();
      expect(api.categoryCalls, hasLength(1));
      await finish(tester);
    },
  );

  for (final post in [false, true]) {
    testWidgets(
      'category and Poizon brand open as a scoped catalog (POST $post)',
      (tester) async {
        final api = _Api();
        const provider = OtcommerceMarketplace.poizon;
        await _mount(
          tester,
          api,
          postDelivery: post,
          collection: OtcommerceCollection(
            provider: provider,
            category: post
                ? null
                : const OtcommerceCategory(
                    id: '123',
                    name: 'Рюкзаки',
                    provider: provider,
                  ),
            brand: post ? (id: 'nike-id', name: 'Nike') : null,
          ),
        );
        await tester.pump();
        final request = api.searches.single;
        expect(request.query['provider'], 'poizon');
        expect(request.query['q'], post ? 'Nike' : '');
        expect(request.query['categoryId'], post ? null : '123');
        expect(request.query['brandId'], post ? 'nike-id' : null);
        request.result.complete(page('Рюкзак Nike', 'poizon'));
        await tester.pumpAndSettle();
        expect(find.text('Рюкзак Nike'), findsWidgets);
        expect(tester.takeException(), isNull);
        await finish(tester);
      },
    );
  }

  testWidgets(
    'store facets apply on confirmation, keep options through empty pages and reset cleanly',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 680, boundary: boundary);
      await tester.enterText(find.byType(TextField), 'наушники');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        ...page('Спортивные наушники', '1688'),
        'ephemeral': true,
        'facets': facets,
      });
      await tester.pumpAndSettle();
      final original = api.searches.single.query;
      Future<void> tap(Finder button) async {
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
      }

      Finder group(String key) => find.byKey(ValueKey('filter-group-$key'));
      Finder option(String key) => find.byKey(ValueKey('filter-option-$key'));
      await tap(find.byTooltip('Фильтры'));
      expect(group(''), findsNothing);
      await _capture(tester, boundary, 'filters-all-320');
      expect(find.byKey(const ValueKey('filter-tmall')), findsNothing);
      await tap(find.byKey(const ValueKey('filter-provider-taobao')));
      await tap(find.byKey(const ValueKey('filter-tmall')));
      await tap(group(''));
      await tap(option('jbl-id'));
      await tap(group('color'));
      await _capture(tester, boundary, 'filters-options-320');
      await tap(option('v_black'));
      await tap(group('style'));
      await tap(option('v_full'));
      await _capture(tester, boundary, 'filters-picked-320');
      expect(api.searches, hasLength(1));
      await tap(find.text('Показать'));
      final filtered = api.searches.last.query;
      expect(filtered, {
        ...original,
        'provider': 'taobao',
        'tmallOnly': '1',
        'brandId': 'jbl-id',
        'properties': 'v_black,v_full',
      });
      api.searches.last.result.complete({
        ...page('Наушники JBL', 'taobao'),
        'hasMore': true,
        'nextCursor': 'filtered',
      });
      await tester.pump();
      await tester.pump();
      expect(api.searches.last.query, {...filtered, 'cursor': 'filtered'});
      api.searches.last.result.complete({'items': [], 'hasMore': false});
      await tester.pumpAndSettle();
      expect(find.text('Наушники JBL'), findsOneWidget);
      await _capture(tester, boundary, 'filters-results-320');
      await tap(find.byKey(const ValueKey('store-selected-options')));
      await tap(group('color'));
      await tap(option('v_white'));
      await tap(find.text('Показать'));
      expect(api.searches.last.query, {
        ...filtered,
        'properties': 'v_white,v_full',
      });
      api.searches.last.result.complete({'items': [], 'hasMore': false});
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Фильтры'));
      expect(find.text('Белый'), findsOneWidget);
      await tap(group(''));
      expect(find.text('Sony'), findsOneWidget);
      await tap(option('sony-id'));
      await tap(find.byTooltip('Убрать Цвет'));
      await tap(find.text('Сбросить').last);
      expect(group('color'), findsNothing);
      await tap(find.text('Показать').last);
      expect(api.searches.last.query, original);
      api.searches.last.result.complete(page('Общая выдача', '1688'));
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Фильтры'));
      await tap(find.byKey(const ValueKey('filter-provider-taobao')));
      expect(group('color'), findsOneWidget);
      expect(find.text('Sony'), findsNothing);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'store facets in Chinese work with a category and clear on the next query',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(
        tester,
        api,
        height: 650,
        boundary: boundary,
        locale: const Locale('zh'),
      );
      final field = find.byType(TextField);
      await tester.enterText(field, '耳机');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [],
        'hasMore': false,
        'categorySuggestions': categories,
      });
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(suggestion));
      await tester.pump();
      api.searches.last.result.complete({
        ...page('蓝牙耳机', 'taobao'),
        'facets': [
          {
            'provider': 'taobao',
            'brands': [
              for (var i = 0; i < 20; i++) {'id': 'b$i', 'name': '品牌 $i'},
            ],
            'properties': [
              {
                'id': 'color',
                'name': '颜色',
                'values': [
                  {'id': 'black', 'name': '黑色'},
                ],
              },
            ],
          },
        ],
      });
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('筛选'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('品牌'));
      await tester.pumpAndSettle();
      await tester.enterText(field.last, '19');
      await tester.pumpAndSettle();
      expect(find.text('品牌 0'), findsNothing);
      await tester.tap(find.text('品牌 19'));
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'filters-zh-320');
      await tester.tap(find.text('查看商品'));
      await tester.pumpAndSettle();
      expect(api.searches.last.query['categoryId'], '50005050');
      expect(api.searches.last.query['brandId'], 'b19');
      expect(api.searches.last.query['provider'], 'taobao');
      api.searches.last.result.complete(page('蓝牙耳机', 'taobao'));
      await tester.pumpAndSettle();
      await tester.enterText(field, '跑鞋');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.last.query['categoryId'], isNull);
      expect(api.searches.last.query['brandId'], isNull);
      expect(api.searches.last.query['provider'], 'all');
      api.searches.last.result.complete(page('跑鞋', '1688'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'quiet continuation preserves previous cards through incomplete empty retries',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 680, boundary: boundary);
      await tester.enterText(find.byType(TextField), 'наушники');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        ...page('Наушники', '1688'),
        'partial': true,
      });
      await tester.pumpAndSettle();
      expect(find.textContaining('частично'), findsNothing);
      await tester.tap(find.text('Показать ещё'));
      await tester.pump();
      api.searches.last.result.complete({'items': [], 'partial': true});
      await tester.pumpAndSettle();
      expect(find.text('Наушники'), findsOneWidget);
      expect(find.text('Показать ещё'), findsOneWidget);
      expect(api.searches, hasLength(2));
      await _capture(tester, boundary, 'quiet-continue-320');
      await finish(tester);
    },
  );

  testWidgets(
    'unfocused store search shows the beginning and restores the editing caret',
    (tester) async {
      final api = _Api();
      await _mount(tester, api, height: 620);
      final field = find.byType(TextField);
      const query = 'беспроводные наушники для спорта';
      await tester.enterText(field, query);
      final controller = tester.widget<TextField>(field).controller!;
      const selection = TextSelection.collapsed(offset: 19);
      controller.selection = selection;
      await tester.pumpAndSettle();
      RenderEditable render() => tester
          .state<EditableTextState>(find.byType(EditableText))
          .renderEditable;
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(
        render().getLocalRectForCaret(const TextPosition(offset: 0)).left,
        greaterThanOrEqualTo(0),
      );
      expect(controller.text, query);
      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      expect(controller.selection, selection);
      expect(
        render().getLocalRectForCaret(selection.extent).left,
        inInclusiveRange(0, render().size.width),
      );
      api.searches.single.result.complete(page('Наушники', '1688'));
      await tester.pumpAndSettle();
      await finish(tester);
    },
  );

  testWidgets(
    'category refinement on a larger phone shows the selected products',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, width: 430, height: 860, boundary: boundary);
      await tester.enterText(find.byType(TextField), 'наушники');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [
          product('Спортивные наушники'),
          product('Наушники с микрофоном', provider: 'taobao'),
        ],
        'hasMore': false,
        'categorySuggestions': categories,
      });
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'store-search-categories-430');
      await tester.tap(find.byKey(suggestion));
      await tester.pump();
      api.searches.last.result.complete({
        'items': [
          product('Наушники Bluetooth', provider: 'taobao'),
          {
            ...product('Беспроводная гарнитура', provider: 'taobao'),
            'id': '124',
          },
        ],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.text('Наушники Bluetooth'), findsOneWidget);
      expect(find.text('Беспроводная гарнитура'), findsOneWidget);
      await _capture(tester, boundary, 'store-search-category-selected-430');
      await finish(tester);
    },
  );

  testWidgets(
    'category refinement preserves text, prices and sort and drops stale cursors',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 620, boundary: boundary);
      const query = 'беспроводные наушники';
      await tester.enterText(find.byType(TextField), query);
      await tester.tap(find.byTooltip('Фильтры'));
      await tester.pumpAndSettle();
      for (final (label, amount) in [('От', '100'), ('До', '2000')]) {
        await tester.enterText(
          find.byWidgetPredicate(
            (w) => w is TextField && w.decoration?.labelText == label,
          ),
          amount,
        );
        await tester.pump();
      }
      await tester.tap(find.text('Показать'));
      await tester.pump();
      api.searches.single.result.complete(page('Товар', '1688'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Сортировка'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сначала дешевле'));
      await tester.pump();
      final original = api.searches.last.query;
      expect(original['q'], query);
      expect(original['provider'], 'all');
      expect(original['sort'], 'price');
      expect(original['minPriceRub'], '100.00');
      expect(original['maxPriceRub'], '2000.00');
      api.searches.last.result.complete({
        ...page('Наушники с микрофоном', '1688'),
        'categorySuggestions': categories,
        'ephemeral': true,
        'hasMore': true,
        'nextCursor': 'original',
      });
      await tester.pumpAndSettle();
      final old = api.searches.last;
      expect(old.query['cursor'], 'original');
      expect(old.query['categoryId'], isNull);
      expect(find.text('Taobao · Bluetooth-наушники'), findsOneWidget);
      expect(find.text('1688 · Наушники'), findsOneWidget);
      await _capture(tester, boundary, 'store-search-categories-320');
      expect(
        tester.getTopLeft(find.byKey(suggestion)).dx,
        greaterThanOrEqualTo(0),
      );
      await tester.tap(find.byKey(suggestion));
      await tester.pump();
      expect(api.searches.last.query, {
        ...original,
        'provider': 'taobao',
        'categoryId': '50005050',
      });
      old.result.complete(page('Старое продолжение', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Старое продолжение'), findsNothing);
      api.searches.last.result.complete({
        'items': [],
        'hasMore': false,
        'categorySuggestions': categories,
      });
      await tester.pumpAndSettle();
      expect(find.text('1688 · Наушники'), findsNothing);
      expect(find.text('Товары не найдены'), findsOneWidget);
      expect(
        find.byTooltip('Снять уточнение · Taobao · Bluetooth-наушники'),
        findsOneWidget,
      );
      expect(find.text('Изменить запрос'), findsOneWidget);
      expect(find.text('Искать на всех площадках'), findsNothing);
      await _capture(tester, boundary, 'store-search-category-selected-320');
      await tester.tap(find.text('Убрать категорию'));
      await tester.pump();
      expect(api.searches.last.query, original);
      api.searches.last.result.complete(page('Все площадки', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Все площадки'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'a category refinement can be cleared mid-flight on a single marketplace in Chinese',
    (tester) async {
      final api = _Api();
      await _mount(tester, api, height: 620, locale: const Locale('zh'));
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '耳机');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      final original = api.searches.single.query;
      expect(original['provider'], 'taobao');
      final name = '蓝牙耳机' * 20;
      api.searches.single.result.complete({
        'items': [],
        'hasMore': false,
        'ephemeral': true,
        'categorySuggestions': [
          {...categories.first, 'name': name},
          categories.last,
        ],
      });
      await tester.pumpAndSettle();
      expect(find.text('未找到商品'), findsOneWidget);
      expect(find.text(name), findsOneWidget);
      expect(find.text('Наушники'), findsNothing);
      await tester.tap(find.byKey(suggestion));
      await tester.pump();
      final refined = api.searches.last;
      expect(refined.query, {...original, 'categoryId': '50005050'});
      expect(find.byTooltip('清除分类筛选 · $name'), findsOneWidget);
      await tester.tap(find.byKey(suggestion));
      await tester.pump();
      expect(api.searches, hasLength(3));
      expect(api.searches.last.query, original);
      api.searches.last.result.complete(page('原始结果', 'taobao'));
      await tester.pumpAndSettle();
      refined.result.complete(page('旧结果', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('原始结果'), findsOneWidget);
      expect(find.text('旧结果'), findsNothing);
      expect(find.byKey(suggestion), findsNothing);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'category suggestions can arrive later and never narrow the next text search',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 620, boundary: boundary);
      final field = find.byType(TextField);
      await tester.enterText(field, 'беспроводные наушники');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [],
        'hasMore': true,
        'nextCursor': 'next',
      });
      await tester.pumpAndSettle();
      expect(find.byKey(suggestion), findsNothing);
      api.searches.last.result.complete({
        'items': [],
        'hasMore': false,
        'categorySuggestions': categories,
      });
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'store-search-categories-empty-320');
      await tester.drag(find.byKey(suggestion), const Offset(-170, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(secondSuggestion));
      await tester.pump();
      expect(api.searches.last.query['provider'], '1688');
      expect(api.searches.last.query['categoryId'], '82');
      api.searches.last.result.complete(page('Гарнитура', '1688'));
      await tester.pumpAndSettle();
      await tester.enterText(field, 'настольная лампа');
      await tester.pump();
      expect(find.byKey(secondSuggestion), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.last.query['provider'], 'all');
      expect(api.searches.last.query['categoryId'], isNull);
      expect(api.searches.last.query['q'], 'настольная лампа');
      api.searches.last.result.complete(page('Лампа', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Лампа'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'refining a text search pauses the next page and keeps focus and cursor',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 620, boundary: boundary);
      final field = find.byType(TextField);
      await tester.enterText(field, 'фонарь на велосипед');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.text('Товары не найдены'), findsNothing);
      await _capture(tester, boundary, 'store-search-start-320');
      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      api.searches.single.result.complete({
        'items': [],
        'pendingProviders': ['1688'],
        'hasMore': true,
        'nextCursor': 'resume-here',
      });
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      expect(api.searches, hasLength(1));
      expect(find.text('Продолжить поиск'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches, hasLength(2));
      expect(api.searches.last.query, {
        ...api.searches.first.query,
        'cursor': 'resume-here',
      });
      api.searches.last.result.complete(page('Фонарь', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Фонарь'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'a new text draft in Chinese blocks old paging and submits once with the keyboard open',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(
        tester,
        api,
        height: 620,
        boundary: boundary,
        locale: const Locale('zh'),
      );
      final field = find.byType(TextField);
      await tester.enterText(field, '鞋子');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      expect(find.byType(AppSkeleton), findsWidgets);
      await tester.enterText(field, '跑步鞋');
      await tester.pump();
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      addTearDown(tester.view.resetViewInsets);
      api.searches.single.result.complete({
        'items': [],
        'hasMore': true,
        'nextCursor': 'old',
      });
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(1));
      expect(find.text('关键词已修改'), findsNothing);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      final submit = find.widgetWithText(OutlinedButton, '搜索');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'store-search-edit-zh-320');
      await tester.tap(submit);
      tester.view.resetViewInsets();
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(2));
      expect(api.searches.last.query['q'], '跑步鞋');
      expect(api.searches.last.query['cursor'], isNull);
      api.searches.last.result.complete(page('新鞋', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('新鞋'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'late text search cannot replace a new query or trigger its old continuation',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      for (final query in ['шлем', 'перчатки', 'перчатки ']) {
        await tester.enterText(find.byType(TextField), query);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();
      }
      expect(api.searches, hasLength(2));
      api.searches.last.result.complete(page('Новые перчатки', 'taobao'));
      await tester.pumpAndSettle();
      api.searches.first.result.complete({
        ...page('Старый шлем', '1688'),
        'hasMore': true,
        'nextCursor': 'obsolete',
      });
      await tester.pumpAndSettle();
      expect(find.text('Новые перчатки'), findsOneWidget);
      expect(find.text('Старый шлем'), findsNothing);
      expect(api.searches, hasLength(2));
      await finish(tester);
    },
  );

  testWidgets(
    'a timeout on the next page keeps the visible items and retries the cursor',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.enterText(find.byType(TextField), 'рюкзак');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        ...page('Первый рюкзак', '1688'),
        'hasMore': true,
        'nextCursor': 'next',
        'pendingProviders': ['taobao'],
      });
      await tester.pump();
      await tester.pump();
      expect(api.searches.last.query['cursor'], 'next');
      expect(find.text('Первый рюкзак'), findsOneWidget);
      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
      expect(find.text('Превышено время ожидания'), findsNothing);
      expect(find.text('Первый рюкзак'), findsOneWidget);
      await tester.tap(find.text('Показать ещё'));
      await tester.pump();
      expect(api.searches, hasLength(3));
      expect(api.searches.last.query, api.searches[1].query);
      api.searches.last.result.complete(page('Второй рюкзак', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Первый рюкзак'), findsOneWidget);
      expect(find.text('Второй рюкзак'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'a small ephemeral first page stays on screen while the next page loads automatically',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 620, boundary: boundary);
      await tester.enterText(find.byType(TextField), 'будильник');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [
          product('Будильник'),
          {...product('Часы'), 'id': '124'},
        ],
        'ephemeral': true,
        'hasMore': true,
        'nextCursor': 'live',
      });
      await tester.pump();
      await tester.pump();
      expect(api.searches, hasLength(2));
      expect(api.searches.last.query['cursor'], 'live');
      expect(find.text('Будильник'), findsOneWidget);
      expect(find.text('Часы'), findsOneWidget);
      await _capture(tester, boundary, 'store-search-early-320');
      api.searches.last.result.complete(page('Световой будильник', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Будильник'), findsOneWidget);
      expect(find.text('Часы'), findsOneWidget);
      expect(find.text('Световой будильник'), findsOneWidget);
      await finish(tester);
    },
  );

  Future<_Api> pausedFour(
    WidgetTester tester,
    TargetPlatform platform, {
    double height = 956,
  }) async {
    final api = _Api();
    await _mount(
      tester,
      api,
      width: 440,
      height: height,
      theme: ThemeData(platform: platform, fontFamily: 'Gilroy'),
    );
    await tester.enterText(find.byType(TextField), 'машинка для барби');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    for (final (ids, cursor) in [
      ([1, 2, 3], 'preview'),
      ([4], 'after-four'),
      (<int>[], 'paused'),
    ]) {
      api.searches.last.result.complete({
        'items': [
          for (final id in ids) {...product('Товар $id'), 'id': '$id'},
        ],
        if (ids.length == 3) 'ephemeral': true,
        if (ids.isEmpty) 'autoContinue': false,
        'hasMore': true,
        'nextCursor': cursor,
      });
      await tester.pump();
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(api.searches.map((request) => request.query['cursor']), [
      null,
      'preview',
      'after-four',
    ]);
    // On compact screens the second row is built only after scrolling.
    expect(
      tester
          .widget<SliverGrid>(find.byType(SliverGrid))
          .delegate
          .estimatedChildCount,
      4,
    );
    return api;
  }

  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'paused grid follows a fling that reaches the edge after release ($platform)',
      (tester) async {
        final api = await pausedFour(tester, platform, height: 620);
        final grid = find.byType(CustomScrollView);
        final position = tester
            .widget<CustomScrollView>(grid)
            .controller!
            .position;
        // Lay out the footer before measuring the final scroll extent.
        position.jumpTo(position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(find.text('Товар 4'), findsOneWidget);
        expect(position.maxScrollExtent, greaterThan(200));
        position.jumpTo(position.maxScrollExtent - 200);
        await tester.pumpAndSettle();
        await tester.fling(grid, const Offset(0, -120), 1400);
        expect(position.extentAfter, closeTo(80, 5));
        expect(api.searches, hasLength(3));
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(4));
        expect(api.searches.last.query['cursor'], 'paused');
        api.searches.last.result.complete(page('Товар 5', 'taobao'));
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(4));
        expect(find.text('Товар 5'), findsOneWidget);
        await finish(tester);
      },
    );

    testWidgets(
      'phone loads past four results after a drag with taller photos ($platform)',
      (tester) async {
        final api = await pausedFour(tester, platform);
        final grid = find.byType(CustomScrollView);
        expect(find.text('Товар 4'), findsOneWidget);
        await tester.drag(grid, const Offset(0, -220));
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(4));
        expect(api.searches.last.query['cursor'], 'paused');
        api.searches.last.result.complete(page('Товар 5', 'taobao'));
        await tester.pumpAndSettle();
        await tester.drag(grid, const Offset(0, -300));
        await tester.pumpAndSettle();
        expect(find.text('Товар 5').hitTestable(), findsOneWidget);
        await finish(tester);
      },
    );
    testWidgets(
      'paused 3+1 results resume once per new drag on a short grid ($platform)',
      (tester) async {
        final api = await pausedFour(tester, platform, height: 1080);
        expect(find.text('Товар 4'), findsOneWidget);
        final grid = find.byType(CustomScrollView);
        final position = tester
            .widget<CustomScrollView>(grid)
            .controller!
            .position;
        expect(position.maxScrollExtent, 0);
        expect(
          position.physics.toString(),
          contains(
            platform == TargetPlatform.iOS
                ? 'BouncingScrollPhysics'
                : 'ClampingScrollPhysics',
          ),
        );
        expect(find.text('Показать ещё'), findsOneWidget);
        await tester.showKeyboard(find.byType(TextField));
        tester.view.viewInsets = const FakeViewPadding(bottom: 350);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpAndSettle();
        FocusManager.instance.primaryFocus?.unfocus();
        tester.view.resetViewInsets();
        await tester.pumpAndSettle();
        await tester.drag(grid, const Offset(0, 50));
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(3));
        final gesture = await tester.startGesture(tester.getCenter(grid));
        await gesture.moveBy(const Offset(0, -30));
        await gesture.moveBy(const Offset(0, -90));
        await tester.pump();
        await gesture.moveBy(const Offset(0, -100));
        await tester.pump();
        expect(api.searches, hasLength(3));
        await gesture.up();
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(4));
        expect(api.searches.last.query, {
          ...api.searches.first.query,
          'cursor': 'paused',
        });
        api.searches.last.result.complete({
          'items': [],
          'autoContinue': false,
          'hasMore': true,
          'nextCursor': 'paused-again',
        });
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(4));
        expect(find.text('Показать ещё'), findsOneWidget);
        await tester.drag(grid, const Offset(0, -130));
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(5));
        expect(api.searches.last.query['cursor'], 'paused-again');
        api.searches.last.result.complete(page('Товар 5', 'taobao'));
        await tester.pumpAndSettle();
        expect(find.text('Товар 1'), findsOneWidget);
        expect(find.text('Товар 5'), findsOneWidget);
        expect(find.text('Показать ещё'), findsNothing);
        expect(api.searches, hasLength(5));
        await finish(tester);
      },
    );
  }

  testWidgets(
    'paused grid resumes a local autoContinue limit only on a new forward drag',
    (tester) async {
      final api = _Api();
      await _mount(tester, api, width: 440, height: 956);
      await tester.enterText(find.byType(TextField), 'рюкзак');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      for (var i = 0; i <= 12; i++) {
        api.searches.last.result.complete({
          'items': [if (i == 0) product('Рюкзак')],
          if (i > 0) 'autoContinue': true,
          'hasMore': true,
          'nextCursor': 'cursor-$i',
        });
        await tester.pump();
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(13));
      expect(find.text('Показать ещё'), findsOneWidget);
      final grid = find.byType(CustomScrollView);
      final reversed = await tester.startGesture(tester.getCenter(grid));
      await reversed.moveBy(const Offset(0, -30));
      await reversed.moveBy(const Offset(0, -50));
      await reversed.moveBy(const Offset(0, 30));
      await reversed.up();
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(13));
      await tester.drag(grid, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(14));
      expect(api.searches.last.query, {
        ...api.searches.first.query,
        'cursor': 'cursor-12',
      });
      api.searches.last.result.complete(page('Рюкзак городской', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Рюкзак'), findsOneWidget);
      expect(find.text('Рюкзак городской'), findsOneWidget);
      expect(find.text('Показать ещё'), findsNothing);
      await finish(tester);
    },
  );

  testWidgets(
    'paused grid ignores programmatic scrolling and retains the cursor after a drag timeout',
    (tester) async {
      final api = await pausedFour(tester, TargetPlatform.android, height: 620);
      final grid = find.byType(CustomScrollView);
      final scroll = tester.widget<CustomScrollView>(grid).controller!;
      expect(scroll.position.maxScrollExtent, greaterThan(0));
      unawaited(
        scroll.animateTo(
          scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.linear,
        ),
      );
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(3));
      await tester.drag(grid, const Offset(0, -300));
      await tester.pump();
      expect(api.searches, hasLength(4));
      final query = api.searches.last.query;
      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
      await tester.drag(grid, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(4));
      expect(find.text('Товар 4'), findsOneWidget);
      await tester.tap(find.text('Показать ещё'));
      await tester.pump();
      expect(api.searches, hasLength(5));
      expect(api.searches.last.query, query);
      api.searches.last.result.complete(page('Товар 5', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Товар 5'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'paused grid ignores an edited draft and stale responses from a previous drag',
    (tester) async {
      final api = await pausedFour(tester, TargetPlatform.iOS);
      final grid = find.byType(CustomScrollView);
      final field = find.byType(TextField);
      await tester.enterText(field, 'другой запрос');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.drag(grid, const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(3));
      await tester.enterText(field, 'машинка для барби');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.drag(grid, const Offset(0, -240));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(4));
      final old = api.searches.last;
      await tester.enterText(field, 'телефон');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches, hasLength(5));
      expect(api.searches.last.query['cursor'], isNull);
      api.searches.last.result.complete(page('Телефон', '1688'));
      old.result.complete({
        ...page('Старый товар', 'taobao'),
        'hasMore': true,
        'nextCursor': 'obsolete',
      });
      await tester.pumpAndSettle();
      expect(find.text('Телефон'), findsOneWidget);
      expect(find.text('Старый товар'), findsNothing);
      expect(api.searches, hasLength(5));
      await finish(tester);
    },
  );

  testWidgets(
    'paused grid resumes after unchanged focus only with a fresh drag',
    (tester) async {
      final api = _Api();
      await _mount(tester, api, width: 440, height: 956);
      final field = find.byType(TextField);
      await tester.enterText(field, 'рюкзак');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      await tester.showKeyboard(field);
      await tester.pumpAndSettle();
      api.searches.single.result.complete({
        ...page('Рюкзак', '1688'),
        'hasMore': true,
        'nextCursor': 'after-focus',
      });
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(1));
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -170));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(2));
      expect(api.searches.last.query['cursor'], 'after-focus');
      api.searches.last.result.complete(page('Дорожный рюкзак', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Дорожный рюкзак'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'paused grid pull to refresh does not spend the continuation cursor',
    (tester) async {
      final api = await pausedFour(tester, TargetPlatform.android);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 400));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(api.searches, hasLength(4));
      expect(api.searches.last.query, api.searches.first.query);
      api.searches.last.result.complete(page('Обновлённый товар', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Обновлённый товар'), findsOneWidget);
      expect(api.searches, hasLength(4));
      await finish(tester);
    },
  );

  testWidgets(
    'submitting the same pending query continues after visible products',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      final field = find.byType(TextField);
      await tester.enterText(field, 'вентилятор');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      for (var index = 0; index < 4; index++) {
        api.searches.last.result.complete({
          'items': [if (index == 0) product('Настольный вентилятор')],
          'pendingProviders': ['taobao'],
          'hasMore': true,
          'nextCursor': 'more-$index',
        });
        await tester.pump();
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(4));
      expect(find.text('Показать ещё'), findsOneWidget);
      await tester.enterText(field, 'вентилятор');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.last.query['cursor'], 'more-3');
      expect(find.text('Настольный вентилятор'), findsOneWidget);
      api.searches.last.result.complete(page('Напольный вентилятор', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Настольный вентилятор'), findsOneWidget);
      expect(find.text('Напольный вентилятор'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'a pending text search without a cursor can retry, never reports no results',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.enterText(find.byType(TextField), 'платье');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [],
        'pendingProviders': ['taobao'],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.text('Товары не найдены'), findsNothing);
      expect(find.text('Не удалось загрузить товары'), findsOneWidget);
      await tester.tap(find.text('Повторить'));
      await tester.pump();
      expect(api.searches.last.query, api.searches.first.query);
      api.searches.last.result.complete(page('Платье', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Платье'), findsOneWidget);
      await finish(tester);
    },
  );

  testWidgets(
    'autoContinue reaches the fifth page after expired-only results and keeps visible cards',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, height: 620, boundary: boundary);
      await tester.enterText(find.byType(TextField), 'машинка для барби');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      final original = api.searches.single.query;
      for (var i = 1; i <= 9; i++) {
        final cursor = 'next-$i';
        api.searches.last.result.complete({
          'items': [
            if (i == 5)
              product('Кабриолет для Барби')
            else
              {...product('Устаревшая карточка'), 'expired': true},
          ],
          if (i == 1)
            'categorySuggestions': [
              {'provider': '1688', 'id': '1234', 'name': 'Транспорт для кукол'},
            ],
          'autoContinue': i != 5,
          'nextCursor': cursor,
          'hasMore': true,
        });
        await tester.pump();
        await tester.pump();
        expect(api.searches, hasLength(i + 1));
        expect(api.searches.last.query, {...original, 'cursor': cursor});
        expect(find.text('Устаревшая карточка'), findsNothing);
        expect(find.text('Продолжить поиск'), findsNothing);
        expect(find.text('Товары не найдены'), findsNothing);
        if (i >= 5) expect(find.text('Кабриолет для Барби'), findsOneWidget);
      }
      api.searches.last.result.complete(page('Автомобиль для кукол', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Кабриолет для Барби'), findsOneWidget);
      expect(find.text('Автомобиль для кукол'), findsOneWidget);
      expect(find.text('1688 · Транспорт для кукол'), findsOneWidget);
      await _capture(tester, boundary, 'store-search-found-320');
      await finish(tester);
    },
  );

  testWidgets('autoContinue is bounded and a different search starts fresh', (
    tester,
  ) async {
    final api = _Api();
    await _mount(tester, api);
    await tester.enterText(find.byType(TextField), 'рюкзак');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    for (var i = 1; i <= 13; i++) {
      api.searches.last.result.complete({
        'items': [],
        'autoContinue': true,
        'hasMore': true,
        'nextCursor': 'page-$i',
      });
      await tester.pump();
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(api.searches, hasLength(13));
    expect(find.text('Товары не найдены'), findsNothing);
    expect(find.text('Продолжить поиск'), findsNothing);
    expect(find.text('Показать ещё'), findsNothing);
    await tester.tap(find.text('Изменить запрос'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'спортивный рюкзак');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(api.searches.last.query['cursor'], isNull);
    api.searches.last.result.complete({
      'items': [],
      'pendingProviders': ['taobao'],
      'autoContinue': true,
      'hasMore': true,
      'nextCursor': 'resume',
    });
    await tester.pump();
    await tester.pump();
    expect(api.searches, hasLength(15));
    expect(api.searches.last.query['cursor'], 'resume');
    api.searches.last.result.complete(page('Спортивный рюкзак', 'taobao'));
    await tester.pumpAndSettle();
    expect(find.text('Спортивный рюкзак'), findsOneWidget);
    await finish(tester);
  });

  for (final single in [true, false]) {
    testWidgets(
      'empty search broadens only to another allowed marketplace (single: $single)',
      (tester) async {
        final api = _Api();
        final boundary = GlobalKey();
        await _mount(
          tester,
          api,
          height: 620,
          boundary: boundary,
          availableProviders: {'1688', if (!single) 'taobao'},
        );
        await tester.tap(
          find.byKey(const ValueKey('store-provider-alibaba1688')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'машинка для барби');
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pump();
        final original = api.searches.single.query;
        expect(original['provider'], '1688');
        api.searches.single.result.complete({
          'items': [],
          'hasMore': true,
          'autoContinue': false,
          'nextCursor': 'stop',
        });
        await tester.pumpAndSettle();
        expect(api.searches, hasLength(1));
        expect(find.text('Изменить запрос'), findsOneWidget);
        final all = find.text('Искать на всех площадках');
        if (single) {
          expect(all, findsNothing);
        } else {
          await _capture(tester, boundary, 'store-search-all-320');
          await tester.tap(all);
          await tester.pump();
          expect(api.searches.last.query, {...original, 'provider': 'all'});
          api.searches.last.result.complete(page('Кабриолет', 'taobao'));
          await tester.pumpAndSettle();
          expect(find.text('Кабриолет'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
        await finish(tester);
      },
    );
  }

  testWidgets(
    'legacy pending pages stop after three and keep the query editable',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(tester, api, width: 320, height: 620, boundary: boundary);
      await tester.enterText(find.byType(TextField), 'кабриолет для барби');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      for (final token in ['one', 'two', 'three']) {
        api.searches.last.result.complete({
          'items': [],
          'partial': false,
          'pendingProviders': ['taobao'],
          'hasMore': true,
          'nextCursor': token,
        });
        await tester.pump();
        await tester.pump();
        if (token != 'three') {
          expect(find.text('Ждём ответ от Taobao…'), findsNothing);
          expect(find.byType(AppSkeleton), findsWidgets);
        }
        if (token == 'two') {
          await tester.pump(const Duration(milliseconds: 350));
          await _capture(tester, boundary, 'store-search-waiting-320');
        }
      }
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(3));
      expect(find.text('Поиск ещё не завершён'), findsNothing);
      expect(find.text('Товары не найдены'), findsNothing);
      expect(find.text('Показать ещё'), findsNothing);
      await tester.ensureVisible(find.text('Изменить запрос'));
      await _capture(tester, boundary, 'store-search-refine-320');
      await tester.tap(find.text('Изменить запрос'));
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.focusNode!.hasFocus, isTrue);
      expect(field.controller!.text, 'кабриолет для барби');
      expect(api.searches, hasLength(3));
      expect(find.text('Продолжить поиск'), findsNothing);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches, hasLength(4));
      expect(api.searches.last.query['cursor'], 'three');
      api.searches.last.result.complete({
        'items': [
          {...product('Кабриолет для Барби', provider: 'taobao'), 'id': '124'},
          {...product('Авто для кукол'), 'searchMatch': 'alternative'},
        ],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.text('Похожий товар'), findsOneWidget);
      expect(find.text('Кабриолет для Барби'), findsOneWidget);
      await _capture(tester, boundary, 'store-search-alternative-320');
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

  testWidgets(
    'empty incomplete results can retry in Chinese without provider diagnostics',
    (tester) async {
      final api = _Api();
      await _mount(
        tester,
        api,
        width: 390,
        height: 844,
        locale: const Locale('zh'),
      );
      await tester.enterText(find.byType(TextField), '玩具汽车');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      final first = api.searches.single.query;
      api.searches.single.result.complete({
        'items': [],
        'hasMore': false,
        'partial': true,
        'retryFromStart': true,
        'unavailableProviders': [
          {'provider': 'taobao', 'reason': 'search_timeout'},
        ],
      });
      await tester.pumpAndSettle();
      expect(find.text('Taobao 暂未响应，请重试。'), findsNothing);
      expect(find.text('商品加载失败'), findsOneWidget);
      expect(find.text('未找到商品'), findsNothing);
      await tester.tap(find.text('重试'));
      await tester.pump();
      expect(api.searches, hasLength(2));
      expect(api.searches.last.query, first);
      api.searches.last.result.complete({
        'items': [
          {...product('汽车'), 'searchMatch': 'alternative'},
        ],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.text('相似商品'), findsOneWidget);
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

  testWidgets(
    'hung text search stops and late response cannot replace the retry',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      const query = 'Машика для барби';
      await tester.enterText(find.byType(TextField), query);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches.single.query['q'], query);
      await tester.pump(const Duration(seconds: 20));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить товары'), findsOneWidget);
      expect(find.text(query), findsOneWidget);
      await tester.ensureVisible(find.text('Повторить').last);
      await tester.tap(find.text('Повторить').last);
      await tester.pump();
      expect(api.searches, hasLength(2));
      api.searches.last.result.complete(page('Машинка для Барби', '1688'));
      await tester.pumpAndSettle();
      api.searches.first.result.complete(page('Опоздавший ответ', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('Машинка для Барби'), findsOneWidget);
      expect(find.text('Опоздавший ответ'), findsNothing);
      await finish(tester);
    },
  );

  testWidgets(
    'incomplete empty text page provides a retry, not a false no-results state',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.enterText(find.byType(TextField), 'Машика для барби');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [],
        'hasMore': false,
        'partial': true,
      });
      await tester.pumpAndSettle();
      expect(find.text('Товары не найдены'), findsNothing);
      expect(find.text('Результаты загружены частично'), findsNothing);
      expect(find.text('Не удалось загрузить товары'), findsOneWidget);
      expect(find.text('Не все площадки ответили'), findsNothing);
      await finish(tester);
    },
  );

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
    expect(find.text('Ищем на следующих страницах…'), findsNothing);
    expect(find.byType(AppSkeleton), findsWidgets);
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
    expect(find.text('Ищем на следующих страницах…'), findsNothing);
    expect(find.text('Пока нет подходящих товаров'), findsNothing);
    expect(find.text('Продолжить поиск'), findsNothing);
    await tester.tap(find.text('Изменить запрос'));
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(api.searches.last.query['cursor'], 'search-third');
    api.searches.last.result.complete(page('Доступная сумка', '1688'));
    await tester.pumpAndSettle();
    expect(find.text('Доступная сумка'), findsOneWidget);
    expect(find.text('Просроченная сумка'), findsNothing);
    await finish(tester);
  });

  testWidgets(
    'sparse search keeps the query and resumes the cursor on a small ZH screen',
    (tester) async {
      final api = _Api();
      final boundary = GlobalKey();
      await _mount(
        tester,
        api,
        width: 320,
        height: 620,
        boundary: boundary,
        locale: const Locale('zh'),
      );
      await tester.enterText(find.byType(TextField), '芭比娃娃跑车');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      for (final cursor in ['one', 'two']) {
        api.searches.last.result.complete({
          'items': [],
          'hasMore': true,
          'nextCursor': cursor,
        });
        await tester.pump();
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('暂未找到合适的商品'), findsNothing);
      expect(find.text('未找到商品'), findsNothing);
      expect(find.text('加载更多'), findsNothing);
      final more = find.text('继续搜索');
      expect(more, findsNothing);
      await tester.ensureVisible(find.text('修改关键词'));
      await tester.pumpAndSettle();
      await _capture(tester, boundary, 'store-search-refine-zh-320');
      await tester.tap(find.text('修改关键词'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
        isTrue,
      );
      expect(api.searches, hasLength(2));
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      expect(api.searches, hasLength(3));
      expect(api.searches.last.query['cursor'], 'two');
      expect(api.searches.last.query['q'], '芭比娃娃跑车');
      api.searches.last.result.complete(page('芭比汽车', '1688'));
      await tester.pumpAndSettle();
      expect(find.text('芭比汽车'), findsOneWidget);
      expect(more, findsNothing);
      expect(tester.takeException(), isNull);
      await finish(tester);
    },
  );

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

  for (final zh in [false, true]) {
    testWidgets(
      'empty Poizon feed keeps paging and broadens only on request (zh: $zh)',
      (tester) async {
        final api = _Api()
          ..paginateFeed = true
          ..emptyStorefront = true;
        final boundary = GlobalKey();
        await _mount(
          tester,
          api,
          width: zh ? 320 : 440,
          height: zh ? 720 : 956,
          fullShell: true,
          // Use the test harness's CJK fallback on the headless engine.
          theme: zh
              ? null
              : AppTheme.lightWithColors(
                  BrandColors.fromHex(null, null, themePreset: 4),
                  style: AppInterfaceStyle.bubble,
                ),
          locale: Locale(zh ? 'zh' : 'ru'),
          availableProviders: zh ? {'poizon'} : {'poizon', '1688'},
          boundary: boundary,
        );
        await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
        await tester.pump();
        final initialReads = api.allFeedCalls.length;
        for (final cursor in ['one', 'two']) {
          expect(api.feedCalls.last.query['provider'], 'poizon');
          api.feedCalls.last.result.complete({
            'items': [
              {...product('Expired', provider: 'poizon'), 'expired': true},
            ],
            'hasMore': true,
            'nextCursor': cursor,
          });
          await tester.pumpAndSettle();
        }
        expect(api.feedCalls, hasLength(2));
        expect(api.allFeedCalls, hasLength(initialReads));
        expect(find.text('Expired'), findsNothing);
        expect(
          find.text(zh ? '浏览 Poizon 下一页' : 'Следующая страница Poizon'),
          findsOneWidget,
        );
        expect(
          find.text(
            zh ? 'Poizon 精选暂时没有商品' : 'В подборке Poizon пока нет товаров',
          ),
          findsOneWidget,
        );
        await _capture(
          tester,
          boundary,
          zh ? 'poizon-zh-320' : 'poizon-ru-440',
        );
        if (zh) {
          expect(find.text('所有平台'), findsNothing);
          await tester.tap(find.byType(OtcommerceContinueBrowsing));
          await tester.pump();
          expect(api.feedCalls.last.query['cursor'], 'two');
          api.feedCalls.last.result.complete(page('New item', 'poizon'));
          await tester.pumpAndSettle();
          expect(find.text('New item'), findsOneWidget);
          expect(find.text('Poizon 精选暂时没有商品'), findsNothing);
        } else {
          await tester.tap(find.text('Все площадки'));
          await tester.pumpAndSettle();
          expect(find.text('Popular fixture'), findsOneWidget);
          expect(find.text('В подборке Poizon пока нет товаров'), findsNothing);
        }
        expect(tester.takeException(), isNull);
        await finish(tester);
      },
    );
  }

  group('provider maintenance', () {
    const notice = ValueKey('store-provider-maintenance');
    for (final (zh, post) in [(false, false), (true, false), (false, true)]) {
      testWidgets(
        'stops the feed and keeps navigation (zh: $zh, POST: $post)',
        (tester) async {
          final api = _Api()
            ..paginateFeed = true
            ..emptyStorefront = true;
          final boundary = GlobalKey();
          await _mount(
            tester,
            api,
            width: zh ? 320 : 440,
            height: zh ? 720 : 956,
            fullShell: !post,
            postDelivery: post,
            theme: zh
                ? null
                : AppTheme.lightWithColors(
                    BrandColors.fromHex(null, null, themePreset: 4),
                    style: AppInterfaceStyle.bubble,
                  ),
            locale: Locale(zh ? 'zh' : 'ru'),
            availableProviders: zh ? {'poizon'} : {'poizon', '1688', 'taobao'},
            boundary: boundary,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
          await tester.pump();
          api.feedCalls.single.result.complete({
            'items': [],
            'maintenanceProviders': ['poizon'],
            'hasMore': false,
          });
          await tester.pumpAndSettle();
          expect(find.byKey(notice), findsOneWidget);
          expect(
            find.text(
              zh ? 'Poizon 正在维护中' : 'На Poizon ведутся технические работы',
            ),
            findsOneWidget,
          );
          expect(find.byType(TextField), findsNothing);
          expect(find.byTooltip(zh ? '筛选' : 'Фильтры'), findsNothing);
          expect(find.byType(OtcommerceContinueBrowsing), findsNothing);
          expect(
            find.byKey(const ValueKey('store-provider-all')),
            zh ? findsNothing : findsOneWidget,
          );
          expect(find.text(zh ? '重试' : 'Повторить'), findsNothing);
          expect(api.feedCalls, hasLength(1));
          if (post) {
            expect(find.text('Заказы'), findsOneWidget);
            expect(find.text('Корзина'), findsOneWidget);
          }
          await _capture(
            tester,
            boundary,
            zh
                ? 'maintenance-zh-320'
                : post
                ? 'maintenance-post-ru-440'
                : 'maintenance-ru-440',
          );
          if (zh) {
            expect(find.text('所有平台'), findsNothing);
            final refresh = tester
                .widget<AppRefreshIndicator>(find.byType(AppRefreshIndicator))
                .onRefresh();
            await tester.pump();
            expect(api.feedCalls, hasLength(2));
            expect(api.feedCalls.last.query['cursor'], isNull);
            api.feedCalls.last.result.complete(page('New item', 'poizon'));
            await refresh;
            await tester.pumpAndSettle();
            expect(find.text('New item'), findsOneWidget);
          } else {
            await tester.tap(find.text('Все площадки'));
            await tester.pumpAndSettle();
            expect(find.text('Popular fixture'), findsOneWidget);
          }
          expect(find.byKey(notice), findsNothing);
          expect(find.byType(TextField), findsOneWidget);
          expect(tester.takeException(), isNull);
          await finish(tester);
        },
      );
    }

    testWidgets('preserves the query when switching to a working provider', (
      tester,
    ) async {
      final api = _Api()..emptyStorefront = true;
      await _mount(tester, api, availableProviders: {'taobao', '1688'});
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Nike');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pump();
      api.searches.single.result.complete({
        'items': [],
        'maintenanceProviders': ['taobao'],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsOneWidget);
      expect(find.text('На Taobao ведутся технические работы'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Изменить запрос'), findsNothing);
      expect(api.searches, hasLength(1));
      await tester.tap(
        find.byKey(const ValueKey('store-provider-alibaba1688')),
      );
      await tester.pump();
      expect(api.searches, hasLength(2));
      expect(api.searches.last.query['q'], 'Nike');
      expect(api.searches.last.query['provider'], '1688');
      api.searches.last.result.complete(page('Nike shoes', '1688'));
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsNothing);
      expect(find.text('Nike shoes'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Nike',
      );
      await finish(tester);
    });

    testWidgets(
      'keeps a confirmed notice while the mixed feed is still paging',
      (tester) async {
        final api = _Api()
          ..emptyStorefront = true
          ..paginateFeed = true
          ..paginateAllFeed = true;
        await _mount(
          tester,
          api,
          width: 440,
          height: 956,
          availableProviders: {'poizon', 'taobao', '1688'},
        );
        api.allFeedCalls.single.result.complete({
          'items': List.generate(
            24,
            (i) => {
              ...product('Item $i', provider: 'taobao'),
              'id': '${200 + i}',
            },
          ),
          'hasMore': true,
          'nextCursor': 'more',
        });
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
        await tester.pump();
        api.feedCalls.single.result.complete({
          'items': [],
          'maintenanceProviders': ['poizon'],
          'hasMore': false,
        });
        await tester.pumpAndSettle();
        await tester.tap(find.text('Все площадки'));
        await tester.pump();
        if (api.allFeedCalls.length > 1) {
          api.allFeedCalls.last.result.complete(
            await api.allFeedCalls.first.result.future,
          );
        }
        await tester.pumpAndSettle();
        final caption = find.text('На Poizon ведутся технические работы');
        expect(find.text('Item 0'), findsOneWidget);
        expect(find.byKey(notice), findsNothing);
        expect(caption, findsOneWidget);
        await tester.pump(const Duration(seconds: 61));
        expect(caption, findsNothing);
        expect(find.text('Item 0'), findsOneWidget);
        await finish(tester);
      },
    );

    testWidgets('keeps mixed results from healthy providers visible', (
      tester,
    ) async {
      final api = _Api()..paginateAllFeed = true;
      final container = await _mount(
        tester,
        api,
        availableProviders: {'poizon', 'taobao', '1688'},
      );
      api.allFeedCalls.single.result.complete({
        ...page('Taobao item', 'taobao'),
        'maintenanceProviders': ['poizon'],
      });
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsNothing);
      expect(find.text('Taobao item'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('На Poizon ведутся технические работы'), findsOneWidget);
      container.read(otcommerceCatalogOpenRequestProvider.notifier).open();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('category-provider-poizon')));
      await tester.pumpAndSettle();
      final sheet = find.byType(OtcommerceCategorySheet);
      expect(
        find.descendant(
          of: sheet,
          matching: find.text('На Poizon ведутся технические работы'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('category-poizon-10')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('category-provider-taobao')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-taobao-10')), findsOneWidget);
      Navigator.of(tester.element(sheet)).pop();
      await tester.pumpAndSettle();
      await finish(tester);
    });

    testWidgets('keeps a live featured product above an empty feed', (
      tester,
    ) async {
      final api = _Api()..paginateFeed = true;
      await _mount(tester, api, availableProviders: {'poizon', '1688'});
      await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
      await tester.pump();
      api.feedCalls.single.result.complete({
        'items': [],
        'maintenanceProviders': ['poizon'],
        'hasMore': false,
      });
      await tester.pumpAndSettle();
      expect(find.byKey(notice), findsNothing);
      expect(find.text('Popular fixture'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      await finish(tester);
    });

    testWidgets(
      'shows the affected marketplace for a photo and retains its token',
      (tester) async {
        final api = _Api()
          ..emptyStorefront = true
          ..photoPending = Completer<Map<String, dynamic>>();
        await _mount(
          tester,
          api,
          availableProviders: {'poizon', '1688'},
          picker: (_) async => _PhotoFixture(
            base64Decode(
              'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Поиск по фото'));
        await tester.pumpAndSettle();
        api.photoPending!.complete({
          'items': [],
          'maintenanceProviders': ['poizon'],
          'photoToken': 'original-photo',
          'hasMore': false,
        });
        await tester.tap(find.text('Выбрать из галереи'));
        await tester.pumpAndSettle();
        expect(find.byKey(notice), findsOneWidget);
        expect(
          find.byKey(const ValueKey('store-provider-taobao')),
          findsNothing,
        );
        await tester.tap(find.text('Все площадки'));
        await tester.pump();
        expect(api.searches.single.query['photoToken'], 'original-photo');
        expect(api.searches.single.query['provider'], 'all');
        api.searches.single.result.complete({
          ...page('Photo goods', '1688'),
          'photoToken': 'original-photo',
        });
        await tester.pumpAndSettle();
        expect(find.text('Photo goods'), findsOneWidget);
        await finish(tester);
      },
    );
  });

  testWidgets('partial Poizon failure does not claim the catalog is empty', (
    tester,
  ) async {
    final api = _Api()
      ..paginateFeed = true
      ..emptyStorefront = true;
    await _mount(tester, api);
    await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
    await tester.pump();
    api.feedCalls.single.result.complete({
      'items': [],
      'hasMore': false,
      'partial': true,
    });
    await tester.pumpAndSettle();
    expect(find.text('Не удалось загрузить товары'), findsOneWidget);
    expect(find.text('В подборке Poizon пока нет товаров'), findsNothing);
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
      api.searches.single.result.complete({
        ...page('Sorted photo', '1688'),
        'categorySuggestions': categories,
      });
      await tester.pumpAndSettle();
      expect(find.text('Sorted photo'), findsOneWidget);
      expect(find.byKey(secondSuggestion), findsNothing);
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
      await tester.tap(
        find.byTooltip('Выбрать количество и добавить в корзину'),
      );
      await tester.pumpAndSettle();
      expect(api.mutations, isNot(contains('POST /shop/otcommerce/cart')));
      await tester.tap(find.byKey(const ValueKey('variant-confirm')));
      await tester.pumpAndSettle();
      expect(api.mutations, contains('POST /shop/otcommerce/cart'));
      expect(
        find.byTooltip('Выбрать количество и добавить в корзину'),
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
              {
                ...product(title),
                'id': '${9000 + i}',
                if (i == 0) 'salesCount': 42,
              },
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
        Rect picture(int index) => tester.getRect(
          find.descendant(
            of: find.byKey(ValueKey('1688:${9000 + index}')),
            matching: find.byType(OtcommerceProductImage),
          ),
        );
        expect(picture(0).height, closeTo(item(0).width.clamp(150, 320), 1));
        expect(picture(0).bottom, picture(1).bottom);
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
      expect(find.text('Ленту нужно обновить'), findsNothing);
      await Scrollable.ensureVisible(
        tester.element(find.text('Показать ещё')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать ещё'));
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
  Future<void> startPhoto(WidgetTester tester, _Api api) async {
    await _mount(
      tester,
      api,
      picker: (_) async => XFile.fromData(
        Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
        name: 'photo.png',
        path: 'photo.png',
      ),
    );
    await tester.tap(find.byTooltip('Поиск по фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выбрать из галереи'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'photo expiry asks for a new photo and never reuses the expired token',
    (tester) async {
      final api = _Api();
      await startPhoto(tester, api);
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pump();
      expect(api.searches.single.query['photoToken'], 'signed-token');
      api.searches.single.result.completeError(
        expiredSearch('photo_token_expired'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Срок поиска по фото истёк'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('store-provider-poizon')));
      await tester.pumpAndSettle();
      expect(api.searches, hasLength(1));
      expect(
        api.mutations.where((op) => op == 'POST /shop/otcommerce/search'),
        hasLength(1),
      );
      await tester.tap(find.text('Выбрать фото'));
      await tester.pumpAndSettle();
      expect(find.text('Выбрать из галереи'), findsOneWidget);
      expect(
        api.mutations.where((op) => op == 'POST /shop/otcommerce/search'),
        hasLength(1),
      );
      await finish(tester);
    },
  );

  testWidgets(
    'switching provider after a photo submits typed text without the photo token',
    (tester) async {
      final api = _Api();
      await startPhoto(tester, api);
      await tester.enterText(find.byType(TextField), 'платье');
      await tester.pump();
      expect(find.byTooltip('Отменить поиск по фото'), findsNothing);
      await tester.tap(find.byTooltip('Очистить поиск'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Отменить поиск по фото'), findsOneWidget);
      expect(api.searches, isEmpty);
      await tester.enterText(find.byType(TextField), 'платье');
      await tester.tap(find.byKey(const ValueKey('store-provider-taobao')));
      await tester.pump();
      expect(api.searches.single.query['q'], 'платье');
      expect(api.searches.single.query.containsKey('photoToken'), isFalse);
      api.searches.single.result.complete(page('Платье', 'taobao'));
      await tester.pumpAndSettle();
      expect(find.text('Платье'), findsOneWidget);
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
