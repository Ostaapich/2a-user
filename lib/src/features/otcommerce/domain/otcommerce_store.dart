import 'otcommerce_product.dart';

enum OtcommerceStoreTab { home, catalog, favorites, cart }

/// In-app navigation only. Search still validates provider access and facet IDs.
class OtcommerceCollection {
  const OtcommerceCollection({
    required this.provider,
    this.category,
    this.brand,
  });
  final OtcommerceMarketplace provider;
  final OtcommerceCategory? category;
  final OtcommerceFacetValue? brand;
}

class OtcommerceCategory {
  const OtcommerceCategory({
    required this.id,
    required this.name,
    required this.provider,
    this.children = const [],
  });
  final String id, name;
  final OtcommerceMarketplace provider;
  final List<OtcommerceCategory> children;
  factory OtcommerceCategory.fromJson(Map<String, dynamic> json) =>
      OtcommerceCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        provider: OtcommerceMarketplace.parse(json['provider']),
        children: json['children'] == null || (json['children'] as List).isEmpty
            ? const []
            : List<OtcommerceCategory>.unmodifiable(
                (json['children'] as List).map(
                  (v) => OtcommerceCategory.fromJson(v as Map<String, dynamic>),
                ),
              ),
      );
}

class OtcommerceSection {
  const OtcommerceSection({
    required this.id,
    required this.title,
    required this.kind,
    required this.items,
  });
  final String id, title, kind;
  final List<OtcommerceProduct> items;
  factory OtcommerceSection.fromJson(Map<String, dynamic> json) =>
      OtcommerceSection(
        id: json['id'] as String,
        title: json['title'] as String? ?? '',
        kind: json['kind'] as String? ?? '',
        items: (json['items'] as List? ?? [])
            .map((v) => OtcommerceProduct.fromJson(v as Map<String, dynamic>))
            .where((product) => !product.unavailable)
            .toList(growable: false),
      );
}

class OtcommerceStorefront {
  const OtcommerceStorefront({
    this.categories = const [],
    this.sections = const [],
    this.partial = false,
  });
  final List<OtcommerceCategory> categories;
  final List<OtcommerceSection> sections;
  final bool partial;
  factory OtcommerceStorefront.fromJson(Map<String, dynamic> json) =>
      OtcommerceStorefront(
        categories: (json['categories'] as List? ?? [])
            .map((v) => OtcommerceCategory.fromJson(v as Map<String, dynamic>))
            .toList(growable: false),
        sections: (json['sections'] as List? ?? [])
            .map((v) => OtcommerceSection.fromJson(v as Map<String, dynamic>))
            .toList(growable: false),
        partial: json['partial'] == true,
      );
}

class OtcommerceCartLine {
  const OtcommerceCartLine({
    required this.id,
    required this.product,
    required this.configurationId,
    required this.quantity,
    required this.selected,
    required this.revision,
  });
  final String id;
  final OtcommerceProduct product;
  final String? configurationId;
  final int quantity, revision;
  final bool selected;
  OtcommerceSku? get sku =>
      product.configuredItems.where((v) => v.id == configurationId).firstOrNull;
  String? get imageUrl =>
      product.variantImageUrl(sku) ?? product.imageUrls.firstOrNull;
  double? get priceCny =>
      configurationId == null ? product.priceCny : sku?.priceCny;
  String get variantLabel => sku?.optionLabels.join(' · ') ?? '';
  factory OtcommerceCartLine.fromJson(Map<String, dynamic> json) =>
      OtcommerceCartLine(
        id: json['id'].toString(),
        product: OtcommerceProduct.fromJson(
          json['product'] as Map<String, dynamic>,
        ),
        configurationId: json['configurationId'] as String?,
        quantity: json['quantity'] as int,
        selected: json['selected'] == true,
        revision: json['revision'] as int,
      );
}

/// Options must resolve to one exact configuration; partial selections never pick the first SKU.
OtcommerceSku? resolveOtcommerceSku(
  List<OtcommerceSku> skus,
  Map<String, String> selection,
) {
  if (skus.length == 1 && skus.single.options.isEmpty && selection.isEmpty) {
    return skus.single;
  }
  if (skus.isEmpty || selection.isEmpty) return null;
  OtcommerceSku? match;
  for (final sku in skus) {
    if (sku.options.isEmpty ||
        !sku.options.every((o) => selection[o.propertyId] == o.valueId)) {
      continue;
    }
    if (match != null) return null;
    match = sku;
  }
  return match;
}
