import 'product_info_completeness.dart';
import 'track_item.dart';

/// General descriptions cover unnamed tracks only. A strict tariff requires
/// complete individual items even when both tariff flags are enabled.
class AssemblyProductCheck {
  const AssemblyProductCheck._(this.tracks, this.issue, this.needsDescription);

  final List<TrackItem> tracks;
  final ProductInfoCompleteness? issue;
  final bool needsDescription;

  bool get needsIndividualItems => issue != null;

  factory AssemblyProductCheck({
    required List<TrackItem> selected,
    required bool requireNames,
    required bool requireComplete,
    String? rejection,
    Set<int> missingIds = const {},
  }) {
    if (rejection != null) {
      final affected = selected
          .where((t) => missingIds.contains(t.id))
          .toList();
      switch (rejection) {
        case 'ASSEMBLY_PRODUCT_INFO_REQUIRED':
          return AssemblyProductCheck._(affected, null, true);
        case 'TRACK_PRODUCT_PHOTO_REQUIRED':
          return AssemblyProductCheck._(
            affected,
            ProductInfoCompleteness.missingPhoto,
            false,
          );
        case 'TRACK_PRODUCT_INFO_REQUIRED':
          return AssemblyProductCheck._(
            affected,
            ProductInfoCompleteness.missingNameOrQuantity,
            false,
          );
      }
    }
    if (requireComplete) {
      final incomplete = <TrackItem>[];
      ProductInfoCompleteness? issue;
      for (final track in selected) {
        final status = productInfoCompleteness(track.allProductInfos);
        if (status == ProductInfoCompleteness.complete) continue;
        incomplete.add(track);
        if (issue == null ||
            status == ProductInfoCompleteness.missingNameOrQuantity) {
          issue = status;
        }
      }
      return AssemblyProductCheck._(incomplete, issue, false);
    }
    final unnamed = requireNames
        ? selected
              .where(
                (track) => !track.allProductInfos.any(
                  (row) => row.name?.trim().isNotEmpty == true,
                ),
              )
              .toList()
        : const <TrackItem>[];
    return AssemblyProductCheck._(unnamed, null, unnamed.isNotEmpty);
  }
}
