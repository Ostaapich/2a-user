part of 'tracks_screen.dart';

class _AssemblyMissingProducts extends StatelessWidget {
  const _AssemblyMissingProducts({required this.check, required this.onEdit});

  final AssemblyProductCheck check;
  final ValueChanged<MissingProduct> onEdit;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String issueLabel(ProductInfoCompleteness issue) => switch (issue) {
      ProductInfoCompleteness.missingNameOrQuantity => tr(
        context,
        ru: 'названия или количества',
        zh: '名称和数量',
      ),
      ProductInfoCompleteness.missingPhoto => tr(context, ru: 'фото', zh: '照片'),
      ProductInfoCompleteness.missingPrice => tr(
        context,
        ru: 'цены за штуку',
        zh: '单价',
      ),
      ProductInfoCompleteness.complete => '',
    };

    Widget row(MissingProduct item) {
      final track = item.track;
      final positions = track.allProductInfos;
      final position = positions.length > 1 ? ' · № ${item.index + 1}' : '';
      final name = positions.elementAtOrNull(item.index)?.name?.trim();
      final missing = item.issues
          .map(issueLabel)
          .join(isZh(context) ? '、' : ', ');
      return _CargoModalRow(
        key: ValueKey('assembly-product-${track.id}-${item.index}'),
        title: '${track.code}$position',
        description: [
          if (name != null && name.isNotEmpty) name,
          tr(
            context,
            ru: 'Не хватает $missing',
            en: '$missing missing',
            be: 'Не хапае $missing',
            zh: '缺少：$missing',
          ),
        ].join(' · '),
        trailing: Icon(Icons.edit_outlined, size: 20, color: design.accent),
        onTap: () => onEdit(item),
      );
    }

    return _CargoPanel(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Text(
            check.needsDescription
                ? tr(context, ru: 'Или заполните по товарам', zh: '或逐件填写')
                : tr(
                    context,
                    ru: 'Дополните данные о товарах',
                    zh: '请完善以下商品资料',
                  ),
            style: design.text(
              14,
              FontWeight.w800,
              color: design.statusInk('return_requested'),
            ),
          ),
        ),
        for (final item in check.missing) ...[const _CargoDivider(), row(item)],
      ],
    );
  }
}
