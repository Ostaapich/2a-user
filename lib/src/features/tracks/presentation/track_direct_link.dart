part of 'tracks_screen.dart';

final _directTrackProvider = FutureProvider.autoDispose
    .family<TrackItem?, ({String clientCode, int? trackId, String? trackCode})>(
      (ref, target) async {
        ref.watch(
          authProvider.select((auth) => (auth.clientId, auth.userDomain)),
        );
        final api = ref.watch(tracksApiServiceProvider);
        if (target.trackId case final id?) {
          final track = await api.getTrackById(id, throwOnError: true);
          if (track?.clientCode?.toUpperCase() ==
              target.clientCode.toUpperCase()) {
            return track;
          }
          return null;
        }
        final code = target.trackCode?.trim();
        if (code == null || code.isEmpty) return null;
        final tracks = await api.fetchTracksForDeepLink(
          clientCode: target.clientCode,
          search: code,
          throwOnError: true,
        );
        return tracks
            .where((track) => track.code.toUpperCase() == code.toUpperCase())
            .firstOrNull;
      },
    );

extension on _TracksScreenState {
  Widget _buildDirectTrackLink(String clientCode) {
    final request = _directTrackProvider((
      clientCode: clientCode,
      trackId: widget.initialTrackId,
      trackCode: widget.initialTrackCode,
    ));
    final track = ref.watch(request);
    final design = CargoDesign(context);
    void back() {
      final router = GoRouter.maybeOf(context);
      if (router?.canPop() == true) {
        router!.pop();
      } else {
        router?.go('/tracks');
      }
    }

    Widget state({
      required String title,
      String? message,
      VoidCallback? retry,
      bool loading = false,
    }) => _DirectoryState(
      icon: loading ? Icons.local_shipping_outlined : Icons.search_off_rounded,
      title: title,
      message: message,
      loading: loading,
      error: retry != null,
      action: retry == null ? null : tr(context, ru: 'Повторить', zh: '重试'),
      onAction: retry,
    );

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        AppLayout.useSideNavigation(context)
            ? 16
            : AppLayout.topBarTotalHeight(context),
        16,
        AppLayout.bottomScrollPadding(context),
      ),
      children: [
        Row(
          children: [
            BackButton(onPressed: back),
            Expanded(
              child: Text(
                tr(context, ru: 'Трек', zh: '运单'),
                style: design.text(24, FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        track.when(
          loading: () => state(
            title: tr(context, ru: 'Загружаем трек…', zh: '正在加载运单…'),
            loading: true,
          ),
          error: (error, _) {
            final info = ErrorUtils.getErrorInfo(error);
            return state(
              title: info.getTitle(context),
              message: info.getMessage(context),
              retry: () => ref.invalidate(request),
            );
          },
          data: (item) => item == null
              ? state(
                  title: tr(context, ru: 'Трек недоступен', zh: '运单不可用'),
                  message: tr(
                    context,
                    ru: 'Проверьте ссылку и выбранный код клиента.',
                    zh: '请检查链接和所选客户代码。',
                  ),
                )
              : _buildTrackGroupCard(
                  _GroupBucket(assembly: null, tracks: [item]),
                  directLink: (open) => _DirectTrackEntry(
                    key: ValueKey((clientCode, item.id, item.code)),
                    track: item,
                    onOpen: open,
                  ),
                ),
        ),
      ],
    );
  }
}

class _DirectTrackEntry extends StatefulWidget {
  const _DirectTrackEntry({
    super.key,
    required this.track,
    required this.onOpen,
  });

  final TrackItem track;
  final VoidCallback onOpen;

  @override
  State<_DirectTrackEntry> createState() => _DirectTrackEntryState();
}

class _DirectTrackEntryState extends State<_DirectTrackEntry> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) widget.onOpen();
    });
  }

  @override
  Widget build(BuildContext context) => _DirectoryState(
    icon: Icons.local_shipping_outlined,
    title: widget.track.code,
    message: widget.track.status,
    action: tr(context, ru: 'Открыть трек', zh: '打开运单'),
    onAction: widget.onOpen,
  );
}

Future<void> _showFullTrackPage({
  required BuildContext context,
  required WidgetBuilder builder,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  MaterialPageRoute(
    builder: (context) => Scaffold(
      backgroundColor: CargoDesign(context).surface,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: Builder(builder: builder),
          ),
        ),
      ),
    ),
  ),
);
