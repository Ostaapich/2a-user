import 'otcommerce_product_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_product_content_api.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_product_details.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_content.dart';

class OtcommerceProductSupplement extends ConsumerWidget {
  const OtcommerceProductSupplement({super.key, required this.product});
  final OtcommerceProduct product;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final request = (
      provider: product.provider,
      itemId: product.id,
      language: isZh(context) ? 'zh' : 'ru',
    );
    final overview = ref.watch(otcommerceProductOverviewProvider(request));
    final data = overview.asData?.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (overview.isLoading && data == null)
          OtcommerceProductLoading(
            title: tr(context, ru: 'Продавец', zh: '商家'),
          ),
        if (data != null && data.available) ...[
          if (data.vendor != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: OtcommerceVendorCard(
                vendor: data.vendor!,
                onOpen: () => context.pushNamed(
                  'otcommerce-seller',
                  pathParameters: {
                    'provider': product.provider.code,
                    'itemId': product.id,
                  },
                  extra: product,
                ),
              ),
            ),
        ],
        OtcommerceProductContent(
          product: product,
          article: data?.article,
          showDescription: false,
        ),
        OtcommerceDeferredMedia(
          placeholder: const SizedBox(width: double.infinity, height: 24),
          preloadExtent: 0,
          builder: (_) => _ProductDescription(
            product: product,
            request: request,
            article: data?.article,
          ),
        ),
        if (overview.hasError)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () =>
                  ref.invalidate(otcommerceProductOverviewProvider(request)),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                tr(
                  context,
                  ru: 'Повторить сведения о продавце',
                  zh: '重新加载商家信息',
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ProductDescription extends ConsumerWidget {
  const _ProductDescription({
    required this.product,
    required this.request,
    this.article,
  });
  final String? article;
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
            article: article,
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
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onOpen,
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
                      ? Icon(
                          Icons.storefront_outlined,
                          color: context.brandPrimary,
                        )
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
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        vendor.shopName.isEmpty ? vendor.name : vendor.shopName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          color: Color(0xFF202024),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
            if (vendor.location.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  vendor.location.join(', '),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            if (vendor.itemScore != null ||
                vendor.serviceScore != null ||
                vendor.deliveryScore != null) ...[
              const SizedBox(height: 14),
              Text(
                tr(context, ru: 'Оценки продавца', zh: '商家评分'),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 16,
                runSpacing: 8,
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
            Text(
              tr(context, ru: 'Смотреть товары продавца', zh: '查看商家的商品'),
              style: TextStyle(
                color: context.brandPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _score(BuildContext context, String label, double score) {
    final value = score
        .toStringAsFixed(1)
        .replaceAll('.', isZh(context) ? '.' : ',');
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
                        const Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: Color(0xFFE3E7EE),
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
