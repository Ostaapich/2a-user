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

List<String> _videoUrls(Object? value) {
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
        imageUrl: json['imageUrl'] as String?,
        isConfigurator: json['isConfigurator'] == true,
      );
}

class OtcommerceSku {
  const OtcommerceSku({
    required this.id,
    required this.priceCny,
    required this.quantity,
    required this.optionLabels,
    this.options = const [],
  });

  final String id;
  final double? priceCny;
  final int? quantity;
  final List<String> optionLabels;
  final List<OtcommerceOption> options;

  factory OtcommerceSku.fromJson(
    Map<String, dynamic> json, {
    bool fakeQuantity = false,
  }) {
    final id = json['id'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('Invalid configuration');
    }
    return OtcommerceSku(
      id: id,
      priceCny: _price(json['priceCny']),
      quantity: fakeQuantity ? null : _quantity(json['quantity']),
      options: _records(
        json['options'],
      ).map(OtcommerceOption.fromJson).toList(growable: false),
      optionLabels: _records(json['options'])
          .map((option) {
            final name = _readableText(option['name'], option['originalName']);
            final value = _readableText(
              option['value'],
              option['originalValue'],
            );
            return [
              name,
              value,
            ].whereType<String>().where((v) => v.isNotEmpty).join(': ');
          })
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
    this.brandName = '',
    this.categoryId = '',
    this.priceTiers = const [],
    this.isSellAllowed,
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
  final bool partial;
  final bool configurationsAvailable;
  final int? minOrderQuantity;
  final List<OtcommerceSku> configuredItems;
  final List<OtcommerceOption> attributes;
  final String? descriptionHtml;
  final int? orderQuantityStep;
  final bool? isSellAllowed;
  final String vendorName, vendorId, externalUrl, brandName, categoryId;
  final List<({int minQuantity, double priceCny})> priceTiers;

  String get identity => '${provider.code}:$id';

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
      videoUrls: _videoUrls(json['videoUrls']),
      imageUrls: images.toList(growable: false),
      priceCny: _price(json['priceCny']),
      listPriceCny: _price(json['listPriceCny']),
      quantity: fakeQuantity ? null : _quantity(json['quantity']),
      fakeQuantity: fakeQuantity,
      expired: json['expired'] == true,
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
      attributes: _records(
        json['attributes'],
      ).map(OtcommerceOption.fromJson).toList(growable: false),
      descriptionHtml: json['descriptionHtml'] as String?,
      vendorName: json['vendorName'] as String? ?? '',
      vendorId: json['vendorId'] as String? ?? '',
      externalUrl: json['externalUrl'] as String? ?? '',
      brandName: json['brandName'] as String? ?? '',
      categoryId: json['categoryId'] as String? ?? '',
      priceTiers: _records(json['priceTiers'])
          .where(
            (v) =>
                _quantity(v['minQuantity']) != null &&
                _price(v['priceCny']) != null,
          )
          .map(
            (v) => (
              minQuantity: _quantity(v['minQuantity'])!,
              priceCny: _price(v['priceCny'])!,
            ),
          )
          .toList(growable: false),
      configuredItems: _records(json['configuredItems'])
          .map(
            (value) =>
                OtcommerceSku.fromJson(value, fakeQuantity: fakeQuantity),
          )
          .toList(growable: false),
    );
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
  });
  final List<OtcommerceProduct> items;
  final bool hasMore;
  final bool partial;
  final String? photoToken;
  final String? unavailableReason;
  final String? nextCursor;

  factory OtcommerceSearchPage.fromJson(Map<String, dynamic> json) =>
      OtcommerceSearchPage(
        items: _records(json['items'])
            .map(OtcommerceProduct.fromJson)
            .where((product) => !product.expired)
            .toList(growable: false),
        hasMore: json['hasMore'] == true,
        partial: json['partial'] == true,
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
