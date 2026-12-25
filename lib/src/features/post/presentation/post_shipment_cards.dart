part of 'post_shipment.dart';

class _Notice extends StatelessWidget {
  const _Notice({
    required this.title,
    this.body,
    this.warning = false,
    this.done = false,
    this.inset = true,
  });
  final String title;
  final String? body;
  final bool warning;
  final bool done;
  final bool inset;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Container(
      constraints: BoxConstraints(minHeight: inset ? 0 : 133),
      decoration: d.card(
        color: inset ? d.inset : d.surface,
        shadow: !inset && d.bubble,
      ),
      padding: const EdgeInsets.fromLTRB(13, 12, 12, 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: PostIcon(
              done ? 'check' : 'clock',
              size: 17,
              color: warning ? d.warning : d.accent,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: d.text(inset ? 14 : 16, FontWeight.w800)),
                if (body != null) ...[
                  const SizedBox(height: 7),
                  Text(
                    body!,
                    style: d.text(
                      13,
                      FontWeight.w700,
                      color: d.secondary,
                      height: 18 / 13,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackingCard extends StatelessWidget {
  const _TrackingCard({required this.carriers, required this.tracks});
  final Map<String, String> carriers;
  final List<String> tracks;

  Future<void> _copy(BuildContext context, String number) async {
    String message;
    try {
      await Clipboard.setData(ClipboardData(text: number));
      if (!context.mounted) return;
      message = tr(context, ru: 'Трек скопирован', zh: '运单号已复制');
    } catch (_) {
      if (!context.mounted) return;
      message = tr(
        context,
        ru: 'Не удалось скопировать трек. Выделите номер и скопируйте вручную.',
        zh: '复制失败，请选中运单号并手动复制。',
      );
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    String title(String carrier) => carriers.length == 1
        ? tr(context, ru: 'Трек доставки', zh: '配送运单')
        : tr(
            context,
            ru: 'Трек доставки · $carrier',
            en: 'Delivery track · $carrier',
            be: 'Трэк дастаўкі · $carrier',
            zh: '配送运单 · $carrier',
          );
    if (d.wide) {
      return PostCard(
        padding: const EdgeInsets.fromLTRB(17, 16, 17, 25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final carrier in carriers.entries) ...[
              Text(
                title(carrier.key),
                style: d.text(18, FontWeight.w800, height: 21 / 18),
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      carrier.value,
                      style: d
                          .text(21, FontWeight.w500, height: 25 / 21)
                          .copyWith(fontFamily: 'IBM Plex Mono'),
                    ),
                  ),
                  IconButton(
                    padding: const EdgeInsets.only(left: 12),
                    tooltip: tr(
                      context,
                      ru: 'Скопировать трек ${carrier.key}',
                      en: 'Copy track ${carrier.key}',
                      be: 'Скапіраваць трэк ${carrier.key}',
                      zh: '复制 ${carrier.key} 运单号',
                    ),
                    icon: const PostIcon('copy'),
                    onPressed: () => _copy(context, carrier.value),
                  ),
                ],
              ),
            ],
            if (tracks.isNotEmpty) ...[
              const SizedBox(height: 5),
              SelectableText(
                [
                  tr(context, ru: 'Трек до склада', zh: '入库运单'),
                  ...tracks,
                ].join(' · '),
                style: d.text(
                  13,
                  FontWeight.w500,
                  color: d.secondary,
                  height: 15 / 13,
                ),
              ),
            ],
          ],
        ),
      );
    }
    return Container(
      decoration: d.card(color: d.inset, shadow: false),
      padding: EdgeInsets.fromLTRB(13, 12, 11, tracks.isEmpty ? 17 : 23),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final carrier in carriers.entries) ...[
            Text(
              title(carrier.key),
              style: d.text(13, FontWeight.w700, color: d.secondary),
            ),
            Row(
              children: [
                Expanded(
                  child: SelectableText(
                    carrier.value,
                    style: d
                        .text(20, FontWeight.w500, height: 25 / 20)
                        .copyWith(fontFamily: 'IBM Plex Mono'),
                  ),
                ),
                IconButton(
                  padding: const EdgeInsets.only(left: 22),
                  tooltip: tr(
                    context,
                    ru: 'Скопировать трек ${carrier.key}',
                    en: 'Copy track ${carrier.key}',
                    be: 'Скапіраваць трэк ${carrier.key}',
                    zh: '复制 ${carrier.key} 运单号',
                  ),
                  onPressed: () => _copy(context, carrier.value),
                  icon: const PostIcon('copy', size: 20),
                ),
              ],
            ),
          ],
          if (tracks.isNotEmpty) ...[
            Divider(height: 1, color: d.border),
            const SizedBox(height: 14),
            _Pair(
              tr(context, ru: 'Трек до склада', zh: '入库运单'),
              tracks.join('\n'),
            ),
          ],
        ],
      ),
    );
  }
}

class _Pair extends StatelessWidget {
  const _Pair(this.label, this.value);
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: d.text(13, FontWeight.w700, color: d.secondary),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: d.text(13, FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({required this.row, required this.tracks});
  final PostRecord row;
  final List<String> tracks;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final address = [
      row['cityName'],
      if (row['deliveryMode'] == 'pickup')
        tr(context, ru: 'ПВЗ СДЭК', zh: 'СДЭК 自提点'),
      row['officeCode'],
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');
    final dimensions = [row['lengthCm'], row['widthCm'], row['heightCm']];
    final measurements = [
      if (row['weightGrams'] case final num weight)
        '${weight / 1000} ${tr(context, ru: "кг", zh: "千克")}',
      if (dimensions.every((v) => v != null))
        '${dimensions.join(" × ")} ${tr(context, ru: "см", zh: "厘米")}',
    ].join(' · ');
    if (d.wide &&
        row['paid'] == true &&
        (row['etowerTrackingNumber'] != null ||
            row['cdekTrackingNumber'] != null)) {
      return _WideDelivery(
        row: row,
        address: address,
        measurements: measurements,
      );
    }
    return PostCard(
      padding: const EdgeInsets.fromLTRB(13, 6, 13, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostInfoRow(
            icon: 'pin',
            title: tr(context, ru: 'Куда доставим', zh: '配送地址'),
            value: address,
          ),
          if (tracks.isNotEmpty || measurements.isNotEmpty) ...[
            Divider(color: d.border, height: 1),
            if (tracks.isNotEmpty)
              PostInfoRow(
                icon: 'box',
                title: tr(context, ru: 'Состав', zh: '包裹内容'),
                value: tracks.join('\n'),
              ),
            if (measurements.isNotEmpty)
              PostInfoRow(
                icon: 'truck',
                title: tr(context, ru: 'Вес и габариты', zh: '重量和尺寸'),
                value: measurements,
              ),
          ],
        ],
      ),
    );
  }
}

class _History extends StatelessWidget {
  const _History(this.events);
  final List<PostRecord> events;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final zh = isZh(context);
    final format = DateFormat(
      zh ? 'M月d日 HH:mm' : 'd MMM, HH:mm',
      AppCopy.languageOf(context),
    );
    String label(PostRecord event) => [
      if (DateTime.tryParse(event['occurredAt']?.toString() ?? '')
          case final DateTime time)
        format.format(time.toUtc().add(const Duration(hours: 3))),
      switch (event['source']) {
        'etower' => 'eTower',
        'cdek' => 'СДЭК',
        _ => '2A Post',
      },
    ].join(' · ');
    if (d.wide) return _WideTimeline(events: events, label: label);
    return Column(
      children: [
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: Text(
                tr(context, ru: 'История доставки', zh: '物流历史'),
                style: d.text(18, FontWeight.w800),
              ),
            ),
            Text(
              tr(context, ru: 'МСК', zh: '莫斯科时间'),
              style: d.text(12, FontWeight.w700, color: d.secondary),
            ),
          ],
        ),
        for (final (i, event) in events.indexed) ...[
          SizedBox(height: i == 0 ? 15 : 13),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(3, 6, 11, 0),
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: i == 0 ? d.accent : d.border,
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      postState(context, event['code'] as String?),
                      style: d.text(14, FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      label(event),
                      style: d.text(
                        12,
                        FontWeight.w700,
                        color: d.secondary,
                        height: 15 / 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  const _InvoiceCard({
    required this.row,
    required this.paid,
    required this.review,
  });
  final PostRecord row;
  final bool paid;
  final bool review;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final quote = postRecord(row['quote']);
    final cancelled = row['state'] == 'cancelled';
    final label = paid
        ? tr(context, ru: 'Оплачен', zh: '已支付')
        : review
        ? tr(context, ru: 'На проверке', zh: '审核中')
        : cancelled
        ? tr(context, ru: 'Отменён', zh: '已取消')
        : tr(context, ru: 'К оплате', zh: '待支付');
    final expandable = (paid || review || cancelled) && quote.isNotEmpty;
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 3),
              Text(
                tr(
                  context,
                  ru: 'Счёт № ${row["reference"]}',
                  en: 'Invoice № ${row["reference"]}',
                  be: 'Рахунак № ${row["reference"]}',
                  zh: '账单编号 ${row["reference"]}',
                ),
                style: d
                    .text(15, FontWeight.w500, height: 18 / 15)
                    .copyWith(fontFamily: 'IBM Plex Mono'),
              ),
              if (quote['totalRub'] != null) ...[
                const SizedBox(height: 7),
                Text(
                  postRub(context, quote['totalRub']),
                  style: d.text(
                    paid ? 14 : 23,
                    paid ? FontWeight.w700 : FontWeight.w800,
                    color: paid ? d.secondary : d.ink,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PostStateBadge(
                    label,
                    minWidth: 86,
                    warning: !paid,
                    neutral: cancelled,
                  ),
                  if (expandable) ...[
                    const SizedBox(height: 6),
                    RotatedBox(
                      quarterTurns: 1,
                      child: PostIcon('chevron', size: 16, color: d.secondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return PostCard(
      padding: expandable
          ? const EdgeInsets.fromLTRB(13, 3, 13, 18)
          : const EdgeInsets.fromLTRB(13, 10, 13, 15),
      child: expandable
          ? ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.zero,
              minTileHeight: 59,
              showTrailingIcon: false,
              title: Semantics(
                label: tr(context, ru: 'Стоимость отправки', zh: '配送费用'),
                child: header,
              ),
              children: [_QuoteCard(quote: quote)],
            )
          : header,
    );
  }
}

class _QuoteCard extends StatelessWidget {
  const _QuoteCard({required this.quote});
  final PostRecord quote;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 13, 13, 17),
      decoration: d.card(color: d.inset, shadow: false),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final line in postRows(quote['lines'])) ...[
            _Pair(
              _lineLabel(context, line['code'] as String),
              '${line["amountUsd"]} USD',
            ),
            const SizedBox(height: 10),
          ],
          if (quote['daysMax'] != null) ...[
            _Pair(
              'СДЭК',
              '${quote["daysMin"] ?? quote["daysMax"]}–${quote["daysMax"]} ${tr(context, ru: "дн.", zh: "天")}',
            ),
            const SizedBox(height: 10),
          ],
          Divider(height: 1, color: d.border),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text(
                  tr(context, ru: 'Итого', zh: '合计'),
                  style: d.text(15, FontWeight.w700),
                ),
                Text(
                  postRub(context, quote['totalRub']),
                  style: d.text(27, FontWeight.w800),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${quote["totalUsd"]} USD · ${quote["totalCny"]} CNY',
            style: d.text(13, FontWeight.w700, color: d.secondary),
          ),
        ],
      ),
    );
  }
}

String _lineLabel(BuildContext context, String code) => switch (code) {
  'freight' => tr(context, ru: 'Китай — Владивосток', zh: '中国至符拉迪沃斯托克'),
  'clearance' => tr(context, ru: 'Таможенное оформление', zh: '清关'),
  'cdek' => tr(context, ru: 'Доставка СДЭК', zh: 'СДЭК 配送'),
  'packaging' => tr(context, ru: 'Упаковка', zh: '包装'),
  'insurance' => tr(context, ru: 'Страховка', zh: '保险'),
  'photo' => tr(context, ru: 'Фотоотчёт', zh: '照片报告'),
  'duty' => tr(context, ru: 'Пошлина', zh: '关税'),
  _ => tr(context, ru: 'Дополнительная услуга', zh: '附加服务'),
};
