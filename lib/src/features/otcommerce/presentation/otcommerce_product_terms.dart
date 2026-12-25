import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_pricing.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_media.dart';

typedef _Tier = ({int minQuantity, double priceCny});

// Match store-state.ts: the highest qualifying product threshold applies.
// Never substitute a different wholesale price for a selected SKU.
_Tier? _applicableTier(List<_Tier> tiers, int quantity) {
  _Tier? best;
  for (final tier in tiers) {
    if (tier.minQuantity <= quantity &&
        (best == null || tier.minQuantity > best.minQuantity)) {
      best = tier;
    }
  }
  return best;
}

double? otcommerceTierPrice(OtcommerceProduct product, int quantity) =>
    _applicableTier(product.priceTiers, quantity)?.priceCny;

bool otcommerceTierConflict(
  OtcommerceProduct product,
  OtcommerceSku? sku,
  int quantity,
) {
  final tier = otcommerceTierPrice(product, quantity);
  return sku != null && tier != null && tier != sku.priceCny;
}

/// The two amounts must come from the same product, SKU or quantity tier.
class OtcommerceProductDiscount extends StatelessWidget {
  const OtcommerceProductDiscount({
    super.key,
    required this.priceCny,
    required this.listPriceCny,
  });

  final double? priceCny, listPriceCny;

  @override
  Widget build(BuildContext context) {
    final price = priceCny, list = listPriceCny;
    if (price == null || list == null || price <= 0 || list <= price) {
      return const SizedBox.shrink();
    }
    final cents = otcommerceScaledAmount(price.toString(), 2);
    final original = otcommerceScaledAmount(list.toString(), 2);
    if (cents == null ||
        original == null ||
        cents <= BigInt.zero ||
        original <= cents) {
      return const SizedBox.shrink();
    }
    if (OtcommercePricingScope.contains(context)) {
      final pricing = OtcommercePricingScope.of(context);
      final before = pricing?.baseRub(list);
      final now = pricing?.baseRub(price);
      if (before == null || now == null || before <= now) {
        return const SizedBox.shrink();
      }
    }
    final percent = ((original - cents) * BigInt.from(100)) ~/ original;
    final design = CargoDesign(context);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(
          otcommercePrice(context, list),
          style: design
              .text(13, FontWeight.w600, color: design.secondary)
              .copyWith(decoration: TextDecoration.lineThrough),
        ),
        if (percent > BigInt.zero)
          Text(
            '−$percent%',
            style: design.text(13, FontWeight.w800, color: design.accentInk),
          ),
      ],
    );
  }
}

/// Supplier pack size is informational. Only FirstLotQuantity/NextLotQuantity
/// constrain the existing basket validation.
class OtcommerceProductTerms extends StatelessWidget {
  const OtcommerceProductTerms({
    super.key,
    required this.product,
    required this.sku,
    required this.quantity,
    this.showMinimum = true,
  });

  final OtcommerceProduct product;
  final OtcommerceSku? sku;
  final int quantity;
  final bool showMinimum;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final minimum = product.minOrderQuantity ?? 1;
    final step = product.orderQuantityStep ?? 1;
    final pack = product.batchLotQuantity ?? 1;
    final labels = [
      if (showMinimum && minimum > 1)
        tr(
          context,
          ru: 'Минимум $minimum шт.',
          en: 'Minimum $minimum units',
          be: 'Мінімум $minimum шт.',
          zh: '起订量 $minimum 件',
        ),
      if (step > 1)
        tr(
          context,
          ru: 'Шаг $step шт.',
          en: 'Step $step units',
          be: 'Крок $step шт.',
          zh: '每次增加 $step 件',
        ),
      if (pack > 1)
        tr(
          context,
          ru: 'В упаковке $pack шт.',
          en: '$pack units in package',
          be: 'У пакаванні $pack шт.',
          zh: '每包 $pack 件',
        ),
    ];
    final selected = sku;
    final skuTiers = selected?.priceTiers;
    final specific = skuTiers != null && skuTiers.isNotEmpty;
    final tiers = specific ? skuTiers : product.priceTiers;
    if (tiers.isEmpty && labels.isEmpty) return const SizedBox.shrink();
    final conflict = otcommerceTierConflict(product, selected, quantity);
    final active = _applicableTier(tiers, quantity);
    final stock =
        selected?.quantity ??
        (product.configuredItems.isEmpty ? product.quantity : null);
    final applies =
        active != null &&
        !product.unavailable &&
        product.configurationsAvailable &&
        quantity >= minimum &&
        (quantity - minimum) % step == 0 &&
        (stock == null || stock >= quantity) &&
        !conflict &&
        (product.configuredItems.isEmpty ||
            selected?.priceCny == active.priceCny);
    final caption = design.text(13, FontWeight.w600, color: design.secondary);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        if (labels.isNotEmpty)
          Wrap(
            spacing: 10,
            runSpacing: 4,
            children: [for (final label in labels) Text(label, style: caption)],
          ),
        if (tiers.isNotEmpty) ...[
          Text(
            tr(context, ru: 'Оптовые цены', zh: '阶梯价格'),
            style: design.text(14, FontWeight.w700),
          ),
          for (final tier in tiers)
            _TierRow(tier: tier, active: applies && tier == active),
          if (conflict)
            Text(
              tr(
                context,
                ru: 'Оптовая цена отличается от цены варианта. Измените количество или вариант.',
                zh: '批发价与所选规格价格不一致，请更改数量或规格。',
              ),
              style: design.text(13, FontWeight.w600, color: design.dangerInk),
            )
          else if (product.configuredItems.isNotEmpty && !applies)
            Text(
              tr(
                context,
                ru: 'Цена зависит от выбранного варианта.',
                zh: '实际价格以所选规格为准。',
              ),
              style: caption,
            ),
        ],
      ],
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({required this.tier, required this.active});
  final _Tier tier;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final style = design.text(
      13,
      active ? FontWeight.w800 : FontWeight.w600,
      color: active ? design.accentInk : design.secondary,
    );
    return Semantics(
      selected: active,
      key: ValueKey('wholesale-tier-${tier.minQuantity}'),
      child: DecoratedBox(
        decoration: design.box(
          color: active ? design.inset : design.surface,
          radius: 10,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(
                tr(
                  context,
                  ru: 'От ${tier.minQuantity} шт.',
                  en: '${tier.minQuantity} units',
                  be: 'Ад ${tier.minQuantity} шт.',
                  zh: '${tier.minQuantity} 件起',
                ),
                style: style,
              ),
              Text(
                tr(
                  context,
                  ru: '${otcommercePrice(context, tier.priceCny)} / шт.',
                  en: '${otcommercePrice(context, tier.priceCny)} / unit',
                  be: '${otcommercePrice(context, tier.priceCny)} /шт.',
                  zh: '${otcommercePrice(context, tier.priceCny)} / 件',
                ),
                style: style,
              ),
              if (active)
                Icon(Icons.check_rounded, color: design.accentInk, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class OtcommerceSelectionTotal extends StatelessWidget {
  const OtcommerceSelectionTotal({
    super.key,
    required this.priceCny,
    required this.quantity,
  });

  final double priceCny;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    final pricing = OtcommercePricingScope.of(context);
    final subtotal = pricing?.baseRub(priceCny, quantity: quantity);
    // Order-subtotal policies need the selected basket across all providers.
    // A missing policy must not silently become a 0% commission.
    final feePending =
        !OtcommercePricingScope.policyKnown(context) ||
        pricing?.quote(priceCny, quantity: quantity) == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        if (subtotal != null && feePending)
          Text(
            tr(
              context,
              ru: 'За $quantity шт. без комиссии ${otcommerceRubles(subtotal)}',
              en: '$quantity units without commission ${otcommerceRubles(subtotal)}',
              be: 'За $quantity шт. без камісій ${otcommerceRubles(subtotal)}',
              zh: '$quantity 件小计（不含服务费）${otcommerceRubles(subtotal)}',
            ),
            style: CargoDesign(context).text(14, FontWeight.w700),
          ),
        OtcommerceCommissionBreakdown(priceCny: priceCny, quantity: quantity),
      ],
    );
  }
}
