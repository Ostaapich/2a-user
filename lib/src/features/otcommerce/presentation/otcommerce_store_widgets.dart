import 'package:flutter/material.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_sheet.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_store_design.dart';

SliverGridDelegate storeProductGrid(BuildContext context, double width) {
  final textScaler = MediaQuery.textScalerOf(context);
  final largeText = textScaler.scale(13) > 18;
  return SliverGridDelegateWithFixedCrossAxisCount(
    crossAxisCount: largeText
        ? 1
        : switch (width) {
            >= 1350 => 5,
            >= 690 => 4,
            >= 540 => 3,
            _ => 2,
          },
    mainAxisSpacing: 12,
    crossAxisSpacing: 11,
    mainAxisExtent: largeText
        ? 360 + textScaler.scale(20)
        : (CargoDesign(context).bubble ? 256 : 250),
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
    return StoreTicket(
      onTap: onOpen,
      top: Expanded(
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
                  constraints: const BoxConstraints(
                    minWidth: 44,
                    minHeight: 44,
                  ),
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
        ),
      ),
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
