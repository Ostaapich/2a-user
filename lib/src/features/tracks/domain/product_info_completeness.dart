import 'track_item.dart';
import 'product_price.dart';
import 'tariff_product_rules.dart';

enum ProductInfoCompleteness {
  complete,
  missingNameOrQuantity,
  missingPhoto,
  missingPrice,
}

List<ProductInfoCompleteness> missingProductFields(
  ProductInfo? row,
  TariffProductRules policy,
) => [
  if (policy.nameQuantity &&
      ((row?.name?.trim().isEmpty ?? true) || (row?.quantity ?? 0) <= 0))
    ProductInfoCompleteness.missingNameOrQuantity,
  if (policy.photo && !hasSavedProductPhoto(row?.imageUrl))
    ProductInfoCompleteness.missingPhoto,
  if (policy.price && normalizedProductPriceCny(row?.priceCny) == null)
    ProductInfoCompleteness.missingPrice,
];

/// Compatibility for callers checking the original strict tariff.
ProductInfoCompleteness productInfoCompleteness(Iterable<ProductInfo> rows) {
  if (rows.isEmpty) return ProductInfoCompleteness.missingNameOrQuantity;
  const strict = TariffProductRules(nameQuantity: true, photo: true);
  final issues = rows
      .expand((row) => missingProductFields(row, strict))
      .toSet();
  if (issues.contains(ProductInfoCompleteness.missingNameOrQuantity)) {
    return ProductInfoCompleteness.missingNameOrQuantity;
  }
  return issues.firstOrNull ?? ProductInfoCompleteness.complete;
}

/// Only persisted ProductInfo.imageUrl counts, never draft pictures or reports.
bool hasSavedProductPhoto(String? value) =>
    value != null &&
    RegExp(
      r'^(https?://[^\s/]+/\S+|/(?!/)\S+)$',
      caseSensitive: false,
    ).hasMatch(value.trim());
