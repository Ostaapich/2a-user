import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_actions.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_gallery.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_media.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_variants.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_cached_image.dart';
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_pricing.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_page.dart';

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

Map<String, dynamic> _product(String id, String title) => {
  'id': id,
  'provider': '1688',
  'title': title,
  'priceCny': 10,
  'quantity': 30,
  'minOrderQuantity': 2,
  'vendorId': '567',
  'vendorName': 'Fixture seller',
  'imageUrls': <String>[],
  'configuredItems': [
    for (final value in ['Red', 'Blue'])
      {
        'id': 'sku-$value',
        'priceCny': value == 'Red' ? 12 : 14,
        'quantity': 8,
        'options': [
          {
            'propertyId': 'color',
            'valueId': value,
            'name': 'Color',
            'value': value,
          },
        ],
      },
  ],
};

class _Api implements ApiClient {
  final List<Map<String, dynamic>> discoveryCalls = [];
  final List<String> contentCalls = [];
  Map<String, dynamic>? added;
  bool failSimilar = false;
  bool paginateSimilar = false;
  bool productStale = false;
  int productLoads = 0;
  Completer<void>? productPending;
  int cartWrites = 0;
  Map<String, dynamic>? productOverride;
  final similarNext = Completer<Map<String, dynamic>>();

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    Object data;
    if (path.endsWith('/favorites') || path.endsWith('/cart')) {
      data = {
        'items': path.endsWith('/cart') && added != null
            ? [
                {
                  'id': 'line-1',
                  'product': _product(
                    added!['itemId'] as String,
                    'Product fixture',
                  ),
                  'configurationId': added!['configurationId'],
                  'quantity': added!['quantity'],
                  'selected': true,
                  'revision': 1,
                },
              ]
            : <dynamic>[],
      };
    } else if (path.endsWith('/product-content')) {
      contentCalls.add(queryParameters!['section'] as String);
      data = {
        'available': false,
        'partial': false,
        'items': <dynamic>[],
        'hasMore': false,
      };
    } else if (path.endsWith('/discovery')) {
      discoveryCalls.add({...queryParameters!});
      final similar = queryParameters['kind'] == 'similar';
      if (similar && failSimilar) throw Exception('supplier unavailable');
      if (similar && paginateSimilar) {
        data = queryParameters['page'] == 1
            ? {
                'items': [
                  for (var i = 0; i < 12; i++)
                    _product('${8000 + i}', 'Similar item $i'),
                ],
                'hasMore': true,
                'partial': false,
              }
            : await similarNext.future;
      } else {
        data = {
          'items': [
            _product(
              similar ? '789' : '456',
              similar ? 'Similar fixture' : 'Seller fixture',
            ),
          ],
          'hasMore': false,
          'partial': false,
        };
      }
    } else {
      productLoads++;
      if (productPending != null) await productPending!.future;
      if (productStale) {
        final request = RequestOptions(path: path);
        throw DioException.badResponse(
          statusCode: 404,
          requestOptions: request,
          response: Response<Map<String, dynamic>>(
            statusCode: 404,
            requestOptions: request,
            data: {'reason': 'product_stale'},
          ),
        );
      }
      data = {
        'item':
            productOverride ??
            _product(
              queryParameters!['itemId'] as String,
              'Product ${queryParameters['itemId']}',
            ),
        'partial': false,
      };
    }
    return Response<T>(
      data: data as T,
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
    if (path.endsWith('/cart')) cartWrites++;
    added = data as Map<String, dynamic>;
    return Response<T>(
      statusCode: 200,
      requestOptions: RequestOptions(path: path),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<GoRouter> _mount(
  WidgetTester tester,
  _Api api, {
  double width = 440,
  Locale? locale,
  ScrollController? catalogScroll,
  GlobalKey? boundary,
  double height = 1000,
  int postCodeId = 84,
  bool standalone = false,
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
        builder: (context, state) => Scaffold(
          body: Column(
            children: [
              TextButton(
                onPressed: () => context.pushNamed(
                  'otcommerce-product',
                  pathParameters: {'provider': '1688', 'itemId': '123'},
                ),
                child: const Text('Open product'),
              ),
              Expanded(
                child: ListView.builder(
                  controller: catalogScroll,
                  itemCount: 60,
                  itemExtent: 60,
                  itemBuilder: (_, i) => Text('Catalog item $i'),
                ),
              ),
            ],
          ),
        ),
        routes: [
          GoRoute(
            name: 'otcommerce-product',
            path: 'products/:provider/:itemId',
            builder: (_, state) {
              final post = state.uri.queryParameters['delivery'] == 'post';
              final product = OtcommerceProductPage.fromRoute(
                provider: OtcommerceMarketplace.parse(
                  state.pathParameters['provider'],
                ),
                itemId: state.pathParameters['itemId']!,
                extra: state.extra,
                postDelivery: post,
              );
              if (standalone) return Scaffold(body: product);
              return post
                  ? PostStorePage(title: 'Товар', product: true, child: product)
                  : AppScaffold(title: 'Товар', child: product);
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
        showCargoShopProvider.overrideWithValue(true),
        postOverviewProvider.overrideWithValue(
          AsyncData({
            'visible': true,
            'enabled': true,
            'codes': [
              {'id': postCodeId, 'code': '2A-01'},
            ],
          }),
        ),
        otcommercePricingProvider.overrideWith(
          (ref) async => OtcommercePricingMetadata(
            policy: const OtcommerceCommissionPolicy(
              mode: 'flat',
              percentBasisPoints: 500,
            ),
            rateMicro: BigInt.from(1000000),
            rateDate: DateTime(2026, 11, 20),
          ),
        ),
        currentCnyRateProvider.overrideWith(
          (ref) async =>
              CurrentCnyRate(date: DateTime(2026, 11, 20), rubPerCny: 1),
        ),
        clientCodesControllerProvider.overrideWith(_Codes.new),
        activeClientCodeProvider.overrideWithValue('2A-01'),
        notificationsControllerProvider.overrideWith(_Notifications.new),
        unreadNotificationsCountProvider.overrideWith(_Unread.new),
        otcommerceIdentityProvider.overrideWithValue('site:45'),
        otcommerceCartScopeProvider.overrideWithValue((
          identity: 'site:45',
          codeId: 84,
        )),
      ],
      child: RepaintBoundary(
        key: boundary,
        child: MaterialApp.router(
          builder: (context, child) => AppKeyboardDismissRegion(child: child!),
          locale: locale,
          supportedLocales: [locale ?? const Locale('en')],
          localizationsDelegates: locale == null
              ? null
              : GlobalMaterialLocalizations.delegates,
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
  await tester.pumpAndSettle();
  return router;
}

Future<void> _capture(
  WidgetTester tester,
  GlobalKey boundary,
  String name,
) async {
  const directory = String.fromEnvironment('OTCOMMERCE_PREVIEW_DIR');
  if (directory.isEmpty) return;
  final render =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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
      'product is a pushed page, validates SKU and preserves catalog position at $width',
      (tester) async {
        final api = _Api();
        final scroll = ScrollController();
        final boundary = GlobalKey();
        addTearDown(scroll.dispose);
        await _mount(
          tester,
          api,
          width: width,
          catalogScroll: scroll,
          boundary: boundary,
        );
        scroll.jumpTo(700);
        await tester.pump();
        await tester.tap(find.text('Open product'));
        await tester.pumpAndSettle();
        expect(
          GoRouterState.of(
            tester.element(find.byType(OtcommerceProductPage).last),
          ).uri.path,
          '/shop/products/1688/123',
        );
        expect(find.byTooltip('Закрыть'), findsNothing);
        expect(find.byType(AppFloatingTopBar), findsNothing);
        expect(find.text('От 10,00 ₽'), findsOneWidget);
        expect(find.text('Комиссия 5%'), findsOneWidget);
        expect(find.byKey(const ValueKey('product-total-price')), findsNothing);
        await _capture(tester, boundary, 'store-product-page-${width.toInt()}');
        final fixedBackY = tester.getTopLeft(find.byTooltip('Назад')).dy;
        final viewport = tester.getRect(
          find.byKey(const ValueKey('otcommerce-product-scroll')),
        );
        final page = tester.getRect(find.byType(OtcommerceProductPage));
        final gallery = tester.getRect(find.byType(OtcommerceProductGallery));
        expect(gallery.height, closeTo(width - 32, 1));
        expect(
          tester.getBottomLeft(find.text('От 10,00 ₽')).dy,
          lessThan(viewport.bottom),
        );
        expect(viewport.top, page.top);
        expect(
          viewport.bottom,
          lessThan(
            tester
                .getRect(find.byKey(const ValueKey('otcommerce-add-to-cart')))
                .top,
          ),
        );
        expect(
          find.byKey(const ValueKey('product-select-variant')),
          findsNothing,
        );
        final add = find.byKey(const ValueKey('otcommerce-add-to-cart'));
        expect(tester.widget<FilledButton>(add).onPressed, isNotNull);
        await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Red'));
        await _capture(
          tester,
          boundary,
          'store-product-options-${width.toInt()}',
        );
        await tester.tap(find.text('Red'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('variant-confirm')));
        await tester.pumpAndSettle();
        await tester.pump();
        expect(
          tester
              .widget<Text>(
                find.byKey(const ValueKey('otcommerce-product-price')),
              )
              .data,
          '12,00 ₽',
        );
        expect(find.text('Комиссия 5% · 1,20 ₽ за 2 шт.'), findsOneWidget);
        expect(
          tester
              .widget<Text>(find.byKey(const ValueKey('product-total-price')))
              .data,
          '25,20 ₽',
        );
        expect(api.added?['configurationId'], 'sku-Red');
        expect(api.added?['quantity'], 2);
        final purchase = tester.getRect(add);
        final menu = tester.getRect(
          find.byKey(const ValueKey('store-bottom-navigation')),
        );
        expect(menu.top - purchase.bottom, closeTo(12, 1));
        for (var i = 0; i < 6; i++) {
          await tester.drag(
            find.byKey(const ValueKey('otcommerce-product-scroll')),
            const Offset(0, -700),
          );
          await tester.pumpAndSettle();
        }
        expect(tester.getTopLeft(find.byTooltip('Назад')).dy, fixedBackY);
        expect(tester.getRect(add), purchase);
        final last = find.byKey(const ValueKey('discovery-similar-1688:789'));
        expect(last.hitTestable(), findsOneWidget);
        expect(
          purchase.top - tester.getRect(last).bottom,
          inInclusiveRange(1, 16),
        );
        await _capture(tester, boundary, 'store-product-end-${width.toInt()}');
        expect(
          find.byKey(const ValueKey('product-quantity-edit')),
          findsNothing,
        );
        expect(api.discoveryCalls.map((c) => c['kind']).toSet(), {
          'seller',
          'similar',
        });
        expect(api.discoveryCalls.every((c) => c['itemId'] == '123'), isTrue);
        expect(tester.takeException(), isNull);
        await tester.drag(
          find.byKey(const ValueKey('otcommerce-product-scroll')),
          const Offset(0, 5000),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Назад'));
        await tester.pumpAndSettle();
        expect(find.byType(OtcommerceProductPage), findsNothing);
        expect(scroll.offset, 700);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets(
    'changing the variant previews its photo immediately, cancel restores and confirm commits the same SKU',
    (tester) async {
      const cover = 'https://example.org/cover.jpg';
      const blue = 'https://example.org/blue.jpg';
      const red = 'https://example.org/red.jpg';
      final detail = _product('123', 'Product 123')..['mainImageUrl'] = cover;
      (detail['configuredItems'] as List).last['imageUrl'] = blue;
      detail['attributes'] = [
        {
          'propertyId': 'color',
          'valueId': 'Red',
          'imageUrl': red,
          'isConfigurator': true,
        },
      ];
      final api = _Api()..productOverride = detail;
      await _mount(tester, api);
      await tester.tap(find.text('Open product'));
      await tester.pumpAndSettle();
      String? preview() => tester
          .widgetList<OtcommerceProductImage>(
            find.descendant(
              of: find.byType(OtcommerceVariantPicker),
              matching: find.byType(OtcommerceProductImage),
            ),
          )
          .first
          .url;
      String? gallery() => tester
          .widget<OtcommerceProductGallery>(
            find.byType(OtcommerceProductGallery, skipOffstage: false).first,
          )
          .selectedImageUrl;
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey(key));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap('otcommerce-add-to-cart');
      expect(preview(), cover);
      await tap('variant-choice-color-Red');
      expect(preview(), red);
      expect(gallery(), red);
      await tap('variant-choice-color-Blue');
      expect(preview(), blue);
      expect(gallery(), blue);
      Navigator.of(tester.element(find.byType(OtcommerceVariantPicker))).pop();
      await tester.pumpAndSettle();
      expect(gallery(), isNull);
      expect(api.cartWrites, 0);
      await tap('otcommerce-add-to-cart');
      await tap('variant-choice-color-Blue');
      await tap('variant-confirm');
      expect(gallery(), blue);
      expect(api.added?['configurationId'], 'sku-Blue');
      expect(api.added?.containsKey('imageUrl'), isFalse);
      expect(api.cartWrites, 1);
      await tap('otcommerce-add-to-cart');
      expect(preview(), blue);
      await tap('variant-choice-color-Red');
      expect(gallery(), red);
      Navigator.of(tester.element(find.byType(OtcommerceVariantPicker))).pop();
      await tester.pumpAndSettle();
      expect(gallery(), blue);
      expect(api.cartWrites, 1);
    },
  );

  testWidgets('cart image follows the saved SKU through a fresh product read', (
    tester,
  ) async {
    const cover = 'https://example.org/cover.jpg';
    const blue = 'https://example.org/blue.jpg';
    final detail = _product('123', 'Product 123')..['mainImageUrl'] = cover;
    detail['attributes'] = [
      {
        'propertyId': 'color',
        'valueId': 'Blue',
        'imageUrl': blue,
        'isConfigurator': true,
      },
    ];
    final api = _Api()..productOverride = detail;
    final router = await _mount(tester, api);
    final line = OtcommerceCartLine(
      id: 'line-2',
      product: OtcommerceProduct.fromJson(detail),
      configurationId: 'sku-Blue',
      quantity: 2,
      selected: true,
      revision: 1,
    );
    unawaited(router.push<void>('/shop/products/1688/123', extra: line));
    await tester.pumpAndSettle();
    expect(api.productLoads, 1);
    expect(
      tester
          .widget<OtcommerceProductGallery>(
            find.byType(OtcommerceProductGallery),
          )
          .selectedImageUrl,
      blue,
    );
    expect(
      tester
          .widget<OtcommerceCachedImage>(
            find.descendant(
              of: find.byKey(const ValueKey('product-gallery-image-1')),
              matching: find.byType(OtcommerceCachedImage),
            ),
          )
          .url,
      blue,
    );
    await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<OtcommerceVariantPicker>(find.byType(OtcommerceVariantPicker))
          .initialSelection,
      {'color': 'Blue'},
    );
    expect(api.cartWrites, 0);
  });

  for (final (width, height) in [
    (320.0, 640.0),
    (440.0, 956.0),
    (1024.0, 768.0),
  ]) {
    testWidgets(
      'POST matches Cargo gallery, price, toolbar and purchase action at $width',
      (tester) async {
        final api = _Api()
          ..productOverride = _product('123', 'Машинка для куклы');
        final boundary = GlobalKey();
        final router = await _mount(
          tester,
          api,
          width: width,
          height: height,
          locale: const Locale('ru'),
          boundary: boundary,
        );
        Future<({List<Rect> layout, Color? color})> measure({
          required bool post,
        }) async {
          final query = post ? '?delivery=post' : '';
          unawaited(router.push<void>('/shop/products/1688/123$query'));
          await tester.pumpAndSettle();
          final action = find.byKey(const ValueKey('otcommerce-add-to-cart'));
          expect(action.hitTestable(), findsOneWidget);
          expect(find.text('От 10,00 ₽'), findsOneWidget);
          expect(find.text('Комиссия 5%'), findsOneWidget);
          expect(
            find.textContaining('Доставка Post пока недоступна'),
            findsNothing,
          );
          final color = tester
              .widget<FilledButton>(action)
              .style
              ?.backgroundColor
              ?.resolve({});
          final layout = [
            tester.getRect(find.byType(OtcommerceGalleryActions)),
            tester.getRect(find.byType(OtcommerceProductGallery)),
            tester.getRect(find.byType(OtcommerceProductPriceBlock)),
            tester.getRect(action),
          ];
          final suffix = '${post ? "post" : "cargo"}-${width.toInt()}';
          await _capture(tester, boundary, 'product-$suffix');
          await tester.tap(action);
          await tester.pumpAndSettle();
          final picker = find.byType(OtcommerceVariantPicker);
          layout.add(tester.getRect(picker));
          layout.add(
            tester.getRect(find.byKey(const ValueKey('variant-confirm'))),
          );
          await tester.tap(
            find.byKey(const ValueKey('variant-choice-color-Red')),
          );
          await tester.pumpAndSettle();
          await _capture(tester, boundary, 'variant-$suffix');
          Navigator.of(tester.element(picker)).pop();
          await tester.pumpAndSettle();
          expect(api.cartWrites, 0);
          await tester.tap(find.byTooltip('Назад'));
          await tester.pumpAndSettle();
          expect(find.text('Open product'), findsOneWidget);
          return (layout: layout, color: color);
        }

        final cargo = await measure(post: false);
        final post = await measure(post: true);
        expect(post.layout, cargo.layout);
        expect(post.color, isNotNull);
        expect(post.color, isNot(cargo.color));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'POST explains unavailable delivery for the current code while keeping the cart usable',
    (tester) async {
      final api = _Api();
      final router = await _mount(tester, api, postCodeId: 55);
      unawaited(router.push<void>('/shop/products/1688/123?delivery=post'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Доставка Post пока недоступна'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceVariantPicker), findsOneWidget);
      expect(api.cartWrites, 0);
      await tester.tap(find.byKey(const ValueKey('variant-choice-color-Red')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('variant-confirm')));
      await tester.pumpAndSettle();
      expect(api.cartWrites, 1);
      expect(api.added?['configurationId'], 'sku-Red');
      expect(
        find.textContaining('Доставка Post пока недоступна'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'POST keeps the selected color through size changes and clears the old photo',
    (tester) async {
      const blue = 'https://example.org/blue.jpg';
      final detail = {
        ..._product('123', 'Product 123'),
        'mainImageUrl': 'https://example.org/cover.jpg',
        'attributes': [
          {
            'propertyId': 'color',
            'valueId': 'Blue',
            'imageUrl': blue,
            'isConfigurator': true,
          },
        ],
        'configuredItems': [
          for (final color in ['Blue', 'Plain'])
            for (final size in ['M', 'L'])
              {
                'id': '$color-$size',
                'priceCny': 12,
                'quantity': 10,
                'options': [
                  {
                    'propertyId': 'size',
                    'valueId': size,
                    'value': size,
                    'name': 'Размер',
                  },
                  {
                    'propertyId': 'color',
                    'valueId': color,
                    'value': color,
                    'name': 'Цвет',
                  },
                ],
              },
        ],
      };
      final api = _Api()..productOverride = detail;
      final router = await _mount(tester, api, locale: const Locale('zh'));
      unawaited(router.push<void>('/shop/products/1688/123?delivery=post'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
      await tester.pumpAndSettle();
      expect(find.byType(OtcommerceVariantPicker), findsOneWidget);
      Future<void> choose(
        String key,
        String? expected, {
        bool deselected = false,
      }) async {
        final target = find.byKey(ValueKey('variant-choice-$key'));
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        expect(target.hitTestable(), findsOneWidget);
        await tester.tap(target);
        await tester.pumpAndSettle();
        expect(
          tester.getSemantics(target).flagsCollection.isSelected,
          deselected ? ui.Tristate.isFalse : ui.Tristate.isTrue,
        );
        expect(
          tester
              .widget<OtcommerceProductGallery>(
                find.byType(OtcommerceProductGallery, skipOffstage: false),
              )
              .selectedImageUrl,
          expected,
        );
      }

      await choose('color-Blue', blue);
      await choose('size-M', blue);
      await choose('size-L', blue);
      await choose('size-L', blue, deselected: true);
      await choose('color-Plain', null);
      expect(api.cartWrites, 0);
      await choose('size-L', null);
      await choose('color-Blue', blue);
      await tester.tap(find.byKey(const ValueKey('variant-confirm')));
      await tester.pumpAndSettle();
      expect(api.cartWrites, 1);
      expect(api.added?['configurationId'], 'Blue-L');
      expect(
        tester
            .widget<OtcommerceProductGallery>(
              find.byType(OtcommerceProductGallery),
            )
            .selectedImageUrl,
        blue,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sticky purchase action opens SKU selection before adding', (
    tester,
  ) async {
    final api = _Api();
    await _mount(tester, api);
    await tester.tap(find.text('Open product'));
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('otcommerce-add-to-cart'));
    expect(tester.getRect(action).bottom, lessThan(1000));
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('variant-confirm')), findsOneWidget);
    expect(api.added, isNull);
    await tester.tap(find.text('Red').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('variant-confirm')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('product-total-price')))
          .data,
      '25,20 ₽',
    );
    expect(api.added?['configurationId'], 'sku-Red');
    expect(api.added?['quantity'], 2);
    expect(api.cartWrites, 1);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('variant-confirm')), findsOneWidget);
    expect(api.cartWrites, 1);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('variant-confirm'))),
    ).pop();
    await tester.pumpAndSettle();
    expect(api.cartWrites, 1);
    expect(
      find.byTooltip('Выбрать вариант и добавить в корзину'),
      findsOneWidget,
    );
    // Deletion in the basket must restore Add without losing the selected SKU.
    api.added = null;
    ProviderScope.containerOf(
      tester.element(find.byType(OtcommerceProductPage)),
    ).invalidate(otcommerceCartProvider);
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('Выбрать вариант и добавить в корзину'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('product-total-price')))
          .data,
      '25,20 ₽',
    );
    expect(tester.widget<FilledButton>(action).onPressed, isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('product releases navigation space while the keyboard is open', (
    tester,
  ) async {
    await _mount(tester, _Api(), width: 320, height: 640);
    await tester.tap(find.text('Open product'));
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('otcommerce-add-to-cart'));
    final menu = find.byKey(const ValueKey('store-bottom-navigation'));
    final original = tester.getRect(action);
    expect(menu, findsOneWidget);
    addTearDown(tester.view.resetViewInsets);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(tester.getRect(action).bottom, closeTo(640 - 260 - 12, 1));
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    expect(tester.getRect(action), original);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide standalone product needs no mobile footer', (tester) async {
    await _mount(tester, _Api(), width: 834, height: 900, standalone: true);
    await tester.tap(find.text('Open product'));
    await tester.pumpAndSettle();
    final action = find.byKey(const ValueKey('otcommerce-add-to-cart'));
    expect(tester.getRect(action).bottom, closeTo(900 - 19, 1));
    expect(tester.takeException(), isNull);
  });

  for (final width in [834.0, 1440.0]) {
    testWidgets(
      'store product places facts next to the gallery and purchase below at $width',
      (tester) async {
        final boundary = GlobalKey();
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        final router = await _mount(
          tester,
          _Api(),
          catalogScroll: scroll,
          width: width,
          height: width == 834 ? 1112 : 900,
          boundary: boundary,
        );
        router.pushNamed(
          'otcommerce-product',
          pathParameters: {'provider': '1688', 'itemId': '123'},
        );
        await tester.pumpAndSettle();
        final back = tester.getRect(find.byTooltip('Назад'));
        final price = tester.getRect(
          find.byKey(const ValueKey('otcommerce-product-price')),
        );
        final purchase = tester.getRect(
          find.byKey(const ValueKey('otcommerce-add-to-cart')),
        );
        expect(price.left, greaterThan(back.right + 100));
        expect(purchase.left, closeTo(back.left, 2));
        expect(purchase.top, greaterThan(price.bottom));
        expect(
          purchase.bottom,
          closeTo(tester.view.physicalSize.height - 19, 1),
        );
        expect(purchase.width, inInclusiveRange(250, 440));
        expect(tester.takeException(), isNull);
        await _capture(tester, boundary, 'store-product-wide-${width.toInt()}');
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('opening product does not spend calls on unseen lower sections', (
    tester,
  ) async {
    final api = _Api()
      ..productOverride = {
        ..._product('123', 'Product with specifications'),
        'attributes': [
          for (var i = 0; i < 12; i++)
            {
              'propertyId': 'spec-$i',
              'name': 'Specification $i',
              'value': 'A meaningful product detail',
            },
        ],
      };
    await _mount(tester, api);
    tester.view.physicalSize = const Size(440, 740);
    await tester.pump();
    await tester.tap(find.text('Open product'));
    await tester.pumpAndSettle();
    expect(api.productLoads, 1);
    expect(api.discoveryCalls, isEmpty);
    // This short fixture already exposes the seller overview; deeper paid
    // reviews/description and discovery stay untouched until actually viewed.
    expect(api.contentCalls, isNot(contains('description')));
    final vertical = find
        .descendant(
          of: find.byKey(const ValueKey('otcommerce-product-scroll')),
          matching: find.byType(Scrollable),
        )
        .first;
    // Wait for the description and seller list to expand between gestures.
    // A fixed fling can move past the horizontal list while it is loading.
    final seller = find.text('Seller fixture');
    for (var i = 0; i < 8 && seller.evaluate().isEmpty; i++) {
      await tester.drag(vertical, const Offset(0, -180));
      await tester.pumpAndSettle();
    }
    expect(seller, findsOneWidget);
    // Keep the seller clear of the fixed gallery toolbar.
    await Scrollable.ensureVisible(tester.element(seller), alignment: .5);
    await tester.pumpAndSettle();
    expect(seller.hitTestable(), findsOneWidget);
    expect(
      api.discoveryCalls.where((x) => x['kind'] == 'seller'),
      hasLength(1),
    );
    final before = api.discoveryCalls.length;
    await tester.pump();
    await tester.pump();
    expect(api.discoveryCalls.length, before);
    await tester.pumpWidget(const SizedBox());
  });

  for (final zh in [false, true]) {
    testWidgets(
      'preview stock is hidden and retry only refreshes the product (zh: $zh)',
      (tester) async {
        final pending = Completer<void>();
        final api = _Api()..productPending = pending;
        final router = await _mount(
          tester,
          api,
          locale: Locale(zh ? 'zh' : 'ru'),
        );
        final preview = {
          ..._product('123', 'Preview'),
          'quantity': 0,
          'availableFields': {'configuredItems': false},
          'configuredItems': [],
        };
        router.pushNamed(
          'otcommerce-product',
          pathParameters: {'provider': '1688', 'itemId': '123'},
          extra: OtcommerceProduct.fromJson(preview),
        );
        await tester.pumpAndSettle();
        final zero = find.text(zh ? '库存：0 件' : 'В наличии 0 шт.');
        final unavailable = find.text(
          zh ? '规格暂不可用' : 'Варианты пока недоступны',
        );
        final cart = find.byKey(const ValueKey('otcommerce-add-to-cart'));
        expect(api.productLoads, 1);
        expect(find.byKey(const ValueKey('product-total-price')), findsNothing);
        expect(zero, findsNothing);
        expect(unavailable, findsNothing);
        expect(tester.widget<FilledButton>(cart).onPressed, isNull);
        pending.completeError(
          DioException.connectionError(
            requestOptions: RequestOptions(path: '/shop/otcommerce'),
            reason: 'connection failed',
          ),
        );
        await tester.pumpAndSettle();
        expect(zero, findsNothing);
        expect(unavailable, findsNothing);
        expect(cart, findsNothing);
        final retry = find.text(zh ? '刷新商品详情' : 'Обновить карточку');
        expect(retry, findsOneWidget);
        expect(find.text(zh ? '重新加载' : 'Повторить загрузку'), findsNothing);
        expect(find.byKey(const ValueKey('product-total-price')), findsNothing);
        api.productPending = Completer<void>();
        api.productOverride = {
          ...preview,
          'availableFields': {'configuredItems': true},
          'isSellAllowed': false,
        };
        await tester.tap(retry);
        await tester.tap(retry);
        await tester.pump();
        expect(api.productLoads, 2);
        expect(zero, findsNothing);
        expect(retry, findsNothing);
        api.productPending!.complete();
        await tester.pumpAndSettle();
        expect(zero, findsOneWidget);
        expect(find.text(zh ? '商品已停售' : 'Товар не продаётся'), findsOneWidget);
        expect(tester.widget<FilledButton>(cart).onPressed, isNull);
        expect(api.cartWrites, 0);
        expect(api.added, isNull);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  for (final reason in ['server', 'expired', 'catalogBlocked']) {
    testWidgets(
      'unavailable product from a saved card cannot be ordered ($reason)',
      (tester) async {
        final api = _Api()
          ..productStale = reason == 'server'
          ..productOverride = {
            ..._product('123', 'Старая карточка'),
            if (reason != 'server') reason: true,
          };
        final router = await _mount(tester, api);
        router.pushNamed(
          'otcommerce-product',
          pathParameters: {'provider': '1688', 'itemId': '123'},
          extra: OtcommerceProduct.fromJson(_product('123', 'Старая карточка')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Товар недоступен'), findsOneWidget);
        expect(find.text('Старая карточка'), findsNothing);
        expect(
          find.byKey(const ValueKey('otcommerce-add-to-cart')),
          findsNothing,
        );
        expect(find.byTooltip('Назад'), findsOneWidget);
        expect(api.contentCalls, isEmpty);
        expect(api.discoveryCalls, isEmpty);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('seller tile navigates to another product page', (tester) async {
    final api = _Api();
    final router = await _mount(tester, api);
    await tester.tap(find.text('Open product'));
    await tester.pumpAndSettle();
    final vertical = find.descendant(
      of: find.byKey(const ValueKey('otcommerce-product-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Seller fixture'),
      300,
      scrollable: vertical,
    );
    await tester.pumpAndSettle();
    expect(find.text('Товары этого продавца'), findsOneWidget);
    await tester.tap(find.text('Seller fixture'));
    await tester.pumpAndSettle();
    expect(
      GoRouterState.of(
        tester.element(find.byType(OtcommerceProductPage).last),
      ).uri.path,
      '/shop/products/1688/456',
    );
    expect(find.text('Product 456'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    expect(
      GoRouterState.of(
        tester.element(find.byType(OtcommerceProductPage).last),
      ).uri.path,
      '/shop/products/1688/123',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'similar grid appends once on the outer scroll without resetting SKU',
    (tester) async {
      final api = _Api()..paginateSimilar = true;
      final boundary = GlobalKey();
      await _mount(tester, api, boundary: boundary);
      await tester.tap(find.text('Open product'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Red'));
      await tester.tap(find.text('Red'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Увеличить количество'));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('variant-confirm')));
      await tester.pumpAndSettle();
      final pageScroll = find.byKey(
        const ValueKey('otcommerce-product-scroll'),
      );
      final vertical = find.descendant(
        of: pageScroll,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );
      expect(vertical, findsOneWidget);
      expect(
        find.byKey(const ValueKey('discovery-similar-1688:8011')),
        findsNothing,
      );
      final scroll = tester.state<ScrollableState>(vertical).position;
      for (var i = 0; i < 8; i++) {
        scroll.jumpTo(scroll.maxScrollExtent);
        await tester.pump();
        await tester.pump();
        if (api.discoveryCalls.any(
          (call) => call['kind'] == 'similar' && call['page'] == 2,
        )) {
          break;
        }
      }
      expect(
        api.discoveryCalls.where(
          (call) => call['kind'] == 'similar' && call['page'] == 2,
        ),
        hasLength(1),
      );
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pump();
      expect(
        api.discoveryCalls.where(
          (call) => call['kind'] == 'similar' && call['page'] == 2,
        ),
        hasLength(1),
      );
      api.similarNext.complete({
        'items': [
          _product('8000', 'Duplicate first'),
          _product('9000', 'Similar next A'),
          _product('9001', 'Similar next B'),
        ],
        'hasMore': false,
        'partial': false,
      });
      await tester.pumpAndSettle();
      scroll.jumpTo(scroll.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(find.text('Similar next A'), findsOneWidget);
      expect(find.text('Similar next B'), findsOneWidget);
      expect(api.productLoads, 1);
      expect(tester.takeException(), isNull);
      await _capture(tester, boundary, 'store-similar-grid-440');
      await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
      await tester.pumpAndSettle();
      expect(api.added?['configurationId'], 'sku-Red');
      expect(api.added?['quantity'], 3);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('duplicate-only similar pages stop automatic requests', (
    tester,
  ) async {
    final api = _Api()..paginateSimilar = true;
    await _mount(tester, api);
    await tester.tap(find.text('Open product'));
    await tester.pumpAndSettle();
    final vertical = find.descendant(
      of: find.byKey(const ValueKey('otcommerce-product-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    final scroll = tester.state<ScrollableState>(vertical).position;
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    await tester.pump();
    api.similarNext.complete({
      'items': [_product('8000', 'Duplicate')],
      'hasMore': true,
      'partial': false,
    });
    await tester.pumpAndSettle();
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pumpAndSettle();
    expect(
      api.discoveryCalls.where((call) => call['kind'] == 'similar'),
      hasLength(2),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'only configuration keeps exact price and still requires explicit sheet confirmation',
    (tester) async {
      final api = _Api()
        ..productOverride = {
          ..._product('123', 'Only configuration'),
          'configuredItems': [
            {
              'id': 'single-opaque',
              'priceCny': 14,
              'quantity': 8,
              'options': <dynamic>[],
            },
          ],
        };
      await _mount(tester, api);
      await tester.tap(find.text('Open product'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey('otcommerce-product-price')),
            )
            .data,
        '14,00 ₽',
      );
      await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
      await tester.pumpAndSettle();
      expect(api.added, isNull);
      expect(find.byKey(const ValueKey('variant-confirm')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('variant-confirm')));
      await tester.pumpAndSettle();
      expect(api.added?['configurationId'], 'single-opaque');
      expect(api.added?['quantity'], 2);
      expect(find.byKey(const ValueKey('variant-confirm')), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'deferred detail sections have full width and load when visible after layout changes',
    (tester) async {
      final api = _Api();
      await _mount(tester, api);
      await tester.tap(find.text('Open product'));
      await tester.pumpAndSettle();
      final scrollable = find
          .descendant(
            of: find.byKey(const ValueKey('otcommerce-product-scroll')),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Отзывы покупателей'),
        200,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(api.contentCalls, contains('reviews'));
      // Lazy loading must not leave zero-width, permanently invisible spaces.
      final deferred = find.byType(OtcommerceDeferredMedia);
      for (final element in deferred.evaluate()) {
        final render = element.findRenderObject();
        if (render is RenderBox && render.attached && render.hasSize) {
          expect(render.size.width, greaterThan(0));
        }
      }
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'cart opens quantity confirmation for a product without variants',
    (tester) async {
      final api = _Api()
        ..productOverride = {
          ..._product('123', 'No variants'),
          'configuredItems': <dynamic>[],
        };
      await _mount(tester, api);
      await tester.tap(find.text('Open product'));
      await tester.pumpAndSettle();
      expect(
        find.byTooltip('Выбрать количество и добавить в корзину'),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('product-select-variant')),
        findsNothing,
      );
      await tester.tap(find.byKey(const ValueKey('otcommerce-add-to-cart')));
      await tester.pumpAndSettle();
      expect(api.cartWrites, 0);
      final confirm = find.byKey(const ValueKey('variant-confirm'));
      expect(tester.widget<FilledButton>(confirm).onPressed, isNotNull);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(api.cartWrites, 1);
      expect(api.added?['configurationId'], isNull);
      expect(api.added?['quantity'], 2);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
