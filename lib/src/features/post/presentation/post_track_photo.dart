part of 'post_tracks.dart';

// A photo report is a shipment option. Opening this page never places an order.
class _TrackPhoto extends StatelessWidget {
  const _TrackPhoto({required this.track, required this.price});
  final PostRecord track;
  final num price;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final items = postRows(track['declaration']);
    final received = track['receivedAt'] != null;
    final ready = received && items.isNotEmpty && track['id'] is int;
    final amount = price.toStringAsFixed(2);
    final cost = Text(
      '\$${const {'zh', 'en'}.contains(AppCopy.languageOf(context)) ? amount : amount.replaceFirst('.', ',')}',
      style: d.text(24, FontWeight.w800),
    );
    final note = Text(
      tr(
        context,
        ru: 'Стоимость фотоотчёта войдёт в счёт за отправку.',
        zh: '照片报告费用将计入包裹账单。',
      ),
      style: d.text(
        14,
        d.wide ? FontWeight.w500 : FontWeight.w700,
        color: d.secondary,
        height: 19 / 14,
      ),
    );
    final details = Text(
      !received
          ? tr(
              context,
              ru: 'Заказать фотоотчёт можно после приёмки товара на склад. Когда трек будет принят, вернитесь в эту карточку.',
              zh: '商品入库后才可订购照片报告。请在入库后返回此页。',
            )
          : !ready
          ? tr(
              context,
              ru: 'Чтобы оформить отправку, сначала заполните данные товара в карточке трека.',
              zh: '请先在运单详情中填写商品资料，再创建包裹。',
            )
          : tr(
              context,
              ru: 'Фотоотчёт добавится к отправке с этим треком. Вы сможете проверить состав и отключить услугу до подтверждения отправки.',
              zh: '照片报告将添加到包含此运单的包裹中。确认提交前可核对商品并取消服务。',
            ),
      style: d.wide
          ? d.text(14, FontWeight.w500, color: d.secondary, height: 19 / 14)
          : d.text(15, FontWeight.w600, height: 1.4),
    );
    void back() => Navigator.pop(context, false);
    void checkout() => Navigator.pop(context, true);
    final action = tr(context, ru: 'Оформить с фотоотчётом', zh: '创建包裹并添加照片报告');
    final cancel = tr(context, ru: 'Вернуться к треку', zh: '返回运单');
    return PostPage(
      tab: PostTab.tracks,
      child: ListView(
        padding: d.wide
            ? EdgeInsets.zero
            : const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          if (d.wide) ...[
            PostWideTitle(
              tr(context, ru: 'Запрос фотоотчёта', zh: '申请照片报告'),
              subtitle: track['trackNumber'] as String?,
              onBack: back,
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: PostCard(
                  padding: const EdgeInsets.fromLTRB(17, 16, 17, 33),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr(context, ru: 'Товар', zh: '商品'),
                        style: d.text(18, FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      PostInfoRow(
                        icon: 'box',
                        title: items.isEmpty
                            ? track['trackNumber'].toString()
                            : items.map((i) => i['name']).join(', '),
                        value: received
                            ? tr(context, ru: 'На складе', zh: '已入库')
                            : tr(context, ru: 'Ожидаем на складе', zh: '待入库'),
                      ),
                      Divider(height: 19, color: d.border),
                      const SizedBox(height: 11),
                      Text(
                        tr(context, ru: 'Как заказать', zh: '如何申请'),
                        style: d.text(12, FontWeight.w700, color: d.secondary),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: d.card(
                          color: d.inset,
                          shadow: false,
                          radius: d.controlRadius,
                        ),
                        constraints: const BoxConstraints(minHeight: 88),
                        padding: const EdgeInsets.all(12),
                        child: details,
                      ),
                      const SizedBox(height: 24),
                      note,
                      const SizedBox(height: 30),
                      Row(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 14),
                              child: cost,
                            ),
                          ),
                          PostWideButton(
                            ready ? action : cancel,
                            onPressed: ready ? checkout : back,
                            width: 212,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ] else ...[
            PostSectionTitle(
              tr(context, ru: 'Платный фотоотчёт', zh: '付费照片报告'),
              subtitle: tr(
                context,
                ru: 'Сотрудник снимет товар после приёмки.',
                zh: '仓库收货后将拍摄商品。',
              ),
              onBack: back,
            ),
            const SizedBox(height: 17),
            _TrackCard(row: track),
            const SizedBox(height: 17),
            Container(
              decoration: d.card(color: d.inset, shadow: false),
              padding: const EdgeInsets.fromLTRB(14, 11, 16, 13),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(context, ru: 'Стоимость', zh: '费用'),
                          style: d.text(15, FontWeight.w700),
                        ),
                      ),
                      cost,
                    ],
                  ),
                  const SizedBox(height: 10),
                  note,
                ],
              ),
            ),
            const SizedBox(height: 23),
            Text(
              tr(context, ru: 'Как заказать', zh: '如何申请'),
              style: d.text(15, FontWeight.w700),
            ),
            const SizedBox(height: 8),
            PostCard(
              padding: const EdgeInsets.all(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 78),
                child: details,
              ),
            ),
            const SizedBox(height: 25),
            if (ready) ...[
              PostFormButton(action, onPressed: checkout),
              const SizedBox(height: 9),
            ],
            PostFormButton(cancel, onPressed: back, outlined: ready),
          ],
        ],
      ),
    );
  }
}
