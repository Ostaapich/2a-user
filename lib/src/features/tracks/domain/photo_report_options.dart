class PhotoReportOption {
  final bool enabled;
  final String priceUsd;

  const PhotoReportOption({required this.enabled, required this.priceUsd});

  factory PhotoReportOption.fromJson(Map<String, dynamic> json) {
    final price = json['priceUsd']?.toString() ?? '';
    return PhotoReportOption(
      enabled: json['enabled'] == true && _parseCents(price) != null,
      priceUsd: price,
    );
  }

  // Same bounds as the track batch API. A missing quote is never a free one.
  static int? _parseCents(String price) {
    if (!RegExp(r'^\d{1,7}(?:\.\d{1,2})?$').hasMatch(price)) return null;
    final parts = price.split('.');
    final cents =
        int.parse(parts.first) * 100 +
        (parts.length == 2 ? int.parse(parts.last.padRight(2, '0')) : 0);
    return cents <= 100000000 ? cents : null;
  }

  int? get priceCents => _parseCents(priceUsd);

  double get price => double.tryParse(priceUsd) ?? 0;
}

class PhotoReportOptions {
  final PhotoReportOption standard;
  final PhotoReportOption custom;
  final bool supportsTrackBatch;

  const PhotoReportOptions({
    required this.standard,
    required this.custom,
    this.supportsTrackBatch = false,
  });

  factory PhotoReportOptions.fromJson(Map<String, dynamic> json) =>
      PhotoReportOptions(
        standard: PhotoReportOption.fromJson(
          Map<String, dynamic>.from(json['standard'] as Map? ?? {}),
        ),
        custom: PhotoReportOption.fromJson(
          Map<String, dynamic>.from(json['custom'] as Map? ?? {}),
        ),
        supportsTrackBatch: json['supportsTrackBatch'] == true,
      );

  PhotoReportOption option(String type) => type == 'custom' ? custom : standard;
}

class PhotoReportSelection {
  final String reportType;
  final String? wish;
  final String expectedPriceUsd;
  final String? loyaltyRewardType;

  const PhotoReportSelection(
    this.reportType,
    this.wish,
    this.expectedPriceUsd, {
    this.loyaltyRewardType,
  });
}
