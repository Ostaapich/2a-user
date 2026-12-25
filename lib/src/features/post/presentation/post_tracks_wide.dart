part of 'post_tracks.dart';

extension _WideTracks on _PostTracksState {
  Widget _wideList(PostDesign d) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostWideTitle(
          tr(context, ru: 'Трек-номера', zh: '运单号'),
          subtitle: _subtitle,
          action: postEnabled(widget.config)
              ? PostWideButton(
                  tr(context, ru: 'Добавить трек', zh: '添加运单'),
                  width: 150,
                  onPressed: () => _edit(),
                )
              : null,
        ),
        const SizedBox(height: 24),
        Expanded(
          child: FutureBuilder<_TrackPage>(
            future: _future,
            builder: (context, snapshot) {
              final allRows = postRows(snapshot.data?.data['items']);
              final rows = _waiting ? allRows.where(_isWaiting) : allRows;
              final selected =
                  rows
                      .where(
                        (row) =>
                            row['trackNumber'] == _selected?['trackNumber'],
                      )
                      .firstOrNull ??
                  rows.firstOrNull;
              final loading = _showSkeleton(snapshot);
              final list = RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  key: const PageStorageKey('post.tracks.list'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.zero,
                  children: [
                    if (postInDevelopment(widget.config) &&
                        !postEnabled(widget.config)) ...[
                      _trackNotice(d),
                      const SizedBox(height: 14),
                    ],
                    _wideSearch(d),
                    const SizedBox(height: 11),
                    _filters(d, snapshot, allRows.length),
                    const SizedBox(height: 14),
                    if (loading)
                      const AppSkeleton(post: true, height: 350)
                    else if (snapshot.hasError)
                      PostCard(
                        child: Column(
                          spacing: 12,
                          children: [
                            Text(postErrorText(context, snapshot.error!)),
                            PostWideButton(
                              tr(context, ru: 'Попробовать снова', zh: '重试'),
                              onPressed: () => _go(_page),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (rows.isEmpty)
                        PostCard(
                          child: Text(
                            _search.text.trim().isNotEmpty
                                ? tr(
                                    context,
                                    ru: 'Треки не найдены',
                                    zh: '未找到运单',
                                  )
                                : _waiting
                                ? tr(
                                    context,
                                    ru: 'Нет треков в ожидании',
                                    zh: '暂无待入库的运单',
                                  )
                                : _available
                                ? tr(
                                    context,
                                    ru: 'Нет треков для отправки',
                                    zh: '暂无可寄出的运单',
                                  )
                                : postEnabled(widget.config)
                                ? tr(
                                    context,
                                    ru: 'У вас пока нет треков',
                                    zh: '暂无运单',
                                  )
                                : tr(
                                    context,
                                    ru: 'Треков пока нет',
                                    zh: '暂无运单',
                                  ),
                            style: d.text(16, FontWeight.w700),
                          ),
                        )
                      else
                        for (final row in rows) ...[
                          _WideTrackCard(
                            row: row,
                            selected: d.desktop && identical(row, selected),
                            onTap: () => _chooseTrack(row, full: !d.desktop),
                          ),
                          const SizedBox(height: 11),
                        ],
                      if (_page > 1 || snapshot.data?.data['hasMore'] == true)
                        _pageControls(
                          d,
                          snapshot.data?.data['hasMore'] == true,
                        ),
                    ],
                  ],
                ),
              );
              if (!d.desktop) return list;
              return Row(
                spacing: 20,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 486, child: list),
                  Expanded(
                    flex: 650,
                    child: loading
                        ? const AppSkeleton(
                            kind: SkeletonKind.detail,
                            post: true,
                          )
                        : selected == null
                        ? const SizedBox.shrink()
                        : _details(
                            selected,
                            openFull: () => _chooseTrack(selected, full: true),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _wideSearch(PostDesign d) {
    final border = OutlineInputBorder(
      borderSide: BorderSide(color: d.border),
      borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
    );
    final text = d.text(14, FontWeight.w500, height: 17 / 14);
    return TextField(
      key: const ValueKey('post.tracks.query'),
      controller: _search,
      maxLength: 80,
      textInputAction: TextInputAction.search,
      style: text,
      decoration: InputDecoration(
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 13,
        ),
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: d.accent)),
        hintText: tr(context, ru: 'Поиск по трек-номеру', zh: '按快递单号搜索'),
        hintStyle: text.copyWith(color: d.secondary),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 37,
          minHeight: 43,
        ),
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 13, right: 5),
          child: PostIcon('search', size: 19, color: d.secondary),
        ),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _search,
          builder: (context, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: tr(context, ru: 'Очистить поиск', zh: '清除搜索'),
                  icon: Icon(Icons.close_rounded, color: d.secondary, size: 18),
                  onPressed: () {
                    _search.clear();
                    _searching = false;
                    _go(1);
                  },
                ),
        ),
        suffixIconConstraints: const BoxConstraints(maxHeight: 43),
      ),
      onChanged: _searchChanged,
      onSubmitted: (_) => _go(1),
    );
  }
}

class _WideTrackCard extends StatelessWidget {
  const _WideTrackCard({
    required this.row,
    this.onTap,
    this.selected = false,
    this.detail = false,
  });
  final PostRecord row;
  final VoidCallback? onTap;
  final bool selected, detail;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final number = row['trackNumber']?.toString() ?? '';
    final items = postRows(row['declaration']);
    final names = items
        .map((item) => item['name']?.toString() ?? '')
        .where((name) => name.isNotEmpty)
        .join(' · ');
    final count = items.fold<int>(
      0,
      (total, item) => total + (item['quantity'] as int? ?? 1),
    );
    final price = items.fold<double>(
      0,
      (total, item) =>
          total +
          (item['unitValueCny'] as num? ?? 0) * (item['quantity'] as int? ?? 1),
    );
    final money = NumberFormat(
      '0.00',
      Localizations.localeOf(context).languageCode,
    ).format(price);
    final radius = BorderRadius.circular(d.radius);
    return Semantics(
      selected: detail ? null : selected,
      button: onTap != null,
      child: DecoratedBox(
        decoration: d
            .card(
              color: selected ? d.inset : d.surface,
              shadow: detail && d.bubble,
            )
            .copyWith(
              border: Border.all(color: selected ? d.accent : d.border),
            ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: detail
                  ? const EdgeInsets.fromLTRB(18, 16, 5, 20)
                  : const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: detail ? 114 : 69,
                    height: detail ? 114 : 69,
                    decoration: BoxDecoration(
                      color: selected ? d.surface : d.inset,
                      borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
                    ),
                    alignment: Alignment.center,
                    child: PostIcon(
                      'box',
                      size: detail ? 36 : 25,
                      color: d.secondary,
                    ),
                  ),
                  SizedBox(width: detail ? 19 : 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          names.isEmpty
                              ? tr(
                                  context,
                                  ru: 'Данные товара не заполнены',
                                  zh: '未填写商品资料',
                                )
                              : names,
                          style: detail
                              ? d.text(24, FontWeight.w800, height: 29 / 24)
                              : d.text(16, FontWeight.w800, height: 19 / 16),
                          maxLines: detail ? null : 2,
                          overflow: detail ? null : TextOverflow.ellipsis,
                        ),
                        SizedBox(height: detail ? 10 : 6),
                        Text(
                          number,
                          style: d
                              .text(
                                detail ? 14 : 13,
                                FontWeight.w500,
                                color: d.secondary,
                                height: detail ? 17 / 14 : 15 / 13,
                              )
                              .copyWith(fontFamily: 'IBM Plex Mono'),
                          maxLines: detail ? null : 1,
                          overflow: detail ? null : TextOverflow.ellipsis,
                        ),
                        if (detail && price > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            tr(
                              context,
                              ru: '$count шт. · ¥$money',
                              be: '$count шт. · ¥$money',
                              en: '$count pcs · ¥$money',
                              zh: '$count 件 · ¥$money',
                            ),
                            style: d.text(15, FontWeight.w700, height: 18 / 15),
                          ),
                        ],
                        SizedBox(height: detail ? 12 : 8),
                        _status(context, row),
                      ],
                    ),
                  ),
                  if (detail)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: _copyTrackButton(context, number),
                    )
                  else ...[
                    const SizedBox(width: 8),
                    PostIcon('chevron', size: 18, color: d.secondary),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

extension _WideTrackDetails on _TrackDetails {
  Widget _wideDetails(
    BuildContext context,
    PostDesign d,
    bool canEdit,
    List<(String, DateTime)> dates,
    Iterable<Uri> links,
  ) {
    final full = openFull == null;
    final packed = track['shipmentId'] != null;
    final ready =
        track['receivedAt'] != null &&
        canEdit &&
        postRows(track['declaration']).isNotEmpty;
    final heading = d.text(18, FontWeight.w800, height: 21 / 18);
    final secondary = d.text(
      14,
      FontWeight.w500,
      height: 17 / 14,
      color: d.secondary,
    );
    final title = tr(context, ru: 'Карточка трека', zh: '运单详情');
    return ListView(
      key: ValueKey('post.track.detail.${track['trackNumber']}.$full'),
      padding: EdgeInsets.zero,
      children: [
        if (full) ...[
          PostWideTitle(
            title,
            subtitle: track['trackNumber']?.toString(),
            onBack: back,
          ),
          const SizedBox(height: 14),
        ],
        Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              spacing: 16,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _WideTrackCard(row: track, detail: true, onTap: openFull),
                PostCard(
                  padding: const EdgeInsets.fromLTRB(17, 16, 17, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          PostIcon('camera', size: 21, color: d.accent),
                          Expanded(
                            child: Text(
                              tr(context, ru: 'Фотоотчёт', zh: '照片报告'),
                              style: heading,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Text(
                        packed
                            ? tr(
                                context,
                                ru: 'Статус фотоотчёта можно посмотреть в отправке.',
                                zh: '可在包裹详情中查看照片报告状态。',
                              )
                            : tr(
                                context,
                                ru: 'Платный фотоотчёт после приёмки товара.',
                                zh: '商品入库后可申请付费照片报告。',
                              ),
                        style: secondary,
                      ),
                      const SizedBox(height: 13),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          if (_photoButton(context, canEdit)
                              case final Widget button)
                            button,
                          if (packed || ready)
                            PostWideButton(
                              packed
                                  ? tr(
                                      context,
                                      ru: 'Открыть отправку',
                                      zh: '查看包裹',
                                    )
                                  : tr(
                                      context,
                                      ru: 'Оформить отправку',
                                      zh: '创建包裹',
                                    ),
                              onPressed: shipment,
                              width: 212,
                            ),
                          PostWideButton(
                            canEdit
                                ? tr(
                                    context,
                                    ru: 'Изменить данные товара',
                                    zh: '修改商品资料',
                                  )
                                : tr(context, ru: 'Данные товара', zh: '商品资料'),
                            width: 212,
                            onPressed: edit,
                            outlined: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (dates.isNotEmpty)
                  PostCard(
                    padding: const EdgeInsets.fromLTRB(17, 16, 17, 7),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr(context, ru: 'История трека', zh: '运单历史'),
                          style: heading,
                        ),
                        const SizedBox(height: 6),
                        for (final (key, date) in dates)
                          _event(context, key, date),
                      ],
                    ),
                  ),
                for (final link in links)
                  PostInfoRow(
                    icon: 'shop',
                    title: tr(context, ru: 'Ссылка на товар', zh: '商品链接'),
                    value: link.toString().replaceFirst(
                      RegExp('^https?://'),
                      '',
                    ),
                    onTap: () => _openLink(context, link),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
