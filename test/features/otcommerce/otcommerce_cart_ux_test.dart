import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/clients/presentation/client_switcher_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_cart_view.dart';

import '../../helpers/pixso_render.dart';

OtcommerceCartLine line(int quantity) =>
    OtcommerceCartLine.fromJson(cartLine(quantity));

Map<String, dynamic> cartLine(
  int quantity, {
  String id = 'line-1',
  String title = 'Товар в корзине',
}) => {
  'id': id,
  'product': {
    'id': '123',
    'provider': '1688',
    'title': title,
    'expired': false,
    'priceCny': 20,
    'imageUrls': <String>[],
    'configuredItems': <dynamic>[],
  },
  'configurationId': null,
  'quantity': quantity,
  'selected': true,
  'revision': quantity,
};

class _Store implements OtcommerceStoreApi {
  List<OtcommerceCartLine>? savedLines;
  var quantity = 1;
  var reads = 0, writes = 0, removes = 0, quotes = 0;
  bool checkStaleProduct = false;
  final removedIds = <String>[];
  Completer<void>? updatePending;
  Completer<List<OtcommerceCartLine>>? refreshPending;
  @override
  Future<List<OtcommerceCartLine>> cart(int codeId) async {
    reads++;
    if (reads > 1 && refreshPending != null) return refreshPending!.future;
    if (savedLines case final rows?) return rows;
    return [
      line(quantity),
      if (checkStaleProduct && !removedIds.contains('stale-line'))
        OtcommerceCartLine.fromJson(
          cartLine(1, id: 'stale-line', title: 'Устаревшая сумка'),
        ),
    ];
  }

  @override
  Future<void> update(
    int codeId,
    OtcommerceCartLine line, {
    int? quantity,
    bool? selected,
  }) async {
    writes++;
    await updatePending?.future;
    this.quantity = quantity ?? this.quantity;
  }

  @override
  Future<void> remove(int codeId, OtcommerceCartLine line) async {
    removes++;
    removedIds.add(line.id);
  }

  @override
  Future<Map<String, dynamic>> quote(int codeId) async {
    quotes++;
    if (checkStaleProduct) {
      final stale = !removedIds.contains('stale-line');
      return {
        'groups': [
          {
            'provider': '1688',
            'items': [
              {
                ...cartLine(quantity),
                'pricing': {'totalRub': '20.00'},
              },
              if (stale)
                cartLine(1, id: 'stale-line', title: 'Устаревшая сумка'),
            ],
            'subtotalRub': stale ? null : '20.00',
            'commissionRub': stale ? null : '0.00',
            'totalRub': stale ? null : '20.00',
          },
        ],
        'issues': [
          if (stale) {'lineId': 'stale-line', 'reason': 'product_stale'},
        ],
        'canSubmit': !stale,
        'quoteToken': stale ? null : 'verified-quote',
        'subtotalRub': stale ? null : '20.00',
        'commissionRub': stale ? null : '0.00',
        'totalRub': stale ? null : '20.00',
      };
    }
    return {
      'groups': <dynamic>[],
      'issues': <dynamic>[],
      'canSubmit': false,
      'totalRub': '0.00',
    };
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: [], activeCode: null);
}

void main() {
  setUpAll(loadPixsoFonts);

  Future<void> mount(
    WidgetTester tester,
    _Store api, {
    bool hasScope = true,
    GlobalKey? boundary,
    Size size = const Size(320, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: '/shop/basket',
      routes: [
        GoRoute(
          path: '/shop/basket',
          builder: (_, _) => const Scaffold(
            body: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: OtcommerceCartView(),
            ),
          ),
        ),
        GoRoute(
          path: '/shop/products/:provider/:itemId',
          name: 'otcommerce-product',
          builder: (context, state) => Scaffold(
            body: Column(
              children: [
                Text('Открыт товар ${state.pathParameters['itemId']}'),
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('Вернуться'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          otcommerceIdentityProvider.overrideWithValue('test:cart'),
          otcommerceCartScopeProvider.overrideWithValue(
            hasScope ? (identity: 'test:cart', codeId: 84) : null,
          ),
          otcommerceStoreApiProvider.overrideWithValue(api),
          clientCodesControllerProvider.overrideWith(_Codes.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: boundary == null
              ? null
              : (_, child) => RepaintBoundary(key: boundary, child: child),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('cart keeps content and busy row until fresh revision arrives', (
    tester,
  ) async {
    void expectAction(String tooltip, {required bool enabled}) {
      expect(
        tester.getSemantics(find.byTooltip(tooltip)),
        isSemantics(
          isButton: true,
          hasEnabledState: true,
          isEnabled: enabled,
          hasTapAction: enabled,
          tooltip: tooltip,
        ),
      );
    }

    final api = _Store()
      ..updatePending = Completer<void>()
      ..refreshPending = Completer<List<OtcommerceCartLine>>();
    await mount(tester, api);
    expectAction('Уменьшить', enabled: false);
    expectAction('Удалить', enabled: true);
    await tester.tap(find.byTooltip('Увеличить'));
    await tester.pump();
    expect(api.writes, 1);
    expect(find.text('Товар в корзине'), findsOneWidget);
    expectAction('Увеличить', enabled: false);
    expectAction('Удалить', enabled: false);
    await tester.tap(find.byTooltip('Увеличить'));
    await tester.pump();
    expect(api.writes, 1);
    api.updatePending!.complete();
    await tester.pump();
    await tester.pump();
    expect(api.reads, 2);
    expect(find.text('Товар в корзине'), findsOneWidget);
    expectAction('Увеличить', enabled: false);
    api.refreshPending!.complete([line(2)]);
    await tester.pumpAndSettle();
    expectAction('Увеличить', enabled: true);
    expectAction('Уменьшить', enabled: true);
    expectAction('Удалить', enabled: true);
    expect(find.text('2'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('wholesale cart quantity uses one confirmed update', (
    tester,
  ) async {
    final api = _Store();
    await mount(tester, api);
    await tester.tap(find.byKey(const ValueKey('cart-quantity-line-1')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('quantity-editor-input')),
      '120',
    );
    await tester.pump();
    expect(api.writes, 0);
    await tester.tap(find.text('Применить'));
    await tester.pumpAndSettle();
    expect(api.writes, 1);
    expect(api.quantity, 120);
    expect(find.text('120'), findsOneWidget);
  });
  testWidgets('basket product opens pushed detail and returns to basket', (
    tester,
  ) async {
    await mount(tester, _Store());
    await tester.tap(find.byKey(const ValueKey('cart-product-title-line-1')));
    await tester.pumpAndSettle();
    expect(find.text('Открыт товар 123'), findsOneWidget);
    await tester.tap(find.text('Вернуться'));
    await tester.pumpAndSettle();
    expect(find.text('Товар в корзине'), findsOneWidget);
  });
  testWidgets('opening another color from the basket keeps its SKU', (
    tester,
  ) async {
    final rows = [
      for (final color in ['red', 'blue'])
        OtcommerceCartLine.fromJson({
          ...cartLine(1, id: color),
          'configurationId': color,
          'product': {
            'provider': '1688',
            'id': '123',
            'title': 'Товар',
            'configuredItems': [
              {'id': color, 'priceCny': 10},
            ],
          },
        }),
    ];
    await mount(tester, _Store()..savedLines = rows);
    for (final row in rows) {
      await tester.tap(find.byKey(ValueKey('cart-product-image-${row.id}')));
      await tester.pumpAndSettle();
      final context = tester.element(find.text('Открыт товар 123'));
      expect(GoRouterState.of(context).extra, same(row));
      await tester.tap(find.text('Вернуться'));
      await tester.pumpAndSettle();
    }
  });
  testWidgets(
    'cart opens checkout and respects a server response without submission readiness',
    (tester) async {
      final api = _Store();
      await mount(tester, api);
      await tester.ensureVisible(find.text('Оформить заказ'));
      expect(find.text('Отправка заказа пока недоступна.'), findsNothing);
      expect(find.text('Перейти к оформлению'), findsNothing);
      await tester.tap(find.text('Оформить заказ'));
      await tester.pumpAndSettle();
      expect(api.quotes, 1);
      expect(find.text('Проверка заказа'), findsOneWidget);
      expect(
        find.textContaining('Оформление заказа пока недоступно.'),
        findsOneWidget,
      );
      expect(find.text('Оплатить'), findsNothing);
    },
  );
  testWidgets('cart removal needs an explicit confirmation', (tester) async {
    final api = _Store();
    await mount(tester, api);
    await tester.tap(find.byTooltip('Удалить'));
    await tester.pumpAndSettle();
    expect(api.removes, 0);
    expect(find.byType(CargoSheetHandle), findsOneWidget);
    expect(
      tester.getCenter(find.text('Убрать товар из корзины?')).dy,
      greaterThan(
        tester.view.physicalSize.height / tester.view.devicePixelRatio / 2,
      ),
    );
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(api.removes, 0);
    await tester.tap(find.byTooltip('Удалить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Убрать'));
    await tester.pumpAndSettle();
    expect(api.removes, 1);
  });

  testWidgets(
    'quote marks only a newly expired line and checkout continues after removal',
    (tester) async {
      final api = _Store()..checkStaleProduct = true;
      const marker = ValueKey('cart-unavailable-stale-line');
      const submit = ValueKey('otcommerce-submit-order');
      await mount(tester, api, size: const Size(440, 1000));
      expect(find.text('Устаревшая сумка'), findsOneWidget);
      expect(find.byKey(marker), findsNothing);
      await tester.ensureVisible(find.text('Оформить заказ'));
      await tester.tap(find.text('Оформить заказ'));
      await tester.pumpAndSettle();
      expect(find.text('Устаревшая сумка × 1'), findsOneWidget);
      expect(find.text('Товар недоступен'), findsWidgets);
      expect(find.byKey(submit), findsNothing);
      await tester.tap(find.text('Вернуться в корзину'));
      await tester.pumpAndSettle();
      expect(find.byKey(marker), findsOneWidget);
      expect(
        find.byKey(const ValueKey('cart-unavailable-line-1')),
        findsNothing,
      );
      expect(api.removedIds, isEmpty);
      final remove = find.byKey(const ValueKey('cart-remove-stale-line'));
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Убрать'));
      await tester.pumpAndSettle();
      expect(api.removedIds, ['stale-line']);
      expect(find.byKey(marker), findsNothing);
      expect(find.text('Товар в корзине'), findsOneWidget);
      await tester.ensureVisible(find.text('Оформить заказ'));
      await tester.tap(find.text('Оформить заказ'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<FilledButton>(find.byKey(submit)).onPressed,
        isNotNull,
      );
      expect(api.quotes, 2);
    },
  );

  testWidgets('cart removal sheet matches Pixso button layout at 440 dp', (
    tester,
  ) async {
    final boundary = GlobalKey();
    await mount(
      tester,
      _Store(),
      boundary: boundary,
      size: const Size(440, 956),
    );
    await tester.tap(find.byTooltip('Удалить'));
    await tester.pumpAndSettle();
    final cancel = tester.getRect(
      find.widgetWithText(OutlinedButton, 'Отмена'),
    );
    final remove = tester.getRect(
      find.widgetWithText(OutlinedButton, 'Убрать'),
    );
    expect(cancel.size, const Size(200, 48));
    expect(remove.size, cancel.size);
    expect(remove.left - cancel.right, 8);
    expect(cancel.left, 16);
    expect(cancel.top, closeTo(886, 1));
    await savePixsoRender(
      tester,
      boundary,
      '4:3633909',
      environmentKey: 'PIXSO_CLEANUP_RENDER_DIR',
    );
  });
  testWidgets('missing scope has a working inline client selection', (
    tester,
  ) async {
    await mount(tester, _Store(), hasScope: false);
    expect(find.textContaining('верхнем меню'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('cart-select-client')));
    await tester.pumpAndSettle();
    expect(find.byType(ClientSwitcherSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
