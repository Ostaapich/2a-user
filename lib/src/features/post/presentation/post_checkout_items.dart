part of 'post_forms.dart';

String _yuan(BuildContext context, num amount) {
  final price = amount.toStringAsFixed(2);
  return '¥${const {'zh', 'en'}.contains(AppCopy.languageOf(context)) ? price : price.replaceFirst('.', ',')}';
}

(int, num) _itemTotals(List<PostRecord> items) {
  if (items.any(
    (item) => item['quantity'] is! int || item['unitValueCny'] is! num,
  )) {
    return (0, 0);
  }
  final quantity = items.fold<int>(
    0,
    (n, item) => n + (item['quantity'] as int),
  );
  final total = items.fold<num>(
    0,
    (n, item) => n + (item['quantity'] as int) * (item['unitValueCny'] as num),
  );
  return (quantity, total);
}

class _SelectedTrackCard extends StatelessWidget {
  const _SelectedTrackCard(this.row, {this.selected, this.onTap});
  final PostRecord row;
  final bool? selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final items = postRows(row['declaration']);
    final (quantity, total) = _itemTotals(items);
    return Semantics(
      checked: selected,
      child: PostCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 13, 11, 15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: d.card(
                    radius: d.controlRadius,
                    color: d.inset,
                    shadow: false,
                  ),
                  alignment: Alignment.center,
                  child: PostIcon('box', color: d.secondary, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 2),
                      Text(
                        items.map((e) => e['name']).join(', '),
                        style: d.text(16, FontWeight.w700, height: 19 / 16),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        row['trackNumber'] as String,
                        style: d
                            .text(12, FontWeight.w500, color: d.secondary)
                            .copyWith(fontFamily: 'IBM Plex Mono'),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '$quantity ${tr(context, ru: 'шт.', zh: '件')}  /  ${_yuan(context, total)}',
                        style: d.text(14, FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                if (selected == true)
                  PostIcon('check', size: 19, color: d.accent)
                else if (selected == false)
                  Icon(
                    Icons.check_box_outline_blank,
                    size: 19,
                    color: d.secondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeclarationDetails extends StatelessWidget {
  const _DeclarationDetails(this.track, this.onEdit);
  final PostRecord track;
  final VoidCallback onEdit;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    if (!_validDeclaration(track)) {
      return PostCard(
        child: Column(
          children: [
            Text(
              tr(
                context,
                ru: 'В треке ${track['trackNumber']} есть ошибки в декларации. Проверьте название, страну, цену, количество и ссылку.',
                en: 'There are errors in the declaration in track ${track['trackNumber']}. Check name, country, price, number and link.',
                be: 'У трэку ${track['trackNumber']} ёсць памылкі ў дэкларацыі. Праверце назву, краіну, цану, колькасць і спасылку.',
                zh: '运单 ${track['trackNumber']} 的申报信息有误，请检查品名、原产国、单价、数量和链接。',
              ),
            ),
            TextButton(
              onPressed: onEdit,
              child: Text(
                tr(context, ru: 'Исправить декларацию', zh: '修改申报信息'),
              ),
            ),
          ],
        ),
      );
    }
    final weight = track['weightGrams'] as num?;
    final kg = weight == null ? null : (weight / 1000).toString();
    Widget field(String title, String value, {bool native = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: d.text(
            12,
            FontWeight.w700,
            height: 14 / 12,
            color: d.secondary,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          constraints: const BoxConstraints(minHeight: 44),
          decoration: d.card(
            radius: d.bubble ? 18 : 8,
            color: d.bubble ? d.inset : d.surface,
            shadow: false,
          ),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.all(10),
          child: Text(
            value.isEmpty ? '—' : value,
            style: d.text(
              14.5,
              native ? FontWeight.w400 : FontWeight.w700,
              height: 17 / 14.5,
            ),
          ),
        ),
        const SizedBox(height: 7),
      ],
    );
    Widget metric(String label, String value, {bool total = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: d.text(
            total ? 13 : 12,
            FontWeight.w700,
            color: d.secondary,
            height: total ? 15 / 13 : 14 / 12,
          ),
        ),
        SizedBox(height: total ? 5 : 9),
        Text(
          value,
          style: d.text(
            total ? 18 : 17,
            FontWeight.w800,
            height: total ? 21 / 18 : 20 / 17,
          ),
        ),
      ],
    );
    Widget price(int quantity, num unit) => PostCard(
      padding: const EdgeInsets.fromLTRB(13, 11, 13, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 60),
                  child: metric(
                    tr(context, ru: 'Кол-во', zh: '数量'),
                    '$quantity ${tr(context, ru: 'шт.', zh: '件')}',
                  ),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                flex: 2,
                child: metric(
                  tr(context, ru: 'Цена за единицу', zh: '单价'),
                  _yuan(context, unit),
                ),
              ),
            ],
          ),
          Divider(height: 28, color: d.border),
          metric(
            tr(context, ru: 'Объявленная стоимость', zh: '申报价值'),
            _yuan(context, quantity * unit),
            total: true,
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in postRows(track['declaration'])) ...[
          field(
            tr(context, ru: 'Название товара по-русски', zh: '俄文商品名称'),
            item['name'] as String,
          ),
          field(
            tr(context, ru: 'Название на китайском', zh: '中文商品名称'),
            item['nativeName'] as String? ?? '',
            native: true,
          ),
          field(
            tr(context, ru: 'Страна производства', zh: '原产国'),
            item['originCountry'].toString().toUpperCase(),
          ),
          if ((item['productUrl'] as String? ?? '').trim().isEmpty)
            Text(
              tr(
                context,
                ru: 'Ссылка не указана. По возможности добавьте её для таможенной проверки.',
                zh: '未填写商品链接。建议补充链接以便海关核查。',
              ),
              style: d.text(13, FontWeight.w600, color: d.warning),
            )
          else
            field(
              tr(context, ru: 'Ссылка на товар', zh: '商品链接'),
              (item['productUrl'] as String? ?? '').replaceFirst(
                RegExp('^https?://'),
                '',
              ),
            ),
          const SizedBox(height: 4),
          price(item['quantity'] as int, item['unitValueCny'] as num),
          const SizedBox(height: 13),
        ],
        if (kg != null)
          DecoratedBox(
            decoration: d.card(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: PostInfoRow(
                icon: 'box',
                title: tr(context, ru: 'Вес по данным склада', zh: '仓库称重'),
                value:
                    '${const {'zh', 'en'}.contains(AppCopy.languageOf(context)) ? kg : kg.replaceFirst('.', ',')} ${tr(context, ru: 'кг', zh: '公斤')}',
              ),
            ),
          ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: onEdit,
            child: Text(tr(context, ru: 'Изменить', zh: '编辑')),
          ),
        ),
      ],
    );
  }
}

class _WideCheckout extends StatelessWidget {
  const _WideCheckout({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.selected,
    required this.config,
    required this.onBack,
    required this.action,
    required this.onNext,
    required this.status,
  });
  final int step;
  final String title, action;
  final String? subtitle;
  final List<Widget> fields;
  final Iterable<PostRecord> selected;
  final PostRecord config;
  final VoidCallback onBack;
  final VoidCallback? onNext;
  final Widget? status;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final passport = postRecord(config['passport']);
    Widget contents(PostRecord track) {
      final items = postRows(track['declaration']);
      final (quantity, total) = _itemTotals(items);
      return PostInfoRow(
        icon: 'box',
        title: items.map((item) => item['name']).join(', '),
        value: step == 1
            ? '$quantity ${tr(context, ru: 'шт.', zh: '件')} · ${_yuan(context, total)}'
            : track['trackNumber'].toString(),
      );
    }

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: fields,
    );
    final body = step == 1
        ? PostCard(
            padding: const EdgeInsets.fromLTRB(17, 5, 17, 33),
            child: form,
          )
        : form;
    final details = PostCard(
      padding: const EdgeInsets.fromLTRB(17, 16, 17, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(context, ru: 'Данные отправки', zh: '包裹信息'),
            style: d.text(18, FontWeight.w800, height: 21 / 18),
          ),
          const SizedBox(height: 12),
          if (selected.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                tr(
                  context,
                  ru: 'Выберите треки для отправки.',
                  zh: '请选择要寄出的运单。',
                ),
                style: d.text(14, FontWeight.w500, color: d.secondary),
              ),
            )
          else
            for (final track in selected) contents(track),
          Divider(height: 15, color: d.border),
          PostInfoRow(
            icon: passport['status'] == 'approved' ? 'check' : 'passport',
            title: tr(context, ru: 'Таможенные данные', zh: '报关信息'),
            value: passport.isEmpty
                ? tr(
                    context,
                    ru: 'Потребуется паспорт получателя',
                    zh: '请填写收件人护照信息',
                  )
                : postState(context, passport['status'] as String?),
          ),
          const SizedBox(height: 14),
          if (status != null)
            Padding(padding: const EdgeInsets.only(bottom: 10), child: status!),
          PostWideButton(
            action,
            key: const ValueKey('post.checkout.next'),
            onPressed: onNext,
          ),
        ],
      ),
    );
    return ListView(
      key: ValueKey(step),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.zero,
      children: [
        PostWideTitle(
          step == 1
              ? tr(context, ru: 'Оформление отправки', zh: '创建包裹')
              : title,
          subtitle: step == 1
              ? tr(
                  context,
                  ru: 'Посылка со склада 2A Post',
                  zh: '从 2A Post 仓库寄出',
                )
              : subtitle,
          onBack: onBack,
        ),
        const SizedBox(height: 14),
        if (d.desktop)
          Row(
            spacing: 20,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 727, child: body),
              Expanded(flex: 409, child: details),
            ],
          )
        else ...[
          body,
          const SizedBox(height: 16),
          details,
        ],
      ],
    );
  }
}

Widget _deliverySummary(
  PostDesign d,
  String label,
  String value, {
  VoidCallback? onTap,
}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    Text(
      label,
      style: d.text(12, FontWeight.w700, height: 14 / 12, color: d.secondary),
    ),
    const SizedBox(height: 5),
    Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(d.controlRadius),
        child: InputDecorator(
          decoration: _fieldDecoration(d.context),
          child: Text(
            value,
            style: d.text(14.5, FontWeight.w700, height: 17 / 14.5),
          ),
        ),
      ),
    ),
    const SizedBox(height: 5),
  ],
);

Widget _trackOptions(
  BuildContext context,
  List<PostRecord> rows, {
  required bool hasMore,
  required int page,
  required Map<int, PostRecord> selected,
  required ValueChanged<int> onPage,
  required ValueChanged<PostRecord> onToggle,
}) {
  return Column(
    children: [
      if (rows.isEmpty)
        Text(
          tr(
            context,
            ru: 'Треки появятся после приёмки и заполнения состава.',
            zh: '货物入库并填写商品信息后可选。',
          ),
        ),
      for (final row in rows) ...[
        _SelectedTrackCard(
          row,
          selected: selected.containsKey(row['id']),
          onTap: () => onToggle(row),
        ),
        const SizedBox(height: 10),
      ],
      if (selected.length == 30)
        Text(
          tr(
            context,
            ru: 'В отправке может быть до 30 треков.',
            zh: '每个包裹最多可选30个运单。',
          ),
        ),
      Row(
        children: [
          if (page > 1)
            IconButton(
              onPressed: () => onPage(page - 1),
              icon: const Icon(Icons.chevron_left),
              tooltip: tr(context, ru: 'Назад', zh: '上一页'),
            ),
          const Spacer(),
          if (hasMore)
            IconButton(
              onPressed: () => onPage(page + 1),
              icon: const Icon(Icons.chevron_right),
              tooltip: tr(context, ru: 'Дальше', zh: '下一页'),
            ),
        ],
      ),
    ],
  );
}
