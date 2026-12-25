import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/locale_text.dart';
import '../../post/presentation/post_design.dart';
import '../../post/presentation/post_widgets.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_product_gallery.dart';
import 'otcommerce_product_identity.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_store_design.dart';

/// The inline options preselect the existing SKU and quantity picker. Only the
/// picker can confirm a purchase and pass its validated selection to the cart.
class PostStoreProduct extends StatelessWidget {
  const PostStoreProduct({
    super.key,
    required this.product,
    required this.image,
    required this.priceBlock,
    required this.groups,
    required this.selection,
    required this.onOption,
    required this.favorite,
    required this.onFavorite,
    required this.onPurchase,
    required this.purchaseLabel,
  });
  final OtcommerceProduct product;
  final String? image;
  final Widget priceBlock;
  final Map<String, Map<String, OtcommerceOption>> groups;
  final Map<String, String> selection;
  final ValueChanged<OtcommerceOption>? onOption;
  final bool favorite;
  final VoidCallback? onFavorite, onPurchase;
  final String purchaseLabel;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final title = product.title.isEmpty ? product.originalTitle : product.title;
    void back() =>
        context.canPop() ? context.pop() : context.go('/post?tab=shop');
    final wide = d.wide;
    final actions = Wrap(
      spacing: 8,
      alignment: WrapAlignment.end,
      runSpacing: 6,
      children: [
        SizedBox.square(
          dimension: 44,
          child: IconButton.outlined(
            tooltip: tr(context, ru: 'Избранное', zh: '收藏'),
            onPressed: onFavorite,
            icon: Icon(
              favorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            ),
          ),
        ),
        SizedBox.square(
          dimension: 44,
          child: OtcommerceProductShareButton(product: product),
        ),
        PostWideButton(
          tr(context, ru: 'Корзина', zh: '购物车'),
          width: 140,
          outlined: true,
          onPressed: () => context.push('/shop/basket?delivery=post'),
        ),
      ],
    );
    Widget gallery(double ratio) => OtcommerceProductGallery(
      imageUrls: product.imageUrls,
      videoUrls: product.videoUrls,
      selectedImageUrl: image,
      imageBuilder: (_, url) =>
          OtcommerceProductImage(url: url, fit: BoxFit.cover),
      aspectRatio: ratio,
      cornerRadius: d.bubble ? 18 : 8,
      showSingleCounter: false,
      showThumbnails: false,
    );
    final options = [
      priceBlock,
      for (final group in groups.values)
        if (group.length <= 12) ...[
          SizedBox(height: wide ? 17 : 16),
          Text(
            group.values.first.name.isEmpty
                ? tr(context, ru: 'Вариант', zh: '规格')
                : group.values.first.name,
            style: wide
                ? d.text(15, FontWeight.w700)
                : d.text(14, FontWeight.w700, height: 17 / 14),
          ),
          SizedBox(height: wide ? 10 : 6),
          LayoutBuilder(
            builder: (context, box) {
              final columns = group.length.clamp(1, 3);
              return Wrap(
                spacing: wide ? 10 : 5,
                runSpacing: wide ? 10 : 5,
                children: [
                  for (final option in group.values)
                    SizedBox(
                      width: wide
                          ? null
                          : (box.maxWidth - 5 * (columns - 1)) / columns,
                      child: _option(context, option),
                    ),
                ],
              );
            },
          ),
        ],
      SizedBox(height: wide ? 22 : 16),
      PostStoreDelivery.preview(
        address: wide
            ? null
            : tr(
                context,
                ru: 'Товар поступит на склад 2A Post после выкупа.',
                zh: '采购后商品将送至 2A Post 仓库。',
              ),
      ),
    ];
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PostStoreHeading(
            title: title.isEmpty ? tr(context, ru: 'Товар', zh: '商品') : title,
            subtitle: product.marketplaceLabel,
            heading: title.length <= 28
                ? null
                : OtcommerceProductTitle(title: title),
            onBack: back,
          ),
          const SizedBox(height: 17),
          gallery(358 / 244),
          const SizedBox(height: 15),
          ...options,
          const SizedBox(height: 5),
          actions,
        ],
      );
    }
    final params = DecoratedBox(
      decoration: d.card(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...options,
            const SizedBox(height: 38),
            PostWideButton(
              purchaseLabel,
              key: const ValueKey('otcommerce-add-to-cart'),
              onPressed: onPurchase,
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostStoreWideHeading(
          title,
          subtitle: product.marketplaceLabel,
          onBack: back,
          actions: actions,
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, box) {
            final stacked =
                box.maxWidth < 620 ||
                MediaQuery.textScalerOf(context).scale(14) > 21;
            final width = stacked
                ? box.maxWidth
                : d.desktop
                ? (box.maxWidth * .51).roundToDouble()
                : box.maxWidth - 390;
            final photo = Container(
              width: width,
              decoration: d.card(),
              padding: const EdgeInsets.all(11),
              child: gallery((width - 24) / 404),
            );
            if (stacked) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [photo, params],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [
                photo,
                Expanded(child: params),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _option(BuildContext context, OtcommerceOption option) {
    final d = PostDesign(context);
    final selected = selection[option.propertyId] == option.valueId;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        key: ValueKey('post.store.${option.propertyId}.${option.valueId}'),
        onPressed: onOption == null ? null : () => onOption!(option),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          minimumSize: Size(72, d.wide ? 38 : 42),
          visualDensity: VisualDensity.standard,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              !d.wide && d.bubble ? 18 : d.controlRadius,
            ),
          ),
          side: BorderSide(color: selected ? d.mint : d.border),
          backgroundColor: selected
              ? d.mint
              : d.wide
              ? d.inset
              : d.surface,
          foregroundColor: selected
              ? d.deep
              : d.wide
              ? d.ink
              : d.secondary,
          textStyle: d.text(13, FontWeight.w800),
        ),
        child: Text(
          option.value.isNotEmpty
              ? option.value
              : tr(
                  context,
                  ru: 'Вариант ${groups[option.propertyId]!.keys.toList().indexOf(option.valueId) + 1}',
                  en: 'Option ${groups[option.propertyId]!.keys.toList().indexOf(option.valueId) + 1}',
                  be: 'Варыянт ${groups[option.propertyId]!.keys.toList().indexOf(option.valueId) + 1}',
                  zh: '款式 ${groups[option.propertyId]!.keys.toList().indexOf(option.valueId) + 1}',
                ),
        ),
      ),
    );
  }
}
