import 'freight_badges.dart';

/// Snapshot for a single code. Never mix these totals with game currency.
class FreightProgress {
  const FreightProgress({
    required this.shippedGrams,
    required this.shipments,
    required this.tracks,
    required this.received,
    required this.photos,
  });

  final int shippedGrams, shipments, tracks, received, photos;

  factory FreightProgress.fromJson(Object? raw, {required int clientCodeId}) {
    if (raw is! Map ||
        clientCodeId <= 0 ||
        raw['clientCodeId'] is! int ||
        raw['clientCodeId'] != clientCodeId) {
      throw const FormatException('korobysh_code_mismatch');
    }
    int read(String key) {
      final n = raw[key];
      if (n is! int || n < 0 || n > 9007199254740991) {
        throw const FormatException('korobysh_invalid_total');
      }
      return n;
    }

    return FreightProgress(
      shippedGrams: read('shippedGrams'),
      shipments: read('shipments'),
      tracks: read('tracks'),
      received: read('received'),
      photos: read('photos'),
    );
  }

  num value(FreightSeries series) => switch (series) {
    FreightSeries.weight => shippedGrams / 1000,
    FreightSeries.shipments => shipments,
    FreightSeries.tracks => tracks,
    FreightSeries.received => received,
    FreightSeries.photos => photos,
  };

  int unlocked(FreightSeries series) =>
      series.badges.where((b) => b.reached(value(series))).length;

  Iterable<FreightBadge> gainedSince(FreightProgress previous) sync* {
    for (final series in FreightSeries.values) {
      for (final badge in series.badges) {
        if (badge.reached(value(series)) &&
            !badge.reached(previous.value(series))) {
          yield badge;
        }
      }
    }
  }

  int get earned => FreightSeries.values.fold(0, (sum, s) => sum + unlocked(s));
  static final total = FreightSeries.values.fold<int>(
    0,
    (sum, s) => sum + s.badges.length,
  );
}
