part of 'post_home.dart';

String _eventsTitle(BuildContext context) =>
    tr(context, ru: 'Последние события', zh: '最新动态');

class PostEvents extends ConsumerWidget {
  const PostEvents({
    super.key,
    required this.onBack,
    required this.onTracks,
    required this.onShipments,
  });
  final VoidCallback onBack;
  final VoidCallback onTracks;
  final VoidCallback onShipments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wide = PostDesign(context).wide;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) onBack();
      },
      child: RefreshIndicator(
        onRefresh: () async {
          try {
            ref.invalidate(postRecentEventsProvider);
            await ref.read(postRecentEventsProvider.future);
          } catch (_) {
            // The list has its own inline retry.
          }
        },
        child: ListView(
          key: const PageStorageKey('post.events'),
          padding: wide
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(16, 13, 16, 20),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (wide)
              PostWideTitle(_eventsTitle(context))
            else
              PostSectionTitle(
                _eventsTitle(context),
                onBack: onBack,
                subtitle: tr(
                  context,
                  ru: 'Обновления по товарам и отправкам 2A Post.',
                  zh: '2A Post 商品和包裹的最新动态。',
                ),
              ),
            SizedBox(height: wide ? 31 : 17),
            Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: wide ? 792 : double.infinity,
                ),
                child: _RecentEvents(
                  onTracks: onTracks,
                  onShipments: onShipments,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _loadingEvents(PostDesign d, {required bool compact}) => AppSkeleton(
  kind: SkeletonKind.row,
  post: true,
  count: compact && !d.wide ? 2 : 3,
  height: compact ? (d.wide ? 166 : 130) : 235,
);

class _RecentEvents extends ConsumerWidget {
  const _RecentEvents({
    this.onOpen,
    required this.onTracks,
    required this.onShipments,
  });
  final VoidCallback? onOpen;
  final VoidCallback onTracks;
  final VoidCallback onShipments;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = PostDesign(context);
    final events = ref.watch(postRecentEventsProvider);
    final compact = onOpen != null;
    Widget row(PostRecentEvent item) => _EventRow(
      item: item,
      compact: compact,
      onTap: () async {
        if (item.isTrack) {
          onTracks();
        } else if (item.shipmentId case final id? when id.isNotEmpty) {
          await showPostShipment(context, id);
          if (context.mounted) ref.invalidate(postRecentEventsProvider);
        } else {
          onShipments();
        }
      },
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (compact && d.wide) ...[
          Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Text(
                    _eventsTitle(context),
                    style: d.text(21, FontWeight.w800, height: 25 / 21),
                  ),
                ),
              ),
              SizedBox(
                width: 132,
                child: TextButton(
                  onPressed: onOpen,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.only(bottom: 1),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    tr(context, ru: 'Все события', zh: '全部动态'),
                    style: d.text(14, FontWeight.w800, height: 17 / 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ] else if (compact)
          Semantics(
            button: true,
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _eventsTitle(context),
                        style: d.text(19, FontWeight.w800, height: 23 / 19),
                      ),
                    ),
                    SizedBox(
                      width: 42,
                      height: 40,
                      child: Center(
                        child: PostIcon('arrow', size: 22, color: d.accent),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        events.when(
          loading: () => _loadingEvents(d, compact: compact),
          error: (error, _) => _Surface(
            onTap: () => ref.invalidate(postRecentEventsProvider),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                tr(
                  context,
                  ru: 'Не удалось загрузить события. Повторить',
                  zh: '动态加载失败，点击重试',
                ),
                style: d.text(14, FontWeight.w700, color: d.accent),
              ),
            ),
          ),
          data: (items) {
            if (items.isEmpty) {
              return _Surface(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    tr(context, ru: 'Событий пока нет', zh: '暂无动态'),
                    style: d.text(14, FontWeight.w500, color: d.secondary),
                  ),
                ),
              );
            }
            if (d.wide) {
              final visible = compact ? items.take(3) : items;
              return _Surface(
                child: Padding(
                  padding: compact
                      ? const EdgeInsets.fromLTRB(16, 4, 16, 3)
                      : const EdgeInsets.fromLTRB(18, 8, 18, 15),
                  child: Column(
                    children: [
                      for (final (i, item) in visible.indexed)
                        Stack(
                          children: [
                            row(item),
                            if (compact ? i < visible.length - 1 : i > 0)
                              Positioned(
                                top: compact ? null : 0,
                                bottom: compact ? 0 : null,
                                left: compact ? 32 : 40,
                                right: 0,
                                child: Divider(
                                  height: 1,
                                  thickness: 1,
                                  color: d.border,
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            }
            if (!compact) {
              return Column(
                spacing: 11,
                children: [
                  for (final item in items) _Surface(child: row(item)),
                ],
              );
            }
            return _Surface(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Column(
                  children: [
                    row(items.first),
                    if (items.length > 1)
                      Stack(
                        children: [
                          row(items[1]),
                          Positioned(
                            left: 50,
                            right: 12,
                            top: 0,
                            child: Divider(
                              height: 1,
                              thickness: 1,
                              color: d.border,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({
    required this.item,
    required this.onTap,
    required this.compact,
  });
  final PostRecentEvent item;
  final VoidCallback onTap;
  final bool compact;

  String _date(BuildContext context, DateTime at) {
    final now = DateTime.now();
    final today = DateUtils.isSameDay(now, at);
    final yesterday = DateUtils.isSameDay(
      DateTime(now.year, now.month, now.day - 1),
      at,
    );
    String two(int part) => part.toString().padLeft(2, '0');
    final day = today
        ? tr(context, ru: 'Сегодня', zh: '今天')
        : yesterday
        ? tr(context, ru: 'Вчера', zh: '昨天')
        : tr(
            context,
            ru: '${two(at.day)}.${two(at.month)}.${at.year}',
            zh: '${at.year}.${two(at.month)}.${two(at.day)}',
          );
    return '$day, ${two(at.hour)}:${two(at.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final title = switch (item.state) {
      'received' => tr(context, ru: 'Товар принят на склад', zh: '商品已入库'),
      'added' => tr(context, ru: 'Трек добавлен', zh: '已添加运单'),
      'paid' => tr(context, ru: 'Оплата подтверждена', zh: '已确认付款'),
      'payment_review' => tr(context, ru: 'Проверка оплаты', zh: '付款审核中'),
      _ => postState(context, item.state),
    };
    final icon = item.isTrack
        ? 'box'
        : item.state == 'photo_ready'
        ? 'camera'
        : 'truck';
    final small = d.text(
      12,
      FontWeight.w500,
      color: d.secondary,
      height: d.wide && compact ? 14 / 12 : 15 / 12,
    );
    final badge = Container(
      width: 30,
      height: 32,
      alignment: Alignment.topCenter,
      padding: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: d.inset,
        borderRadius: BorderRadius.circular(6),
      ),
      child: PostIcon(icon, size: 18, color: d.accent),
    );
    if (d.wide) {
      return Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 56 : 66),
            child: Row(
              children: [
                if (compact)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: PostIcon(icon),
                  )
                else
                  badge,
                SizedBox(width: compact ? 12 : 10),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 8, bottom: compact ? 9 : 11),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: compact ? 4 : 3,
                      children: [
                        Text(
                          title,
                          style: d.text(14, FontWeight.w800, height: 17 / 14),
                        ),
                        Text(item.reference, style: small),
                      ],
                    ),
                  ),
                ),
                if (item.occurredAt case final at?) ...[
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      _date(context, at),
                      textAlign: TextAlign.right,
                      style: small.copyWith(
                        fontWeight: compact ? FontWeight.w700 : FontWeight.w500,
                        height: compact ? 14 / 12 : 20 / 12,
                      ),
                    ),
                  ),
                  SizedBox(width: compact ? 11 : 15),
                ],
                PostIcon(
                  'chevron',
                  size: compact ? 18 : 17,
                  color: d.secondary,
                ),
              ],
            ),
          ),
        ),
      );
    }
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 15),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(padding: const EdgeInsets.only(top: 3), child: badge),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: d.text(14, FontWeight.w800, height: 17 / 14),
                    ),
                    const SizedBox(height: 3),
                    Text(item.reference, style: small),
                    if (!compact && item.occurredAt != null) ...[
                      const SizedBox(height: 20),
                      Text(
                        _date(context, item.occurredAt!),
                        style: small.copyWith(height: 14 / 12),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 11, left: 5),
                child: PostIcon('chevron', size: 17, color: d.secondary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
