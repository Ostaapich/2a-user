import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../domain/otcommerce_product.dart';
import 'otcommerce_product_recommendations.dart';
import 'otcommerce_product_sheet.dart';

/// A pushed route preserves the catalog and its scroll position underneath.
class OtcommerceProductPage extends StatelessWidget {
  const OtcommerceProductPage({
    super.key,
    required this.provider,
    required this.itemId,
    this.preview,
  });

  final OtcommerceMarketplace provider;
  final String itemId;
  final OtcommerceProduct? preview;

  @override
  Widget build(BuildContext context) {
    final product = preview?.provider == provider && preview?.id == itemId
        ? preview!
        : OtcommerceProduct.fromJson({'provider': provider.code, 'id': itemId});
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) => OtcommerceProductSheet(
          wideLayout: constraints.maxWidth >= 660,
          key: ValueKey('${provider.code}:$itemId'),
          preview: product,
          pageMode: true,
          afterDetailsSliverBuilder: (item) => OtcommerceProductRecommendations(
            key: ValueKey(item.identity),
            product: item,
            onOpen: (next) => context.pushNamed(
              'otcommerce-product',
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
}
