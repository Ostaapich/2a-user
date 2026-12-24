import 'product_info_completeness.dart';
import 'tariff_product_rules.dart';
import 'track_item.dart';

typedef MissingProduct = ({
  TrackItem track,
  int index,
  List<ProductInfoCompleteness> issues,
});

class AssemblyProductCheck {
  const AssemblyProductCheck._(this.rules, this.missing, this.needsDescription);

  final TariffProductRules rules;
  final List<MissingProduct> missing;
  final bool needsDescription;
  bool get needsIndividualItems => !needsDescription && missing.isNotEmpty;
  bool get showDescription =>
      needsDescription ||
      (!needsIndividualItems && !rules.legacy && rules.allowDescription);
  List<TrackItem> get tracks =>
      missing.map((item) => item.track).toSet().toList();
  ProductInfoCompleteness? get issue => needsIndividualItems
      ? missing
            .expand((item) => item.issues)
            .reduce((a, b) => a.index < b.index ? a : b)
      : null;

  factory AssemblyProductCheck({
    required List<TrackItem> selected,
    TariffProductRules? rules,
    bool requireNames = false,
    bool requireComplete = false,
    String? rejection,
    Set<int> missingIds = const {},
  }) {
    final policy =
        rules ?? TariffProductRules.legacy(requireNames, requireComplete);
    final serverIssue = switch (rejection) {
      'TRACK_PRODUCT_PHOTO_REQUIRED' => ProductInfoCompleteness.missingPhoto,
      'TRACK_PRODUCT_PRICE_REQUIRED' => ProductInfoCompleteness.missingPrice,
      'TRACK_PRODUCT_INFO_REQUIRED' || 'ASSEMBLY_PRODUCT_INFO_REQUIRED' =>
        ProductInfoCompleteness.missingNameOrQuantity,
      _ => null,
    };
    final missing = <MissingProduct>[];
    // Old servers may reject a stale selection without returning the flags.
    if (serverIssue != null && policy.legacy) {
      final general = rejection == 'ASSEMBLY_PRODUCT_INFO_REQUIRED';
      return AssemblyProductCheck._(policy, [
        for (final track in selected)
          if (missingIds.isEmpty || missingIds.contains(track.id))
            (track: track, index: 0, issues: [serverIssue]),
      ], general);
    }
    for (final track in selected) {
      final rows = track.allProductInfos;
      final rejected =
          serverIssue != null &&
          (missingIds.isEmpty || missingIds.contains(track.id));
      // Legacy soft tariffs accepted one named product per track.
      if (policy.legacy && policy.allowDescription) {
        if (policy.nameQuantity &&
            !rows.any((row) => row.name?.trim().isNotEmpty == true)) {
          missing.add((
            track: track,
            index: 0,
            issues: const [ProductInfoCompleteness.missingNameOrQuantity],
          ));
        }
        continue;
      }
      final previous = missing.length;
      for (int i = 0; i < (rows.isEmpty ? 1 : rows.length); i++) {
        final issues = missingProductFields(rows.elementAtOrNull(i), policy);
        if (issues.isNotEmpty) {
          missing.add((track: track, index: i, issues: issues));
        }
      }
      if (rejected && missing.length == previous) {
        missing.add((track: track, index: 0, issues: [serverIssue]));
      }
    }
    return AssemblyProductCheck._(
      policy,
      missing,
      policy.allowDescription && missing.isNotEmpty,
    );
  }
}
