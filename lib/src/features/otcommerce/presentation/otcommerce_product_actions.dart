import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_pricing.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_identity.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_product_surface.dart';

/// Product actions over the gallery, as observed on the mobile reference.
class OtcommerceGalleryActions extends StatelessWidget {
  const OtcommerceGalleryActions({
    super.key,
    required this.product,
    required this.favorite,
    required this.onFavorite,
  });
  final OtcommerceProduct product;
  final bool favorite;
  final VoidCallback? onFavorite;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      _surface(
        IconButton(
          tooltip: tr(context, ru: 'Назад', zh: '返回'),
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      const SizedBox(width: 8),
      Container(
        height: 44,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          product.provider.label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
      ),
      const Spacer(),
      _surface(
        IconButton(
          tooltip: tr(context, ru: 'Избранное', zh: '收藏'),
          onPressed: onFavorite,
          icon: Icon(
            favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            color: context.brandPrimary,
          ),
        ),
      ),
      const SizedBox(width: 8),
      _surface(OtcommerceProductShareButton(product: product)),
    ],
  );
  Widget _surface(Widget child) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: SizedBox(width: 44, height: 44, child: child),
  );
}

/// The purchase action and actual amount remain visible above the store footer.
class OtcommerceProductPurchaseBar extends StatelessWidget {
  const OtcommerceProductPurchaseBar({
    super.key,
    required this.priceCny,
    required this.startingPriceCny,
    required this.quantity,
    required this.label,
    required this.onPressed,
    required this.busy,
    required this.added,
    required this.hasCartScope,
    this.pageMode = true,
    this.selectionLabel = '',
    this.stock,
    this.minimum,
  });
  final double? priceCny, startingPriceCny;
  final int quantity;
  final String label, selectionLabel;
  final VoidCallback? onPressed;
  final bool busy, added, hasCartScope, pageMode;
  final int? stock, minimum;
  @override
  Widget build(BuildContext context) {
    final pricing = OtcommercePricingScope.of(context);
    final total = OtcommercePricingScope.policyKnown(context)
        ? pricing?.quote(priceCny, quantity: quantity)
        : null;
    final price = total != null
        ? otcommerceRubles(total.totalRub)
        : startingPriceCny != null
        ? tr(
            context,
            ru: 'От ${otcommercePrice(context, startingPriceCny)}',
            zh: '${otcommercePrice(context, startingPriceCny)}起',
          )
        : otcommercePrice(context, priceCny);
    final details = [
      if (stock != null)
        tr(context, ru: 'Доступно: $stock шт.', zh: '库存：$stock 件'),
      if (minimum != null)
        tr(context, ru: 'от $minimum шт.', zh: '$minimum 件起'),
    ].join(' · ');
    final summary = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          price,
          key: const ValueKey('product-sticky-price'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: context.brandPrimary,
          ),
        ),
        if (details.isNotEmpty) ...[
          const SizedBox(height: 3),
          Text(
            details,
            key: const ValueKey('purchase-stock-minimum'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
    return SafeArea(
      top: false,
      bottom: !pageMode,
      child: Padding(
        padding: pageMode
            ? const EdgeInsets.only(top: 8)
            : const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: OtcommerceProductSurface(
          enabled: pageMode,
          elevated: true,
          padding: 8,
          child: Row(
            children: [
              if (pageMode)
                Expanded(
                  child: Tooltip(
                    message: [
                      if (total != null)
                        tr(context, ru: 'Итого с комиссией', zh: '含服务费合计'),
                      details,
                    ].where((s) => s.isNotEmpty).join(' · '),
                    child: summary,
                  ),
                ),
              if (!pageMode) const Spacer(),
              const SizedBox(width: 8),
              Tooltip(
                message: label,
                child: FilledButton(
                  key: const ValueKey('otcommerce-add-to-cart'),
                  onPressed: onPressed,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(52, 48),
                    padding: const EdgeInsets.all(12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Semantics(
                          label: label,
                          child: const Icon(Icons.shopping_cart_outlined),
                        ),
                ),
              ),
            ],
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
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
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
  });
  final OtcommerceProduct product;
  final Widget priceWidget;
  final double? priceCny;
  final int quantity;
  final bool showOriginal;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 15,
                  decoration: TextDecoration.lineThrough,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (quote != null)
              Text(
                quote.percent == 0
                    ? tr(context, ru: 'Без комиссии', zh: '免服务费')
                    : tr(
                        context,
                        ru: 'Комиссия $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? ' за $quantity шт.' : ''}',
                        zh: '服务费 $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? '（$quantity 件）' : ''}',
                      ),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              )
            else
              OtcommerceCommissionBreakdown(
                priceCny: priceCny,
                quantity: quantity,
                compact: true,
              ),
            if (product.salesCount != null)
              OtcommerceProductSales(product: product),
            if (product.minOrderQuantity != null)
              Text(
                tr(
                  context,
                  ru: 'Заказ от ${product.minOrderQuantity} шт.',
                  zh: '${product.minOrderQuantity} 件起订',
                ),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
