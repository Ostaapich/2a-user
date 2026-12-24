import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_media.dart';

/// Both the selected options and the amount belong to the server quote.
class OtcommerceCheckoutItem extends StatelessWidget {
  const OtcommerceCheckoutItem({
    super.key,
    required this.line,
    required this.amount,
    required this.unavailable,
  });

  final OtcommerceCartLine line;
  final String amount;
  final bool unavailable;

  @override
  Widget build(BuildContext context) {
    final product = line.product;
    final title = product.title.isEmpty ? product.originalTitle : product.title;
    final variant = line.variantLabel;
    final design = CargoDesign(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          ClipRRect(
            borderRadius: design.corners(10, 14),
            child: SizedBox.square(
              dimension: 56,
              child: OtcommerceProductImage(
                url: line.imageUrl,
                cacheWidth: (56 * MediaQuery.devicePixelRatioOf(context))
                    .ceil()
                    .clamp(1, 320),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 4,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        unavailable ? '$title × ${line.quantity}' : title,
                        maxLines: unavailable ? null : 2,
                        overflow: unavailable ? null : TextOverflow.ellipsis,
                        style: design.text(14, FontWeight.w700),
                      ),
                    ),
                    if (!unavailable)
                      Text(
                        ' × ${line.quantity}',
                        style: design.text(14, FontWeight.w700),
                      ),
                  ],
                ),
                if (variant.isNotEmpty)
                  Text(
                    variant,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: design.secondary,
                    ),
                  ),
                Text(
                  amount,
                  style: design.text(
                    14,
                    FontWeight.w800,
                    color: unavailable ? design.dangerInk : design.ink,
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
