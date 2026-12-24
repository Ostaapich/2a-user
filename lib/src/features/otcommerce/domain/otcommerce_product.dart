enum OtcommerceMarketplace {
  alibaba1688('1688', '1688'),
  taobao('taobao', 'Taobao'),
  poizon('poizon', 'Poizon');

  const OtcommerceMarketplace(this.code, this.label);
  final String code;
  final String label;

  static OtcommerceMarketplace parse(Object? value) => values.firstWhere(
    (entry) => entry.code == value,
    orElse: () => throw const FormatException('Invalid marketplace'),
  );
}

double? _price(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value.toDouble() : null;

int? _quantity(Object? value) =>
    value is num &&
        value.isFinite &&
        value >= 0 &&
        value == value.truncateToDouble()
    ? value.toInt()
    : null;

int? _metadataCount(Object? value) {
  final count = _quantity(value);
  return count != null && count <= 9007199254740991 ? count : null;
}

List<String> otcommerceVideoUrls(Object? value) {
  if (value is! List) return const [];
  final urls = <String>{};
  for (final raw in value) {
    if (raw is! String || raw.length > 4096 || !raw.startsWith('https://')) {
      continue;
    }
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443) {
      continue;
    }
    final host = uri.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (!RegExp(
          r'^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,63}$',
        ).hasMatch(host) ||
        RegExp(
          r'(?:^|\.)(?:localhost|local|internal|lan|home|localdomain|test|invalid)$',
        ).hasMatch(host)) {
      continue;
    }
    urls.add(uri.toString());
    if (urls.length == 10) break;
  }
  return urls.toList(growable: false);
}

Map<String, dynamic> _map(Object? value) => value is Map<String, dynamic>
    ? value
    : throw const FormatException('Invalid product data');

List<Map<String, dynamic>> _records(Object? value) => value == null
    ? const []
    : (value as List).map(_map).toList(growable: false);

String _readableText(Object? preferred, Object? original) {
  for (final value in [preferred, original]) {
    if (value is String && value.trim().isNotEmpty) return value.trim();
  }
  return '';
}

String? _variantImage(Object? value) {
  if (value is! String) return null;
  final raw = value.trim();
  if (raw.isEmpty || raw.length > 4096) return null;
  final url = raw.startsWith('//') ? 'https:$raw' : raw;
  final uri = Uri.tryParse(url);
  if (uri == null ||
      !const {'http', 'https'}.contains(uri.scheme) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return url;
}

class OtcommerceOption {
  const OtcommerceOption({
    required this.propertyId,
    required this.valueId,
    required this.name,
    required this.value,
    this.imageUrl,
    this.isConfigurator = false,
  });
  final String propertyId, valueId, name, value;
  final String? imageUrl;
  final bool isConfigurator;
  factory OtcommerceOption.fromJson(Map<String, dynamic> json) =>
      OtcommerceOption(
        propertyId: json['propertyId'] as String? ?? '',
        valueId: json['valueId'] as String? ?? '',
        name: _readableText(json['name'], json['originalName']),
        value: _readableText(json['value'], json['originalValue']),
        imageUrl: _variantImage(json['imageUrl']),
        isConfigurator: json['isConfigurator'] == true,
      );
}

String? _optionalText(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;

String otcommerceBrand(Object? value) {
  final name = _optionalText(value);
  if (name == null ||
      RegExp(
        r'^(?:无品牌(?:[（(]无注册商标[）)]|/无注册商标)?|其他家?|other(?:/其他)?|no brand|без бренда)$',
        caseSensitive: false,
      ).hasMatch(name)) {
    return '';
  }
  return name;
}

List<({int minQuantity, double priceCny})> _tiers(Object? raw) {
  if (raw is! List) return const [];
  final tiers = <({int minQuantity, double priceCny})>[];
  for (final row in raw.whereType<Map>()) {
    final min = _metadataCount(row['minQuantity']);
    final amount = _price(row['priceCny']);
    if (min != null && min > 0 && amount != null && amount > 0) {
      tiers.add((minQuantity: min, priceCny: amount));
    }
  }
  return tiers..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
}

class OtcommerceSku {
  const OtcommerceSku({
    required this.id,
    required this.priceCny,
    required this.quantity,
    required this.optionLabels,
    this.priceTiers = const [],
    this.listPriceCny,
    this.options = const [],
    this.imageUrl,
  });

  final String id;
  final double? priceCny;
  final int? quantity;
  final List<String> optionLabels;
  final double? listPriceCny;
  final List<({int minQuantity, double priceCny})> priceTiers;
  final List<OtcommerceOption> options;
  final String? imageUrl;

  factory OtcommerceSku.fromJson(
    Map<String, dynamic> json, {
    bool fakeQuantity = false,
  }) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid configuration');
    }
    final options = _records(
      json['options'],
    ).map(OtcommerceOption.fromJson).toList(growable: false);
    return OtcommerceSku(
      id: id,
      imageUrl: _variantImage(json['imageUrl']),
      priceCny: _price(json['priceCny']),
      listPriceCny: _price(json['listPriceCny']),
      priceTiers: _tiers(json['priceTiers']),
      quantity: fakeQuantity ? null : _quantity(json['quantity']),
      options: options,
      optionLabels: options
          .map(
            (option) => [
              if (option.name.isNotEmpty) option.name,
              if (option.value.isNotEmpty) option.value,
            ].join(': '),
          )
          .where((label) => label.isNotEmpty)
          .toList(growable: false),
    );
  }
}

class OtcommerceProduct {
  const OtcommerceProduct({
    required this.provider,
    required this.id,
    required this.title,
    required this.originalTitle,
    required this.imageUrls,
    required this.priceCny,
    required this.quantity,
    required this.fakeQuantity,
    required this.expired,
    this.isSearchAlternative = false,
    required this.minOrderQuantity,
    required this.configuredItems,
    this.partial = false,
    this.configurationsAvailable = true,
    this.attributes = const [],
    this.descriptionHtml,
    this.orderQuantityStep,
    this.vendorName = '',
    this.vendorId = '',
    this.externalUrl = '',
    this.article,
    this.brandId,
    this.batchLotQuantity,
    this.stuffStatus,
    this.isTmall = false,
    this.incomplete = false,
    this.brandName = '',
    this.categoryId = '',
    this.priceTiers = const [],
    this.isSellAllowed,
    this.catalogBlocked = false,
    this.listPriceCny,
    this.salesCount,
    this.salesPeriodDays,
    this.reviewCount,
    this.videoUrls = const [],
  });

  final OtcommerceMarketplace provider;
  final String id;
  final String title;
  final String originalTitle;
  final int? salesCount, salesPeriodDays, reviewCount;
  final List<String> videoUrls;
  final List<String> imageUrls;
  final double? priceCny;
  final double? listPriceCny;
  final int? quantity;
  final bool fakeQuantity;
  final bool expired;
  final bool isSearchAlternative;
  final bool partial;
  final bool configurationsAvailable;
  final int? minOrderQuantity;
  final List<OtcommerceSku> configuredItems;
  final List<OtcommerceOption> attributes;
  final String? descriptionHtml;
  final int? orderQuantityStep;
  final int? batchLotQuantity;
  final String? brandId, article, stuffStatus;
  final bool isTmall, incomplete;
  String get marketplaceLabel =>
      isTmall && provider == OtcommerceMarketplace.taobao
      ? 'Tmall'
      : provider.label;
  bool get hasMeaningfulSeller {
    final id = vendorId.trim().toLowerCase();
    if (id.isEmpty) return false;
    if (provider != OtcommerceMarketplace.poizon) return true;
    const generic = {'poizon', 'dewu', '得物', 'poizon китай'};
    bool placeholder(String value) =>
        generic.contains(value.startsWith('pz-') ? value.substring(3) : value);
    return !placeholder(id) && !placeholder(vendorName.trim().toLowerCase());
  }

  final bool catalogBlocked;
  bool get hiddenFromCatalog => expired || incomplete || catalogBlocked;
  bool get unavailable => hiddenFromCatalog || isSellAllowed == false;
  final bool? isSellAllowed;
  final String vendorName, vendorId, externalUrl, brandName, categoryId;
  final List<({int minQuantity, double priceCny})> priceTiers;

  String get identity => '${provider.code}:$id';

  // Older responses keep the image only on the matching product attribute.
  String? optionImageUrl(OtcommerceOption option) {
    if (option.imageUrl != null) return option.imageUrl;
    if (option.propertyId.isEmpty || option.valueId.isEmpty) return null;
    for (final attribute in attributes) {
      if (attribute.propertyId == option.propertyId &&
          attribute.valueId == option.valueId &&
          attribute.imageUrl != null) {
        return attribute.imageUrl;
      }
    }
    return null;
  }

  String? variantImageUrl(OtcommerceSku? sku) {
    if (sku == null) return null;
    if (sku.imageUrl != null) return sku.imageUrl;
    for (final option in sku.options) {
      final image = optionImageUrl(option);
      if (image != null) return image;
    }
    return null;
  }

  factory OtcommerceProduct.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    if (id is! String || !RegExp(r'^\d+$').hasMatch(id)) {
      throw const FormatException('Invalid product identifier');
    }
    final fakeQuantity = json['fakeQuantity'] == true;
    final images = <String>{};
    for (final value in [
      json['mainImageUrl'],
      ...?json['imageUrls'] as List?,
    ]) {
      if (value is! String) {
        continue;
      }
      final uri = Uri.tryParse(value);
      if (uri != null &&
          (uri.scheme == 'https' || uri.scheme == 'http') &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty) {
        images.add(value);
      }
    }
    return OtcommerceProduct(
      provider: OtcommerceMarketplace.parse(json['provider']),
      id: id,
      title: json['title'] as String? ?? '',
      originalTitle: json['originalTitle'] as String? ?? '',
      salesCount: (_metadataCount(json['salesCount']) ?? 0) > 0
          ? _metadataCount(json['salesCount'])
          : null,
      salesPeriodDays:
          (_metadataCount(json['salesCount']) ?? 0) > 0 &&
              json['salesPeriodDays'] == 30
          ? 30
          : null,
      reviewCount: _metadataCount(json['reviewCount']),
      videoUrls: otcommerceVideoUrls(json['videoUrls']),
      imageUrls: images.toList(growable: false),
      priceCny: _price(json['priceCny']),
      listPriceCny: _price(json['listPriceCny']),
      quantity: fakeQuantity ? null : _quantity(json['quantity']),
      fakeQuantity: fakeQuantity,
      expired: json['expired'] == true,
      isSearchAlternative: json['searchMatch'] == 'alternative',
      partial: json['partial'] == true,
      configurationsAvailable: json['availableFields'] is Map
          ? (json['availableFields'] as Map)['configuredItems'] == true
          : json['configuredItems'] is List,
      minOrderQuantity: (_quantity(json['minOrderQuantity']) ?? 0) > 0
          ? _quantity(json['minOrderQuantity'])
          : null,
      orderQuantityStep: (_quantity(json['orderQuantityStep']) ?? 0) > 0
          ? _quantity(json['orderQuantityStep'])
          : null,
      isSellAllowed: json['isSellAllowed'] as bool?,
      catalogBlocked: json['catalogBlocked'] == true,
      attributes: _records(
        json['attributes'],
      ).map(OtcommerceOption.fromJson).toList(growable: false),
      descriptionHtml: json['descriptionHtml'] as String?,
      vendorName: json['vendorName'] as String? ?? '',
      vendorId: json['vendorId'] as String? ?? '',
      externalUrl: json['externalUrl'] as String? ?? '',
      brandName: otcommerceBrand(json['brandName']),
      brandId: _optionalText(json['brandId']),
      stuffStatus: _optionalText(json['stuffStatus']),
      article: _optionalText(json['article']),
      batchLotQuantity: _metadataCount(json['batchLotQuantity']),
      isTmall:
          json['isTmall'] == true ||
          (json['features'] is List &&
              (json['features'] as List).contains('Tmall')),
      incomplete:
          json['incomplete'] == true ||
          (json['features'] is List &&
              (json['features'] as List).contains('Incomplete')),
      categoryId: json['categoryId'] as String? ?? '',
      priceTiers: _tiers(json['priceTiers']),
      configuredItems: _records(json['configuredItems'])
          .map(
            (value) =>
                OtcommerceSku.fromJson(value, fakeQuantity: fakeQuantity),
          )
          .toList(growable: false),
    );
  }
}

List<OtcommerceMarketplace> _searchProviders(
  Object? entries, {
  bool codesOnly = false,
}) {
  if (entries is! List || entries.isEmpty) return const [];
  final codes = entries
      .map((entry) => !codesOnly && entry is Map ? entry['provider'] : entry)
      .whereType<String>()
      .toSet();
  return OtcommerceMarketplace.values
      .where((provider) => codes.contains(provider.code))
      .toList(growable: false);
}

typedef OtcommerceSearchCategory = ({
  OtcommerceMarketplace provider,
  String id,
  String name,
});

final _suggestedCategoryId = RegExp(r'^[1-9][0-9]{0,99}$');

// A malformed optional suggestion must not discard the page of products.
List<OtcommerceSearchCategory> _searchCategories(Object? entries) {
  if (entries is! List || entries.isEmpty) return const [];
  final suggestions = <OtcommerceSearchCategory>[];
  final seen = <OtcommerceMarketplace, Set<String>>{};
  for (final entry in entries) {
    if (entry is! Map) continue;
    final id = entry['id'];
    final name = entry['name'];
    if (id is! String ||
        !_suggestedCategoryId.hasMatch(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.runes.length > 100) {
      continue;
    }
    final provider = OtcommerceMarketplace.values
        .where((p) => p.code == entry['provider'])
        .firstOrNull;
    if (provider == null) continue;
    final ids = seen[provider] ??= {};
    if (ids.length >= 3 || !ids.add(id)) continue;
    suggestions.add((provider: provider, id: id, name: name.trim()));
  }
  return suggestions;
}

typedef OtcommerceFacetValue = ({String id, String name});
typedef OtcommerceFacetProperty = ({
  String id,
  String name,
  List<OtcommerceFacetValue> values,
});

class OtcommerceFacets {
  const OtcommerceFacets({
    required this.provider,
    required this.brands,
    required this.properties,
  });

  final OtcommerceMarketplace provider;
  final List<OtcommerceFacetValue> brands;
  final List<OtcommerceFacetProperty> properties;
  static const maxSelections = 6;
  static final _id = RegExp(r'^[A-Za-z0-9_-]{1,512}$');
  static bool validId(String value) => _id.hasMatch(value);

  // A later page can add options or return only the selected subset.
  // Preserve server order and keep the per-marketplace bounds.
  OtcommerceFacets merge(OtcommerceFacets page) {
    assert(provider == page.provider);
    List<OtcommerceFacetValue> combine(
      List<OtcommerceFacetValue> previous,
      List<OtcommerceFacetValue> incoming,
      int limit,
    ) => {
      for (final v in previous) v.id: v,
      for (final v in incoming) v.id: v,
    }.values.take(limit).toList(growable: false);
    final groups = {for (final p in properties) p.id: p};
    for (final group in page.properties) {
      final old = groups[group.id];
      groups[group.id] = old == null
          ? group
          : (
              id: group.id,
              name: group.name,
              values: combine(old.values, group.values, 24),
            );
    }
    return OtcommerceFacets(
      provider: provider,
      brands: combine(brands, page.brands, 40),
      properties: groups.values.take(8).toList(growable: false),
    );
  }

  static OtcommerceFacetValue? _parse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'], name = raw['name'];
    if (id is! String ||
        !validId(id) ||
        name is! String ||
        name.trim().isEmpty ||
        name.runes.length > 100) {
      return null;
    }
    return (id: id, name: name.trim());
  }

  static List<OtcommerceFacetValue> _values(Object? raw, int limit) {
    if (raw is! List) return const [];
    final values = <String, OtcommerceFacetValue>{};
    for (final item in raw) {
      final value = _parse(item);
      if (value != null) values[value.id] = value;
      if (values.length == limit) break;
    }
    return values.values.toList(growable: false);
  }

  static List<OtcommerceFacets> parse(Object? entries) {
    if (entries is! List) return const [];
    final result = <OtcommerceMarketplace, OtcommerceFacets>{};
    for (final entry in entries.whereType<Map>()) {
      final provider = OtcommerceMarketplace.values
          .where((p) => p.code == entry['provider'])
          .firstOrNull;
      if (provider == null || result.containsKey(provider)) continue;
      final brands = _values(entry['brands'], 40);
      final properties = <String, OtcommerceFacetProperty>{};
      final raw = entry['properties'];
      if (raw is List) {
        for (final item in raw.whereType<Map>()) {
          final field = _parse(item);
          if (field == null) continue;
          final values = _values(item['values'], 24);
          if (values.isEmpty) continue;
          properties[field.id] = (
            id: field.id,
            name: field.name,
            values: values,
          );
          if (properties.length == 8) break;
        }
      }
      if (brands.isEmpty && properties.isEmpty) continue;
      result[provider] = OtcommerceFacets(
        provider: provider,
        brands: brands,
        properties: properties.values.toList(growable: false),
      );
    }
    return result.values.toList(growable: false);
  }
}

class OtcommerceSearchPage {
  const OtcommerceSearchPage({
    required this.items,
    required this.hasMore,
    required this.partial,
    this.photoToken,
    this.unavailableReason,
    this.nextCursor,
    this.retryFromStart = false,
    this.autoContinue,
    this.pendingProviders = const [],
    this.unavailableProviders = const [],
    this.maintenanceProviders = const [],
    List<OtcommerceSearchCategory>? categorySuggestions,
    this.facets = const [],
  }) : updatesCategorySuggestions = categorySuggestions != null,
       categorySuggestions = categorySuggestions ?? const [];
  final List<OtcommerceFacets> facets;
  final bool updatesCategorySuggestions;
  final List<OtcommerceSearchCategory> categorySuggestions;
  final bool retryFromStart;

  /// Null for servers that rely on the legacy short empty-page limit.
  final bool? autoContinue;
  final List<OtcommerceMarketplace> pendingProviders, unavailableProviders;
  final List<OtcommerceMarketplace> maintenanceProviders;
  bool get incomplete =>
      partial || retryFromStart || unavailableProviders.isNotEmpty;
  final List<OtcommerceProduct> items;
  final bool hasMore;
  final bool partial;
  final String? photoToken;
  final String? unavailableReason;
  final String? nextCursor;

  factory OtcommerceSearchPage.fromJson(Map<String, dynamic> json) {
    final items = _records(json['items'])
        .map(OtcommerceProduct.fromJson)
        .where((product) => !product.unavailable)
        .toList(growable: false);
    final maintenance = _searchProviders(
      json['maintenanceProviders'],
      codesOnly: true,
    );
    return OtcommerceSearchPage(
      items: items,
      // Fresh products take precedence over a conflicting maintenance flag.
      maintenanceProviders: maintenance
          .where((provider) => !items.any((item) => item.provider == provider))
          .toList(growable: false),
      hasMore: json['hasMore'] == true,
      partial: json['partial'] == true,
      retryFromStart: json['retryFromStart'] == true,
      autoContinue: json['autoContinue'] is bool
          ? json['autoContinue'] as bool
          : null,
      pendingProviders: _searchProviders(json['pendingProviders']),
      unavailableProviders: _searchProviders(json['unavailableProviders']),
      categorySuggestions: json['categorySuggestions'] is List
          ? _searchCategories(json['categorySuggestions'])
          : null,
      facets: OtcommerceFacets.parse(json['facets']),
      unavailableReason: json['unavailableReason'] is String
          ? json['unavailableReason'] as String
          : null,
      nextCursor:
          json['nextCursor'] is String &&
              (json['nextCursor'] as String).isNotEmpty
          ? json['nextCursor'] as String
          : null,
      photoToken: json['photoToken'] is String
          ? json['photoToken'] as String
          : null,
    );
  }
}
