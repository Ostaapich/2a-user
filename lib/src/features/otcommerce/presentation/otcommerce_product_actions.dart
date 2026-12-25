import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_pricing.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_identity.dart';
import 'otcommerce_product_terms.dart';
import 'otcommerce_store_design.dart';

/// Product actions over the gallery, as observed on the mobile reference.
class OtcommerceGalleryActions extends StatelessWidget {
  const OtcommerceGalleryActions({
    super.key,
    required this.product,
    required this.favorite,
    required this.onFavorite,
    this.showProductActions = true,
    required this.postDelivery,
  });
  final OtcommerceProduct product;
  final bool favorite;
  final VoidCallback? onFavorite;
  final bool showProductActions, postDelivery;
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
              router.go(postDelivery ? '/shop?delivery=post' : '/shop');
            }
          },
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            product.marketplaceLabel,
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
    this.totalLabel,
    required this.onPressed,
    required this.busy,
    this.retry = false,
    this.loading = false,
    this.pageMode = true,
  });
  final String label, actionLabel;
  final String? totalLabel;
  final VoidCallback? onPressed;
  final bool busy, pageMode, retry, loading;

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
            message: loading
                ? tr(context, ru: 'Карточка товара', zh: '商品详情')
                : actionLabel,
            child: design.withCardShadow(
              FilledButton(
                key: retry
                    ? const ValueKey('otcommerce-retry-product')
                    : const ValueKey('otcommerce-add-to-cart'),
                onPressed: onPressed,
                style: design
                    .filled(height: 46)
                    .copyWith(
                      tapTargetSize: MaterialTapTargetSize.padded,
                      backgroundColor: loading
                          ? WidgetStatePropertyAll(design.surface)
                          : null,
                    ),
                child: loading
                    ? const AppSkeleton(
                        kind: SkeletonKind.bar,
                        height: 18,
                        framed: false,
                      )
                    : busy
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Row(
                        children: [
                          Icon(
                            retry
                                ? Icons.refresh_rounded
                                : Icons.shopping_cart_outlined,
                            size: 18,
                          ),
                          Expanded(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (totalLabel case final total?)
                            Flexible(
                              child: Text(
                                total,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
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
  String get _sales => product.salesCount.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '\u00a0',
  );
  @override
  Widget build(BuildContext context) => product.salesCount == null
      ? const SizedBox.shrink()
      : Text(
          tr(
            context,
            ru: product.salesPeriodDays == 30
                ? 'Продаж за 30 дней: $_sales'
                : 'Продаж: $_sales',
            en: product.salesPeriodDays == 30
                ? 'Sold in 30 days: $_sales'
                : 'Sold: $_sales',
            be: product.salesPeriodDays == 30
                ? 'Продажы за 30 дзён: $_sales'
                : 'Продажы: $_sales',
            zh: product.salesPeriodDays == 30 ? '近30天销量：$_sales' : '销量：$_sales',
          ),
          style: CargoDesign(
            context,
          ).text(13, FontWeight.w600, color: context.appSecondaryInk),
        );
}

class OtcommerceProductPriceBlock extends StatelessWidget {
  const OtcommerceProductPriceBlock({
    super.key,
    required this.product,
    required this.priceWidget,
    required this.priceCny,
    required this.quantity,
    required this.sku,
    required this.conflict,
    this.preview = false,
    this.title,
    this.stock,
  });
  final OtcommerceProduct product;
  final Widget priceWidget;
  final double? priceCny;
  final int quantity;
  final OtcommerceSku? sku;
  final bool conflict, preview;
  final String? title;
  final int? stock;
  @override
  Widget build(BuildContext context) {
    // Until a SKU is chosen, the advertised starting price is not a quote.
    final starting =
        preview || (sku == null && product.configuredItems.isNotEmpty);
    final unitPrice = starting ? null : priceCny;
    final quote = !conflict && OtcommercePricingScope.policyKnown(context)
        ? OtcommercePricingScope.of(
            context,
          )?.quote(unitPrice, quantity: quantity)
        : null;
    final percent = quote == null
        ? null
        : (quote.percent / 100).toStringAsFixed(
            quote.percent % 100 == 0 ? 0 : 2,
          );
    final design = CargoDesign(context);
    return Container(
      decoration: design.box(radius: 14, bubbleRadius: 24),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Wrap(
            spacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              priceWidget,
              if (!conflict && !starting)
                OtcommerceProductDiscount(
                  priceCny: priceCny,
                  listPriceCny: sku != null
                      ? sku?.listPriceCny
                      : (product.priceCny == priceCny
                            ? product.listPriceCny
                            : null),
                ),
            ],
          ),
          Wrap(
            spacing: 14,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (quote != null)
                Text(
                  quote.percent == 0
                      ? tr(context, ru: 'Без комиссии', zh: '免服务费')
                      : tr(
                          context,
                          ru: 'Комиссия $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? ' за $quantity шт.' : ''}',
                          en: 'Commission $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? ' за $quantity шт.' : ''}',
                          be: 'Камісія $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? ' за $quantity шт.' : ''}',
                          zh: '服务费 $percent% · ${otcommerceRubles(quote.commissionRub)}${quantity > 1 ? '（$quantity 件）' : ''}',
                        ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                )
              else if (!conflict)
                OtcommerceCommissionBreakdown(
                  priceCny: unitPrice,
                  captionStyle: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                  quantity: quantity,
                  compact: true,
                ),
              if (product.salesCount != null)
                OtcommerceProductSales(product: product),
            ],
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
              if (product.minOrderQuantity case final minimum? when minimum > 1)
                Text(
                  tr(
                    context,
                    ru: 'От $minimum шт.',
                    en: '$minimum units',
                    be: 'Ад $minimum шт.',
                    zh: '$minimum 件起',
                  ),
                  style: design.text(13, FontWeight.w800),
                ),
              if (stock case final available?)
                Text(
                  tr(
                    context,
                    ru: 'В наличии $available шт.',
                    en: '$available units available',
                    be: 'У наяўнасці $available шт.',
                    zh: '库存：$available 件',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                ),
              if (product.stuffStatus == 'Second' ||
                  product.stuffStatus == 'Unused')
                Text(
                  product.stuffStatus == 'Second'
                      ? tr(context, ru: 'Бывший в употреблении', zh: '二手')
                      : tr(context, ru: 'Не использовался', zh: '未使用'),
                  style: design.text(13, FontWeight.w700),
                ),
            ],
          ),
          OtcommerceProductTerms(
            product: product,
            sku: sku,
            quantity: quantity,
            showMinimum: false,
          ),
          if (title case final name? when name.isNotEmpty) ...[
            Divider(height: 12, thickness: 1, color: design.border),
            OtcommerceProductTitle(title: name),
          ],
        ],
      ),
    );
  }
}
