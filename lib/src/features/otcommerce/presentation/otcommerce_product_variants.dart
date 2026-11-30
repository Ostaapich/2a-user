import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_quantity_editor.dart';
import 'otcommerce_product_gallery.dart';

class OtcommerceVariantSelection {
  const OtcommerceVariantSelection({
    required this.options,
    required this.quantity,
    this.imageUrl,
  });
  final Map<String, String> options;
  final int quantity;
  final String? imageUrl;
}

Map<String, Map<String, OtcommerceOption>> _groups(OtcommerceProduct product) {
  final result = <String, Map<String, OtcommerceOption>>{};
  for (final sku in product.configuredItems) {
    for (final option in sku.options) {
      result.putIfAbsent(option.propertyId, () => {})[option.valueId] = option;
    }
  }
  return result;
}

String? _optionImage(OtcommerceProduct product, OtcommerceOption option) =>
    option.imageUrl ??
    product.attributes
        .where(
          (value) =>
              value.propertyId == option.propertyId &&
              value.valueId == option.valueId,
        )
        .firstOrNull
        ?.imageUrl;

double? _optionPrice(OtcommerceProduct product, OtcommerceOption option) {
  final prices =
      product.configuredItems
          .where(
            (sku) => sku.options.any(
              (value) =>
                  value.propertyId == option.propertyId &&
                  value.valueId == option.valueId,
            ),
          )
          .map((sku) => sku.priceCny)
          .whereType<double>()
          .toList()
        ..sort();
  return prices.firstOrNull;
}

class OtcommerceProductModels extends StatelessWidget {
  const OtcommerceProductModels({
    super.key,
    required this.product,
    required this.selection,
    required this.onOpen,
  });
  final OtcommerceProduct product;
  final Map<String, String> selection;
  final ValueChanged<OtcommerceOption?> onOpen;

  @override
  Widget build(BuildContext context) {
    final groups = _groups(product);
    if (groups.isEmpty) return const SizedBox.shrink();
    final model =
        groups.entries
            .where(
              (entry) => entry.value.values.any(
                (option) => _optionImage(product, option) != null,
              ),
            )
            .firstOrNull ??
        groups.entries.first;
    final values = model.value.values.toList(growable: false);
    final labels = groups.values
        .expand(
          (group) => group.values.where(
            (option) => selection[option.propertyId] == option.valueId,
          ),
        )
        .map((option) => option.value)
        .where((value) => value.isNotEmpty)
        .toList();
    final hasImages = values.any(
      (option) => _optionImage(product, option) != null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          model.value.values.first.name.isEmpty
              ? tr(context, ru: 'Модель', zh: '款式')
              : model.value.values.first.name,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: hasImages ? 166 : 94,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final option = values[index],
                  image = _optionImage(product, values[index]);
              final selected = selection[option.propertyId] == option.valueId;
              return SizedBox(
                width: hasImages ? 112 : 120,
                child: Material(
                  color: selected
                      ? context.brandPrimary.withValues(alpha: .07)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: ValueKey(
                      'product-model-${option.propertyId}-${option.valueId}',
                    ),
                    onTap: () => onOpen(option),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? context.brandPrimary
                              : context.appBorder(const Color(0xFFE3E7EE)),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (hasImages)
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: OtcommerceProductImage(
                                  url: image,
                                  cacheWidth: 320,
                                ),
                              ),
                            ),
                          const SizedBox(height: 6),
                          Text(
                            option.value.isEmpty
                                ? tr(
                                    context,
                                    ru: 'Вариант ${index + 1}',
                                    zh: '款式 ${index + 1}',
                                  )
                                : option.value,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            otcommercePrice(
                              context,
                              _optionPrice(product, option),
                            ),
                            maxLines: 1,
                            style: TextStyle(
                              color: context.brandInk,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        InkWell(
          key: const ValueKey('product-select-variant'),
          onTap: () => onOpen(null),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    labels.isEmpty
                        ? tr(context, ru: 'Выбрать характеристики', zh: '选择规格')
                        : labels.join(' · '),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const Icon(Icons.chevron_right_rounded),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class OtcommerceVariantPicker extends StatefulWidget {
  const OtcommerceVariantPicker({
    super.key,
    required this.product,
    required this.initialSelection,
    required this.initialQuantity,
    this.imageBuilder,
    this.purchaseIntent = false,
  });
  final OtcommerceProduct product;
  final Map<String, String> initialSelection;
  final int initialQuantity;
  final bool purchaseIntent;
  final Widget Function(BuildContext, String?)? imageBuilder;
  @override
  State<OtcommerceVariantPicker> createState() => _VariantPickerState();
}

class _VariantPickerState extends State<OtcommerceVariantPicker> {
  late final _selection = Map<String, String>.from(widget.initialSelection);
  late int _quantity = widget.initialQuantity;
  bool _changedCombination = false;
  @override
  void initState() {
    super.initState();
    if (_selection.isEmpty && widget.product.configuredItems.length == 1) {
      for (final option in widget.product.configuredItems.single.options) {
        _selection[option.propertyId] = option.valueId;
      }
    }
  }

  void _choose(OtcommerceOption option) {
    setState(() {
      if (_selection[option.propertyId] == option.valueId) {
        _selection.remove(option.propertyId);
      } else {
        _selection[option.propertyId] = option.valueId;
        final possible = widget.product.configuredItems.any(
          (sku) => _selection.entries.every(
            (entry) => sku.options.any(
              (value) =>
                  value.propertyId == entry.key && value.valueId == entry.value,
            ),
          ),
        );
        if (!possible) {
          _changedCombination = true;
          _selection.removeWhere((key, _) => key != option.propertyId);
        }
      }
    });
  }

  Widget _image(BuildContext context, String? url) =>
      widget.imageBuilder?.call(context, url) ??
      OtcommerceProductImage(url: url, cacheWidth: 320);

  String? _selectedImage() {
    for (final group in _groups(widget.product).values) {
      for (final option in group.values) {
        if (_selection[option.propertyId] == option.valueId) {
          final image = _optionImage(widget.product, option);
          if (image != null) return image;
        }
      }
    }
    return widget.product.imageUrls.firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final product = widget.product, groups = _groups(widget.product);
    final sku = resolveOtcommerceSku(product.configuredItems, _selection);
    final minimum = product.minOrderQuantity ?? 1,
        step = product.orderQuantityStep ?? 1;
    final hasConfigurations = product.configuredItems.isNotEmpty;
    final stock = hasConfigurations ? sku?.quantity : product.quantity;
    final candidatePrices =
        product.configuredItems
            .where(
              (candidate) => _selection.entries.every(
                (entry) => candidate.options.any(
                  (option) =>
                      option.propertyId == entry.key &&
                      option.valueId == entry.value,
                ),
              ),
            )
            .map((candidate) => candidate.priceCny)
            .whereType<double>()
            .toList()
          ..sort();
    var displayPrice = sku == null
        ? candidatePrices.firstOrNull ?? product.priceCny
        : sku.priceCny;
    if (!hasConfigurations) {
      final tiers =
          product.priceTiers
              .where((tier) => tier.minQuantity <= _quantity)
              .toList()
            ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
      if (tiers.isNotEmpty) displayPrice = tiers.last.priceCny;
    }
    final valid =
        _quantity >= minimum &&
        _quantity <= 1000000 &&
        (_quantity - minimum) % step == 0 &&
        (!hasConfigurations || sku != null) &&
        product.configurationsAvailable &&
        product.isSellAllowed != false &&
        displayPrice != null &&
        (stock == null || stock >= _quantity);
    final screen = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final wide = AppLayout.useSideNavigation(context);
    final compactOptions = product.provider == OtcommerceMarketplace.poizon;
    final estimatedHeight =
        335 * textScale +
        groups.values.fold<double>(0, (height, group) {
          final rows = compactOptions
              ? (group.length / 4).ceil()
              : group.length;
          return height + (35 + rows * 48) * textScale;
        });
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: estimatedHeight.clamp(0.0, screen.height * .84),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          wide ? 24 : 16,
          wide ? 24 : 0,
          wide ? 24 : 16,
          12 + safeBottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide) const CargoSheetHandle(bottom: 8),
            Text(
              groups.isEmpty
                  ? tr(context, ru: 'Количество', zh: '数量')
                  : tr(context, ru: 'Выберите вариант', zh: '选择商品规格'),
              style: design.text(24, FontWeight.w800),
            ),
            Text(
              product.provider.label,
              style: design.text(13, FontWeight.w600, color: design.secondary),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox.square(
                  dimension: 67,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: _image(context, _selectedImage()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        product.title.isEmpty
                            ? product.originalTitle
                            : product.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: design.text(15, FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hasConfigurations && sku == null && displayPrice != null
                            ? tr(
                                context,
                                ru: 'От ${otcommercePrice(context, displayPrice)}',
                                zh: '${otcommercePrice(context, displayPrice)}起',
                              )
                            : otcommercePrice(context, displayPrice),
                        style: design.text(17, FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_changedCombination && sku == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          tr(
                            context,
                            ru: 'Для нового варианта выберите остальные характеристики',
                            zh: '请为新款式重新选择其他规格',
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.appSecondaryInk,
                          ),
                        ),
                      ),
                    for (final group in groups.values) ...[
                      const SizedBox(height: 14),
                      Text(
                        group.values.first.name.isEmpty
                            ? tr(context, ru: 'Характеристика', zh: '规格')
                            : group.values.first.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final (index, option) in group.values.indexed)
                            _optionTile(
                              context,
                              product,
                              option,
                              group.values,
                              index,
                              compact: compactOptions,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tr(context, ru: 'Количество', zh: '数量'),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton.outlined(
                          style: IconButton.styleFrom(
                            foregroundColor: design.ink,
                            backgroundColor: design.surface,
                            side: BorderSide(color: design.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          tooltip: tr(
                            context,
                            ru: 'Уменьшить количество',
                            zh: '减少数量',
                          ),
                          onPressed: _quantity > minimum
                              ? () => setState(
                                  () => _quantity = (_quantity - step).clamp(
                                    minimum,
                                    1000000,
                                  ),
                                )
                              : null,
                          icon: const Icon(Icons.remove_rounded),
                        ),
                        TextButton(
                          key: const ValueKey('variant-quantity-edit'),
                          onPressed: () async {
                            final value = await showOtcommerceQuantityEditor(
                              context,
                              quantity: _quantity,
                              minimum: minimum,
                              step: step,
                              maximum: stock,
                            );
                            if (!mounted || value == null) return;
                            setState(() => _quantity = value);
                          },
                          style: design.outline(height: 44),
                          child: Text(
                            '$_quantity',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton.outlined(
                          style: IconButton.styleFrom(
                            foregroundColor: design.ink,
                            backgroundColor: design.surface,
                            side: BorderSide(color: design.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          tooltip: tr(
                            context,
                            ru: 'Увеличить количество',
                            zh: '增加数量',
                          ),
                          onPressed:
                              _quantity + step >
                                  (stock ?? 1000000).clamp(0, 1000000)
                              ? null
                              : () => setState(() => _quantity += step),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    if (minimum > 1)
                      Text(
                        tr(
                          context,
                          ru: 'Минимум $minimum шт.',
                          zh: '起订量 $minimum 件',
                        ),
                        style: design.text(
                          13,
                          FontWeight.w600,
                          color: design.secondary,
                        ),
                      ),
                    if (stock != null)
                      Text(
                        tr(
                          context,
                          ru: 'Доступно: $stock шт.',
                          zh: '库存：$stock 件',
                        ),
                        style: TextStyle(color: context.appSecondaryInk),
                      ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (!valid && sku != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  stock != null && stock < _quantity
                      ? tr(
                          context,
                          ru: 'Недостаточно товара для этого количества',
                          zh: '此数量库存不足',
                        )
                      : tr(
                          context,
                          ru: 'Цена или наличие пока недоступны',
                          zh: '价格或库存暂不可用',
                        ),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.appSecondaryInk,
                  ),
                ),
              ),
            FilledButton(
              key: const ValueKey('variant-confirm'),
              style: design.filled().copyWith(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? design.muted
                      : design.accent,
                ),
                foregroundColor: WidgetStateProperty.resolveWith(
                  (states) => states.contains(WidgetState.disabled)
                      ? design.secondary
                      : design.onAccent,
                ),
              ),
              onPressed: valid
                  ? () => Navigator.of(context).pop(
                      OtcommerceVariantSelection(
                        options: Map.unmodifiable(_selection),
                        quantity: _quantity,
                        imageUrl: _selectedImage(),
                      ),
                    )
                  : null,
              child: Text(
                widget.purchaseIntent
                    ? tr(context, ru: 'В корзину', zh: '加入购物车')
                    : tr(context, ru: 'Готово', zh: '完成'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _optionTile(
    BuildContext context,
    OtcommerceProduct product,
    OtcommerceOption option,
    Iterable<OtcommerceOption> group,
    int index, {
    required bool compact,
  }) {
    final design = CargoDesign(context);
    final selected = _selection[option.propertyId] == option.valueId;
    final photo = _optionImage(product, option);
    final label = option.value.isEmpty
        ? tr(context, ru: 'Вариант ${index + 1}', zh: '款式 ${index + 1}')
        : option.value;
    final title = Text(
      label,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: design.text(13, FontWeight.w700),
    );
    return Material(
      color: selected ? design.muted : design.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: selected ? design.accent : design.border),
        borderRadius: BorderRadius.circular(10),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          key: ValueKey(
            'variant-choice-${option.propertyId}-${option.valueId}',
          ),
          onTap: () => _choose(option),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: 44,
              minWidth: compact ? 44 : double.infinity,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: compact && photo == null
                  ? Center(widthFactor: 1, child: title)
                  : Row(
                      children: [
                        if (photo != null) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: SizedBox.square(
                              dimension: 30,
                              child: _image(context, photo),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Expanded(child: title),
                        if (photo != null)
                          IconButton(
                            key: ValueKey(
                              'variant-zoom-${option.propertyId}-${option.valueId}',
                            ),
                            tooltip: tr(
                              context,
                              ru: 'Увеличить фото ${option.value}',
                              zh: '放大${option.value}图片',
                            ),
                            icon: const Icon(
                              Icons.chevron_right_rounded,
                              size: 19,
                            ),
                            onPressed: () {
                              final images = group
                                  .map((value) => _optionImage(product, value))
                                  .whereType<String>()
                                  .toSet()
                                  .toList();
                              showOtcommerceImageGallery(
                                context,
                                imageUrls: images,
                                initialIndex: images.indexOf(photo),
                                imageBuilder: _image,
                              );
                            },
                          )
                        else if (selected)
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: design.ink,
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
