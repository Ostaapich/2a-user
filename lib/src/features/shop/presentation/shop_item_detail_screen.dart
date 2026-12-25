import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../otcommerce/presentation/otcommerce_store_design.dart';
import '../../../core/ui/tutorial_card.dart';
import '../data/purchase_provider.dart';
import '../data/shop_availability_provider.dart';
import '../data/shop_provider.dart';
import '../domain/marketplace.dart';
import '../domain/shop_item_detail.dart';

class ShopItemDetailScreen extends ConsumerStatefulWidget {
  final String itemId;
  final Marketplace marketplace;

  const ShopItemDetailScreen({
    super.key,
    required this.itemId,
    required this.marketplace,
  });

  @override
  ConsumerState<ShopItemDetailScreen> createState() =>
      _ShopItemDetailScreenState();
}

class _ShopItemDetailScreenState extends ConsumerState<ShopItemDetailScreen> {
  int _currentImageIndex = 0;
  // pid -> vid
  final Map<String, String> _selectedConfigs = {};
  bool _initialized = false;
  int _quantity = 1;
  bool _isAddingToList = false;

  void _initDefaults(ShopItemDetail item) {
    if (_initialized) return;
    _initialized = true;
    _quantity = item.minOrderQuantity ?? 1;
    if (_quantity < 1) _quantity = 1;

    // Select first option for each configurator group
    for (final entry in item.configuratorGroups.entries) {
      if (entry.value.isNotEmpty) {
        final first = entry.value.first;
        _selectedConfigs[first.pid] = first.vid;
      }
    }
  }

  ConfiguredItem? _getSelectedConfiguredItem(ShopItemDetail item) {
    return item.findConfiguredItem(_selectedConfigs);
  }

  @override
  Widget build(BuildContext context) {
    final detailParams = ShopItemDetailParams(
      itemId: widget.itemId,
      marketplace: widget.marketplace,
    );
    final detailAsync = ref.watch(shopItemDetailProvider(detailParams));

    return detailAsync.when(
      data: (item) {
        if (item == null) {
          return _linkState(
            context,
            title: tr(context, ru: 'Товар не найден', zh: '未找到商品'),
            message: tr(
              context,
              ru: 'Проверьте ссылку на товар.',
              zh: '请检查商品链接。',
            ),
          );
        }
        _initDefaults(item);
        return TutorialScreenWrapper(
          screenKey: 'shop_item_detail',
          steps: [
            TutorialStep(
              icon: Icons.info_outline_rounded,
              title: tr(
                context,
                ru: 'О товаре',
                en: 'The commodity',
                be: 'Пра тавар',
                zh: '初级商品',
              ),
              description: tr(
                context,
                ru: 'Здесь показана подробная информация о товаре: фото, название, характеристики и описание.',
                en: 'This shows the details of the item: photo, name, characteristics and description.',
                be: 'Тут паказана падрабязная інфармацыя пра тавар: фота, назва, характарыстыкі і апісанне.',
                zh: '此表显示项目的细节:照片、姓名、特征和说明。',
              ),
            ),
            TutorialStep(
              icon: Icons.tune_rounded,
              title: tr(
                context,
                ru: 'Выбор вариации',
                en: 'Choice of variation',
                be: 'Выбар варыяцыі',
                zh: '变化的选择',
              ),
              description: tr(
                context,
                ru: 'Если у товара есть цвет, размер или другие параметры — выберите нужный вариант, нажав на него.',
                en: 'Tap the color, size or other option you want.',
                be: 'Націсніце на патрэбны колер, памер або іншы параметр тавару.',
                zh: '点击选择所需的颜色、尺寸或其他规格。',
              ),
            ),
            TutorialStep(
              icon: Icons.remove_circle_outline_rounded,
              title: tr(
                context,
                ru: 'Количество',
                en: 'Quantity',
                be: 'Колькасць',
                zh: '终止原因 原因 终止原因',
              ),
              description: tr(
                context,
                ru: 'Используйте кнопки «−» и «+» внизу экрана, чтобы указать нужное количество товара.',
                en: 'Use − and + at the bottom to set the quantity.',
                be: 'Змяніце колькасць тавару кнопкамі «−» і «+» унізе экрана.',
                zh: '使用屏幕下方的“−”和“+”调整商品数量。',
              ),
            ),
            TutorialStep(
              icon: Icons.add_shopping_cart_rounded,
              title: tr(
                context,
                ru: 'В список выкупа',
                en: 'To the purchase list',
                be: 'У спіс выкупу',
                zh: '至采购清单',
              ),
              description: tr(
                context,
                ru: 'Нажмите кнопку «В список выкупа», чтобы добавить товар в текущую заявку на выкуп.',
                en: 'Press the purchase list button to add the item to the current purchase request.',
                be: 'Націсніце кнопку «У спіс выкупу», каб дадаць тавар у бягучую заяўку на выкуп.',
                zh: '按下购买列表按钮将项目添加到当前购买请求中 。',
              ),
            ),
          ],
          child: Stack(
            children: [
              _buildContent(context, item),
              _buildBottomBar(context, item),
            ],
          ),
        );
      },
      loading: () => _linkState(
        context,
        title: tr(context, ru: 'Загружаем товар…', zh: '正在加载商品…'),
        loading: true,
      ),
      error: (error, _) => _linkState(
        context,
        title: tr(
          context,
          ru: 'Не удалось проверить доступность',
          zh: '无法确认商品是否可用',
        ),
        message: ErrorUtils.getErrorInfo(error).getMessage(context),
        retry: () => ref.invalidate(shopItemDetailProvider(detailParams)),
      ),
    );
  }

  Widget _linkState(
    BuildContext context, {
    required String title,
    String? message,
    bool loading = false,
    VoidCallback? retry,
  }) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    children: [
      StorePageHeading(
        title: tr(
          context,
          ru: 'Каталог ${widget.marketplace.displayName}',
          be: 'Каталог ${widget.marketplace.displayName}',
          en: 'Catalogue ${widget.marketplace.displayName}',
          zh: '${widget.marketplace.displayName} 商品目录',
        ),
        back: _back(context),
      ),
      const SizedBox(height: 14),
      if (loading)
        AppSkeleton(kind: SkeletonKind.product, height: 510, label: title)
      else
        HelpStateCard(
          title: title,
          message: message,
          onRetry: retry,
          icon: 'procurementCatalog',
        ),
    ],
  );

  Widget _back(BuildContext context) => StoreBackButton(
    onPressed: () {
      final router = GoRouter.maybeOf(context);
      if (router == null) {
        Navigator.of(context).maybePop();
      } else if (router.canPop()) {
        router.pop();
      } else {
        router.go('/shop');
      }
    },
  );

  Widget _buildContent(BuildContext context, ShopItemDetail item) {
    final selectedSku = _getSelectedConfiguredItem(item);
    final displayPrice = selectedSku?.priceDisplay ?? item.priceDisplay;
    final strippedDescription = _stripHtml(item.description);
    final isPoizon = item.provider.toLowerCase() == 'poizon';

    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return ListView(
      padding: EdgeInsets.fromLTRB(0, 0, 0, 180 + bottomPad),
      children: [
        // Page title (like other screens)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: StorePageHeading(title: item.title, back: _back(context)),
        ),

        // 1. Image carousel
        _buildImageCarousel(context, item),

        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Original title (if different)
              if (item.originalTitle.isNotEmpty &&
                  item.originalTitle != item.title) ...[
                Text(
                  item.originalTitle,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade500,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 3. Configurator (variations)
              if (item.configuratorGroups.isNotEmpty)
                ...item.configuratorGroups.entries.map(
                  (entry) => _buildConfigSection(
                    context,
                    item,
                    entry.key,
                    entry.value,
                  ),
                ),

              // 4. Price (of selected SKU)
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    displayPrice,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: context.brandInk,
                    ),
                  ),
                  if (selectedSku != null && selectedSku.quantity > 0) ...[
                    const SizedBox(width: 12),
                    Text(
                      tr(
                        context,
                        ru: 'В наличии: ${selectedSku.quantity} шт.',
                        en: 'In stock: ${selectedSku.quantity} pcs',
                        be: 'У наяўнасці: ${selectedSku.quantity} шт.',
                        zh: '库存：${selectedSku.quantity} 件',
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ],
              ),

              // 5 & 6. Sales + Vendor rating / Volume
              const SizedBox(height: 16),
              _buildRatingsBlock(context, item),

              // 7. Info attributes (characteristics)
              if (item.infoAttributes.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildDivider(),
                const SizedBox(height: 16),
                Text(
                  tr(
                    context,
                    ru: 'Характеристики',
                    en: 'Characteristics',
                    be: 'Характарыстыкі',
                    zh: '特征',
                  ),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: context.appInk,
                  ),
                ),
                const SizedBox(height: 12),
                ...item.infoAttributes.map(_buildAttributeRow),
              ],

              // Description — hide for Poizon (always empty)
              if (!isPoizon && strippedDescription.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildDivider(),
                const SizedBox(height: 16),
                Text(
                  tr(
                    context,
                    ru: 'Описание',
                    en: 'Description',
                    be: 'Апісанне',
                    zh: '说明',
                  ),
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: context.appInk,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  strippedDescription,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade700,
                    height: 1.5,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, ShopItemDetail item) {
    final selectedSku = _getSelectedConfiguredItem(item);
    final displayPrice = selectedSku?.priceDisplay ?? item.priceDisplay;
    final minimumQuantity = (item.minOrderQuantity ?? 1) > 0
        ? item.minOrderQuantity ?? 1
        : 1;
    final availableQuantity = selectedSku?.quantity ?? item.quantity;
    final canDecrease = _quantity > minimumQuantity;
    final canIncrease =
        availableQuantity == null || _quantity < availableQuantity;
    final hasRequiredSku =
        item.configuratorGroups.isEmpty || selectedSku != null;
    final purchaseListAvailable =
        ref
            .watch(shopAvailabilityProvider)
            .asData
            ?.value
            .canUsePurchaseList(item.provider) ??
        false;
    final canAdd =
        purchaseListAvailable &&
        hasRequiredSku &&
        (availableQuantity == null || availableQuantity >= minimumQuantity);
    final bottomPad = WidePageHeaderScope.isVisible(context)
        ? 12.0
        : MediaQuery.paddingOf(context).bottom +
              72 +
              AppLayout.bottomBarBottomMarginFor(context);

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomPad,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: CargoDesign(context).box(radius: 15),
        child: Row(
          children: [
            // Price
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    displayPrice,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: context.brandInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  // Quantity selector
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: canDecrease
                            ? () => setState(() => _quantity--)
                            : null,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: canDecrease
                                ? Colors.grey.shade200
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.remove,
                            size: 16,
                            color: canDecrease
                                ? context.appInk
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          '$_quantity',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: context.appInk,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: canIncrease
                            ? () => setState(() => _quantity++)
                            : null,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: canIncrease
                                ? Colors.grey.shade200
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            Icons.add,
                            size: 16,
                            color: canIncrease
                                ? context.appInk
                                : Colors.grey.shade400,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Add to list button
            FilledButton.icon(
              onPressed: _isAddingToList || !canAdd
                  ? null
                  : () => _addToList(item),
              icon: _isAddingToList
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.add_shopping_cart, size: 20),
              label: Text(
                _isAddingToList
                    ? 'Добавляем...'
                    : purchaseListAvailable
                    ? 'В список выкупа'
                    : 'Выкуп готовится',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addToList(ShopItemDetail item) async {
    if (_isAddingToList) return;

    setState(() => _isAddingToList = true);

    try {
      final apiClient = ref.read(apiClientProvider);

      // 1. Get or create draft list
      int listId;
      final activeList = ref.read(activePurchaseListProvider).value;
      if (activeList != null) {
        listId = activeList.id;
      } else {
        final createResp = await apiClient.post('/shop/purchase-lists');
        if (createResp.statusCode != 200 || createResp.data == null) {
          throw Exception('Failed to create purchase list');
        }
        final data = createResp.data as Map<String, dynamic>;
        listId = (data['list'] as Map<String, dynamic>)['id'] as int;
      }

      final selectedSku = _getSelectedConfiguredItem(item);

      // 2. Backend reloads the selected provider and creates a trusted
      // price/SKU snapshot. Client-supplied price is never accepted.
      await apiClient.post(
        '/shop/purchase-lists/$listId/items',
        data: {
          'externalItemId': item.id,
          'provider': item.provider,
          'quantity': _quantity,
          'skuId': selectedSku?.id,
        },
      );

      // 3. Refresh providers
      ref.invalidate(activePurchaseListProvider);

      if (mounted) {
        AppToast.showFromSnackBar(
          context,
          SnackBar(
            content: Text(
              tr(
                context,
                ru: 'Добавлено в список выкупа',
                en: 'Added to purchase list',
                be: 'Дададзена ў спіс для выкупу',
                zh: '已加入采购清单',
              ),
            ),
            backgroundColor: context.brandPrimary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.showFromSnackBar(
          context,
          SnackBar(
            content: Text(ErrorUtils.getErrorInfo(e).getMessage(context)),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isAddingToList = false);
      }
    }
  }

  Widget _buildImageCarousel(BuildContext context, ShopItemDetail item) {
    final images = item.images.isNotEmpty
        ? item.images.map((img) => img.url).toList()
        : (item.mainImage.isNotEmpty ? [item.mainImage] : <String>[]);

    if (images.isEmpty) {
      return Container(
        height: 300,
        color: Colors.grey.shade100,
        child: Center(
          child: Icon(
            Icons.image_outlined,
            size: 64,
            color: Colors.grey.shade300,
          ),
        ),
      );
    }

    return SizedBox(
      height: 360,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: images.length,
            onPageChanged: (index) {
              setState(() => _currentImageIndex = index);
            },
            itemBuilder: (context, index) {
              return AuthenticatedCachedImage(
                imageUrl: images[index],
                fit: BoxFit.contain,
                placeholder: (_, _) => const ExcludeSemantics(
                  child: AppSkeleton(kind: SkeletonKind.bar, framed: false),
                ),
                errorWidget: (_, _, _) => Container(
                  color: Colors.grey.shade50,
                  child: const Icon(Icons.broken_image, size: 48),
                ),
              );
            },
          ),
          // Counter
          if (images.length > 1)
            Positioned(
              bottom: 12,
              right: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_currentImageIndex + 1}/${images.length}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          // Dots
          if (images.length > 1 && images.length <= 10)
            Positioned(
              bottom: 12,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  images.length,
                  (i) => Container(
                    width: i == _currentImageIndex ? 20 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: i == _currentImageIndex
                          ? context.brandPrimary
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildRatingsBlock(BuildContext context, ShopItemDetail item) {
    final isPoizon = item.provider.toLowerCase() == 'poizon';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Sales
          if (item.totalSales != null && item.totalSales! > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.shopping_bag_outlined,
                    size: 18,
                    color: context.brandInk,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tr(
                      context,
                      ru: '${item.totalSales} продаж',
                      en: '${item.totalSales} sales',
                      be: '${item.totalSales} продажаў',
                      zh: '${item.totalSales}销售',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.appInk,
                    ),
                  ),
                ],
              ),
            ),

          // Volume (purchase count) — shown for Poizon if no totalSales
          if (isPoizon &&
              (item.totalSales == null || item.totalSales == 0) &&
              item.volume != null &&
              item.volume! > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Icon(
                    Icons.shopping_bag_outlined,
                    size: 18,
                    color: context.brandInk,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    tr(
                      context,
                      ru: '${item.volume} покупок',
                      en: '${item.volume} purchases',
                      be: '${item.volume} пакупак',
                      zh: '${item.volume} 采购',
                    ),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: context.appInk,
                    ),
                  ),
                ],
              ),
            ),

          // Vendor
          if (item.vendorName.isNotEmpty)
            Row(
              children: [
                Icon(
                  CupertinoIcons.building_2_fill,
                  size: 18,
                  color: Colors.grey.shade600,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.vendorName,
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade700),
                  ),
                ),
                if (item.vendorScore != null && item.vendorScore! > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: Colors.amber.shade700,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${item.vendorScore}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.amber.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildConfigSection(
    BuildContext context,
    ShopItemDetail item,
    String propertyName,
    List<ItemAttribute> options,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            propertyName,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: context.appInk,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: options.map((attr) {
              final isSelected = _selectedConfigs[attr.pid] == attr.vid;
              final hasImage = attr.imageUrl.isNotEmpty;

              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedConfigs[attr.pid] = attr.vid;
                    final selectedSku = _getSelectedConfiguredItem(item);
                    final minimum = (item.minOrderQuantity ?? 1) > 0
                        ? item.minOrderQuantity ?? 1
                        : 1;
                    if (_quantity < minimum) _quantity = minimum;
                    if (selectedSku != null &&
                        selectedSku.quantity >= minimum &&
                        _quantity > selectedSku.quantity) {
                      _quantity = selectedSku.quantity;
                    }
                  });
                },
                child: Container(
                  constraints: const BoxConstraints(minWidth: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? context.brandPrimary.withValues(alpha: 0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? context.brandPrimary
                          : Colors.grey.shade300,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hasImage) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: AuthenticatedCachedImage(
                            imageUrl: attr.imageUrl,
                            width: 28,
                            height: 28,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          attr.value,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: isSelected
                                ? context.brandPrimary
                                : context.appInk,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAttributeRow(ItemAttribute attr) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              attr.propertyName,
              style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              attr.value,
              style: TextStyle(fontSize: 14, color: context.appInk),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(color: Colors.grey.shade200, height: 1);
  }

  /// Strip HTML tags for plain text display
  static String _stripHtml(String html) {
    return html
        .replaceAll(RegExp(r'<br\s*/?>'), '\n')
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .trim();
  }
}
