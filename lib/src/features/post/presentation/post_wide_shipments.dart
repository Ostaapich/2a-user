part of 'post_shipments.dart';

class _WideShipmentCard extends StatelessWidget {
  const _WideShipmentCard({
    required this.row,
    required this.details,
    required this.selected,
    required this.open,
    required this.pay,
  });
  final PostRecord row;
  final String details;
  final bool selected;
  final VoidCallback open;
  final VoidCallback? pay;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final due = _due(row);
    final total = postRecord(row['quote'])['totalRub'];
    final decoration = selected
        ? d
              .card(color: d.inset, shadow: false)
              .copyWith(border: Border.all(color: d.accent))
        : d.card(shadow: false);
    return Semantics(
      selected: d.desktop ? selected : null,
      button: true,
      child: DecoratedBox(
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: decoration.borderRadius,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: open,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 112),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 18, 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const PostIcon('box', size: 23),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row['reference']?.toString() ?? '',
                            style: d
                                .text(17, FontWeight.w500, height: 20 / 17)
                                .copyWith(fontFamily: 'IBM Plex Mono'),
                          ),
                          const SizedBox(height: 13),
                          Text(
                            details,
                            style: d.text(
                              14,
                              FontWeight.w500,
                              color: d.secondary,
                              height: 17 / 14,
                            ),
                          ),
                          if (due && total != null) ...[
                            const SizedBox(height: 10),
                            Text(
                              postRub(context, total),
                              style: d.text(
                                16,
                                FontWeight.w800,
                                height: 19 / 16,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: IntrinsicWidth(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              IntrinsicWidth(
                                child: PostStateBadge(
                                  _status(context, row),
                                  minWidth: 83,
                                  warning: due,
                                  neutral: row['state'] == 'cancelled',
                                ),
                              ),
                              if (!d.desktop && pay != null) ...[
                                const SizedBox(height: 18),
                                PostWideButton(
                                  tr(context, ru: 'Оплатить', zh: '付款'),
                                  onPressed: pay,
                                  width: 108,
                                ),
                              ] else if (!selected) ...[
                                const SizedBox(height: 24),
                                PostIcon(
                                  'chevron',
                                  size: 17,
                                  color: d.secondary,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShipmentPreview extends StatelessWidget {
  const _ShipmentPreview({
    required this.row,
    required this.onOpen,
    required this.onPay,
  });
  final PostRecord row;
  final VoidCallback onOpen;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final heading = d.text(18, FontWeight.w800, height: 21 / 18);
    final reference = row['reference']?.toString() ?? '';
    final total = postRecord(row['quote'])['totalRub'];
    final pickup = row['deliveryMode'] == 'pickup';
    final destination = [
      row['cityName'],
      if (pickup) row['officeCode'],
    ].whereType<String>().join(' · ');
    final mode = pickup
        ? tr(context, ru: 'ПВЗ СДЭК', zh: 'СДЭК 自提点')
        : tr(context, ru: 'доставка до адреса', zh: '送货上门');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        PostCard(
          padding: EdgeInsets.zero,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(17, 16, 17, 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(reference, style: heading)),
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: IntrinsicWidth(
                            child: PostStateBadge(
                              _status(context, row),
                              minWidth: 90,
                              warning: _due(row),
                              neutral: row['state'] == 'cancelled',
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 11),
                  Text(
                    [if (destination.isNotEmpty) destination, mode].join(' · '),
                    style: d.text(
                      14,
                      FontWeight.w500,
                      color: d.secondary,
                      height: 17 / 14,
                    ),
                  ),
                  const SizedBox(height: 13),
                  Divider(height: 1, thickness: 1, color: d.border),
                  const SizedBox(height: 16),
                  if (row['invoiceId'] != null) ...[
                    Text(
                      tr(
                        context,
                        ru: 'Счёт № $reference',
                        en: 'Invoice № $reference',
                        be: 'Рахунак № $reference',
                        zh: '账单编号 $reference',
                      ),
                      style: d.text(
                        13,
                        FontWeight.w700,
                        color: d.secondary,
                        height: 15 / 13,
                      ),
                    ),
                    const SizedBox(height: 11),
                  ],
                  if (total != null) ...[
                    Text(
                      postRub(context, total),
                      style: d.text(32, FontWeight.w800, height: 38 / 32),
                    ),
                    const SizedBox(height: 1),
                  ],
                  if (onPay != null)
                    PostWideButton(
                      tr(context, ru: 'Оплатить', zh: '付款'),
                      onPressed: onPay,
                      width: 147,
                    )
                  else
                    PostWideButton(
                      tr(context, ru: 'Открыть отправку', zh: '查看包裹'),
                      outlined: true,
                      onPressed: onOpen,
                    ),
                ],
              ),
            ),
          ),
        ),
        PostCard(
          padding: const EdgeInsets.fromLTRB(17, 16, 17, 7),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(context, ru: 'Доставка', zh: '配送'),
                style: heading,
              ),
              const SizedBox(height: 2),
              PostInfoRow(
                icon: 'pin',
                title: pickup
                    ? mode
                    : tr(context, ru: 'До адреса получателя', zh: '送至收件人地址'),
                value: destination,
                onTap: onOpen,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
