import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_sheet.dart';
import 'otcommerce_pricing_scope.dart';

class OtcommerceProductCard extends StatelessWidget {
  const OtcommerceProductCard({
    super.key,
    required this.product,
    required this.favorite,
    required this.onOpen,
    required this.onFavorite,
  });
  final OtcommerceProduct product;
  final bool favorite;
  final VoidCallback onOpen, onFavorite;
  @override
  Widget build(BuildContext context) => Material(
    color: context.appSurface(Colors.white),
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) => PageView.builder(
                    key: ValueKey('card-photos-${product.identity}'),
                    itemCount: product.imageUrls.isEmpty
                        ? 1
                        : product.imageUrls.length,
                    itemBuilder: (_, index) => OtcommerceProductImage(
                      url: product.imageUrls.isEmpty
                          ? null
                          : product.imageUrls[index],
                      fit: BoxFit.cover,
                      cacheWidth:
                          (constraints.maxWidth *
                                  MediaQuery.devicePixelRatioOf(context))
                              .round()
                              .clamp(160, 768),
                    ),
                  ),
                ),
                Positioned(
                  right: 7,
                  top: 7,
                  child: Material(
                    color: context
                        .appSurface(Colors.white)
                        .withValues(alpha: .94),
                    borderRadius: BorderRadius.circular(12),
                    child: IconButton(
                      tooltip: tr(
                        context,
                        ru: favorite ? 'Убрать из избранного' : 'В избранное',
                        zh: favorite ? '取消收藏' : '收藏商品',
                      ),
                      onPressed: onFavorite,
                      constraints: const BoxConstraints(
                        minWidth: 44,
                        minHeight: 44,
                      ),
                      icon: Icon(
                        favorite
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 20,
                        color: context.brandInk,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
            child: Text(
              otcommercePrice(context, product.priceCny),
              maxLines: 1,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: context.brandInk,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 3, 10, 0),
            child: OtcommerceCommissionBreakdown(
              priceCny: product.priceCny,
              compact: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 5, 10, 0),
            child: Text(
              product.title.isEmpty ? product.originalTitle : product.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.25,
                color: context.appInk,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    product.provider.label,
                    style: TextStyle(
                      fontSize: 11,
                      color: context.appSecondaryInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class OtcommerceStoreNotice extends StatelessWidget {
  const OtcommerceStoreNotice({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.icon = Icons.info_outline_rounded,
  });
  final String title, message;
  final VoidCallback? onRetry;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.appSurface(Colors.white),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: context.brandInk),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                message,
                style: TextStyle(
                  color: context.appSecondaryInk,
                  fontSize: 13,
                  height: 1.3,
                ),
              ),
              if (onRetry != null)
                TextButton(
                  onPressed: onRetry,
                  child: Text(tr(context, ru: 'Повторить', zh: '重试')),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class OtcommerceCategoryTiles extends StatelessWidget {
  const OtcommerceCategoryTiles({
    super.key,
    required this.categories,
    required this.onSelected,
    this.compact = false,
  });
  final List<OtcommerceCategory> categories;
  final ValueChanged<OtcommerceCategory> onSelected;
  final bool compact;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: (compact ? categories.take(6) : categories)
            .map(
              (category) => SizedBox(
                width: width,
                child: Material(
                  color: context.appSurface(Colors.white),
                  borderRadius: BorderRadius.circular(18),
                  child: InkWell(
                    onTap: () => onSelected(category),
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            category.children.isEmpty
                                ? Icons.category_outlined
                                : Icons.folder_open_rounded,
                            color: context.brandInk,
                            size: 23,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              category.name,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            )
            .toList(),
      );
    },
  );
}

class StorePurchaseListLink extends StatelessWidget {
  const StorePurchaseListLink({super.key});

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => context.push('/shop/cart'),
    icon: const Icon(Icons.list_alt_rounded, size: 18),
    label: Text(tr(context, ru: 'Список выкупа', zh: '代购清单')),
  );
}
