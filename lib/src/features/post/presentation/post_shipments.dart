import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import 'post_design.dart';
import 'post_forms.dart';
import 'post_payment.dart';
import 'post_shipment.dart';
import 'post_widgets.dart';

part 'post_wide_shipments.dart';

class PostShipments extends ConsumerStatefulWidget {
  const PostShipments({super.key, required this.config, required this.changed});
  final PostRecord config;
  final VoidCallback changed;
  @override
  ConsumerState<PostShipments> createState() => _PostShipmentsState();
}

bool _due(PostRecord row) =>
    row['invoiceId'] != null &&
    row['paid'] != true &&
    row['state'] != 'cancelled' &&
    row['invoiceStatus'] == 'unpaid';

String _status(BuildContext context, PostRecord row) => _due(row)
    ? tr(context, ru: 'К оплате', zh: '待付款')
    : row['invoiceStatus'] == 'payment_review'
    ? tr(context, ru: 'Проверка оплаты', zh: '付款审核中')
    : row['paid'] == true && row['state'] == 'invoiced'
    ? tr(context, ru: 'Оплачено', zh: '已付款')
    : postState(context, row['state'] as String?);

class _PostShipmentsState extends ConsumerState<PostShipments> {
  int _page = 1;
  bool _dueOnly = false;
  late Future<PostRecord> _future = _fetch();
  Future<PostRecord> _fetch() =>
      ref.read(postApiProvider).page('shipments', page: _page);
  Future<void> _load([int? page]) async {
    setState(() {
      _page = page ?? _page;
      _future = _fetch();
    });
    try {
      await _future;
    } catch (_) {
      /* Rendered by FutureBuilder. */
    }
  }

  Future<void> _create() async {
    final id = await showPostShipmentForm(context, widget.config);
    if (!mounted || id == null) return;
    await showPostShipment(context, id);
    if (mounted) widget.changed();
  }

  Object? _selectedId;
  bool _opening = false;

  Future<void> _open(PostRecord row, {bool invoice = false}) async {
    if (_opening) return;
    _opening = true;
    try {
      if (invoice) {
        await context.push(postInvoiceRoute(row));
      } else {
        await showPostShipment(context, row['id'].toString());
      }
      if (mounted) await _load();
    } finally {
      _opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final title = tr(context, ru: 'Отправки', zh: '包裹');
    final create = tr(context, ru: 'Оформить отправку', zh: '创建包裹');
    final enabled = postEnabled(widget.config);
    return Column(
      children: [
        if (d.wide) ...[
          PostWideTitle(
            title,
            subtitle: tr(
              context,
              ru: 'Посылки из Китая в Россию',
              zh: '从中国寄往俄罗斯的包裹',
            ),
            action: enabled
                ? PostWideButton(create, onPressed: _create, width: 184)
                : null,
          ),
          const SizedBox(height: 24),
        ],
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _load(1),
            child: FutureBuilder<PostRecord>(
              key: ValueKey(_page),
              future: _future,
              builder: (context, snapshot) {
                final data = snapshot.data;
                // The server does not expose a payment-status filter. It is safe to
                // filter locally only when the entire list fits on the first page.
                final complete =
                    data != null && _page == 1 && data['hasMore'] != true;
                final dueOnly = complete && _dueOnly;
                final items = postRows(
                  data?['items'],
                ).where((row) => !dueOnly || _due(row)).toList();
                final selected =
                    items
                        .where((row) => row['id'] == _selectedId)
                        .firstOrNull ??
                    items.firstOrNull;
                final loading =
                    !snapshot.hasData &&
                    snapshot.connectionState != ConnectionState.done;
                final canPay = widget.config['setupRequired'] != true;
                final list = ListView(
                  primary: !d.desktop,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: d.wide
                      ? EdgeInsets.zero
                      : const EdgeInsets.fromLTRB(16, 16, 16, 10),
                  children: [
                    if (!d.wide) ...[
                      PostSectionTitle(
                        title,
                        subtitle: tr(
                          context,
                          ru: 'Посылки из Китая до вашего адреса',
                          zh: '从中国寄送至您的地址',
                        ),
                      ),
                      const SizedBox(height: 17),
                    ],
                    if (loading)
                      const AppSkeleton(post: true, height: 360)
                    else if (snapshot.hasError) ...[
                      Text(postErrorText(context, snapshot.error!)),
                      TextButton(
                        onPressed: _load,
                        child: Text(tr(context, ru: 'Повторить', zh: '重试')),
                      ),
                    ] else ...[
                      if (complete) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: d.wide ? 238 : double.infinity,
                            child: Row(
                              spacing: d.wide ? 6 : 5,
                              children: [
                                for (final value in [false, true])
                                  Expanded(
                                    child: _filter(
                                      context,
                                      value,
                                      dueOnly == value,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: d.wide ? 17 : 15),
                      ],
                      if (items.isEmpty)
                        PostCard(
                          child: Text(
                            dueOnly
                                ? tr(
                                    context,
                                    ru: 'Нет отправок к оплате',
                                    zh: '暂无待付款包裹',
                                  )
                                : tr(
                                    context,
                                    ru: 'Отправок пока нет',
                                    zh: '暂无包裹',
                                  ),
                          ),
                        ),
                      for (final row in items) ...[
                        _ShipmentCard(
                          row: row,
                          selected: d.desktop && identical(row, selected),
                          open: () => d.desktop && !identical(row, selected)
                              ? setState(() => _selectedId = row['id'])
                              : _open(row),
                          pay: canPay && _due(row)
                              ? () => _open(row, invoice: true)
                              : null,
                        ),
                        SizedBox(height: d.wide ? 12 : 14),
                      ],
                      Row(
                        children: [
                          if (_page > 1)
                            IconButton(
                              tooltip: tr(context, ru: 'Назад', zh: '上一页'),
                              onPressed: () => _load(_page - 1),
                              icon: const PostIcon('back'),
                            ),
                          const Spacer(),
                          if (data?['hasMore'] == true)
                            IconButton(
                              tooltip: tr(context, ru: 'Дальше', zh: '下一页'),
                              onPressed: () => _load(_page + 1),
                              icon: const PostIcon('chevron'),
                            ),
                        ],
                      ),
                    ],
                  ],
                );
                if (!d.desktop ||
                    snapshot.hasError ||
                    (!loading && selected == null)) {
                  return list;
                }
                return Row(
                  spacing: 20,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 486, child: list),
                    Expanded(
                      flex: 650,
                      child: loading || selected == null
                          ? const AppSkeleton(
                              kind: SkeletonKind.detail,
                              post: true,
                            )
                          : ListView(
                              key: ValueKey(selected['id']),
                              primary: false,
                              padding: EdgeInsets.zero,
                              children: [
                                _ShipmentPreview(
                                  row: selected,
                                  onOpen: () => _open(selected),
                                  onPay: canPay && _due(selected)
                                      ? () => _open(selected, invoice: true)
                                      : null,
                                ),
                              ],
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        if (!d.wide && enabled)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 5, 16, 3),
            child: PostFormButton(create, onPressed: _create, outlined: true),
          ),
      ],
    );
  }

  Widget _filter(BuildContext context, bool due, bool selected) {
    final d = PostDesign(context);
    return Semantics(
      selected: selected,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: selected ? (d.wide ? d.success : d.mint) : d.surface,
          foregroundColor: selected
              ? (d.wide ? d.accent : d.deep)
              : d.secondary,
          side: selected ? BorderSide.none : BorderSide(color: d.border),
          minimumSize: Size(0, d.wide ? 38 : 42),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          textStyle: d.text(13, FontWeight.w800, height: 15 / 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
          ),
        ),
        onPressed: () => setState(() => _dueOnly = due),
        child: Text(
          due
              ? tr(context, ru: 'К оплате', zh: '待付款')
              : tr(context, ru: 'Все', zh: '全部'),
        ),
      ),
    );
  }
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({
    required this.row,
    required this.selected,
    required this.pay,
    required this.open,
  });
  final bool selected;
  final PostRecord row;
  final VoidCallback? pay;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final due = _due(row);
    final tracks = postRows(row['tracks']);
    final quote = postRecord(row['quote']);
    final status = _status(context, row);
    final details = [
      if (row['cityName'] != null) row['cityName'],
      if (tracks.isNotEmpty)
        tr(
          context,
          ru: 'Треков: ${tracks.length}',
          en: 'Parcels: ${tracks.length}',
          be: 'Трэкаў: ${tracks.length}',
          zh: '${tracks.length} 个运单',
        ),
    ].join(' · ');
    if (d.wide) {
      return _WideShipmentCard(
        row: row,
        details: details,
        selected: selected,
        open: open,
        pay: pay,
      );
    }
    return PostCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: open,
        child: Padding(
          padding: EdgeInsets.fromLTRB(13, 11, 13, due ? 13 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                runSpacing: 5,
                children: [
                  Text(
                    row['reference']?.toString() ?? '',
                    style: d
                        .text(16, FontWeight.w500, height: 20 / 16)
                        .copyWith(fontFamily: 'IBM Plex Mono'),
                  ),
                  IntrinsicWidth(
                    child: PostStateBadge(
                      status,
                      minWidth: due ? 90 : 78,
                      warning: due,
                      neutral: row['state'] == 'cancelled',
                    ),
                  ),
                ],
              ),
              SizedBox(height: due ? 6 : 13),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      details,
                      style: d.text(
                        15,
                        FontWeight.w700,
                        height: 18 / 15,
                        color: d.secondary,
                      ),
                    ),
                  ),
                  if (!due) const PostIcon('chevron', size: 16),
                ],
              ),
              if (due) ...[
                if (quote['totalRub'] != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    postRub(context, quote['totalRub']),
                    style: d.text(22, FontWeight.w800, height: 26 / 22),
                  ),
                ],
                if (pay != null) const SizedBox(height: 12),
                if (pay != null)
                  PostFormButton(
                    tr(context, ru: 'Оплатить', zh: '付款'),
                    onPressed: pay,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
