import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import 'post_design.dart';
import 'post_forms.dart';
import 'post_shipment.dart';
import 'post_widgets.dart';

part 'post_tracks_wide.dart';
part 'post_track_photo.dart';

class PostTracks extends ConsumerStatefulWidget {
  const PostTracks({super.key, required this.config, required this.changed});

  final PostRecord config;
  final VoidCallback changed;

  @override
  ConsumerState<PostTracks> createState() => _PostTracksState();
}

enum _TrackFilter { all, waiting, available }

typedef _TrackQuery = ({int page, bool available, String search});
typedef _TrackPage = ({_TrackQuery query, PostRecord data});

bool _isWaiting(PostRecord row) =>
    row['shipmentId'] == null && row['receivedAt'] == null;

class _PostTracksState extends ConsumerState<PostTracks> {
  int _page = 1;
  _TrackFilter _filter = _TrackFilter.all;
  bool get _available => _filter == _TrackFilter.available;
  bool get _waiting => _filter == _TrackFilter.waiting;
  bool _searching = false;
  final _search = TextEditingController();
  Timer? _debounce;
  PostRecord? _selected;
  bool _fullDetails = false;
  late Future<_TrackPage> _future = _load();

  // FutureBuilder retains the last response while the new request runs.
  // Only reuse rows from the same query, without remounting the search field.
  _TrackQuery get _query =>
      (page: _page, available: _available, search: _search.text.trim());

  Future<_TrackPage> _load() async {
    final query = _query;
    final data = await ref
        .read(postApiProvider)
        .page(
          'tracks',
          page: query.page,
          available: query.available,
          search: query.search,
        );
    return (query: query, data: data);
  }

  bool _showSkeleton(AsyncSnapshot<_TrackPage> snapshot) =>
      snapshot.connectionState != ConnectionState.done &&
      snapshot.data?.query != _query;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _go(int page) {
    _debounce?.cancel();
    setState(() {
      _selected = null;
      _fullDetails = false;
      if (_waiting) _filter = _TrackFilter.all;
      _page = page;
      _future = _load();
    });
  }

  void _selectFilter(_TrackFilter value) {
    if (value == _filter) return;
    if (_available || value == _TrackFilter.available) {
      _filter = value;
      _go(1);
      return;
    }
    setState(() {
      _selected = null;
      _fullDetails = false;
      _filter = value;
    });
  }

  String get _subtitle => switch (_filter) {
    _TrackFilter.available => tr(
      context,
      ru: 'Товары, доступные для отправки',
      zh: '可寄出的商品',
    ),
    _TrackFilter.waiting => tr(
      context,
      ru: 'Товары в пути на склад 2A Post',
      zh: '寄往 2A Post 仓库途中的商品',
    ),
    _TrackFilter.all => tr(
      context,
      ru: 'Товары на адрес склада 2A Post',
      zh: '寄往 2A Post 仓库的商品',
    ),
  };

  Widget _filters(PostDesign d, AsyncSnapshot<_TrackPage> snapshot, int count) {
    // Waiting is not an API filter. Never offer it for a partial or searched list.
    final complete =
        !_available &&
        !_searching &&
        _page == 1 &&
        !_showSkeleton(snapshot) &&
        snapshot.data?.data['hasMore'] != true &&
        snapshot.data?.data['total'] == count;
    final buttons = [
      for (final (value, label) in [
        (_TrackFilter.all, tr(context, ru: 'Все', zh: '全部')),
        if (complete)
          (_TrackFilter.waiting, tr(context, ru: 'Ожидаем', zh: '待入库')),
        (_TrackFilter.available, tr(context, ru: 'На складе', zh: '已入库')),
      ])
        _filterButton(d, value, label),
    ];
    return d.wide
        ? Wrap(spacing: 6, runSpacing: 6, children: buttons)
        : Row(
            spacing: 5,
            children: [for (final button in buttons) Expanded(child: button)],
          );
  }

  Widget _filterButton(PostDesign d, _TrackFilter value, String label) {
    final selected = _filter == value;
    return Semantics(
      selected: selected,
      child: FilledButton(
        onPressed: () => _selectFilter(value),
        style: FilledButton.styleFrom(
          backgroundColor: selected ? (d.wide ? d.success : d.mint) : d.surface,
          foregroundColor: selected
              ? (d.wide ? d.accent : d.deep)
              : d.secondary,
          side: selected ? BorderSide.none : BorderSide(color: d.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          minimumSize: d.wide ? const Size(116, 38) : const Size(0, 42),
          padding: EdgeInsets.symmetric(
            horizontal: d.wide ? 12 : 6,
            vertical: 10,
          ),
          textStyle: d.text(13, FontWeight.w800, height: 15 / 13),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }

  void _back() {
    if (_selected != null) {
      setState(() {
        if (!PostDesign(context).desktop) _selected = null;
        _fullDetails = false;
      });
    } else if (_searching) {
      _searching = false;
      _search.clear();
      _go(1);
    }
  }

  Future<void> _refresh() async {
    if (!postEnabled(widget.config)) ref.invalidate(postOverviewProvider);
    _go(_page);
    try {
      await _future;
    } catch (_) {
      /* FutureBuilder renders retry. */
    }
  }

  void _searchChanged(String value) {
    _debounce?.cancel();
    _searching = value.trim().isNotEmpty || !PostDesign(context).wide;
    _debounce = Timer(const Duration(milliseconds: 300), () => _go(1));
  }

  Widget _pageControls(PostDesign d, bool hasMore) => Row(
    children: [
      if (_page > 1)
        IconButton(
          onPressed: () => _go(_page - 1),
          icon: PostIcon('back', color: d.ink),
          tooltip: tr(context, ru: 'Назад', zh: '上一页'),
        ),
      const Spacer(),
      if (hasMore)
        IconButton(
          onPressed: () => _go(_page + 1),
          icon: PostIcon('chevron', color: d.ink),
          tooltip: tr(context, ru: 'Дальше', zh: '下一页'),
        ),
    ],
  );

  void _chooseTrack(PostRecord track, {required bool full}) {
    _debounce?.cancel();
    FocusScope.of(context).unfocus();
    setState(() {
      _selected = track;
      _fullDetails = full;
    });
  }

  Widget _details(PostRecord track, {VoidCallback? openFull}) => _TrackDetails(
    track: track,
    config: widget.config,
    back: _back,
    openFull: openFull,
    edit: () => _edit(track),
    shipment: () => _shipment(track['shipmentId'] as String?),
    orderPhoto: () => _shipment(null, photoTrack: track),
  );

  Future<void> _edit([PostRecord? track]) async {
    final saved = await showPostTrackForm(context, widget.config, track: track);
    if (!mounted || saved != true) return;
    _selected = null;
    _search.clear();
    _filter = _TrackFilter.all;
    _searching = false;
    _go(1);
  }

  Future<void> _shipment(String? shipmentId, {PostRecord? photoTrack}) async {
    final id =
        shipmentId ??
        await showPostShipmentForm(
          context,
          widget.config,
          photoTrack: photoTrack,
        );
    if (!mounted || id == null) return;
    await showPostShipment(context, id);
    if (mounted) widget.changed();
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final enabled = postEnabled(widget.config);
    final selected = _selected;
    return PopScope(
      canPop:
          (selected == null || (d.desktop && !_fullDetails)) &&
          (d.wide || !_searching),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: selected != null && (!d.desktop || _fullDetails)
          ? _details(selected)
          : d.wide
          ? _wideList(d)
          : FutureBuilder<_TrackPage>(
              future: _future,
              builder: (context, snapshot) {
                final loading = _showSkeleton(snapshot);
                final allRows = postRows(snapshot.data?.data['items']);
                final rows = _waiting ? allRows.where(_isWaiting) : allRows;
                final empty =
                    !loading &&
                    _page == 1 &&
                    _filter == _TrackFilter.all &&
                    !_searching &&
                    rows.isEmpty;
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (_searching) ...[
                        PostSectionTitle(
                          tr(context, ru: 'Поиск треков', zh: '搜索运单'),
                          onBack: _back,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tr(
                            context,
                            ru: 'Трек-номер или код клиента',
                            zh: '快递单号或客户编号',
                          ),
                          style: d.text(
                            12,
                            FontWeight.w700,
                            color: d.secondary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        TextField(
                          key: const ValueKey('post.tracks.query'),
                          autofocus: true,
                          maxLength: 80,
                          controller: _search,
                          textInputAction: TextInputAction.search,
                          style: d.text(14.5, FontWeight.w700),
                          decoration: const InputDecoration(counterText: ''),
                          onChanged: _searchChanged,
                          onSubmitted: (_) => _go(1),
                        ),
                      ] else ...[
                        PostSectionTitle(
                          tr(context, ru: 'Трек-номера', zh: '运单号'),
                          subtitle: _subtitle,
                        ),
                        if (postInDevelopment(widget.config) && !enabled) ...[
                          const SizedBox(height: 14),
                          _trackNotice(d),
                        ],
                        if (!empty) ...[
                          const SizedBox(height: 17),
                          if (_filter == _TrackFilter.all) ...[
                            InkWell(
                              onTap: () => setState(() => _searching = true),
                              borderRadius: BorderRadius.circular(
                                d.bubble ? 22 : 12,
                              ),
                              child: Ink(
                                decoration: d.card(
                                  radius: d.bubble ? 22 : 12,
                                  shadow: false,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 12,
                                ),
                                child: Row(
                                  spacing: 10,
                                  children: [
                                    PostIcon(
                                      'search',
                                      size: 16,
                                      color: d.secondary,
                                    ),
                                    Expanded(
                                      child: Text(
                                        tr(
                                          context,
                                          ru: 'Поиск по трек-номеру',
                                          zh: '按快递单号搜索',
                                        ),
                                        style: d.text(
                                          15,
                                          FontWeight.w700,
                                          color: d.secondary,
                                          height: 18 / 15,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 11),
                          ],
                          _filters(d, snapshot, allRows.length),
                        ],
                      ],
                      SizedBox(
                        height: empty
                            ? 27
                            : _filter == _TrackFilter.all
                            ? 13
                            : 16,
                      ),
                      if (loading)
                        const AppSkeleton(post: true, height: 384)
                      else if (snapshot.hasError)
                        PostCard(
                          child: Column(
                            spacing: 12,
                            children: [
                              Text(
                                postErrorText(context, snapshot.error!),
                                style: d.text(14, FontWeight.w600),
                              ),
                              PostFormButton(
                                tr(context, ru: 'Попробовать снова', zh: '重试'),
                                onPressed: () => _go(_page),
                              ),
                            ],
                          ),
                        )
                      else if (empty)
                        _emptyCard(d, enabled)
                      else ...[
                        if (rows.isEmpty)
                          PostCard(
                            child: Text(
                              _searching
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
                                  : tr(
                                      context,
                                      ru: 'Нет треков для отправки',
                                      zh: '暂无可寄出的运单',
                                    ),
                              style: d.text(15, FontWeight.w700),
                            ),
                          )
                        else ...[
                          if (snapshot.data?.data['total'] case final int count
                              when _searching) ...[
                            Text(
                              tr(
                                context,
                                ru: 'Найдено треков — $count',
                                en: 'The parcels Found — $count',
                                be: 'Знойдзена трэкаў — $count',
                                zh: '找到 $count 个运单',
                              ),
                              style: d.text(
                                14,
                                FontWeight.w700,
                                color: d.secondary,
                              ),
                            ),
                            const SizedBox(height: 13),
                          ],
                          for (final row in rows) ...[
                            _TrackCard(
                              row: row,
                              onTap: () => _chooseTrack(row, full: true),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                        if (_page > 1 || snapshot.data?.data['hasMore'] == true)
                          _pageControls(
                            d,
                            snapshot.data?.data['hasMore'] == true,
                          ),
                        if (enabled && !_searching && !_available) ...[
                          const SizedBox(height: 11),
                          PostFormButton(
                            tr(context, ru: 'Добавить трек', zh: '添加运单'),
                            onPressed: () => _edit(),
                          ),
                        ],
                      ],
                    ],
                  ),
                );
              },
            ),
    );
  }

  Widget _trackNotice(PostDesign d) => PostCard(
    child: Row(
      spacing: 12,
      children: [
        PostIcon('clock', color: d.warning),
        Expanded(
          child: Text(
            tr(
              context,
              ru: 'Добавлять треки можно будет после запуска Post.',
              zh: 'Post 上线后即可添加运单。',
            ),
            style: d.text(15, FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: tr(context, ru: 'Обновить', zh: '刷新'),
          onPressed: () => ref.invalidate(postOverviewProvider),
          icon: Icon(Icons.refresh_rounded, color: d.accent),
        ),
      ],
    ),
  );

  Widget _emptyCard(PostDesign d, bool enabled) => PostCard(
    padding: const EdgeInsets.fromLTRB(16, 24, 16, 11),
    child: Column(
      children: [
        Container(
          width: 52,
          height: 52,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: d.inset,
            borderRadius: BorderRadius.circular(d.bubble ? 26 : 13),
          ),
          child: PostIcon('box', size: 24, color: d.ink),
        ),
        const SizedBox(height: 17),
        Text(
          enabled
              ? tr(context, ru: 'У вас пока нет треков', zh: '暂无运单')
              : tr(context, ru: 'Треков пока нет', zh: '暂无运单'),
          textAlign: TextAlign.center,
          style: d.text(19, FontWeight.w800, height: 23 / 19),
        ),
        if (enabled) ...[
          const SizedBox(height: 11),
          Text(
            tr(
              context,
              ru: 'После покупки добавьте трек-номер и данные товара.',
              zh: '购买后，请添加快递单号和商品资料。',
            ),
            textAlign: TextAlign.center,
            style: d.text(
              14,
              FontWeight.w700,
              height: 20 / 14,
              color: d.secondary,
            ),
          ),
          const SizedBox(height: 10),
          PostFormButton(
            tr(context, ru: 'Добавить трек', zh: '添加运单'),
            onPressed: () => _edit(),
          ),
        ],
      ],
    ),
  );
}

Widget _status(BuildContext context, PostRecord row, {bool detail = false}) {
  final shipped = row['shipmentId'] != null;
  final waiting = _isWaiting(row);
  final d = PostDesign(context);
  final inShipment = d.wide && shipped;
  return PostStateBadge(
    waiting
        ? tr(context, ru: 'Ожидаем на складе', zh: '等待入库')
        : shipped
        ? tr(context, ru: 'В отправке', zh: '已加入包裹')
        : detail
        ? tr(context, ru: 'На складе 2A Post', zh: '已到 2A Post 仓库')
        : tr(context, ru: 'На складе', zh: '已入库'),
    warning: waiting,
    neutral: shipped && !detail,
    minWidth: waiting
        ? 136
        : shipped
        ? 88
        : detail
        ? 0
        : 81,
    backgroundColor: inShipment
        ? (d.bubble ? const Color(0xffdeeff8) : const Color(0xff294254))
        : null,
    foregroundColor: inShipment
        ? (d.bubble ? const Color(0xff225875) : const Color(0xffc0e6ff))
        : null,
  );
}

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.row, this.onTap});
  final PostRecord row;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final number = row['trackNumber']?.toString() ?? '';
    final items = postRows(row['declaration']);
    final names = items
        .map((i) => i['name']?.toString() ?? '')
        .where((s) => s.isNotEmpty)
        .join(' · ');
    final detail = onTap == null;
    final price = items.fold<double>(
      0,
      (total, item) =>
          total +
          ((item['unitValueCny'] as num?) ?? 0) *
              ((item['quantity'] as num?) ?? 1),
    );
    return PostCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: detail ? 8 : 9,
            vertical: detail ? 8 : 12,
          ),
          child: Row(
            children: [
              Container(
                width: detail ? 67 : 62,
                height: 70,
                alignment: Alignment.center,
                decoration: d.card(
                  radius: d.bubble ? 20 : 10,
                  color: d.inset,
                  shadow: false,
                ),
                child: PostIcon('box', size: 22, color: d.secondary),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      names.isEmpty &&
                              postRows(row['suggestedDeclaration']).isNotEmpty
                          ? tr(
                              context,
                              ru: 'Проверьте товары из Store',
                              zh: '请核对商城商品',
                            )
                          : names.isEmpty
                          ? tr(
                              context,
                              ru: 'Данные товара не заполнены',
                              zh: '未填写商品资料',
                            )
                          : names,
                      maxLines: detail ? null : 2,
                      overflow: detail ? null : TextOverflow.ellipsis,
                      style: d.text(15, FontWeight.w700, height: 18 / 15),
                    ),
                    SizedBox(height: detail ? 10 : 5),
                    Text(
                      number,
                      maxLines: detail ? null : 1,
                      overflow: detail ? null : TextOverflow.ellipsis,
                      style: d
                          .text(
                            12,
                            FontWeight.w500,
                            height: 14 / 12,
                            color: d.secondary,
                          )
                          .copyWith(fontFamily: 'IBM Plex Mono'),
                    ),
                    if (!detail) ...[
                      const SizedBox(height: 7),
                      _status(context, row),
                      const SizedBox(height: 1),
                    ] else if (price > 0) ...[
                      const SizedBox(height: 4),
                      Text(
                        '¥ ${NumberFormat('0.00', Localizations.localeOf(context).languageCode).format(price)}',
                        style: d.text(12, FontWeight.w700, height: 14 / 12),
                      ),
                    ],
                  ],
                ),
              ),
              if (detail)
                _copyTrackButton(context, number)
              else ...[
                const SizedBox(width: 6),
                PostIcon('chevron', size: 16, color: d.secondary),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

Widget _copyTrackButton(BuildContext context, String number) {
  final d = PostDesign(context);
  return IconButton(
    tooltip: tr(context, ru: 'Скопировать трек-номер', zh: '复制快递单号'),
    padding: d.wide ? null : const EdgeInsets.only(left: 26, top: 6),
    icon: PostIcon(
      'copy',
      size: d.wide ? 17 : 16,
      color: d.wide ? d.accent : d.secondary,
    ),
    onPressed: () async {
      final copied = tr(context, ru: 'Трек-номер скопирован', zh: '快递单号已复制');
      final failed = tr(
        context,
        ru: 'Не удалось скопировать трек-номер. Попробуйте ещё раз.',
        zh: '无法复制快递单号，请重试。',
      );
      var message = copied;
      try {
        await Clipboard.setData(ClipboardData(text: number));
      } catch (_) {
        message = failed;
      }
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
    },
  );
}

class _TrackDetails extends StatelessWidget {
  const _TrackDetails({
    required this.track,
    required this.config,
    required this.back,
    required this.edit,
    required this.shipment,
    required this.orderPhoto,
    this.openFull,
  });
  final PostRecord track;
  final PostRecord config;
  final VoidCallback back;
  final VoidCallback edit;
  final VoidCallback shipment;
  final VoidCallback orderPhoto;

  Widget? _photoButton(BuildContext context, bool canEdit) {
    final price = num.tryParse(config['photoUsd']?.toString() ?? '');
    if (!canEdit || price == null || !price.isFinite || price < 0) return null;
    Future<void> open() async {
      final add = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => _TrackPhoto(track: track, price: price),
        ),
      );
      if (context.mounted && add == true) orderPhoto();
    }

    final label = tr(context, ru: 'Запросить фотоотчёт', zh: '申请照片报告');
    return PostDesign(context).wide
        ? PostWideButton(label, width: 212, onPressed: open)
        : PostFormButton(label, onPressed: open, outlined: true);
  }

  final VoidCallback? openFull;

  Widget _event(BuildContext context, String key, DateTime date) => PostInfoRow(
    icon: key == 'receivedAt' ? 'check' : 'clock',
    title: key == 'receivedAt'
        ? tr(context, ru: 'Принят на склад 2A Post', zh: '已到 2A Post 仓库')
        : tr(context, ru: 'Трек добавлен', zh: '已添加运单'),
    value: DateFormat(
      Localizations.localeOf(context).languageCode == 'zh'
          ? 'M月d日 · HH:mm'
          : 'd MMMM · HH:mm',
      Localizations.localeOf(context).languageCode,
    ).format(date),
  );

  Future<void> _openLink(BuildContext context, Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      /* The system may not have an available browser. */
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Не удалось открыть ссылку. Попробуйте позже.',
              zh: '无法打开链接，请稍后重试。',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final packed = track['shipmentId'] != null;
    final received = track['receivedAt'] != null;
    final items = postRows(track['declaration']);
    final canEdit =
        !packed &&
        postEnabled(config) &&
        postClientCodes(
          config,
        ).any((row) => row['id'] == track['clientCodeId']);
    final links = items
        .map((item) => Uri.tryParse(item['productUrl']?.toString() ?? ''))
        .whereType<Uri>()
        .where(
          (uri) =>
              ['https', 'http'].contains(uri.scheme) && uri.host.isNotEmpty,
        );
    final dates = [
      for (final key in ['receivedAt', 'createdAt'])
        if (DateTime.tryParse(track[key]?.toString() ?? '')
            case final DateTime date)
          (key, date.toLocal()),
    ];
    if (d.wide) return _wideDetails(context, d, canEdit, dates, links);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 13, 16, 24),
      children: [
        PostSectionTitle(
          tr(context, ru: 'Карточка трека', zh: '运单详情'),
          onBack: back,
        ),
        const SizedBox(height: 12),
        _status(context, track, detail: true),
        const SizedBox(height: 14),
        _TrackCard(row: track),
        const SizedBox(height: 8),
        for (final link in links)
          PostInfoRow(
            icon: 'shop',
            title: tr(context, ru: 'Ссылка на товар', zh: '商品链接'),
            value: link.toString().replaceFirst(RegExp('^https?://'), ''),
            onTap: () => _openLink(context, link),
          ),
        const SizedBox(height: 13),
        PostCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 9,
                children: [
                  PostIcon('camera', color: d.ink),
                  Expanded(
                    child: Text(
                      tr(context, ru: 'Фотоотчёт', zh: '照片报告'),
                      style: d.text(16, FontWeight.w700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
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
                style: d.text(14, FontWeight.w700, color: d.secondary),
              ),
              if (_photoButton(context, canEdit) case final Widget button) ...[
                const SizedBox(height: 20),
                button,
              ],
            ],
          ),
        ),
        if (dates.isNotEmpty) ...[
          const SizedBox(height: 23),
          Text(
            tr(context, ru: 'История', zh: '历史记录'),
            style: d.text(19, FontWeight.w800, height: 23 / 19),
          ),
          const SizedBox(height: 8),
          for (final (key, date) in dates) _event(context, key, date),
        ],
        if (packed || (received && canEdit && items.isNotEmpty)) ...[
          const SizedBox(height: 15),
          PostFormButton(
            packed
                ? tr(context, ru: 'Открыть отправку', zh: '查看包裹')
                : tr(context, ru: 'Оформить отправку', zh: '创建包裹'),
            onPressed: shipment,
          ),
        ],
        const SizedBox(height: 12),
        PostFormButton(
          canEdit &&
                  items.isEmpty &&
                  postRows(track['suggestedDeclaration']).isNotEmpty
              ? tr(context, ru: 'Проверить данные из Store', zh: '核对商城商品')
              : canEdit
              ? tr(context, ru: 'Изменить данные товара', zh: '修改商品资料')
              : tr(context, ru: 'Данные товара', zh: '商品资料'),
          outlined: true,
          onPressed: edit,
        ),
      ],
    );
  }
}
