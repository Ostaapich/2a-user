import 'package:flutter/material.dart';

import '../../../core/ui/app_colors.dart';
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
    final estimatedHeight =
        330 * textScale +
        groups.values.fold<double>(0, (height, group) {
          final photos = group.values.any(
            (option) => _optionImage(product, option) != null,
          );
          final rows = (group.length / (photos ? 3 : 2)).ceil();
          return height +
              54 * textScale +
              rows *
                  (photos
                      ? (screen.width - 56) / 3 + 48 * textScale
                      : 52 * textScale);
        });
    return SizedBox(
      height: estimatedHeight.clamp(
        360,
        (screen.height * .82).clamp(360, double.infinity),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.appBorder(const Color(0xFFE3E7EE)),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    groups.isEmpty
                        ? tr(context, ru: 'Количество', zh: '数量')
                        : tr(context, ru: 'Выберите вариант', zh: '选择商品规格'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 76,
                  height: 76,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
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
                        style: const TextStyle(fontWeight: FontWeight.w700),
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
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: context.brandInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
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
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final values = group.values.toList(growable: false);
                          final photos = values.any(
                            (option) => _optionImage(product, option) != null,
                          );
                          return Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (
                                var index = 0;
                                index < values.length;
                                index++
                              )
                                SizedBox(
                                  width: photos
                                      ? (constraints.maxWidth - 16) / 3
                                      : null,
                                  child: Material(
                                    color:
                                        _selection[values[index].propertyId] ==
                                            values[index].valueId
                                        ? context.brandPrimary.withValues(
                                            alpha: .08,
                                          )
                                        : context.appInset(
                                            const Color(0xFFF8FAFC),
                                          ),
                                    borderRadius: BorderRadius.circular(12),
                                    clipBehavior: Clip.antiAlias,
                                    child: Semantics(
                                      selected:
                                          _selection[values[index]
                                              .propertyId] ==
                                          values[index].valueId,
                                      button: true,
                                      child: InkWell(
                                        key: ValueKey(
                                          'variant-choice-${values[index].propertyId}-${values[index].valueId}',
                                        ),
                                        onTap: () => _choose(values[index]),
                                        child: Container(
                                          constraints: const BoxConstraints(
                                            minWidth: 44,
                                            minHeight: 44,
                                          ),
                                          padding: const EdgeInsets.all(9),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color:
                                                  _selection[values[index]
                                                          .propertyId] ==
                                                      values[index].valueId
                                                  ? context.brandPrimary
                                                  : context.appBorder(
                                                      const Color(0xFFE3E7EE),
                                                    ),
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (photos)
                                                AspectRatio(
                                                  aspectRatio: 1,
                                                  child: Stack(
                                                    fit: StackFit.expand,
                                                    children: [
                                                      _image(
                                                        context,
                                                        _optionImage(
                                                          product,
                                                          values[index],
                                                        ),
                                                      ),
                                                      if (_optionImage(
                                                            product,
                                                            values[index],
                                                          ) !=
                                                          null)
                                                        Positioned(
                                                          top: 0,
                                                          left: 0,
                                                          child: Material(
                                                            color: context
                                                                .appSurface(
                                                                  Colors.white,
                                                                )
                                                                .withValues(
                                                                  alpha: .94,
                                                                ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  10,
                                                                ),
                                                            child: IconButton(
                                                              key: ValueKey(
                                                                'variant-zoom-${values[index].propertyId}-${values[index].valueId}',
                                                              ),
                                                              tooltip: tr(
                                                                context,
                                                                ru: 'Увеличить фото ${values[index].value}',
                                                                zh: '放大${values[index].value}图片',
                                                              ),
                                                              constraints:
                                                                  const BoxConstraints(
                                                                    minWidth:
                                                                        40,
                                                                    minHeight:
                                                                        40,
                                                                  ),
                                                              padding:
                                                                  const EdgeInsets.all(
                                                                    8,
                                                                  ),
                                                              icon: const Icon(
                                                                Icons
                                                                    .open_in_full_rounded,
                                                                size: 18,
                                                              ),
                                                              onPressed: () {
                                                                final images = values
                                                                    .map(
                                                                      (
                                                                        option,
                                                                      ) => _optionImage(
                                                                        product,
                                                                        option,
                                                                      ),
                                                                    )
                                                                    .whereType<
                                                                      String
                                                                    >()
                                                                    .toSet()
                                                                    .toList();
                                                                showOtcommerceImageGallery(
                                                                  context,
                                                                  imageUrls:
                                                                      images,
                                                                  initialIndex: images.indexOf(
                                                                    _optionImage(
                                                                      product,
                                                                      values[index],
                                                                    )!,
                                                                  ),
                                                                  imageBuilder:
                                                                      (
                                                                        context,
                                                                        url,
                                                                      ) => _image(
                                                                        context,
                                                                        url,
                                                                      ),
                                                                );
                                                              },
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              if (photos)
                                                const SizedBox(height: 6),
                                              Text(
                                                values[index].value.isEmpty
                                                    ? tr(
                                                        context,
                                                        ru: 'Вариант ${index + 1}',
                                                        zh: '款式 ${index + 1}',
                                                      )
                                                    : values[index].value,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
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
                        IconButton(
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
                          icon: const Icon(Icons.remove_circle_outline),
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
                          child: Text(
                            '$_quantity',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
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
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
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
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: context.brandPrimary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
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
              child: widget.purchaseIntent
                  ? Semantics(
                      label: tr(context, ru: 'В корзину', zh: '加入购物车'),
                      child: Tooltip(
                        message: tr(context, ru: 'В корзину', zh: '加入购物车'),
                        child: const Icon(Icons.shopping_cart_outlined),
                      ),
                    )
                  : Text(tr(context, ru: 'Готово', zh: '完成')),
            ),
          ],
        ),
      ),
    );
  }
}
