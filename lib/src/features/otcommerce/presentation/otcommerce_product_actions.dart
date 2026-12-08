import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_pricing.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_identity.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_store_design.dart';

/// Product actions over the gallery, as observed on the mobile reference.
class OtcommerceGalleryActions extends StatelessWidget {
  const OtcommerceGalleryActions({
    super.key,
    required this.product,
    required this.favorite,
    required this.onFavorite,
    this.showProductActions = true,
  });
  final OtcommerceProduct product;
  final bool favorite;
  final VoidCallback? onFavorite;
  final bool showProductActions;
  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      children: [
        StoreBackButton(
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router == null || Navigator.of(context).canPop()) {
              Navigator.of(context).maybePop();
            } else {
              router.go('/shop');
            }
          },
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            product.provider.label,
            style: design.text(18, FontWeight.w800),
          ),
        ),
        if (showProductActions) ...[
          _surface(
            design,
            IconButton(
              tooltip: tr(context, ru: 'Избранное', zh: '收藏'),
              onPressed: onFavorite,
              icon: Icon(
                favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: design.ink,
                size: 21,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _surface(design, OtcommerceProductShareButton(product: product)),
        ],
      ],
    );
  }

  Widget _surface(CargoDesign design, Widget child) => Material(
    color: design.surface,
    shape: RoundedRectangleBorder(
      borderRadius: design.corners(12, 22),
      side: BorderSide(color: design.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: SizedBox(width: 44, height: 44, child: child),
  );
}

class OtcommerceProductPurchaseBar extends StatelessWidget {
  const OtcommerceProductPurchaseBar({
    super.key,
    required this.label,
    required this.actionLabel,
    required this.onPressed,
    required this.busy,
    this.pageMode = true,
  });
  final String label, actionLabel;
  final VoidCallback? onPressed;
  final bool busy, pageMode;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SafeArea(
      top: false,
      bottom: !pageMode,
      child: Padding(
        padding: pageMode
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          width: double.infinity,
          child: Tooltip(
            message: actionLabel,
            child: design.withCardShadow(
              FilledButton(
                key: const ValueKey('otcommerce-add-to-cart'),
                onPressed: onPressed,
                style: design
                    .filled(height: 46)
                    .copyWith(tapTargetSize: MaterialTapTargetSize.padded),
                child: busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Row(
                        children: [
                          const Icon(Icons.shopping_cart_outlined, size: 18),
                          Expanded(
                            child: Text(label, textAlign: TextAlign.center),
                          ),
                          const SizedBox(width: 18),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class OtcommerceProductSales extends StatelessWidget {
  const OtcommerceProductSales({super.key, required this.product});
  final OtcommerceProduct product;
  @override
  Widget build(BuildContext context) => product.salesCount == null
      ? const SizedBox.shrink()
      : Text(
          tr(
            context,
            ru: product.salesPeriodDays == 30
                ? 'Продаж за 30 дней: ${product.salesCount}'
                : 'Продаж: ${product.salesCount}',
            zh: product.salesPeriodDays == 30
                ? '近30天销量：${product.salesCount}'
                : '销量：${product.salesCount}',
          ),
          style: TextStyle(color: context.appSecondaryInk, fontSize: 12),
        );
}

class OtcommerceProductPriceBlock extends StatelessWidget {
  const OtcommerceProductPriceBlock({
    super.key,
    required this.product,
    required this.priceWidget,
    required this.priceCny,
    required this.quantity,
    required this.showOriginal,
    this.stock,
  });
  final OtcommerceProduct product;
  final Widget priceWidget;
  final double? priceCny;
  final int quantity;
  final bool showOriginal;
  final int? stock;
  @override
  Widget build(BuildContext context) {
    final quote = OtcommercePricingScope.policyKnown(context)
        ? OtcommercePricingScope.of(
            context,
          )?.quote(priceCny, quantity: quantity)
        : null;
    final percent = quote == null
        ? null
        : (quote.percent / 100).toStringAsFixed(
            quote.percent % 100 == 0 ? 0 : 2,
          );
    final design = CargoDesign(context);
    return Container(
      decoration: design.box(radius: 12, bubbleRadius: 24, raised: true),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              priceWidget,
              if (showOriginal &&
                  product.listPriceCny != null &&
                  product.priceCny != null &&
                  product.listPriceCny! > product.priceCny!)
                Text(
                  otcommercePrice(context, product.listPriceCny),
                  style: design
                      .text(14, FontWeight.w600, color: design.secondary)
                      .copyWith(decoration: TextDecoration.lineThrough),
                ),
            ],
          ),
          if (quote != null)
            Text(
              quote.percent == 0
                  ? tr(context, ru: 'Без комиссии', zh: '免服务费')
                  : tr(
                      context,
                      ru: 'Комиссия $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? ' за $quantity шт.' : ''}',
                      zh: '服务费 $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? '（$quantity 件）' : ''}',
                    ),
              style: design.text(13, FontWeight.w600, color: design.secondary),
            )
          else
            OtcommerceCommissionBreakdown(
              priceCny: priceCny,
              quantity: quantity,
              compact: true,
            ),
          if (quote != null &&
              (quantity > 1 || quote.commissionRub > BigInt.zero))
            Wrap(
              spacing: 8,
              children: [
                Text(
                  tr(context, ru: 'Итого с комиссией', zh: '含服务费合计'),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                ),
                Text(
                  otcommerceRubles(quote.totalRub),
                  key: const ValueKey('product-total-price'),
                  style: design.text(14, FontWeight.w800),
                ),
              ],
            ),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (product.minOrderQuantity case final minimum?)
                Text(
                  tr(context, ru: 'От $minimum шт.', zh: '$minimum 件起'),
                  style: design.text(13, FontWeight.w800),
                ),
              if (stock case final available?)
                Text(
                  tr(
                    context,
                    ru: 'В наличии $available шт.',
                    zh: '库存：$available 件',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                ),
              if (product.salesCount != null)
                OtcommerceProductSales(product: product),
            ],
          ),
        ],
      ),
    );
  }
}
