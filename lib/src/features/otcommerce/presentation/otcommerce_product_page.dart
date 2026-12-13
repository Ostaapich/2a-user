import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../post/presentation/post_design.dart';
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
    this.postDelivery = false,
  });

  final OtcommerceMarketplace provider;
  final String itemId;
  final OtcommerceProduct? preview;
  final bool postDelivery;

  @override
  Widget build(BuildContext context) {
    final product = preview?.provider == provider && preview?.id == itemId
        ? preview!
        : OtcommerceProduct.fromJson({'provider': provider.code, 'id': itemId});
    final postWide = postDelivery && PostDesign(context).wide;
    return Padding(
      padding: postWide
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16),
      child: LayoutBuilder(
        builder: (context, constraints) => OtcommerceProductSheet(
          wideLayout: postWide || constraints.maxWidth >= 660,
          key: ValueKey('${provider.code}:$itemId'),
          preview: product,
          pageMode: true,
          postDelivery: postDelivery,
          afterDetailsSliverBuilder: (item) => OtcommerceProductRecommendations(
            key: ValueKey(item.identity),
            product: item,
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
}
