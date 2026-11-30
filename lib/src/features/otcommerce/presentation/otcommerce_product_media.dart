import 'package:flutter/material.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_pricing_scope.dart';
import '../domain/otcommerce_pricing.dart';

String otcommercePrice(BuildContext context, double? amount) {
  if (amount == null) return tr(context, ru: 'Цена уточняется', zh: '价格待确认');
  if (!OtcommercePricingScope.contains(context)) {
    return '¥ ${amount.toStringAsFixed(2)}';
  }
  final rub = OtcommercePricingScope.of(context)?.baseRub(amount);
  return rub == null
      ? tr(context, ru: 'Курс уточняется', zh: '汇率待确认')
      : otcommerceRubles(rub);
}

class OtcommerceProductImage extends StatelessWidget {
  const OtcommerceProductImage({
    super.key,
    required this.url,
    this.fit = BoxFit.contain,
    this.cacheWidth,
  });
  final String? url;
  final BoxFit fit;
  final int? cacheWidth;

  @override
  Widget build(BuildContext context) => url == null
      ? ColoredBox(
          color: CargoDesign(context).inset,
          child: Center(
            child: Icon(
              Icons.image_outlined,
              color: CargoDesign(context).secondary,
            ),
          ),
        )
      : OtcommerceCachedImage(url: url!, fit: fit, cacheWidth: cacheWidth);
}
