part of 'post_shipment.dart';

class _WideTransit extends StatelessWidget {
  const _WideTransit({
    required this.tracking,
    required this.delivery,
    required this.actions,
  });
  final List<Widget> tracking;
  final List<Widget> delivery;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) {
    if (!PostDesign(context).desktop) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...tracking,
          const SizedBox(height: 16),
          ...delivery,
          ...actions,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 20,
      children: [
        Expanded(
          flex: 738,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [...tracking, ...actions],
          ),
        ),
        Expanded(
          flex: 398,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: delivery,
          ),
        ),
      ],
    );
  }
}

class _WideDelivery extends StatelessWidget {
  const _WideDelivery({
    required this.row,
    required this.address,
    required this.measurements,
  });
  final PostRecord row;
  final String address;
  final String measurements;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final quote = postRecord(row['quote']);
    return PostCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, ru: 'Доставка и оплата', zh: '配送与付款'),
            style: d.text(18, FontWeight.w800, height: 21 / 18),
          ),
          const SizedBox(height: 9),
          PostInfoRow(
            icon: 'pin',
            title: address,
            value: row['deliveryMode'] == 'pickup'
                ? tr(
                    context,
                    ru: 'Доставка в пункт выдачи СДЭК',
                    zh: '配送至 СДЭК 自提点',
                  )
                : tr(
                    context,
                    ru: 'Доставка до адреса получателя',
                    zh: '送至收件人地址',
                  ),
          ),
          if (row['invoiceId'] != null) ...[
            Divider(height: 15, color: d.border, thickness: 1),
            PostInfoRow(
              icon: 'card',
              title: tr(
                context,
                ru: 'Счёт № ${row["reference"]}',
                en: 'Invoice № ${row["reference"]}',
                be: 'Рахунак № ${row["reference"]}',
                zh: '账单编号 ${row["reference"]}',
              ),
              value: [
                tr(context, ru: 'Оплачено', zh: '已付款'),
                if (quote['totalRub'] != null)
                  postRub(context, quote['totalRub']),
              ].join(' · '),
            ),
            if (quote.isNotEmpty)
              ExpansionTile(
                title: Text(
                  tr(context, ru: 'Стоимость отправки', zh: '配送费用'),
                  style: d.text(14, FontWeight.w700),
                ),
                tilePadding: EdgeInsets.zero,
                children: [_QuoteCard(quote: quote)],
              ),
          ],
          if (measurements.isNotEmpty)
            PostInfoRow(
              icon: 'box',
              title: tr(context, ru: 'Вес и габариты', zh: '重量和尺寸'),
              value: measurements,
            ),
        ],
      ),
    );
  }
}

class _WideTimeline extends StatelessWidget {
  const _WideTimeline({required this.events, required this.label});
  final List<PostRecord> events;
  final String Function(PostRecord) label;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return PostCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'История доставки', zh: '物流历史'),
                  style: d.text(18, FontWeight.w800, height: 21 / 18),
                ),
              ),
              Text(
                tr(context, ru: 'МСК', zh: '莫斯科时间'),
                style: d.text(12, FontWeight.w700, color: d.secondary),
              ),
            ],
          ),
          const SizedBox(height: 25),
          for (final (i, event) in events.indexed)
            Stack(
              children: [
                Positioned(
                  left: 7,
                  width: 1,
                  top: i == 0 ? 3 : 0,
                  bottom: i == events.length - 1 ? null : 0,
                  height: i == events.length - 1 ? 25 : null,
                  child: ColoredBox(color: d.border),
                ),
                Positioned(
                  left: 2,
                  top: 5,
                  child: Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i == 0 ? d.accent : d.inset,
                      border: Border.all(color: d.border),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 25, bottom: 21),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 7,
                    children: [
                      Text(
                        postState(context, event['code'] as String?),
                        style: d.text(15, FontWeight.w800, height: 18 / 15),
                      ),
                      Text(
                        label(event),
                        style: d.text(
                          13,
                          FontWeight.w500,
                          color: d.secondary,
                          height: 15 / 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
