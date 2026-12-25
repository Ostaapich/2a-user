part of 'tracks_screen.dart';

extension on _TracksScreenState {
  Widget _buildTrackRows(
    List<_GroupBucket> groups,
    PaginatedTracksState tracksState,
    Object rowRevision,
    String assemblyTrackSearch,
    double bottomPad,
  ) {
    final targets = _directoryTargets(
      groups,
      _askedQuestions,
      _returnRequestedTracks,
    );

    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
      sliver: _TrackSliverList(
        key: _listKey,
        itemCount: groups.length + 1, // +1 для footer
        itemBuilder: (context, index) {
          // Footer: индикатор загрузки, ошибка или "все загружены"
          if (index == groups.length) {
            if (tracksState.isLoading) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: AppParcelLoadingIndicator()),
              );
            }
            if (tracksState.error != null) {
              return Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: _TracksEndCard(
                  text: tr(
                    context,
                    ru: 'Не удалось загрузить всё. Потяните вниз для обновления.',
                    en: 'Couldn\'t load everything. Pull it down to update it.',
                    be: 'Немагчыма загрузіць усё. Пацягніце ўніз для абнаўлення.',
                    zh: '不能装满所有东西 把它拉下来更新',
                  ),
                  icon: Icons.cloud_off_rounded,
                ),
              );
            }
            return const SizedBox.shrink();
          }

          final g = groups[index];
          final isFirstAssembly = index == targets.firstAssembly;
          Widget trackCard = _buildTrackGroupCard(
            g,
            assemblyTrackSearch: assemblyTrackSearch,
            tutorialActionsKey: index == targets.firstTrack
                ? _actionsRowKey
                : null,
            tutorialAssemblyKey: isFirstAssembly ? _assemblyKey : null,
            trainingTargets: targets.byGroup[index] ?? const {},
          );
          if (index != targets.firstTrack &&
              !isFirstAssembly &&
              !targets.byGroup.containsKey(index)) {
            trackCard = _TrackPageRow(
              revision: rowRevision,
              group: g,
              child: trackCard,
            );
          }
          final groupTargetKey = _groupTargetKey(g);
          final highlighted = _highlightedGroupKey == groupTargetKey;

          return KeyedSubtree(
            key: _keyForGroup(g),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _TargetHighlightFrame(
                highlighted: highlighted,
                child: index == 0
                    ? KeyedSubtree(key: _trackDetailKey, child: trackCard)
                    : trackCard,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Updating the delegate may reuse every visible card. In that case no
/// child requests layout, but the scroll extent still needs the new count.
class _TrackSliverList extends SliverList {
  _TrackSliverList({
    super.key,
    required super.itemCount,
    required super.itemBuilder,
  }) : super.builder(addAutomaticKeepAlives: false, addSemanticIndexes: false);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.markNeedsLayout();
  }
}

/// Keep the visible track or assembly subtree across pagination only. A new
/// screen build (selection, local edits, statuses, etc.) changes revision.
/// The sliver disposes the cache when the row leaves the viewport.
class _TrackPageRow extends StatefulWidget {
  const _TrackPageRow({
    required this.revision,
    required this.group,
    required this.child,
  });
  final Object revision;
  final _GroupBucket group;
  final Widget child;

  @override
  State<_TrackPageRow> createState() => _TrackPageRowState();
}

class _TrackPageRowState extends State<_TrackPageRow> {
  late Widget _child = widget.child;

  @override
  void didUpdateWidget(_TrackPageRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.revision, widget.revision) ||
        !identical(oldWidget.group.assembly, widget.group.assembly) ||
        !listEquals(oldWidget.group.tracks, widget.group.tracks)) {
      _child = widget.child;
    }
  }

  @override
  Widget build(BuildContext context) => _child;
}
