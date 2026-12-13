part of 'tracks_screen.dart';

// One snapshot per screen. Pagination replaces lists, while selection,
// loading flags and unrelated UI changes keep their identity.
class _TrackGrouping {
  (List<TrackItem>, List<TrackAssembly>, ViewMode, TrackSortMode, bool)? _key;
  List<_GroupBucket> _groups = const [];

  List<_GroupBucket> groups(
    PaginatedTracksState state,
    ViewMode viewMode,
    TrackSortMode sortMode,
  ) {
    final key = (
      state.tracks,
      state.boxOnlyAssemblies,
      viewMode,
      sortMode,
      state.filters.usesServerRanking,
    );
    if (_key == key) return _groups;
    final result = _build(state, viewMode, sortMode);
    _key = key;
    return _groups = result;
  }

  List<_GroupBucket> _build(
    PaginatedTracksState state,
    ViewMode viewMode,
    TrackSortMode sortMode,
  ) {
    int groupSortId(_GroupBucket bucket) {
      if (bucket.tracks.isEmpty) return bucket.assembly?.id ?? 0;
      return bucket.tracks.fold(0, (highest, track) {
        final id = track.id ?? 0;
        return id > highest ? id : highest;
      });
    }

    DateTime sortDate(TrackItem track) {
      return sortMode == TrackSortMode.updatedAt
          ? track.updatedAt
          : track.createdAt;
    }

    int compareTracksBySelectedSort(TrackItem a, TrackItem b) {
      final byDate = sortDate(b).compareTo(sortDate(a));
      if (byDate != 0) return byDate;
      return (b.id ?? 0).compareTo(a.id ?? 0);
    }

    DateTime latestGroupDate(_GroupBucket bucket) {
      var latest = DateTime.fromMillisecondsSinceEpoch(0);
      if (bucket.assembly case final assembly? when bucket.tracks.isEmpty) {
        return (sortMode == TrackSortMode.updatedAt
                ? assembly.updatedAt
                : null) ??
            assembly.createdAt ??
            latest;
      }
      for (final track in bucket.tracks) {
        final date = sortDate(track);
        if (date.isAfter(latest)) latest = date;
      }
      return latest;
    }

    final byKey = <String, _GroupBucket>{};
    for (final t in state.tracks) {
      final key = t.groupId ?? '__${t.code}';
      byKey[key] =
          (byKey[key] ?? _GroupBucket(assembly: t.assembly, tracks: []))
            ..tracks.add(t);
    }
    final assemblyIds = byKey.values.map((g) => g.assembly?.id).toSet();
    final list = [
      ...byKey.values,
      if (viewMode == ViewMode.groups)
        for (final assembly in state.boxOnlyAssemblies)
          if (assemblyIds.add(assembly.id))
            _GroupBucket(assembly: assembly, tracks: []),
    ];
    if (state.filters.usesServerRanking) return list;
    for (final bucket in list) {
      bucket.tracks.sort(compareTracksBySelectedSort);
    }
    list.sort((a, b) {
      final byDate = latestGroupDate(b).compareTo(latestGroupDate(a));
      if (byDate != 0) return byDate;
      final byId = groupSortId(b).compareTo(groupSortId(a));
      if (byId != 0) return byId;
      return (b.assembly?.id ?? 0).compareTo(a.assembly?.id ?? 0);
    });
    return list;
  }
}

({int firstAssembly, int firstTrack, Map<int, Set<String>> byGroup})
_directoryTargets(
  List<_GroupBucket> groups,
  Map<String, String> questions,
  Iterable<String> returns,
) {
  final firstAssembly = groups.indexWhere((g) => g.assembly != null);
  final firstTrack = groups.indexWhere(
    (g) => g.assembly == null && g.tracks.length == 1,
  );
  final byGroup = <int, Set<String>>{
    if (firstAssembly >= 0)
      firstAssembly: const {
        'assembly.open',
        'assembly.status',
        'assembly.tracks',
        'assembly.places',
        'assembly.delivery',
      },
    if (firstTrack >= 0)
      firstTrack: {
        'track.open',
        'track.status',
        'track.product',
        'track.photos',
      },
  };

  // Only the first eligible card owns each training target. Local questions
  // and returns can change independently of the server snapshot.
  void assign(String target, bool Function(TrackItem) eligible) {
    if (firstTrack < 0) return;
    final index = groups.indexWhere(
      (g) =>
          g.assembly == null &&
          g.tracks.length == 1 &&
          eligible(g.tracks.single),
      firstTrack,
    );
    if (index >= 0) (byGroup[index] ??= <String>{}).add(target);
  }

  assign(
    'track.question',
    (t) =>
        (t.status == 'В ожидании' || t.status == 'На складе') &&
        !t.questions.any((q) => q.status != 'cancelled') &&
        (questions[t.code] ?? '').trim().isEmpty,
  );
  assign(
    'track.return',
    (t) =>
        t.status == 'На складе' &&
        t.statusCode == 'in_warehouse' &&
        !returns.contains(t.code),
  );
  assign(
    'track.transfer',
    (t) =>
        t.assembly == null &&
        (t.statusCode == 'pending' || t.statusCode == 'in_warehouse') &&
        !t.questions.any(
          (q) =>
              q.status != 'cancelled' &&
              q.questionType == _clientCodeTransferQuestionType &&
              q.isActive,
        ),
  );
  assign(
    'tracks.selection',
    (t) => t.status == 'На складе' && _canSelectTrackForAssembly(t, returns),
  );
  return (
    firstAssembly: firstAssembly,
    firstTrack: firstTrack,
    byGroup: byGroup,
  );
}
