class AddTracksResult {
  final int added;
  final List<SkippedTrack> skipped;
  final int photoReportsCreated;
  final List<String> photoReportsSkipped;

  const AddTracksResult({
    required this.added,
    required this.skipped,
    this.photoReportsCreated = 0,
    this.photoReportsSkipped = const [],
  });
}

class SkippedTrack {
  final String code;
  final String reason;
  final String? reasonCode;

  const SkippedTrack({
    required this.code,
    required this.reason,
    this.reasonCode,
  });
}
