import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_supplement.dart' show OtcommerceSizeChartButton;
import 'otcommerce_product_terms.dart';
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

Map<String, Map<String, OtcommerceOption>> otcommerceOptionGroups(
  OtcommerceProduct product,
) {
  final result = <String, Map<String, OtcommerceOption>>{};
  for (final sku in product.configuredItems) {
    for (final option in sku.options) {
      result.putIfAbsent(option.propertyId, () => {})[option.valueId] = option;
    }
  }
  return result;
}

// A partial selection can already identify a color, even before a size
// is chosen. Never use an arbitrary configuration for that preview.
String? otcommerceSelectionImage(
  OtcommerceProduct product,
  OtcommerceSku? sku,
  Map<String, Map<String, OtcommerceOption>> groups,
  Map<String, String> selection,
) {
  if (sku != null) return product.variantImageUrl(sku);
  for (final group in groups.entries) {
    final option = group.value[selection[group.key]];
    if (option == null) continue;
    final image = product.optionImageUrl(option);
    if (image != null) return image;
  }
  return null;
}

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
    final groups = otcommerceOptionGroups(product);
    if (groups.isEmpty) return const SizedBox.shrink();
    final model =
        groups.entries
            .where(
              (entry) => entry.value.values.any(
                (option) => product.optionImageUrl(option) != null,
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
      (option) => product.optionImageUrl(option) != null,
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
                  image = product.optionImageUrl(option);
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
                                    en: 'Option ${index + 1}',
                                    be: 'Варыянт ${index + 1}',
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
    this.onPreview,
    this.purchaseIntent = false,
  });
  final OtcommerceProduct product;
  final Map<String, String> initialSelection;
  final int initialQuantity;
  final bool purchaseIntent;
  final ValueChanged<String?>? onPreview;
  final Widget Function(BuildContext, String?)? imageBuilder;
  @override
  State<OtcommerceVariantPicker> createState() => _VariantPickerState();
}

class _VariantPickerState extends State<OtcommerceVariantPicker> {
  static const _previewSize = 67.0;
  late final _selection = Map<String, String>.from(widget.initialSelection);
  late int _quantity = widget.initialQuantity;
  bool _changedCombination = false;
  late Map<String, Map<String, OtcommerceOption>> _groups;
  final _images = <(String, String), String>{};
  OtcommerceSku? _sku;
  double? _displayPrice;

  @override
  void initState() {
    super.initState();
    _prepareProduct();
  }

  @override
  void didUpdateWidget(covariant OtcommerceVariantPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(widget.product, oldWidget.product)) return;
    if (widget.product.identity != oldWidget.product.identity) {
      _selection
        ..clear()
        ..addAll(widget.initialSelection);
      _quantity = widget.initialQuantity;
      _changedCombination = false;
    }
    _prepareProduct();
  }

  void _prepareProduct() {
    final product = widget.product;
    _groups = otcommerceOptionGroups(product);
    _images.clear();
    if (_groups.isNotEmpty) {
      for (final attribute in product.attributes) {
        final image = attribute.imageUrl;
        if (image != null) {
          _images.putIfAbsent((
            attribute.propertyId,
            attribute.valueId,
          ), () => image);
        }
      }
    }
    if (_selection.isEmpty && product.configuredItems.length == 1) {
      for (final option in product.configuredItems.single.options) {
        _selection[option.propertyId] = option.valueId;
      }
    }
    _resolveSelection();
  }

  bool _matchesSelection(OtcommerceSku sku) => _selection.entries.every(
    (entry) => sku.options.any(
      (value) => value.propertyId == entry.key && value.valueId == entry.value,
    ),
  );

  // Quantity changes affect stock and tiers, but not the selected configuration.
  void _resolveSelection() {
    final product = widget.product;
    final sku = resolveOtcommerceSku(product.configuredItems, _selection);
    _sku = sku;
    if (sku != null) {
      _displayPrice = sku.priceCny;
      return;
    }
    double? lowest;
    for (final candidate in product.configuredItems) {
      final price = candidate.priceCny;
      if (price != null &&
          (lowest == null || price < lowest) &&
          _matchesSelection(candidate)) {
        lowest = price;
      }
    }
    _displayPrice = lowest ?? product.priceCny;
  }

  void _choose(OtcommerceOption option) {
    setState(() {
      if (_selection[option.propertyId] == option.valueId) {
        _selection.remove(option.propertyId);
      } else {
        _selection[option.propertyId] = option.valueId;
        if (!widget.product.configuredItems.any(_matchesSelection)) {
          _changedCombination = true;
          _selection.removeWhere((key, _) => key != option.propertyId);
        }
      }
      _resolveSelection();
    });
    widget.onPreview?.call(_variantImage);
  }

  String? _photo(OtcommerceOption option) =>
      option.imageUrl ?? _images[(option.propertyId, option.valueId)];

  Widget _image(BuildContext context, String? url) =>
      widget.imageBuilder?.call(context, url) ??
      OtcommerceProductImage(
        url: url,
        // Swatches share the larger preview's cached size.
        cacheWidth: (_previewSize * MediaQuery.devicePixelRatioOf(context))
            .ceil()
            .clamp(1, 320),
      );

  String? get _variantImage =>
      otcommerceSelectionImage(widget.product, _sku, _groups, _selection);

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final product = widget.product, groups = _groups;
    final sku = _sku;
    final minimum = product.minOrderQuantity ?? 1,
        step = product.orderQuantityStep ?? 1;
    final hasConfigurations = product.configuredItems.isNotEmpty;
    final stock = hasConfigurations ? sku?.quantity : product.quantity;
    final tier = otcommerceTierPrice(product, _quantity);
    final displayPrice = hasConfigurations
        ? _displayPrice
        : tier ?? _displayPrice;
    final conflict = otcommerceTierConflict(product, sku, _quantity);
    final listPrice = hasConfigurations
        ? sku?.listPriceCny
        : tier == null
        ? product.listPriceCny
        : null;
    final priced = OtcommercePricingScope.contains(context);
    final valid =
        _quantity >= minimum &&
        _quantity <= otcommerceQuantityLimit &&
        !conflict &&
        (_quantity - minimum) % step == 0 &&
        (!hasConfigurations || sku != null) &&
        product.configurationsAvailable &&
        !product.unavailable &&
        displayPrice != null &&
        displayPrice > 0 &&
        (stock == null || stock >= _quantity);
    final screen = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final wide = AppLayout.useSideNavigation(context);
    final compactGroups = {
      if (product.provider == OtcommerceMarketplace.poizon)
        for (final group in groups.entries)
          if (group.value.values.every(
            (option) => _photo(option) == null && option.value.length <= 14,
          ))
            group.key,
    };
    final short = screen.height / textScale < 630;
    final termsHeight =
        (product.priceTiers.isEmpty && (sku?.priceTiers.isEmpty ?? true))
        ? 0.0
        : 160.0;
    final estimatedHeight =
        (335 +
                termsHeight +
                (priced ? 72 : 0) +
                (listPrice == null ? 0 : 30) +
                (step > 1 || (product.batchLotQuantity ?? 1) > 1 ? 38 : 0)) *
            textScale +
        groups.values.fold<double>(0, (height, group) {
          final compact = compactGroups.contains(group.values.first.propertyId);
          final rows = compact ? (group.length / 4).ceil() : group.length;
          final rowHeight = group.values.any((o) => _photo(o) != null)
              ? 80
              : 52;
          return height + (35 + rows * rowHeight) * textScale;
        });
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final header = [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        children: [
          Text(
            groups.isEmpty
                ? tr(context, ru: 'Количество', zh: '数量')
                : tr(context, ru: 'Выберите вариант', zh: '选择商品规格'),
            style: design.text(22, FontWeight.w800),
          ),
          Text(
            product.marketplaceLabel,
            style: design.text(13, FontWeight.w600, color: design.secondary),
          ),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: _previewSize,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _image(
                context,
                _variantImage ?? product.imageUrls.firstOrNull,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.title.isEmpty ? product.originalTitle : product.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: design.text(14, FontWeight.w600, lineHeight: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  conflict
                      ? tr(context, ru: 'Цена уточняется', zh: '价格待确认')
                      : hasConfigurations && sku == null && displayPrice != null
                      ? tr(
                          context,
                          ru: 'От ${otcommercePrice(context, displayPrice)}',
                          en: 'From ${otcommercePrice(context, displayPrice)}',
                          be: 'Ад ${otcommercePrice(context, displayPrice)}',
                          zh: '${otcommercePrice(context, displayPrice)}起',
                        )
                      : otcommercePrice(context, displayPrice),
                  style: design.text(18, FontWeight.w800),
                ),
                if (listPrice != null && !conflict)
                  OtcommerceProductDiscount(
                    priceCny: displayPrice,
                    listPriceCny: listPrice,
                  ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ];
    final total = valid && priced
        ? OtcommerceSelectionTotal(priceCny: displayPrice, quantity: _quantity)
        : null;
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
            if (!short) ...header,
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (short) ...header,
                    if (priced && groups.isNotEmpty)
                      OtcommerceSizeChartButton(product: product),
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
                        runSpacing: 8,
                        children: [
                          for (final (index, option) in group.values.indexed)
                            _optionTile(
                              context,
                              option,
                              group.values,
                              index,
                              compact: compactGroups.contains(
                                option.propertyId,
                              ),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 3,
                            children: [
                              Text(
                                tr(context, ru: 'Количество', zh: '数量'),
                                style: design.text(14, FontWeight.w800),
                              ),
                              if (stock != null)
                                Text(
                                  tr(
                                    context,
                                    ru: 'Доступно: $stock шт.',
                                    en: 'Available: $stock units',
                                    be: 'Даступна: $stock шт.',
                                    zh: '库存：$stock 件',
                                  ),
                                  style: design.text(
                                    13,
                                    FontWeight.w600,
                                    color: design.secondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton.outlined(
                          style: IconButton.styleFrom(
                            foregroundColor: design.ink,
                            backgroundColor: design.surface,
                            side: BorderSide(color: design.border),
                            shape: RoundedRectangleBorder(
                              borderRadius: design.corners(12, 22),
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
                                    otcommerceQuantityLimit,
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
                              borderRadius: design.corners(12, 22),
                            ),
                          ),
                          tooltip: tr(
                            context,
                            ru: 'Увеличить количество',
                            zh: '增加数量',
                          ),
                          onPressed:
                              _quantity + step >
                                  otcommerceQuantityMaximum(stock)
                              ? null
                              : () => setState(() => _quantity += step),
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                    OtcommerceProductTerms(
                      product: product,
                      sku: sku,
                      quantity: _quantity,
                    ),
                    if (short && total != null) total,
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
            if (!short && total != null) ...[const SizedBox(height: 8), total],
            const SizedBox(height: 12),
            if (_quantity > otcommerceQuantityLimit)
              Text(
                tr(
                  context,
                  ru: 'Максимум $otcommerceQuantityLimit шт.',
                  en: 'Maximum $otcommerceQuantityLimit units',
                  be: 'Максімум $otcommerceQuantityLimit шт.',
                  zh: '最多 $otcommerceQuantityLimit 件',
                ),
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.dangerInk,
                ),
              )
            else if (!valid && !conflict && sku != null)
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
                        imageUrl: _variantImage,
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
    OtcommerceOption option,
    Iterable<OtcommerceOption> group,
    int index, {
    required bool compact,
  }) {
    final design = CargoDesign(context);
    final selected = _selection[option.propertyId] == option.valueId;
    final photo = _photo(option);
    final label = option.value.isEmpty
        ? tr(
            context,
            ru: 'Вариант ${index + 1}',
            en: 'Option ${index + 1}',
            be: 'Варыянт ${index + 1}',
            zh: '款式 ${index + 1}',
          )
        : option.value;
    final title = Text(
      label,
      style: design.text(
        14,
        selected || compact ? FontWeight.w700 : FontWeight.w600,
        lineHeight: 18,
      ),
    );
    return Material(
      color: selected
          ? Color.alphaBlend(
              design.accent.withValues(alpha: .08),
              design.surface,
            )
          : design.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected ? design.accent : design.border,
          width: selected ? 1.5 : 1,
        ),
        borderRadius: design.corners(12, compact ? 22 : 16),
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
              padding: EdgeInsets.fromLTRB(10, 9, photo == null ? 10 : 2, 9),
              child: compact
                  ? Center(widthFactor: 1, child: title)
                  : Row(
                      children: [
                        if (photo != null) ...[
                          Stack(
                            alignment: Alignment.bottomRight,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox.square(
                                  dimension: 46,
                                  child: _image(context, photo),
                                ),
                              ),
                              if (selected)
                                CircleAvatar(
                                  backgroundColor: design.accent,
                                  radius: 9,
                                  child: Icon(
                                    Icons.done_rounded,
                                    color: design.onAccent,
                                    size: 15,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 12),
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
                              en: 'Increase Photo ${option.value}',
                              be: 'Павялічыць фота ${option.value}',
                              zh: '放大${option.value}图片',
                            ),
                            icon: Icon(
                              Icons.zoom_in_rounded,
                              size: 22,
                              color: design.secondary,
                            ),
                            onPressed: () {
                              final images = group
                                  .map(_photo)
                                  .whereType<String>()
                                  .toSet()
                                  .toList();
                              showOtcommerceImageGallery(
                                context,
                                imageUrls: images,
                                initialIndex: images.indexOf(photo),
                                imageBuilder:
                                    widget.imageBuilder ??
                                    (_, url) =>
                                        OtcommerceProductImage(url: url),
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
