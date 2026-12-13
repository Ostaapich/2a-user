part of 'home_screen.dart';

final _homeAssemblyDetailProvider = FutureProvider.autoDispose
    .family<TrackAssembly, int>((ref, id) async {
      ref.watch(
        authProvider.select((auth) => (auth.clientId, auth.userDomain)),
      );
      final response = await ref.read(apiClientProvider).get('/assemblies/$id');
      final data = response.data as Map<String, dynamic>;
      return TrackAssembly.fromJson({
        ...data,
        'trackCount':
            data['trackCount'] ?? (data['tracks'] as List<dynamic>?)?.length,
      });
    });

class _HomeAssemblyUpdate extends ConsumerWidget {
  const _HomeAssemblyUpdate({
    required this.clientCode,
    required this.assembly,
    required this.buildRow,
  });

  final String clientCode;
  final AssemblyItem assembly;
  final Widget Function(VoidCallback) buildRow;

  @override
  Widget build(BuildContext context, WidgetRef ref) => buildRow(
    TracksScreen.detailOpener(
      ref,
      (_) => Consumer(builder: (context, ref, _) => _buildSheet(context, ref)),
    ),
  );

  // The digest already has the row label. Only the opened sheet needs tracks.
  Widget _buildSheet(BuildContext context, WidgetRef ref) {
    final provider = tracksListProvider(
      TracksListParams(
        clientCode: clientCode,
        assemblyId: assembly.id.toString(),
        take: 200,
      ),
    );
    final result = ref.watch(provider);
    final detailProvider = _homeAssemblyDetailProvider(assembly.id);
    void refresh() {
      if (!context.mounted) return;
      ref.invalidate(provider);
      ref.invalidate(detailProvider);
      ref.invalidate(assembliesDigestProvider(clientCode));
    }

    final tracks = result.value;
    if (tracks != null && tracks.firstOrNull?.assembly?.id == assembly.id) {
      return TracksScreen.embedded(
        key: ObjectKey(tracks),
        tracks: tracks,
        asAssembly: true,
        inlineAssemblyDetails: true,
        onEmbeddedChanged: refresh,
      );
    }

    // An assembly can contain boxes without any tracks.
    final details = result.isLoading ? null : ref.watch(detailProvider);
    final detail = details?.asData?.value;
    return TrackSheetSurface(
      icon: Icons.inventory_2_outlined,
      title: assembly.number,
      subtitle: assembly.status,
      child: detail != null
          ? TracksScreen.embedded(
              tracks: const [],
              asAssembly: true,
              assembly: detail,
              onEmbeddedChanged: refresh,
              detailTriggerBuilder: (openDetails) => FilledButton(
                onPressed: openDetails,
                child: Text(tr(context, ru: 'Открыть подробности', zh: '查看详情')),
              ),
            )
          : result.isLoading || details?.isLoading == true
          ? const AppSkeleton(kind: SkeletonKind.detail)
          : CargoHomeSectionError(
              message: tr(
                context,
                ru: 'Не удалось загрузить подробности сборки',
                zh: '无法加载集运包裹详情',
              ),
              onRetry: () {
                ref.invalidate(provider);
                ref.invalidate(detailProvider);
              },
            ),
    );
  }
}
