import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../data/otcommerce_catalog.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import '../data/otcommerce_store_api.dart';
import '../data/otcommerce_cart_mutations.dart';
import 'otcommerce_order_error.dart';
import 'otcommerce_post_delivery.dart';
import 'otcommerce_product_content.dart';
import 'otcommerce_product_supplement.dart';
import 'otcommerce_product_actions.dart';
import 'otcommerce_product_reviews.dart';
import 'otcommerce_cached_image.dart';
import 'otcommerce_product_gallery.dart';
import 'otcommerce_product_identity.dart';
import 'otcommerce_product_loading.dart';
import 'otcommerce_pricing_scope.dart';
import 'otcommerce_product_variants.dart';
import 'otcommerce_product_terms.dart';
import '../domain/otcommerce_pricing.dart';
import 'otcommerce_product_surface.dart';
import 'otcommerce_store_design.dart' show storeNavigationInset;
import 'otcommerce_store_widgets.dart';
import 'otcommerce_product_media.dart';
import 'otcommerce_quantity_editor.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
export 'otcommerce_product_media.dart';

class OtcommerceProductSheet extends ConsumerStatefulWidget {
  const OtcommerceProductSheet({
    super.key,
    required this.preview,
    this.initialConfigurationId,
    this.pageMode = false,
    this.postDelivery = false,
    this.wideLayout = false,
    this.afterDetailsBuilder,
    this.afterDetailsSliverBuilder,
  });
  final OtcommerceProduct preview;
  final String? initialConfigurationId;
  final bool pageMode, wideLayout, postDelivery;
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
  bool _loading = true,
      _busy = false,
      _savingFavorite = false,
      _unavailable = false;
  final Map<String, String> _selection = {};
  int _quantity = 1;
  String? _selectedImageUrl;
  @override
  void initState() {
    super.initState();
    if (widget.initialConfigurationId != null) _selectInitial(widget.preview);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(forceRefresh: false);
    });
  }

  // Re-resolve the cart SKU against fresh details. If it disappeared, never
  // silently replace it with another color, even if only one is left.
  void _selectInitial(OtcommerceProduct product) {
    final id = widget.initialConfigurationId;
    final sku = id == null
        ? product.configuredItems.singleOrNull
        : product.configuredItems.where((entry) => entry.id == id).firstOrNull;
    _selection.clear();
    if (sku != null) {
      for (final option in sku.options) {
        _selection[option.propertyId] = option.valueId;
      }
    }
    _selectedImageUrl = product.variantImageUrl(sku);
  }

  Future<void> _load({bool forceRefresh = true}) async {
    if (forceRefresh && _loading) return;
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
            forceRefresh: forceRefresh,
            language: AppCopy.languageOf(context),
          );
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _product = product;
        _loading = false;
        _unavailable = false;
        _quantity = product.minOrderQuantity ?? 1;
        _selectInitial(product);
      });
    } catch (error) {
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      setState(() {
        _error = error;
        _loading = false;
        if (error is OtcommerceProductUnavailable) _unavailable = true;
      });
    }
  }

  Future<void> _favorite(OtcommerceProduct item, bool selected) async {
    final identity = ref.read(otcommerceIdentityProvider);
    if (identity == null || _savingFavorite) return;
    setState(() => _savingFavorite = true);
    try {
      await ref
          .read(otcommerceFavoritesProvider.notifier)
          .setFavorite(item, !selected);
    } catch (error) {
      if (!mounted) return;
      if (identity != ref.read(otcommerceIdentityProvider)) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(otcommerceOrderError(context, error))),
      );
    } finally {
      if (mounted) setState(() => _savingFavorite = false);
    }
  }

  Future<void> _add(OtcommerceProduct item, OtcommerceSku? sku) async {
    final scope = ref.read(otcommerceCartScopeProvider);
    if (scope == null || _busy) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(otcommerceCartMutationsProvider)
          .add(item, sku?.id, _quantity);
    } catch (error) {
      if (!mounted) return;
      if (scope != ref.read(otcommerceCartScopeProvider)) return;
      if (const {
        'product_stale',
        'product_incomplete',
        'item_not_for_sale',
      }.contains(otcommerceOrderErrorReason(error))) {
        setState(() => _unavailable = true);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(otcommerceOrderError(context, error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleOption(OtcommerceProduct item, OtcommerceOption option) {
    setState(() {
      final key = option.propertyId;
      if (_selection[key] == option.valueId) {
        _selection.remove(key);
      } else {
        _selection[key] = option.valueId;
        final possible = item.configuredItems.any(
          (sku) => _selection.entries.every(
            (entry) => sku.options.any(
              (o) => o.propertyId == entry.key && o.valueId == entry.value,
            ),
          ),
        );
        if (!possible) _selection.removeWhere((other, _) => other != key);
      }
      _selectedImageUrl = otcommerceSelectionImage(
        item,
        resolveOtcommerceSku(item.configuredItems, _selection),
        otcommerceOptionGroups(item),
        _selection,
      );
    });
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
    final previousImage = _selectedImageUrl;
    final selection =
        await showBlurredModalBottomSheet<OtcommerceVariantSelection>(
          context: context,
          useRootNavigator: true,
          isScrollControlled: true,
          backgroundColor: CargoDesign(context).surface,
          constraints: AppLayout.useSideNavigation(context)
              ? const BoxConstraints(maxWidth: 500)
              : null,
          mobileBorderRadius: const BorderRadius.vertical(
            top: Radius.circular(29),
          ),
          builder: (_) => OtcommercePricingScope(
            child: OtcommerceVariantPicker(
              product: product,
              initialSelection: options,
              onPreview: (image) {
                if (mounted && _selectedImageUrl != image) {
                  setState(() => _selectedImageUrl = image);
                }
              },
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
    if (selection == null) {
      if (_selectedImageUrl != previousImage) {
        setState(() => _selectedImageUrl = previousImage);
      }
      return;
    }
    setState(() {
      _selection
        ..clear()
        ..addAll(selection.options);
      _quantity = selection.quantity;
      _selectedImageUrl = selection.imageUrl;
    });
    if (purchaseIntent && scope != null) {
      await _add(
        product,
        resolveOtcommerceSku(product.configuredItems, _selection),
      );
      if (!mounted) return;
    }
  }

  Widget _pageSurface({required Widget child, double padding = 16}) =>
      OtcommerceProductSurface(
        enabled: widget.pageMode,
        padding: padding,
        child: child,
      );

  Widget _detailsScroll(
    Widget details,
    OtcommerceProduct item, {
    bool inlineToolbar = false,
  }) {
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
          padding: inlineToolbar
              ? EdgeInsets.zero
              : const EdgeInsets.only(top: 56),
          sliver: SliverToBoxAdapter(child: details),
        ),
        if (!_loading &&
            _error == null &&
            _product != null &&
            widget.afterDetailsSliverBuilder != null)
          widget.afterDetailsSliverBuilder!(item),
        // Loading and unavailable states have no fixed purchase bar.
        if (inlineToolbar)
          SliverToBoxAdapter(
            child: SizedBox(height: storeNavigationInset(context)),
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
    final missingPreview =
        _loading &&
        _product == null &&
        item.title.isEmpty &&
        item.originalTitle.isEmpty &&
        item.imageUrls.isEmpty &&
        item.videoUrls.isEmpty;
    if (missingPreview || _unavailable || item.hiddenFromCatalog) {
      return _detailsScroll(
        Column(
          children: [
            if (widget.pageMode)
              OtcommerceGalleryActions(
                postDelivery: widget.postDelivery,
                product: item,
                favorite: false,
                onFavorite: null,
                showProductActions: false,
              ),
            SizedBox(height: widget.pageMode ? 8 : 14),
            if (_loading)
              const StoreProductDetailSkeleton()
            else
              OtcommerceStoreNotice(
                title: tr(context, ru: 'Товар недоступен', zh: '商品暂不可用'),
                message:
                    _error != null && _error is! OtcommerceProductUnavailable
                    ? otcommerceOrderError(context, _error!)
                    : tr(
                        context,
                        ru: 'Обновите карточку или вернитесь в каталог.',
                        zh: '请刷新商品详情或返回目录。',
                      ),
                onRetry: _load,
              ),
          ],
        ),
        item,
        inlineToolbar: true,
      );
    }
    final sku = resolveOtcommerceSku(item.configuredItems, _selection);
    final scope = ref.watch(otcommerceCartScopeProvider);
    if (widget.pageMode &&
        _product == null &&
        _error != null &&
        widget.preview.title.isEmpty &&
        widget.preview.originalTitle.isEmpty) {
      return ListView(
        padding: EdgeInsets.only(bottom: storeNavigationInset(context)),
        children: [
          OtcommerceGalleryActions(
            postDelivery: widget.postDelivery,
            product: item,
            favorite: false,
            onFavorite: null,
          ),
          const SizedBox(height: 14),
          OtcommerceStoreNotice(
            title: tr(
              context,
              ru: 'Не удалось проверить доступность',
              zh: '无法确认商品是否可用',
            ),
            message: otcommerceOrderError(context, _error!),
            onRetry: _load,
          ),
        ],
      );
    }
    final favorite = ref.watch(
      otcommerceFavoriteIdsProvider.select(
        (ids) => ids.contains(item.identity),
      ),
    );
    final conflict = otcommerceTierConflict(item, sku, _quantity);
    final price = item.configuredItems.isEmpty
        ? otcommerceTierPrice(item, _quantity) ?? item.priceCny
        : sku?.priceCny;
    // A search preview can have placeholder zeroes and no variant data.
    // Only the detail response can confirm the stock and sale restrictions.
    final confirmed = _product != null && !_loading && _error == null;
    final stock = !confirmed
        ? null
        : item.configuredItems.isEmpty
        ? item.quantity
        : sku?.quantity;
    final startingPrice =
        !confirmed || (item.configuredItems.isNotEmpty && sku == null)
        ? item.priceCny
        : null;
    final priceWidget = Text(
      key: const ValueKey('otcommerce-product-price'),
      startingPrice == null
          ? otcommercePrice(context, price)
          : tr(
              context,
              ru: 'От ${otcommercePrice(context, startingPrice)}',
              en: 'From ${otcommercePrice(context, startingPrice)}',
              be: 'Ад ${otcommercePrice(context, startingPrice)}',
              zh: '${otcommercePrice(context, startingPrice)}起',
            ),
      style: CargoDesign(context).text(24, FontWeight.w900),
    );
    // Product pages open the shared picker. Only inline layouts need groups.
    late final groups = otcommerceOptionGroups(item);
    final retry = _error != null;
    final canChoose =
        confirmed &&
        scope != null &&
        item.configurationsAvailable &&
        item.isSellAllowed != false;
    final label = retry
        ? tr(context, ru: 'Обновить карточку', zh: '刷新商品详情')
        : scope == null
        ? tr(context, ru: 'Выбрать код клиента', zh: '选择客户代码')
        : confirmed && !item.configurationsAvailable
        ? tr(context, ru: 'Варианты пока недоступны', zh: '规格暂不可用')
        : confirmed && item.isSellAllowed == false
        ? tr(context, ru: 'Товар не продаётся', zh: '商品已停售')
        : confirmed && item.configuredItems.isEmpty
        ? tr(context, ru: 'Выбрать количество', zh: '选择数量')
        : tr(context, ru: 'Выбрать вариант', zh: '选择规格');
    final quote =
        canChoose &&
            !conflict &&
            price != null &&
            OtcommercePricingScope.policyKnown(context)
        ? OtcommercePricingScope.of(context)?.quote(price, quantity: _quantity)
        : null;
    final totalLabel = quote == null ? null : otcommerceRubles(quote.totalRub);
    final purchaseBar = OtcommerceProductPurchaseBar(
      totalLabel: totalLabel,
      pageMode: widget.pageMode,
      busy: _busy,
      loading: _loading,
      retry: retry,
      label: label,
      actionLabel: !canChoose
          ? label
          : item.configuredItems.isEmpty
          ? tr(
              context,
              ru: 'Выбрать количество и добавить в корзину',
              zh: '选择数量并加入购物车',
            )
          : tr(
              context,
              ru: 'Выбрать вариант и добавить в корзину',
              zh: '选择规格并加入购物车',
            ),
      onPressed: retry
          ? _load
          : scope == null
          ? () => showBlurredModalBottomSheet<void>(
              context: context,
              useRootNavigator: true,
              isScrollControlled: true,
              builder: (_) => const ClientSwitcherSheet(),
            )
          : canChoose && !_busy
          ? () => _chooseVariants(item, null, purchaseIntent: true)
          : null,
    );
    final gallery = LayoutBuilder(
      builder: (context, bounds) {
        return OtcommerceProductGallery(
          imageUrls: item.imageUrls,
          videoUrls: item.videoUrls,
          selectedImageUrl: _selectedImageUrl,
          aspectRatio: OtcommerceProductGallery.detailAspectRatio(
            context,
            bounds.maxWidth,
            wide: widget.wideLayout,
          ),
          showThumbnails: false,
          cornerRadius: CargoDesign(context).bubble ? 24 : 16,
        );
      },
    );
    final galleryActions = OtcommerceGalleryActions(
      postDelivery: widget.postDelivery,
      product: item,
      favorite: favorite,
      onFavorite: _savingFavorite ? null : () => _favorite(item, favorite),
    );
    final priceBlock = OtcommerceProductPriceBlock(
      product: item,
      priceWidget: priceWidget,
      priceCny: startingPrice ?? price,
      preview: !confirmed,
      title: item.title.isEmpty ? item.originalTitle : item.title,
      quantity: _quantity,
      stock: stock,
      sku: sku,
      conflict: conflict,
    );
    final reviews = OtcommerceDeferredMedia(
      key: ValueKey((
        item.identity,
        item.reviewCount,
        AppCopy.languageOf(context),
      )),
      placeholder: const SizedBox(width: double.infinity, height: 24),
      preloadExtent: 0,
      builder: (_) => _loading || _error != null
          ? const SizedBox.shrink()
          : OtcommerceProductReviews(
              request: (
                provider: item.provider,
                itemId: item.id,
                language: AppCopy.languageOf(context),
              ),
              compact: true,
              knownReviewCount: item.reviewCount,
              product: item,
            ),
    );
    final supplement = OtcommerceDeferredMedia(
      // Lay out the known specifications immediately. Otherwise an empty
      // placeholder briefly exposes the paid seller feed on the first frame.
      placeholder: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 24),
        child: OtcommerceProductContent(product: item, showDescription: false),
      ),
      preloadExtent: 0,
      builder: (_) => OtcommerceProductSupplement(
        product: item,
        postDelivery: widget.postDelivery,
        onCategory: GoRouter.maybeOf(context) == null
            ? null
            : (id, name) => context.pushNamed(
                'shop',
                queryParameters: {if (widget.postDelivery) 'delivery': 'post'},
                extra: OtcommerceCollection(
                  provider: item.provider,
                  category: OtcommerceCategory(
                    provider: item.provider,
                    id: id,
                    name: name,
                  ),
                ),
              ),
      ),
    );
    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.postDelivery) const PostDeliveryUnavailableNotice(),
        priceBlock,
        const SizedBox(height: 10),
        if (widget.pageMode && _error != null)
          OtcommerceProductReadNotice(error: _error!)
        else if (widget.pageMode && _loading)
          const OtcommerceProductLoading(compact: true)
        else
          reviews,
        if (widget.wideLayout && _product != null) ...[
          const SizedBox(height: 10),
          supplement,
        ],
      ],
    );
    final details = _detailsScroll(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.pageMode)
            if (widget.wideLayout)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 24,
                children: [
                  Expanded(flex: 52, child: gallery),
                  Expanded(flex: 48, child: facts),
                ],
              )
            else
              gallery
          else
            _pageSurface(
              padding: 8,
              child: OtcommerceProductGallery(
                imageUrls: item.imageUrls,
                selectedImageUrl: _selectedImageUrl,
                showThumbnails: false,
                showSingleCounter: false,
                cornerRadius: 24,
              ),
            ),
          SizedBox(height: widget.pageMode ? 10 : 14),
          if (widget.pageMode && !widget.wideLayout) facts,
          if (!widget.pageMode) ...[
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
          if (!widget.pageMode && _error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(otcommerceOrderError(context, _error!)),
                TextButton(
                  onPressed: _load,
                  child: Text(
                    tr(context, ru: 'Повторить загрузку', zh: '重新加载'),
                  ),
                ),
              ],
            ),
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
                        return _VariantChoice(
                          label: option.value.isEmpty
                              ? option.valueId
                              : option.value,
                          imageUrl: item.optionImageUrl(option),
                          selected: _selection[group.key] == option.valueId,
                          enabled: true,
                          onTap: () => _toggleOption(item, option),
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
                                          otcommerceQuantityLimit,
                                        );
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
                                otcommerceQuantityMaximum(stock)
                            ? null
                            : () => setState(() {
                                _quantity += item.orderQuantityStep ?? 1;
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
                            en: 'Available: $stock units',
                            be: 'Даступна: $stock шт.',
                            zh: '库存：$stock 件',
                          ),
                    style: TextStyle(color: context.appSecondaryInk),
                  ),
                  if (item.minOrderQuantity != null)
                    Text(
                      tr(
                        context,
                        ru: 'Минимум ${item.minOrderQuantity} шт.',
                        en: 'Minimum ${item.minOrderQuantity} units',
                        be: 'Мінімум ${item.minOrderQuantity} шт.',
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
                            en: '${tier.minQuantity} - ${otcommercePrice(context, tier.priceCny)}',
                            be: 'Ад ${tier.minQuantity} шт. - ${otcommercePrice(context, tier.priceCny)}',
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
          if (widget.pageMode) ...[
            if (!widget.wideLayout && _product != null) supplement,
          ] else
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
    if (widget.pageMode) {
      final buttonBottom =
          storeNavigationInset(context) + (widget.wideLayout ? 19 : 12);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            bottom: buttonBottom,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: details),
                const SizedBox(height: 8),
                if (widget.wideLayout)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FractionallySizedBox(
                      widthFactor: .373,
                      child: purchaseBar,
                    ),
                  )
                else
                  purchaseBar,
              ],
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ColoredBox(
              color: CargoDesign(context).background,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: galleryActions,
              ),
            ),
          ),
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
                  onPressed: _savingFavorite
                      ? null
                      : () => _favorite(item, favorite),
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
