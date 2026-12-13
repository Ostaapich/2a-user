import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/error_utils.dart';
import '../data/otcommerce_store_api.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../post/presentation/post_design.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_sheet.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_store_design.dart';

part 'otcommerce_store_grid_tile.dart';

SliverGridDelegateWithFixedCrossAxisCount storeProductGrid(
  BuildContext context,
  double width, {
  bool postDelivery = false,
}) {
  final textScaler = MediaQuery.textScalerOf(context);
  final largeText = textScaler.scale(13) > 18;
  if (postDelivery && PostDesign(context).wide) {
    final desktop = PostDesign(context).desktop;
    return SliverGridDelegateWithFixedCrossAxisCount(
      crossAxisCount: largeText
          ? (desktop ? 2 : 1)
          : desktop
          ? 4
          : 2,
      crossAxisSpacing: 16,
      mainAxisSpacing: 16,
      mainAxisExtent: (desktop ? 248 : 265) + textScaler.scale(59),
    );
  }
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: largeText
        ? 1
        : switch (width) {
            >= 1350 => 5,
            >= 690 => 4,
            >= 540 => 3,
            _ => 2,
          },
    mainAxisSpacing: postDelivery ? 10 : 12,
    crossAxisSpacing: postDelivery ? 10 : 11,
    mainAxisExtent: postDelivery
        ? 128 + textScaler.scale(69)
        : largeText
        ? 360 + textScaler.scale(20)
        : (CargoDesign(context).bubble ? 256 : 250),
  );
}

/// Keep the same sliver and tile geometry when the first or next page arrives.
SliverGrid storeProductSliver(
  BuildContext context,
  double width, {
  int itemCount = 0,
  IndexedWidgetBuilder? itemBuilder,
  bool loading = false,
  bool postDelivery = false,
}) {
  assert(itemCount == 0 || itemBuilder != null);
  final grid = storeProductGrid(context, width, postDelivery: postDelivery);
  final columns = grid.crossAxisCount;
  final pending = itemCount == 0 ? columns * 3 : columns - itemCount % columns;
  return SliverGrid.builder(
    gridDelegate: grid,
    itemCount: itemCount + (loading ? pending : 0),
    itemBuilder: (context, index) {
      if (index < itemCount) return itemBuilder!(context, index);
      return ExcludeSemantics(
        excluding: index != itemCount,
        child: AppSkeleton(kind: SkeletonKind.product, post: postDelivery),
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
    this.postDelivery = false,
  });
  final OtcommerceProduct product;
  final bool favorite;
  final bool postDelivery;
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
        PositionedDirectional(
          end: postDelivery ? 2 : 8,
          top: postDelivery ? 2 : 8,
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
              style: postDelivery
                  ? IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: EdgeInsets.zero,
                    )
                  : null,
              constraints: postDelivery
                  ? const BoxConstraints.tightFor(width: 32, height: 32)
                  : const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Icon(
                favorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                size: postDelivery ? 15 : 20,
                color: favorite ? design.dangerInk : design.ink,
              ),
            ),
          ),
        ),
      ],
    );
    if (postDelivery) {
      final d = PostDesign(context);
      final wide = d.wide;
      final radius = wide
          ? d.radius
          : d.bubble
          ? 26.0
          : 16.0;
      return DecoratedBox(
        decoration: d.card(radius: radius),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onOpen,
            borderRadius: BorderRadius.circular(radius),
            child: Padding(
              padding: wide
                  ? const EdgeInsets.fromLTRB(10, 10, 10, 13)
                  : const EdgeInsets.fromLTRB(7, 7, 7, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
                      child: pictures,
                    ),
                  ),
                  Padding(
                    padding: wide
                        ? const EdgeInsets.fromLTRB(4, 12, 4, 0)
                        : const EdgeInsets.fromLTRB(5, 7, 5, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: wide ? 0 : 4,
                      children: [
                        Text(
                          product.provider.label,
                          style: d.text(
                            wide ? 12 : 11,
                            wide ? FontWeight.w500 : FontWeight.w700,
                            color: d.secondary,
                            height: wide ? 20 / 12 : 13 / 11,
                          ),
                        ),
                        if (wide) const SizedBox(height: 1),
                        Text(
                          product.title.isEmpty
                              ? product.originalTitle
                              : product.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: wide
                              ? d.text(16, FontWeight.w800, height: 19 / 16)
                              : d.text(13, FontWeight.w700, height: 16 / 13),
                        ),
                        if (wide) const SizedBox(height: 6),
                        Text(
                          postStoreYuan(context, product.priceCny),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: wide
                              ? d.text(17, FontWeight.w800, height: 20 / 17)
                              : d.text(15, FontWeight.w800, height: 18 / 15),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return StoreTicket(
      onTap: onOpen,
      top: Expanded(child: pictures),
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(10, 3, 10, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product.provider.label,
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
          ],
        ),
      ),
    );
  }
}

const otcommerceMaxEmptyAutoPages = 2;

class OtcommerceContinueBrowsing extends StatelessWidget {
  const OtcommerceContinueBrowsing({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      onPressed: onPressed,
      child: Text(tr(context, ru: 'Показать ещё', zh: '加载更多')),
    ),
  );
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
