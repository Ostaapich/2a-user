import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_recommendations.dart';
import 'otcommerce_product_sheet.dart';

/// A pushed route preserves the catalog and its scroll position underneath.
class OtcommerceProductPage extends StatelessWidget {
  const OtcommerceProductPage({
    super.key,
    required this.provider,
    required this.itemId,
    this.preview,
    this.initialConfigurationId,
    this.postDelivery = false,
  });

  factory OtcommerceProductPage.fromRoute({
    required OtcommerceMarketplace provider,
    required String itemId,
    required Object? extra,
    bool postDelivery = false,
  }) {
    final line = extra is OtcommerceCartLine ? extra : null;
    final preview = extra is OtcommerceProduct ? extra : line?.product;
    return OtcommerceProductPage(
      provider: provider,
      itemId: itemId,
      preview: preview,
      initialConfigurationId: line?.configurationId,
      postDelivery: postDelivery,
    );
  }

  final OtcommerceMarketplace provider;
  final String? initialConfigurationId;
  final String itemId;
  final OtcommerceProduct? preview;
  final bool postDelivery;

  @override
  Widget build(BuildContext context) {
    final matches = preview?.provider == provider && preview?.id == itemId;
    final product = matches
        ? preview!
        : OtcommerceProduct.fromJson({'provider': provider.code, 'id': itemId});
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) => OtcommerceProductSheet(
          wideLayout: constraints.maxWidth >= 660,
          key: ValueKey('${provider.code}:$itemId'),
          preview: product,
          initialConfigurationId: matches ? initialConfigurationId : null,
          pageMode: true,
          postDelivery: postDelivery,
          afterDetailsSliverBuilder: (item) => OtcommerceProductRecommendations(
            key: ValueKey(item.identity),
            product: item,
            brandAction: _brandLink(context, item),
            onOpen: (next) => context.pushNamed(
              'otcommerce-product',
              queryParameters: {if (postDelivery) 'delivery': 'post'},
              pathParameters: {
                'provider': next.provider.code,
                'itemId': next.id,
              },
              extra: next,
            ),
          ),
        ),
      ),
    );
  }

  Widget? _brandLink(BuildContext context, OtcommerceProduct item) {
    final id = item.brandId;
    final brand = item.brandName;
    if (item.provider != OtcommerceMarketplace.poizon ||
        item.hasMeaningfulSeller ||
        id == null ||
        !OtcommerceFacets.validId(id) ||
        brand.isEmpty ||
        brand.length > 500) {
      return null;
    }
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: OutlinedButton.icon(
        key: const ValueKey('otcommerce-brand-products'),
        onPressed: () => context.pushNamed(
          'shop',
          queryParameters: {if (postDelivery) 'delivery': 'post'},
          extra: OtcommerceCollection(
            provider: item.provider,
            brand: (id: id, name: brand),
          ),
        ),
        icon: const Icon(Icons.storefront_outlined, size: 19),
        label: Text(
          tr(
            context,
            ru: 'Другие товары $brand',
            en: 'Other goods $brand',
            be: 'Іншыя тавары $brand',
            zh: '更多 $brand 商品',
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        style: CargoDesign(context).outline(),
      ),
    );
  }
}
