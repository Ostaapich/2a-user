part of 'tracks_screen.dart';

/// One viewport for the heading and the rows. The sheet keeps its tabs pinned.
class _AssemblyTracksTab extends StatelessWidget {
  const _AssemblyTracksTab({
    required this.tracks,
    required this.products,
    required this.search,
    required this.onOpen,
  });

  final List<TrackItem> tracks;
  final Map<String, _ProductInfo> products;
  final String search;
  final ValueChanged<TrackItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final corners = design.corners(15, 24);
    return CustomScrollView(
      primary: false,
      shrinkWrap: true,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          sliver: SliverToBoxAdapter(
            child: Text(
              tr(context, ru: 'Посылки в сборке', zh: '集运包裹'),
              style: design.text(16, FontWeight.w800, lineHeight: 21),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            22 + MediaQuery.paddingOf(context).bottom,
          ),
          sliver: DecoratedSliver(
            decoration: design.box(radius: 15, bubbleRadius: 24, raised: true),
            sliver: SliverList.separated(
              itemCount: tracks.length,
              addAutomaticKeepAlives: false,
              separatorBuilder: (_, _) => const _CargoDivider(),
              itemBuilder: (context, index) {
                final track = tracks[index];
                return Material(
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.vertical(
                    top: index == 0 ? corners.topLeft : Radius.zero,
                    bottom: index == tracks.length - 1
                        ? corners.bottomLeft
                        : Radius.zero,
                  ),
                  clipBehavior: index == 0 || index == tracks.length - 1
                      ? Clip.antiAlias
                      : Clip.none,
                  child: _CargoModalRow(
                    key: ValueKey('client-track-card-${track.code}'),
                    title: track.code,
                    searchMatch:
                        search.isNotEmpty &&
                        (track.code.toLowerCase().contains(search) ||
                            track.allProductInfos.any(
                              (product) =>
                                  product.name?.toLowerCase().contains(
                                    search,
                                  ) ??
                                  false,
                            )),
                    description: _assemblyTrackProductDescription(
                      track,
                      localName: products[track.code]?.name,
                    ),
                    height: 47,
                    leading: CargoIcon(
                      'assemblyDetailBox',
                      width: 20,
                      height: 20,
                      color: design.ink,
                    ),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      size: 17,
                      color: design.ink,
                    ),
                    onTap: () => onOpen(track),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}
