import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'otcommerce_order_error.dart';
import '../data/otcommerce_store_api.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_sheet.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_store_design.dart';

part 'otcommerce_store_grid_tile.dart';

// Reserve the sales line even when a supplier omits it, so pictures and
// prices in the same row line up. This excludes the ticket perforation.
double _catalogCaptionHeight(TextScaler scaler) => 15 + scaler.scale(96);

SliverGridDelegateWithFixedCrossAxisCount storeProductGrid(
  BuildContext context,
  double width,
) {
  final textScaler = MediaQuery.textScalerOf(context);
  final largeText = textScaler.scale(13) > 18;
  final columns = largeText
      ? 1
      : switch (width) {
          >= 1350 => 5,
          >= 690 => 4,
          >= 540 => 3,
          _ => 2,
        };
  const gap = 11.0;
  final tileWidth = (width - gap * (columns - 1)) / columns;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: columns,
    mainAxisSpacing: 12,
    crossAxisSpacing: gap,
    mainAxisExtent:
        tileWidth.clamp(150.0, 320.0) + 10 + _catalogCaptionHeight(textScaler),
  );
}

/// Keep the same sliver and tile geometry when the first or next page arrives.
SliverGrid storeProductSliver(
  BuildContext context,
  double width, {
  int itemCount = 0,
  IndexedWidgetBuilder? itemBuilder,
  bool loading = false,
}) {
  assert(itemCount == 0 || itemBuilder != null);
  final grid = storeProductGrid(context, width);
  final columns = grid.crossAxisCount;
  final pending = itemCount == 0 ? columns * 3 : columns - itemCount % columns;
  return SliverGrid.builder(
    gridDelegate: grid,
    itemCount: itemCount + (loading ? pending : 0),
    itemBuilder: (context, index) {
      if (index < itemCount) return itemBuilder!(context, index);
      return ExcludeSemantics(
        excluding: index != itemCount,
        child: const AppSkeleton(kind: SkeletonKind.product),
      );
    },
  );
}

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
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final pictures = Stack(
      fit: StackFit.expand,
      children: [
        if (product.imageUrls.isEmpty)
          const OtcommerceProductImage(url: null, fit: BoxFit.cover)
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final width =
                  (constraints.maxWidth *
                          MediaQuery.devicePixelRatioOf(context))
                      .round()
                      .clamp(160, 768);
              Widget photo(String url) => OtcommerceProductImage(
                url: url,
                fit: BoxFit.cover,
                cacheWidth: width,
              );
              if (product.imageUrls.length == 1) {
                return photo(product.imageUrls.single);
              }
              return PageView.builder(
                key: ValueKey('card-photos-${product.identity}'),
                itemCount: product.imageUrls.length,
                itemBuilder: (_, index) => photo(product.imageUrls[index]),
              );
            },
          ),
        if (product.isSearchAlternative)
          PositionedDirectional(
            start: 6,
            end: 6,
            bottom: 6,
            child: IgnorePointer(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: DecoratedBox(
                  decoration: design.box(radius: 8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: Text(
                      tr(context, ru: 'Похожий товар', zh: '相似商品'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: design.text(
                        11,
                        FontWeight.w700,
                        color: design.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        PositionedDirectional(
          end: 8,
          top: 8,
          child: Material(
            color: favorite ? design.dangerFill : design.surface,
            shape: RoundedRectangleBorder(
              borderRadius: design.corners(12, 22),
              side: BorderSide(color: design.border),
            ),
            child: IconButton(
              tooltip: tr(
                context,
                ru: favorite ? 'Убрать из избранного' : 'В избранное',
                zh: favorite ? '取消收藏' : '收藏商品',
              ),
              onPressed: onFavorite,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Icon(
                favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: 20,
                color: favorite ? design.dangerInk : design.ink,
              ),
            ),
          ),
        ),
      ],
    );
    return StoreTicket(
      onTap: onOpen,
      top: Expanded(child: pictures),
      bottom: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: _catalogCaptionHeight(MediaQuery.textScalerOf(context)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 3, 10, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                product.marketplaceLabel,
                maxLines: 1,
                style: design.text(
                  11,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 14,
                ),
              ),
              const SizedBox(height: 3),
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(32),
                child: Text(
                  product.title.isEmpty ? product.originalTitle : product.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: design.text(13, FontWeight.w800, lineHeight: 16),
                ),
              ),
              Text(
                otcommercePrice(context, product.priceCny),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: design.text(18, FontWeight.w900, lineHeight: 22),
              ),
              const SizedBox(height: 3),
              OtcommerceCommissionBreakdown(
                priceCny: product.priceCny,
                compact: true,
              ),
              _CatalogFacts(product: product),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogFacts extends StatelessWidget {
  const _CatalogFacts({required this.product});
  final OtcommerceProduct product;

  @override
  Widget build(BuildContext context) {
    final minimum = product.minOrderQuantity;
    final count = product.salesCount;
    final facts = [
      if (minimum != null && minimum > 1)
        tr(
          context,
          ru: 'От $minimum шт.',
          en: '$minimum units',
          be: 'Ад $minimum шт.',
          zh: '$minimum 件起',
        ),
      if (count != null)
        product.salesPeriodDays == 30
            ? tr(
                context,
                ru: '$count за 30 дн.',
                be: '$count за 30 дз.',
                en: '$count for 30 days',
                zh: '月销 $count',
              )
            : tr(
                context,
                ru: 'Продано $count',
                en: 'Sold $count',
                be: 'Прададзена $count',
                zh: '已售 $count',
              ),
    ];
    if (facts.isEmpty) return const SizedBox.shrink();
    final design = CargoDesign(context);
    return Text(
      facts.join(' · '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: design.text(11, FontWeight.w600, color: design.secondary),
    );
  }
}

const otcommerceMaxEmptyAutoPages = 2;

class OtcommerceContinueBrowsing extends StatelessWidget {
  const OtcommerceContinueBrowsing({
    super.key,
    required this.onPressed,
    this.label,
  });

  final VoidCallback onPressed;
  final String? label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8, bottom: 8),
    child: OutlinedButton(
      style: CargoDesign(context).outline(),
      onPressed: onPressed,
      child: Text(label ?? tr(context, ru: 'Показать ещё', zh: '加载更多')),
    ),
  );
}

class OtcommerceMaintenanceNotice extends StatelessWidget {
  const OtcommerceMaintenanceNotice({
    super.key,
    required this.providers,
    this.onShowAll,
    this.compact = false,
  });

  final List<OtcommerceMarketplace> providers;
  final VoidCallback? onShowAll;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final names = providers
        .map((market) => market.label)
        .join(isZh(context) ? '、' : ', ');
    final title = tr(
      context,
      ru: 'На $names ведутся технические работы',
      en: '$names Technical work under way',
      be: 'На $names вядуцца тэхнічныя работы',
      zh: '$names 正在维护中',
    );
    if (compact) {
      final design = CargoDesign(context);
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          spacing: 7,
          children: [
            Icon(Icons.build_outlined, size: 16, color: design.secondary),
            Expanded(
              child: Text(
                title,
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return OtcommerceStoreNotice(
      icon: Icons.build_outlined,
      title: title,
      message: onShowAll == null
          ? tr(
              context,
              ru: 'Товары временно недоступны. Загляните позже.',
              zh: '商品暂时不可用，请稍后再来。',
            )
          : tr(
              context,
              ru: 'Пока можно посмотреть товары на других площадках.',
              zh: '您可以先浏览其他平台的商品。',
            ),
      actionLabel: tr(context, ru: 'Все площадки', zh: '所有平台'),
      onRetry: onShowAll,
    );
  }
}

class OtcommerceStoreNotice extends StatelessWidget {
  const OtcommerceStoreNotice({
    super.key,
    required this.title,
    required this.message,
    this.onRetry,
    this.actionLabel,
    this.icon = Icons.info_outline_rounded,
    this.tone = OtcommerceNoticeTone.neutral,
  });

  final String title, message;
  final String? actionLabel;
  final VoidCallback? onRetry;
  final IconData icon;
  final OtcommerceNoticeTone tone;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final (fill, ink) = switch (tone) {
      OtcommerceNoticeTone.neutral => (design.inset, design.ink),
      OtcommerceNoticeTone.error => (design.dangerFill, design.dangerInk),
      OtcommerceNoticeTone.success => (
        design.dark ? const Color(0xFF233A31) : const Color(0xFFD9F4E7),
        design.statusInk('delivered'),
      ),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: design.box(
        radius: 14,
        bubbleRadius: 24,
        color: tone == OtcommerceNoticeTone.success ? fill : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 9,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: fill,
              borderRadius: design.corners(9, 17),
            ),
            child: SizedBox.square(
              dimension: 34,
              child: Icon(icon, size: 21, color: ink),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 5,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    title,
                    style: design.text(15, FontWeight.w800, color: ink),
                  ),
                ),
                Text(
                  message,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                ),
                if (onRetry != null)
                  OutlinedButton(
                    style: design.outline(),
                    onPressed: onRetry,
                    child: Text(
                      actionLabel ?? tr(context, ru: 'Повторить', zh: '重试'),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum OtcommerceNoticeTone { neutral, error, success }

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
