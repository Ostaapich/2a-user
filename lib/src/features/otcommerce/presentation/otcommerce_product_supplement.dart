import 'otcommerce_product_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_product_content_api.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_product_details.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_content.dart';
import 'otcommerce_product_gallery.dart';

class OtcommerceProductSupplement extends ConsumerWidget {
  const OtcommerceProductSupplement({
    super.key,
    required this.product,
    this.postDelivery = false,
    this.onCategory,
  });
  final bool postDelivery;
  final void Function(String id, String name)? onCategory;
  final OtcommerceProduct product;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = (
      provider: product.provider,
      itemId: product.id,
      language: AppCopy.languageOf(context),
    );
    final overview = ref.watch(otcommerceProductOverviewProvider(request));
    final data = overview.asData?.value;
    final vendor = data?.available == true ? data?.vendor : null;
    void openSeller() => context.pushNamed(
      'otcommerce-seller',
      queryParameters: {if (postDelivery) 'delivery': 'post'},
      pathParameters: {'provider': product.provider.code, 'itemId': product.id},
      extra: product,
    );
    final path = data?.categoryPath ?? const <OtcommerceCategoryLink>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OtcommerceProductContent(
          product: product,
          article: product.article ?? data?.article,
          showDescription: false,
        ),
        if (path.isNotEmpty) _CategoryPath(path: path, onCategory: onCategory),
        OtcommerceDeferredMedia(
          placeholder: const SizedBox(width: double.infinity, height: 24),
          preloadExtent: 0,
          builder: (_) =>
              _ProductDescription(product: product, request: request),
        ),
        if (product.hasMeaningfulSeller)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child:
                vendor != null &&
                    (vendor.name.isNotEmpty || vendor.shopName.isNotEmpty)
                ? OtcommerceVendorCard(vendor: vendor, onOpen: openSeller)
                : _SellerLink(onOpen: openSeller),
          ),
        if (overview.hasError)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  ref.invalidate(otcommerceProductOverviewProvider(request)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                tr(context, ru: 'Обновить сведения о товаре', zh: '重新加载商品信息'),
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryPath extends StatelessWidget {
  const _CategoryPath({required this.path, this.onCategory});
  final List<OtcommerceCategoryLink> path;
  final void Function(String id, String name)? onCategory;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final (index, category) in path.indexed)
            // Keep the separator with its category when the path wraps.
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                if (index > 0)
                  CargoIcon(
                    'catalogNext',
                    width: 13,
                    height: 13,
                    color: design.secondary,
                  ),
                Flexible(
                  child: category.id != null && onCategory != null
                      ? OutlinedButton(
                          onPressed: () =>
                              onCategory!(category.id!, category.name),
                          style: design.outline(foreground: design.accentInk),
                          child: Text(
                            category.name,
                            textAlign: TextAlign.center,
                          ),
                        )
                      : Text(
                          category.name,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                          ),
                        ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// Read through the same owner-scoped provider as the expanded description.
/// Never request an extra section on opening a product with only colour choices.
class OtcommerceSizeChartButton extends StatelessWidget {
  const OtcommerceSizeChartButton({super.key, required this.product});
  final OtcommerceProduct product;

  static final _sizes = RegExp(
    r'размер|尺码|尺寸|鞋码|规格|\bsize(?:s)?\b',
    caseSensitive: false,
  );

  @override
  Widget build(BuildContext context) {
    if (!product.configuredItems.any(
      (sku) => sku.options.any((option) => _sizes.hasMatch(option.name)),
    )) {
      return const SizedBox.shrink();
    }
    return Consumer(
      builder: (context, ref, _) {
        final request = (
          provider: product.provider,
          itemId: product.id,
          language: AppCopy.languageOf(context),
        );
        final description = ref
            .watch(otcommerceProductDescriptionProvider(request))
            .asData
            ?.value;
        if (description == null ||
            !description.available ||
            description.sizeChartImageUrls.isEmpty) {
          return const SizedBox.shrink();
        }
        return Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => showOtcommerceImageGallery(
              context,
              imageUrls: description.sizeChartImageUrls,
            ),
            icon: const Icon(Icons.straighten_rounded, size: 18),
            label: Text(tr(context, ru: 'Таблица размеров', zh: '尺码表')),
          ),
        );
      },
    );
  }
}

class _ProductDescription extends ConsumerWidget {
  const _ProductDescription({required this.product, required this.request});
  final OtcommerceProduct product;
  final OtcommerceContentRequest request;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final description = ref.watch(
      otcommerceProductDescriptionProvider(request),
    );
    final content = description.asData?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (description.isLoading && content == null)
          OtcommerceProductLoading(
            title: tr(context, ru: 'Описание', zh: '商品详情'),
          )
        else
          OtcommerceProductContent(
            product: product,
            descriptionBlocks: content?.blocks ?? const [],
            showSpecifications: false,
            descriptionText: content?.text,
            descriptionImageUrls: content?.imageUrls,
            sizeChartImageUrls: content?.sizeChartImageUrls ?? const [],
          ),
        if (description.hasError)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  ref.invalidate(otcommerceProductDescriptionProvider(request)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                tr(context, ru: 'Повторить загрузку описания', zh: '重新加载商品详情'),
              ),
            ),
          ),
      ],
    );
  }
}

class OtcommerceVendorCard extends StatelessWidget {
  const OtcommerceVendorCard({
    super.key,
    required this.vendor,
    required this.onOpen,
  });
  final OtcommerceVendor vendor;
  final VoidCallback onOpen;
  @override
  Widget build(BuildContext context) => Material(
    color: CargoDesign(context).surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: CargoDesign(context).border),
    ),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 42,
                height: 42,
                child: vendor.logoUrl == null
                    ? Icon(Icons.storefront_outlined, color: context.brandInk)
                    : ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: OtcommerceCachedImage(
                          url: vendor.logoUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 160,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, ru: 'Продавец', zh: '商家'),
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      vendor.shopName.isEmpty ? vendor.name : vendor.shopName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: context.appForeground(const Color(0xFF202024)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (vendor.location.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                vendor.location.join(', '),
                style: TextStyle(color: context.appSecondaryInk, fontSize: 12),
              ),
            ),
          if (vendor.itemScore != null ||
              vendor.serviceScore != null ||
              vendor.deliveryScore != null) ...[
            const SizedBox(height: 14),
            Column(
              spacing: 6,
              children: [
                if (vendor.itemScore != null)
                  _score(
                    context,
                    tr(context, ru: 'Качество товаров', zh: '商品质量'),
                    vendor.itemScore!,
                  ),
                if (vendor.serviceScore != null)
                  _score(
                    context,
                    tr(context, ru: 'Сервис', zh: '服务'),
                    vendor.serviceScore!,
                  ),
                if (vendor.deliveryScore != null)
                  _score(
                    context,
                    tr(context, ru: 'Отправка', zh: '发货'),
                    vendor.deliveryScore!,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _SellerLink(onOpen: onOpen),
        ],
      ),
    ),
  );
  Widget _score(BuildContext context, String label, double score) {
    final value = score
        .toStringAsFixed(1)
        .replaceAll(
          '.',
          const {'en', 'zh'}.contains(AppCopy.languageOf(context)) ? '.' : ',',
        );
    return Semantics(
      label: '$label $value/5',
      excludeSemantics: true,
      child: SizedBox(
        width: double.infinity,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var index = 0; index < 5; index++)
                  SizedBox(
                    width: 17,
                    height: 17,
                    child: Stack(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: context.appBorder(const Color(0xFFE3E7EE)),
                        ),
                        ClipRect(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            widthFactor: (score - index).clamp(0, 1).toDouble(),
                            child: const Icon(
                              Icons.star_rounded,
                              size: 17,
                              color: Color(0xFFEEA22A),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 6),
            Text(
              '$value/5',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _SellerLink extends StatelessWidget {
  const _SellerLink({required this.onOpen});
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    style: CargoDesign(context).outline(height: 44),
    onPressed: onOpen,
    child: Text(tr(context, ru: 'Смотреть товары продавца', zh: '查看商家的商品')),
  );
}
