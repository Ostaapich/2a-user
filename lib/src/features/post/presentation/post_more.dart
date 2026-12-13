part of 'post_widgets.dart';

// Keep the covered page mounted and give More its own back gesture. Tracks
// and events already consume Back while showing a search or a detail.
Future<void> showPostMore(
  BuildContext context, {
  required ValueChanged<PostTab> onSelect,
  VoidCallback? onCargo,
}) async {
  if (PostDesign(context).wide || ModalRoute.isCurrentOf(context) == false) {
    return;
  }
  FocusManager.instance.primaryFocus?.unfocus();
  final action = await Navigator.of(context).push<VoidCallback>(
    PageRouteBuilder(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (menu, _, _) {
        void finish(VoidCallback? action) {
          if (ModalRoute.isCurrentOf(menu) == true) Navigator.pop(menu, action);
        }

        return _PostMore(
          onCargo: () =>
              finish(onCargo ?? () => PostModeTransition.toCargo(context)),
          onSelect: (tab) =>
              finish(tab == PostTab.more ? null : () => onSelect(tab)),
        );
      },
    ),
  );
  if (context.mounted) action?.call();
}

class _PostMore extends ConsumerWidget {
  const _PostMore({required this.onCargo, required this.onSelect});
  final VoidCallback onCargo;
  final ValueChanged<PostTab> onSelect;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = PostDesign(context);
    if (d.wide || !ref.watch(cargoPostVisibleProvider)) {
      final route = ModalRoute.of(context)!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
      return const SizedBox.shrink();
    }
    return PostPage(
      root: true,
      tab: PostTab.more,
      onCargo: onCargo,
      bottomNavigationBar: PostNavigationBar(
        tab: PostTab.more,
        select: onSelect,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          PostSectionTitle(tr(context, ru: 'Ещё', zh: '更多')),
          const SizedBox(height: 15),
          DecoratedBox(
            decoration: d.card(color: d.inset, shadow: false),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
              child: PostInfoRow(
                icon: 'swap',
                title: cargoModeName(context),
                value: tr(context, ru: 'Доставка и сборки', zh: '货运与集运'),
                onTap: onCargo,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: DecoratedBox(
                key: const ValueKey('post.more.sections'),
                decoration: d.card(),
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Column(
                      children: [
                        PostInfoRow(
                          icon: 'user',
                          title: tr(context, ru: 'Профиль', zh: '个人资料'),
                          value: tr(
                            context,
                            ru: 'Паспортные данные получателя',
                            zh: '收件人护照资料',
                          ),
                          onTap: () => onSelect(PostTab.profile),
                        ),
                        Divider(
                          height: 0,
                          thickness: 1,
                          color: d.border,
                          indent: 0,
                          endIndent: 0,
                        ),
                        PostInfoRow(
                          icon: 'clock',
                          title: tr(
                            context,
                            ru: 'Последние события',
                            zh: '最新动态',
                          ),
                          value: tr(
                            context,
                            ru: 'Обновления по товарам и отправкам',
                            zh: '商品和包裹动态',
                          ),
                          onTap: () => onSelect(PostTab.events),
                        ),
                        Divider(
                          height: 0,
                          thickness: 1,
                          color: d.border,
                          indent: 0,
                          endIndent: 0,
                        ),
                        PostInfoRow(
                          icon: 'chat',
                          title: tr(context, ru: 'Поддержка', zh: '客服'),
                          value: tr(
                            context,
                            ru: 'Помощь по 2A Post',
                            zh: '2A Post 帮助',
                          ),
                          onTap: () => onSelect(PostTab.support),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
