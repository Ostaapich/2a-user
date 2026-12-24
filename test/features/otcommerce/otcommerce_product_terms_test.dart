import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_pricing.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_pricing_scope.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_terms.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_variants.dart';

import '../../helpers/pixso_render.dart';

const _flat = OtcommerceCommissionPolicy(mode: 'flat', percentBasisPoints: 500);

Map<String, dynamic> _color(String color, double price) => {
  'id': color,
  'priceCny': price,
  'listPriceCny': 20,
  'quantity': 20,
  'options': [
    {'propertyId': 'color', 'valueId': color, 'name': 'Цвет', 'value': color},
  ],
};

Future<GlobalKey> _mount(
  WidgetTester tester,
  Map<String, dynamic> fields, {
  bool zh = false,
  bool small = false,
  int quantity = 2,
  OtcommerceCommissionPolicy policy = _flat,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = small
      ? const Size(320, 520)
      : const Size(390, 844);
  addTearDown(tester.view.reset);
  final key = GlobalKey();
  final locale = Locale(zh ? 'zh' : 'ru');
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        otcommercePricingProvider.overrideWith(
          (ref) async => OtcommercePricingMetadata(
            policy: policy,
            rateMicro: BigInt.from(12000000),
          ),
        ),
        currentCnyRateProvider.overrideWith((ref) async => null),
      ],
      child: RepaintBoundary(
        key: key,
        child: MaterialApp(
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: [locale],
          locale: locale,
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Gilroy'),
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(small ? 1.3 : 1)),
                child: OtcommercePricingScope(
                  child: OtcommerceVariantPicker(
                    product: OtcommerceProduct.fromJson({
                      'provider': '1688',
                      'id': '123',
                      'title': 'Футболка женская из хлопка',
                      'priceCny': 10,
                      'configuredItems': [],
                      ...fields,
                    }),
                    initialSelection: const {},
                    initialQuantity: quantity,
                    purchaseIntent: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return key;
}

void main() {
  setUpAll(loadPixsoFonts);

  testWidgets('SKU price, discount and quantity fee are recomputed together', (
    tester,
  ) async {
    final key = await _mount(tester, {
      'configuredItems': [_color('Красный', 10), _color('Синий', 15)],
    });
    expect(find.byType(OtcommerceSelectionTotal), findsNothing);
    expect(find.text('−50%'), findsNothing);
    await tester.tap(find.text('Красный'));
    await tester.pumpAndSettle();
    expect(find.text('−50%'), findsOneWidget);
    expect(find.text('120,00 ₽'), findsOneWidget);
    expect(find.text('Комиссия 5%: +12,00 ₽'), findsOneWidget);
    expect(find.text('Итого за 2 шт.: 252,00 ₽'), findsOneWidget);
    await tester.tap(find.text('Синий'));
    await tester.pumpAndSettle();
    expect(find.text('−25%'), findsOneWidget);
    expect(find.text('Итого за 2 шт.: 378,00 ₽'), findsOneWidget);
    await tester.tap(find.byTooltip('Увеличить количество'));
    await tester.pumpAndSettle();
    expect(find.text('Итого за 3 шт.: 567,00 ₽'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await savePixsoRender(
      tester,
      key,
      'selected-variant',
      environmentKey: 'OT_TERMS_RENDER_DIR',
    );
  });

  for (final zh in [false, true]) {
    testWidgets(
      'MOQ, pack, step and tier remain usable at 320 dp / 130%, zh=$zh',
      (tester) async {
        final key = await _mount(
          tester,
          {
            'minOrderQuantity': 2,
            'orderQuantityStep': 2,
            'batchLotQuantity': 2,
            'priceTiers': [
              {'minQuantity': 4, 'priceCny': 8},
              {'minQuantity': 2, 'priceCny': 10},
            ],
          },
          zh: zh,
          small: true,
        );
        expect(find.text(zh ? '起订量 2 件' : 'Минимум 2 шт.'), findsOneWidget);
        expect(find.text(zh ? '每次增加 2 件' : 'Шаг 2 шт.'), findsOneWidget);
        expect(find.text(zh ? '每包 2 件' : 'В упаковке 2 шт.'), findsOneWidget);
        bool active(int min) =>
            tester
                .widget<Semantics>(find.byKey(ValueKey('wholesale-tier-$min')))
                .properties
                .selected ==
            true;
        expect(active(2), isTrue);
        expect(active(4), isFalse);
        final plus = find.byTooltip(zh ? '增加数量' : 'Увеличить количество');
        await tester.ensureVisible(plus);
        await tester.tap(plus);
        await tester.pumpAndSettle();
        expect(active(2), isFalse);
        expect(active(4), isTrue);
        final total = find.text(
          zh ? '4 件合计：403,20 ₽' : 'Итого за 4 шт.: 403,20 ₽',
        );
        await tester.ensureVisible(total);
        await tester.pumpAndSettle();
        expect(total, findsOneWidget);
        expect(
          find.byKey(const ValueKey('variant-confirm')).hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        if (!zh) {
          await savePixsoRender(
            tester,
            key,
            'wholesale-320',
            environmentKey: 'OT_TERMS_RENDER_DIR',
          );
        }
      },
    );
  }

  testWidgets(
    'different SKU and product tiers never promise a discount or total',
    (tester) async {
      await _mount(tester, {
        'priceTiers': [
          {'minQuantity': 2, 'priceCny': 8},
        ],
        'configuredItems': [
          {
            ..._color('Красный', 10),
            'priceTiers': [
              {'minQuantity': 2, 'priceCny': 7},
            ],
          },
        ],
      });
      expect(find.byType(OtcommerceSelectionTotal), findsNothing);
      expect(find.textContaining('Оптовая цена отличается'), findsOneWidget);
      FilledButton confirmation() => tester.widget<FilledButton>(
        find.byKey(const ValueKey('variant-confirm')),
      );
      expect(confirmation().onPressed, isNull);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      expect(find.text('84,00 ₽ / шт.'), findsOneWidget);
      expect(find.text('−50%'), findsNothing);
      await tester.tap(find.byTooltip('Уменьшить количество'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Оптовая цена отличается'), findsNothing);
      expect(confirmation().onPressed, isNotNull);
    },
  );

  testWidgets('basket-dependent fee displays only the known goods subtotal', (
    tester,
  ) async {
    await _mount(
      tester,
      {},
      policy: OtcommerceCommissionPolicy(
        mode: 'tiered',
        basis: 'order_subtotal',
        tiers: [
          OtcommerceCommissionTier(
            minimumKopecks: BigInt.zero,
            basisPoints: 500,
          ),
        ],
      ),
    );
    expect(find.text('За 2 шт. без комиссии 240,00 ₽'), findsOneWidget);
    expect(find.text('Комиссия зависит от суммы корзины'), findsOneWidget);
    expect(find.textContaining('Итого за'), findsNothing);
  });
}
