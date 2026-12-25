import 'package:flutter/material.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_search_field.dart';
import '../domain/otcommerce_product.dart';
import 'otcommerce_store_design.dart';

typedef OtcommerceFilterSelection = ({
  double? min,
  double? max,
  OtcommerceMarketplace? provider,
  OtcommerceFacetValue? brand,
  bool tmallOnly,
  Map<String, OtcommerceFacetValue> properties,
});

class OtcommercePriceFilter extends StatefulWidget {
  const OtcommercePriceFilter({
    super.key,
    this.minimum,
    this.markets = OtcommerceMarketplace.values,
    this.maximum,
    this.provider,
    this.facets = const {},
    this.brand,
    this.tmallOnly = false,
    this.allowTmall = true,
    this.properties = const {},
  });
  final List<OtcommerceMarketplace> markets;
  final double? minimum, maximum;
  final OtcommerceMarketplace? provider;
  final Map<OtcommerceMarketplace, OtcommerceFacets> facets;
  final OtcommerceFacetValue? brand;
  final bool tmallOnly, allowTmall;
  final Map<String, OtcommerceFacetValue> properties;
  @override
  State<OtcommercePriceFilter> createState() => _OtcommercePriceFilterState();
}

class _OtcommercePriceFilterState extends State<OtcommercePriceFilter> {
  late OtcommerceMarketplace? _provider = widget.provider;
  late bool _tmallOnly =
      widget.tmallOnly &&
      widget.allowTmall &&
      widget.provider == OtcommerceMarketplace.taobao;
  late OtcommerceFacetValue? _brand = widget.brand;
  late final _properties = {...widget.properties};
  // Null shows the main form. An empty key opens the brand selector.
  String? _picker;

  void _switchProvider(OtcommerceMarketplace? provider) {
    if (_provider == provider) return;
    _provider = provider;
    _tmallOnly = false;
    _brand = null;
    _properties.clear();
  }

  void _choose(String key, OtcommerceFacetValue? option) {
    setState(() {
      if (key.isEmpty) {
        _brand = option;
      } else if (option == null) {
        _properties.remove(key);
      } else {
        _properties[key] = option;
      }
      _picker = null;
    });
  }

  Widget _optionRow(String key, String label, OtcommerceFacetValue? value) {
    final d = CargoDesign(context);
    final enabled =
        key.isEmpty ||
        value != null ||
        _properties.length < OtcommerceFacets.maxSelections;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: ValueKey('filter-group-$key'),
              style: d.outline(),
              onPressed: !enabled
                  ? null
                  : () {
                      FocusScope.of(context).unfocus();
                      setState(() => _picker = key);
                    },
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                          style: value == null
                              ? null
                              : d.text(12, FontWeight.w600, color: d.secondary),
                        ),
                        if (value != null)
                          Text(
                            value.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 19),
                ],
              ),
            ),
          ),
          if (value != null)
            IconButton(
              tooltip: tr(
                context,
                ru: 'Убрать $label',
                en: 'Remove $label',
                be: 'Прыбраць $label',
                zh: '清除$label',
              ),
              onPressed: () => _choose(key, null),
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
        ],
      ),
    );
  }

  late final TextEditingController _min = TextEditingController(
    text: widget.minimum?.toStringAsFixed(2) ?? '',
  );
  late final TextEditingController _max = TextEditingController(
    text: widget.maximum?.toStringAsFixed(2) ?? '',
  );
  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  double? _number(TextEditingController c) =>
      double.tryParse(c.text.replaceAll(',', '.'));
  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final available = widget.facets[_provider];
    final platforms = widget.facets.keys.map((p) => p.label).join(', ');
    final brand = tr(context, ru: 'Бренд', zh: '品牌');
    final picker = _picker;
    if (picker != null && available != null) {
      final group = available.properties
          .where((p) => p.id == picker)
          .firstOrNull;
      return _FacetPicker(
        title: group?.name ?? brand,
        values: group?.values ?? available.brands,
        selected: picker.isEmpty ? _brand : _properties[picker],
        onBack: () => setState(() => _picker = null),
        onChoose: (option) => _choose(picker, option),
      );
    }
    final low = _number(_min), high = _number(_max);
    String? invalid(TextEditingController field, double? value) =>
        field.text.isEmpty ||
            value != null &&
                value.isFinite &&
                value >= 0 &&
                RegExp(r'^\d+(?:[.,]\d{1,2})?$').hasMatch(field.text)
        ? null
        : tr(
            context,
            ru: 'Сумма от 0, до 2 знаков после запятой',
            zh: '请输入非负金额，最多两位小数',
          );
    final minError = invalid(_min, low);
    final maxError =
        invalid(_max, high) ??
        (low != null && high != null && low > high
            ? tr(context, ru: 'Не меньше цены «От»', zh: '不能低于最低价')
            : null);
    final valid = minError == null && maxError == null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            key: const PageStorageKey('store-price-filters'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CargoSheetHandle(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        tr(context, ru: 'Фильтры', zh: '筛选'),
                        style: design.text(24, FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  tr(context, ru: 'Площадки', zh: '平台'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                StoreMarketplaceSelector(
                  selected: _provider,
                  onSelect: (provider) =>
                      setState(() => _switchProvider(provider)),
                  keyPrefix: 'filter-provider',
                  markets: widget.markets,
                ),
                if (widget.allowTmall &&
                    _provider == OtcommerceMarketplace.taobao)
                  CheckboxListTile(
                    key: const ValueKey('filter-tmall'),
                    contentPadding: EdgeInsets.zero,
                    activeColor: design.ink,
                    title: Text(
                      tr(context, ru: 'Только Tmall', zh: '仅天猫'),
                      style: design.text(15, FontWeight.w700),
                    ),
                    value: _tmallOnly,
                    onChanged: (value) =>
                        setState(() => _tmallOnly = value == true),
                  ),
                const SizedBox(height: 20),
                Text(
                  tr(context, ru: 'Цена товара, ₽', zh: '商品价格 · ₽'),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _min,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: appInputDecoration(
                          context,
                          labelText: tr(context, ru: 'От', zh: '最低'),
                          suffixText: '₽',
                          fillColor: design.surface,
                          borderColor: design.border,
                          radius: 12,
                        ).copyWith(errorText: minError, errorMaxLines: 3),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _max,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: appInputDecoration(
                          context,
                          labelText: tr(context, ru: 'До', zh: '最高'),
                          suffixText: '₽',
                          fillColor: design.surface,
                          borderColor: design.border,
                          radius: 12,
                        ).copyWith(errorText: maxError, errorMaxLines: 3),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  tr(context, ru: 'Без комиссии и доставки', zh: '不含服务费和运费'),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.appSecondaryInk,
                  ),
                ),
                if (_provider == null && widget.facets.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    tr(
                      context,
                      ru: 'Дополнительные фильтры доступны на $platforms.',
                      en: 'Additional filters are available on $platforms.',
                      be: 'Дадатковыя фільтры даступныя на $platforms.',
                      zh: '$platforms 提供更多筛选条件。',
                    ),
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: design.secondary,
                    ),
                  ),
                ],
                if (available != null) ...[
                  const SizedBox(height: 8),
                  if (available.brands.isNotEmpty)
                    _optionRow('', brand, _brand),
                  if (available.properties.length >
                      OtcommerceFacets.maxSelections) ...[
                    const SizedBox(height: 12),
                    Text(
                      tr(context, ru: 'До 6 характеристик', zh: '最多选择 6 项属性'),
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                      ),
                    ),
                  ],
                  for (final group in available.properties)
                    _optionRow(group.id, group.name, _properties[group.id]),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: OutlinedButton(
                  style: design.outline(height: 48),
                  onPressed: () => setState(() {
                    _min.clear();
                    _max.clear();
                    _switchProvider(null);
                  }),
                  child: Text(tr(context, ru: 'Сбросить', zh: '重置')),
                ),
              ),
              Expanded(
                child: FilledButton(
                  style: design.filled(),
                  onPressed: valid
                      ? () =>
                            Navigator.pop<OtcommerceFilterSelection>(context, (
                              min: low,
                              max: high,
                              provider: _provider,
                              brand: _brand,
                              tmallOnly: _tmallOnly,
                              properties: Map.unmodifiable(_properties),
                            ))
                      : null,
                  child: Text(tr(context, ru: 'Показать', zh: '查看商品')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _FacetPicker extends StatefulWidget {
  const _FacetPicker({
    required this.title,
    required this.selected,
    required this.values,
    required this.onChoose,
    required this.onBack,
  });
  final String title;
  final OtcommerceFacetValue? selected;
  final List<OtcommerceFacetValue> values;
  final ValueChanged<OtcommerceFacetValue?> onChoose;
  final VoidCallback onBack;

  @override
  State<_FacetPicker> createState() => _FacetPickerState();
}

class _FacetPickerState extends State<_FacetPicker> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final term = _search.text.trim().toLowerCase();
    final options = widget.values
        .where((item) => item.name.toLowerCase().contains(term))
        .toList(growable: false);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onBack();
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CargoSheetHandle(),
            Row(
              children: [
                BackButton(onPressed: widget.onBack),
                Expanded(
                  child: Text(
                    widget.title,
                    style: design.text(20, FontWeight.w800),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            if (widget.values.length > 8)
              AppSearchField(
                controller: _search,
                cargo: true,
                hintText: tr(context, ru: 'Поиск по списку', zh: '搜索选项'),
                onChanged: (_) => setState(() {}),
              ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: options.isEmpty ? 1 : options.length,
                itemBuilder: (context, index) {
                  if (options.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      child: Text(
                        tr(context, ru: 'Измените запрос', zh: '请修改关键词'),
                      ),
                    );
                  }
                  final option = options[index];
                  final selected = option.id == widget.selected?.id;
                  return ListTile(
                    key: ValueKey('filter-option-${option.id}'),
                    title: Text(
                      option.name,
                      style: design.text(15, FontWeight.w700),
                    ),
                    selected: selected,
                    trailing: selected
                        ? Icon(Icons.check_rounded, color: design.accentInk)
                        : null,
                    onTap: () => widget.onChoose(selected ? null : option),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
