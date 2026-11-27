import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_catalog.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import '../data/otcommerce_store_api.dart';
import 'otcommerce_product_content.dart';
import 'otcommerce_product_supplement.dart';
import 'otcommerce_product_actions.dart';
import 'otcommerce_product_reviews.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_gallery.dart';
import 'otcommerce_product_identity.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_variants.dart';
import 'otcommerce_product_surface.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_quantity_editor.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
export 'otcommerce_product_media.dart';

class OtcommerceProductSheet extends ConsumerStatefulWidget {
  const OtcommerceProductSheet({
    super.key,
    required this.preview,
    this.pageMode = false,
    this.afterDetailsBuilder,
    this.afterDetailsSliverBuilder,
  });
  final OtcommerceProduct preview;
  final bool pageMode;
  final Widget Function(OtcommerceProduct product)? afterDetailsBuilder;
  final Widget Function(OtcommerceProduct product)? afterDetailsSliverBuilder;
  @override
  ConsumerState<OtcommerceProductSheet> createState() =>
      _OtcommerceProductSheetState();
}

class _OtcommerceProductSheetState
    extends ConsumerState<OtcommerceProductSheet> {
  OtcommerceProduct? _product;
  Object? _error;
  bool _loading = true, _busy = false, _added = false;
  final Map<String, String> _selection = {};
  int _quantity = 1, _image = 0;
  String? _selectedImageUrl;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final identity = ref.read(otcommerceIdentityProvider);
    try {
      final product = await ref
          .read(otcommerceCatalogProvider)
          .product(
            widget.preview.provider,
            widget.preview.id,
            language: isZh(context) ? 'zh' : 'ru',
          );
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _product = product;
        _loading = false;
        _quantity = (product.minOrderQuantity ?? 1).clamp(1, 1000000);
        _selection.clear();
        if (product.configuredItems.length == 1) {
          for (final option in product.configuredItems.single.options) {
            _selection[option.propertyId] = option.valueId;
          }
        }
        _selectedImageUrl = null;
      });
    } catch (error) {
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _favorite(OtcommerceProduct item, bool selected) async {
    final identity = ref.read(otcommerceIdentityProvider);
    if (identity == null) return;
    setState(() => _busy = true);
    try {
      await ref.read(otcommerceStoreApiProvider).favorite(item, !selected);
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      ref.invalidate(otcommerceFavoritesProvider);
    } catch (error) {
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _add(OtcommerceProduct item, OtcommerceSku? sku) async {
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(otcommerceStoreApiProvider)
          .add(scope.codeId, item, sku?.id, _quantity);
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      ref.invalidate(otcommerceCartProvider);
      setState(() => _added = true);
    } catch (error) {
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseVariants(
    OtcommerceProduct product,
    OtcommerceOption? initial, {
    bool purchaseIntent = false,
  }) async {
    final identity = ref.read(otcommerceIdentityProvider);
    final scope = ref.read(otcommerceCartScopeProvider);
    final options = Map<String, String>.from(_selection);
    if (initial != null) {
      options[initial.propertyId] = initial.valueId;
      final possible = product.configuredItems.any(
        (sku) => options.entries.every(
          (entry) => sku.options.any(
            (option) =>
                option.propertyId == entry.key && option.valueId == entry.value,
          ),
        ),
      );
      if (!possible) options.removeWhere((key, _) => key != initial.propertyId);
    }
    final selection =
        await showBlurredModalBottomSheet<OtcommerceVariantSelection>(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          backgroundColor: context.appSurface(Colors.white),
          builder: (_) => OtcommercePricingScope(
            child: OtcommerceVariantPicker(
              product: product,
              initialSelection: options,
              initialQuantity: _quantity,
              purchaseIntent: purchaseIntent,
            ),
          ),
        );
    if (!mounted) return;
    if (identity != ref.read(otcommerceIdentityProvider) ||
        (scope != null && scope != ref.read(otcommerceCartScopeProvider))) {
      if (ModalRoute.of(context)?.isCurrent == true &&
          Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
      return;
    }
    if (selection == null) return;
    setState(() {
      _selection
        ..clear()
        ..addAll(selection.options);
      _quantity = selection.quantity;
      _selectedImageUrl = selection.imageUrl;
      _added = false;
    });
    if (purchaseIntent && scope != null) {
      await _add(
        product,
        resolveOtcommerceSku(product.configuredItems, _selection),
      );
      if (!mounted) return;
    }
  }

  Widget _pageSurface({
    required Widget child,
    double padding = 16,
    bool elevated = false,
  }) => OtcommerceProductSurface(
    enabled: widget.pageMode,
    padding: padding,
    elevated: elevated,
    child: child,
  );

  double get _storeFooterExtent =>
      MediaQuery.paddingOf(context).bottom +
      68 * AppLayout.compactScale(context) +
      AppLayout.bottomBarBottomMarginFor(context);

  Widget _detailsScroll(Widget details, OtcommerceProduct item) {
    if (!widget.pageMode) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        child: details,
      );
    }
    return CustomScrollView(
      key: const ValueKey('otcommerce-product-scroll'),
      cacheExtent: 240,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.only(top: 56),
          sliver: SliverToBoxAdapter(child: details),
        ),
        if (!_loading &&
            _error == null &&
            _product != null &&
            widget.afterDetailsSliverBuilder != null)
          widget.afterDetailsSliverBuilder!(item),
        SliverToBoxAdapter(
          child: SizedBox(
            height:
                _storeFooterExtent +
                100 *
                    (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(
                      1,
                      1.6,
                    ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(otcommerceIdentityProvider, (previous, next) {
      if (previous != next && mounted) Navigator.of(context).pop();
    });
    ref.listen(otcommerceCartScopeProvider, (previous, next) {
      if (previous != null && previous != next && mounted) {
        Navigator.of(context).pop();
      }
    });
    final item = _product ?? widget.preview;
    final sku = resolveOtcommerceSku(item.configuredItems, _selection);
    final scope = ref.watch(otcommerceCartScopeProvider);
    final favoritesState = ref.watch(otcommerceFavoritesProvider);
    final favorite =
        !favoritesState.isLoading &&
        (favoritesState.asData?.value.any((v) => v.identity == item.identity) ??
            false);
    var price = item.configuredItems.isEmpty ? item.priceCny : sku?.priceCny;
    if (item.configuredItems.isEmpty) {
      final tiers =
          item.priceTiers
              .where((tier) => tier.minQuantity <= _quantity)
              .toList()
            ..sort((a, b) => a.minQuantity.compareTo(b.minQuantity));
      if (tiers.isNotEmpty) price = tiers.last.priceCny;
    }
    final stock = item.configuredItems.isEmpty ? item.quantity : sku?.quantity;
    final cart = ref.watch(otcommerceCartProvider);
    final added =
        _added &&
        (cart.isLoading ||
            (cart.asData?.value.any(
                  (line) =>
                      line.product.identity == item.identity &&
                      line.configurationId == sku?.id,
                ) ??
                false));
    final startingPrice = item.configuredItems.isNotEmpty && sku == null
        ? item.priceCny
        : null;
    final priceWidget = Text(
      key: const ValueKey('otcommerce-product-price'),
      startingPrice == null
          ? otcommercePrice(context, price)
          : tr(
              context,
              ru: 'От ${otcommercePrice(context, startingPrice)}',
              zh: '${otcommercePrice(context, startingPrice)}起',
            ),
      style: TextStyle(
        fontSize: 26,
        fontWeight: FontWeight.w800,
        color: context.brandInk,
      ),
    );
    final groups = <String, Map<String, OtcommerceOption>>{};
    for (final variant in item.configuredItems) {
      for (final option in variant.options) {
        groups.putIfAbsent(option.propertyId, () => {})[option.valueId] =
            option;
      }
    }
    final details = _detailsScroll(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.pageMode)
            LayoutBuilder(
              builder: (context, constraints) => OtcommerceProductGallery(
                imageUrls: item.imageUrls,
                videoUrls: item.videoUrls,
                selectedImageUrl: _selectedImageUrl,
                aspectRatio:
                    constraints.maxWidth /
                    (MediaQuery.sizeOf(context).height * .43).clamp(240, 480),
                showThumbnails: false,
              ),
            )
          else
            _pageSurface(
              padding: 8,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: AspectRatio(
                  aspectRatio: 1.1,
                  child: item.imageUrls.isEmpty
                      ? const OtcommerceProductImage(url: null)
                      : PageView.builder(
                          itemCount: item.imageUrls.length,
                          onPageChanged: (v) => setState(() => _image = v),
                          itemBuilder: (_, i) =>
                              OtcommerceProductImage(url: item.imageUrls[i]),
                        ),
                ),
              ),
            ),
          if (!widget.pageMode && item.imageUrls.length > 1)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  '${_image + 1} / ${item.imageUrls.length}',
                  style: TextStyle(color: context.appSecondaryInk),
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (widget.pageMode) ...[
            _pageSurface(
              child: OtcommerceProductPriceBlock(
                product: item,
                priceWidget: priceWidget,
                priceCny: price ?? startingPrice,
                quantity: _quantity,
                showOriginal: sku == null,
              ),
            ),
          ] else ...[
            Text(
              item.title.isEmpty ? item.originalTitle : item.title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            priceWidget,
          ],
          if (!widget.pageMode && item.vendorName.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                item.vendorName,
                style: TextStyle(color: context.appSecondaryInk),
              ),
            ),
          if (_error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ErrorUtils.getErrorInfo(_error).getMessage(context)),
                TextButton(
                  onPressed: _load,
                  child: Text(
                    tr(context, ru: 'Повторить загрузку', zh: '重新加载'),
                  ),
                ),
              ],
            ),
          if (widget.pageMode) ...[
            const SizedBox(height: 12),
            OtcommerceProductTitle(
              title: item.title.isEmpty ? item.originalTitle : item.title,
            ),
          ],
          if (widget.pageMode) ...[
            OtcommerceDeferredMedia(
              key: ValueKey(
                '${item.identity}:compact-reviews:${item.reviewCount}',
              ),
              placeholder: const SizedBox(width: double.infinity, height: 24),
              preloadExtent: 0,
              builder: (_) => _loading || _error != null
                  ? const SizedBox.shrink()
                  : OtcommerceProductReviews(
                      request: (
                        provider: item.provider,
                        itemId: item.id,
                        language: isZh(context) ? 'zh' : 'ru',
                      ),
                      compact: true,
                      knownReviewCount: item.reviewCount,
                    ),
            ),
            const SizedBox(height: 14),
          ],
          if (!widget.pageMode)
            for (final group in groups.entries) ...[
              const SizedBox(height: 18),
              _pageSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.value.values.first.name.isNotEmpty
                          ? group.value.values.first.name
                          : group.key,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: group.value.values.map((option) {
                        final attribute = item.attributes
                            .where(
                              (a) =>
                                  a.propertyId == group.key &&
                                  a.valueId == option.valueId,
                            )
                            .firstOrNull;
                        return _VariantChoice(
                          label: option.value.isEmpty
                              ? option.valueId
                              : option.value,
                          imageUrl: attribute?.imageUrl,
                          selected: _selection[group.key] == option.valueId,
                          enabled: true,
                          onTap: () => setState(() {
                            if (_selection[group.key] == option.valueId) {
                              _selection.remove(group.key);
                            } else {
                              _selection[group.key] = option.valueId;
                              final possible = item.configuredItems.any(
                                (candidate) => _selection.entries.every(
                                  (entry) => candidate.options.any(
                                    (o) =>
                                        o.propertyId == entry.key &&
                                        o.valueId == entry.value,
                                  ),
                                ),
                              );
                              if (!possible) {
                                _selection.removeWhere(
                                  (key, _) => key != group.key,
                                );
                              }
                            }
                            _added = false;
                          }),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          if (!widget.pageMode) ...[
            const SizedBox(height: 18),
            _pageSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(context, ru: 'Количество', zh: '数量'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        tooltip: tr(context, ru: 'Уменьшить', zh: '减少'),
                        onPressed: _quantity > (item.minOrderQuantity ?? 1)
                            ? () => setState(() {
                                _quantity =
                                    (_quantity - (item.orderQuantityStep ?? 1))
                                        .clamp(
                                          item.minOrderQuantity ?? 1,
                                          1000000,
                                        );
                                _added = false;
                              })
                            : null,
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      TextButton(
                        key: const ValueKey('product-quantity-edit'),
                        onPressed: () async {
                          final value = await showOtcommerceQuantityEditor(
                            context,
                            quantity: _quantity,
                            minimum: item.minOrderQuantity ?? 1,
                            step: item.orderQuantityStep ?? 1,
                            maximum: stock,
                          );
                          if (!mounted || value == null) return;
                          setState(() {
                            _quantity = value;
                            _added = false;
                          });
                        },
                        child: Text(
                          '$_quantity',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      IconButton(
                        tooltip: tr(context, ru: 'Увеличить', zh: '增加'),
                        onPressed:
                            _quantity + (item.orderQuantityStep ?? 1) >
                                (stock ?? 1000000).clamp(0, 1000000)
                            ? null
                            : () => setState(() {
                                _quantity += item.orderQuantityStep ?? 1;
                                _added = false;
                              }),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                  Text(
                    stock == null
                        ? tr(context, ru: 'Наличие уточняется', zh: '库存待确认')
                        : tr(
                            context,
                            ru: 'Доступно: $stock шт.',
                            zh: '库存：$stock 件',
                          ),
                    style: TextStyle(color: context.appSecondaryInk),
                  ),
                  if (item.minOrderQuantity != null)
                    Text(
                      tr(
                        context,
                        ru: 'Минимум ${item.minOrderQuantity} шт.',
                        zh: '起订量 ${item.minOrderQuantity} 件',
                      ),
                    ),
                  if (item.priceTiers.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Text(
                      tr(context, ru: 'Оптовые цены', zh: '阶梯价格'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    ...item.priceTiers.map(
                      (tier) => Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          tr(
                            context,
                            ru: 'От ${tier.minQuantity} шт. — ${otcommercePrice(context, tier.priceCny)}',
                            zh: '${tier.minQuantity} 件起 — ${otcommercePrice(context, tier.priceCny)}',
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (widget.pageMode)
            OtcommerceDeferredMedia(
              placeholder: const SizedBox(width: double.infinity, height: 24),
              preloadExtent: 0,
              builder: (_) => OtcommerceProductSupplement(product: item),
            )
          else
            OtcommerceProductContent(product: item),
          if (!_loading &&
              _error == null &&
              _product != null &&
              widget.afterDetailsBuilder != null)
            widget.afterDetailsBuilder!(item),
        ],
      ),
      item,
    );
    final purchaseBar = OtcommerceProductPurchaseBar(
      pageMode: widget.pageMode,
      priceCny: price,
      startingPriceCny: startingPrice,
      quantity: _quantity,
      busy: _busy,
      added: added,
      hasCartScope: scope != null,
      stock: stock,
      minimum: item.minOrderQuantity,
      selectionLabel: [
        for (final option in sku?.options ?? <OtcommerceOption>[])
          if (option.value.isNotEmpty) option.value,
      ].join(' · '),
      label: scope == null
          ? tr(context, ru: 'Выбрать код клиента', zh: '选择客户代码')
          : !item.configurationsAvailable
          ? tr(context, ru: 'Варианты пока недоступны', zh: '规格暂不可用')
          : item.isSellAllowed == false
          ? tr(context, ru: 'Товар не продаётся', zh: '商品已停售')
          : tr(
              context,
              ru: 'Выбрать вариант и добавить в корзину',
              zh: '选择规格并加入购物车',
            ),
      onPressed: scope == null
          ? () => showBlurredModalBottomSheet<void>(
              context: context,
              useRootNavigator: true,
              isScrollControlled: true,
              builder: (_) => const ClientSwitcherSheet(),
            )
          : !_loading &&
                !_busy &&
                _error == null &&
                item.configurationsAvailable &&
                item.isSellAllowed != false
          ? () => _chooseVariants(item, null, purchaseIntent: true)
          : null,
    );
    if (widget.pageMode) {
      final footer = _storeFooterExtent;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: details),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: OtcommerceGalleryActions(
              product: item,
              favorite: favorite,
              onFavorite: _busy ? null : () => _favorite(item, favorite),
            ),
          ),
          Positioned(left: 0, right: 0, bottom: footer + 4, child: purchaseBar),
        ],
      );
    }
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .9,
      child: Column(
        children: [
          Padding(
            padding: widget.pageMode
                ? const EdgeInsets.only(bottom: 8)
                : const EdgeInsets.fromLTRB(20, 12, 8, 4),
            child: Row(
              children: [
                if (widget.pageMode)
                  IconButton(
                    tooltip: tr(context, ru: 'Назад', zh: '返回'),
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                Expanded(
                  child: Text(
                    item.provider.label,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: tr(context, ru: 'Избранное', zh: '收藏'),
                  onPressed: _busy ? null : () => _favorite(item, favorite),
                  icon: Icon(
                    favorite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: context.brandInk,
                  ),
                ),
                if (widget.pageMode)
                  OtcommerceProductShareButton(product: item),
              ],
            ),
          ),
          Expanded(child: details),
          purchaseBar,
        ],
      ),
    );
  }
}

class _VariantChoice extends StatelessWidget {
  const _VariantChoice({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
    this.imageUrl,
  });
  final String label;
  final bool selected, enabled;
  final VoidCallback onTap;
  final String? imageUrl;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : .4,
    child: Material(
      color: selected
          ? context.brandPrimary.withValues(alpha: .1)
          : context.appInset(const Color(0xFFF8FAFC)),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: BoxConstraints(
            minHeight: 44,
            maxWidth: MediaQuery.sizeOf(context).width - 40,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? context.brandPrimary
                  : context.appBorder(const Color(0xFFE3E7EE)),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (imageUrl != null) ...[
                SizedBox(
                  width: 30,
                  height: 30,
                  child: OtcommerceProductImage(url: imageUrl),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
