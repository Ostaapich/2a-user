typedef CargoMarket = ({int id, String name, String? nameZh});

CargoMarket? parseCargoMarket(Object? raw) {
  if (raw case {
    'id': int id,
    'name': String name,
  } when id > 0 && name.trim().isNotEmpty) {
    final zh = raw['nameZh'];
    return (
      id: id,
      name: name.trim(),
      nameZh: zh is String && zh.trim().isNotEmpty ? zh.trim() : null,
    );
  }
  return null;
}

List<CargoMarket> parseCargoMarkets(Object? rows) {
  if (rows is! List) return const [];
  final seen = <int>{};
  return List.unmodifiable([
    for (final row in rows)
      if (parseCargoMarket(row) case final market? when seen.add(market.id))
        market,
  ]);
}

/// Restrictions apply to the particular tariff response, not the profile
/// directory. Older responses without restrictions allow all packaging.
Map<int, Set<int>> parseMarketPackagingRestrictions(Object? rows) {
  if (rows is! List) return const {};
  final result = <int, Set<int>>{};
  for (final row in rows) {
    if (row case {'id': int id, 'disabledPackagingTypeIds': List ids}) {
      (result[id] ??= {}).addAll(ids.whereType<int>().where((id) => id > 0));
    }
  }
  return Map.unmodifiable({
    for (final entry in result.entries)
      if (entry.value.isNotEmpty) entry.key: Set<int>.unmodifiable(entry.value),
  });
}

int? parseDefaultCargoMarketId(
  Map<String, dynamic> json,
  List<CargoMarket>? markets,
) {
  if (markets == null || markets.isEmpty) return null;
  if (json.containsKey('defaultArrivalMarketId')) {
    final id = json['defaultArrivalMarketId'];
    return id is int && markets.any((m) => m.id == id) ? id : null;
  }
  // Older API responses lack the marker. Accept only one exact match
  // from the original directory migration, never a substring or list index.
  const legacyNames = {
    'южные ворота (19 км)',
    'южные ворота',
    '19 километр',
    '19 км',
    '19км',
  };
  final matches = markets.where(
    (m) => legacyNames.contains(m.name.toLowerCase()),
  );
  return matches.singleOrNull?.id;
}
