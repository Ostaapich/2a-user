import 'package:flutter/material.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../domain/otcommerce_product.dart';

class OtcommercePriceFilter extends StatefulWidget {
  const OtcommercePriceFilter({
    super.key,
    this.minimum,
    this.maximum,
    this.provider,
  });
  final double? minimum, maximum;
  final OtcommerceMarketplace? provider;
  @override
  State<OtcommercePriceFilter> createState() => _OtcommercePriceFilterState();
}

class _OtcommercePriceFilterState extends State<OtcommercePriceFilter> {
  late OtcommerceMarketplace? _provider = widget.provider;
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
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'Фильтры', zh: '筛选'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            tr(context, ru: 'Площадки', zh: '平台'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final provider in <OtcommerceMarketplace?>[
                null,
                ...OtcommerceMarketplace.values,
              ])
                ChoiceChip(
                  key: ValueKey('filter-provider-${provider?.name ?? 'all'}'),
                  label: Text(
                    provider?.label ??
                        tr(context, ru: 'Все площадки', zh: '全部平台'),
                  ),
                  selected: _provider == provider,
                  selectedColor: context.brandPrimary.withValues(alpha: .10),
                  backgroundColor: context.appInset(const Color(0xFFF0F0F3)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  side: BorderSide(
                    color: _provider == provider
                        ? context.brandPrimary
                        : context.appBorder(const Color(0xFFE7E7EC)),
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 10,
                  ),
                  onSelected: (_) => setState(() => _provider = provider),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            tr(context, ru: 'Цена товара · ₽', zh: '商品价格 · ₽'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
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
                    fillColor: context.appBackground(const Color(0xFFF5F5F7)),
                    borderColor: context.appBorder(const Color(0xFFE7E7EC)),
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
                    fillColor: context.appBackground(const Color(0xFFF5F5F7)),
                    borderColor: context.appBorder(const Color(0xFFE7E7EC)),
                    radius: 12,
                  ).copyWith(errorText: maxError, errorMaxLines: 3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            tr(context, ru: 'Без комиссии и доставки', zh: '不含服务费和运费'),
            style: TextStyle(fontSize: 12, color: context.appSecondaryInk),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: valid
                ? () => Navigator.pop(context, (
                    min: low,
                    max: high,
                    provider: _provider,
                  ))
                : null,
            child: Text(tr(context, ru: 'Показать товары', zh: '查看商品')),
          ),
          TextButton(
            onPressed: () => setState(() {
              _min.clear();
              _max.clear();
              _provider = null;
            }),
            child: Text(tr(context, ru: 'Сбросить', zh: '重置')),
          ),
        ],
      ),
    );
  }
}
