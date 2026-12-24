import 'otcommerce_product.dart';

List<Map<String, dynamic>> _rows(Object? value) => value is List
    ? value.whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList()
    : const [];
String _text(Object? value) => value is String ? value.trim() : '';
double? _number(Object? value) =>
    value is num && value.isFinite && value >= 0 ? value.toDouble() : null;
double? _vendorScore(Object? value) {
  final number = _number(value);
  return number != null && number > 0 && number <= 5 ? number : null;
}

String? _imageUrl(Object? value) {
  final url = _text(value);
  final uri = Uri.tryParse(url);
  return uri != null &&
          uri.scheme == 'https' &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty
      ? url
      : null;
}

List<String> _images(Object? value) => value is List
    ? value.map(_imageUrl).whereType<String>().toList(growable: false)
    : const [];

typedef OtcommerceContentRequest = ({
  OtcommerceMarketplace provider,
  String itemId,
  String language,
});

typedef OtcommerceDescriptionBlock = ({String? text, String? imageUrl});

List<OtcommerceDescriptionBlock> _descriptionBlocks(Object? value) {
  final blocks = <OtcommerceDescriptionBlock>[];
  for (final row in _rows(value)) {
    if (row['type'] == 'text') {
      final text = _text(row['text']);
      if (text.isNotEmpty) blocks.add((text: text, imageUrl: null));
    } else if (row['type'] == 'image') {
      final image = _imageUrl(row['url']);
      if (image != null) blocks.add((text: null, imageUrl: image));
    }
  }
  return blocks;
}

class OtcommerceProductDescription {
  const OtcommerceProductDescription({
    required this.available,
    this.text = '',
    this.imageUrls = const [],
    this.blocks = const [],
    this.sizeChartImageUrls = const [],
    this.partial = false,
  });
  final bool available, partial;
  final String text;
  final List<String> imageUrls, sizeChartImageUrls;
  final List<OtcommerceDescriptionBlock> blocks;
  factory OtcommerceProductDescription.fromJson(Map<String, dynamic> json) =>
      OtcommerceProductDescription(
        available: json['available'] == true,
        partial: json['partial'] == true,
        text: _text(json['text']),
        imageUrls: _images(json['imageUrls']),
        blocks: _descriptionBlocks(json['blocks']),
        sizeChartImageUrls: _images(json['sizeChartImageUrls']),
      );
}

class OtcommerceVendor {
  const OtcommerceVendor({
    required this.id,
    required this.name,
    this.shopName = '',
    this.logoUrl,
    this.location = const [],
    this.itemScore,
    this.serviceScore,
    this.deliveryScore,
  });
  final String id, name, shopName;
  final String? logoUrl;
  final List<String> location;
  final double? itemScore, serviceScore, deliveryScore;
  factory OtcommerceVendor.fromJson(Map<String, dynamic> json) {
    final scores = json['scores'] is Map
        ? Map<String, dynamic>.from(json['scores'] as Map)
        : <String, dynamic>{};
    final location = json['location'] is Map
        ? json['location'] as Map
        : const {};
    return OtcommerceVendor(
      id: _text(json['id']),
      name: _text(json['name']),
      shopName: _text(json['shopName']),
      logoUrl: _images([json['logoUrl']]).firstOrNull,
      location: {
        for (final key in ['country', 'state', 'city'])
          if (_text(location[key]).isNotEmpty) _text(location[key]),
      }.toList(),
      itemScore: _vendorScore(scores['item']),
      serviceScore: _vendorScore(scores['service']),
      deliveryScore: _vendorScore(scores['delivery']),
    );
  }
}

typedef OtcommerceCategoryLink = ({String? id, String name});

class OtcommerceProductOverview {
  const OtcommerceProductOverview({
    required this.available,
    this.vendor,
    this.categoryPath = const [],
    this.reviewCount,
    this.article,
    this.externalUrl,
    this.partial = false,
  });
  final bool available, partial;
  final OtcommerceVendor? vendor;
  final List<OtcommerceCategoryLink> categoryPath;
  final int? reviewCount;
  final String? article, externalUrl;
  factory OtcommerceProductOverview.fromJson(Map<String, dynamic> json) {
    final summary = json['reviewSummary'] is Map
        ? json['reviewSummary'] as Map
        : const {};
    final total = summary['total'];
    final article = _text(json['article']);
    return OtcommerceProductOverview(
      available: json['available'] == true,
      partial: json['partial'] == true,
      vendor: json['vendor'] is Map
          ? OtcommerceVendor.fromJson(
              Map<String, dynamic>.from(json['vendor'] as Map),
            )
          : null,
      categoryPath: _rows(json['categoryPath'])
          .map((v) {
            final id = _text(v['id']);
            return (
              id: RegExp(r'^\d{1,100}$').hasMatch(id) ? id : null,
              name: _text(v['name']),
            );
          })
          .where((v) => v.name.isNotEmpty)
          .toList(),
      reviewCount: total is int && total >= 0 ? total : null,
      article: article.isEmpty ? null : article,
      externalUrl: _images([json['externalUrl']]).firstOrNull,
    );
  }
}

class OtcommerceReviewAnswer {
  const OtcommerceReviewAnswer({
    required this.author,
    required this.text,
    this.imageUrls = const [],
    this.isOperator = false,
  });
  final String author, text;
  final List<String> imageUrls;
  final bool isOperator;
  factory OtcommerceReviewAnswer.fromJson(Map<String, dynamic> json) =>
      OtcommerceReviewAnswer(
        author: _text(json['author']),
        text: _text(json['text']).isNotEmpty
            ? _text(json['text'])
            : _text(json['originalText']),
        imageUrls: _images(json['imageUrls']),
        isOperator: json['isOperator'] == true,
      );
}

class OtcommerceReview {
  const OtcommerceReview({
    required this.id,
    required this.author,
    required this.text,
    this.createdAt,
    this.rating,
    this.configurationId,
    this.videoUrls = const [],
    this.imageUrls = const [],
    this.features = const [],
    this.answers = const [],
  });
  final String id, author, text;
  final DateTime? createdAt;
  final double? rating;
  final String? configurationId;
  final List<String> imageUrls, videoUrls, features;
  final List<OtcommerceReviewAnswer> answers;
  factory OtcommerceReview.fromJson(Map<String, dynamic> json) {
    final score = _number(json['rating']);
    final configurationId = json['configurationId'];
    return OtcommerceReview(
      id: _text(json['id']),
      author: _text(json['author']),
      text: _text(json['text']).isNotEmpty
          ? _text(json['text'])
          : _text(json['originalText']),
      createdAt: DateTime.tryParse(_text(json['createdAt'])),
      rating: score != null && score > 0 && score <= 5 ? score : null,
      configurationId:
          configurationId is String && configurationId.trim().isNotEmpty
          ? configurationId
          : null,
      videoUrls: otcommerceVideoUrls(json['videoUrls']),
      imageUrls: _images(json['imageUrls']),
      features: _rows(json['featureValues'])
          .map(
            (f) => _text(f['text']).isNotEmpty
                ? _text(f['text'])
                : [
                    _text(f['name']),
                    _text(f['value']),
                  ].where((v) => v.isNotEmpty).join(': '),
          )
          .where((v) => v.isNotEmpty)
          .toList(),
      answers: _rows(
        json['answers'],
      ).map(OtcommerceReviewAnswer.fromJson).toList(),
    );
  }
}

class OtcommerceReviewsPage {
  const OtcommerceReviewsPage({
    required this.available,
    required this.items,
    required this.hasMore,
    this.total,
    this.partial = false,
  });
  final bool available, hasMore, partial;
  final int? total;
  final List<OtcommerceReview> items;
  factory OtcommerceReviewsPage.fromJson(Map<String, dynamic> json) =>
      OtcommerceReviewsPage(
        available: json['available'] == true,
        items: _rows(json['items']).map(OtcommerceReview.fromJson).toList(),
        hasMore: json['hasMore'] == true,
        total: json['total'] is int && (json['total'] as int) >= 0
            ? json['total'] as int
            : null,
        partial: json['partial'] == true,
      );
}
