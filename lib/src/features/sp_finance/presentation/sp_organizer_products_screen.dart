import '../../../core/network/api_client.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_search_field.dart';
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import 'sp_procurement_widgets.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/utils/error_utils.dart';
import '../data/sp_organizer_models.dart';
import '../data/sp_organizer_provider.dart';
import '../data/sp_v2_provider.dart';
import 'sp_barcode_scanner_sheet.dart';
import 'sp_catalog_categories.dart';
import 'sp_catalog_export.dart';
import 'sp_workflow_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import 'sp_finance_ui.dart';
import 'sp_organizer_navigation.dart';

class SpOrganizerProductsScreen extends ConsumerStatefulWidget {
  final bool embedded;

  const SpOrganizerProductsScreen({super.key, this.embedded = false});

  @override
  ConsumerState<SpOrganizerProductsScreen> createState() =>
      _SpOrganizerProductsScreenState();
}

class _SpOrganizerProductsScreenState
    extends ConsumerState<SpOrganizerProductsScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _loadScheduled = true;
  final Set<int> _busyProductIds = <int>{};
  bool _productSheetPending = false;
  String? _categoryName;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final capabilities = await ref.read(
        spOrganizerCapabilitiesProvider.future,
      );
      if (!mounted) return;
      setState(() => _loadScheduled = false);
      if (!capabilities.products) return;
      await ref.read(spOrganizerProductsControllerProvider.notifier).load();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final capabilitiesAsync = ref.watch(spOrganizerCapabilitiesProvider);
    final state = ref.watch(spOrganizerProductsControllerProvider);
    final bottomPad = AppLayout.bottomScrollPadding(context);

    return Stack(
      children: [
        AppRefreshIndicator(
          onRefresh: () async {
            final capabilities = capabilitiesAsync.asData?.value;
            if (capabilities?.products != true) return;
            await ref
                .read(spOrganizerProductsControllerProvider.notifier)
                .load();
          },
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              widget.embedded ? 17 : cargoProfilePagePadding(context).top,
              16,
              bottomPad + 20,
            ),
            children: [
              if (!widget.embedded) ...[
                SpPageHeader(
                  title: tr(context, ru: 'Каталог товаров', zh: '商品目录'),
                  fallbackRoute: '/sp-finance',
                ),
                const SizedBox(height: 12),
              ],
              capabilitiesAsync.when(
                loading: () => const AppSkeleton(kind: SkeletonKind.row),
                error: (_, _) => _ProductsUnavailableCard(
                  title: tr(
                    context,
                    ru: 'Каталог временно недоступен',
                    zh: '商品目录暂不可用',
                  ),
                  message: tr(
                    context,
                    ru: 'Основные совместные покупки продолжают работать.',
                    zh: '现有拼团功能仍可正常使用。',
                  ),
                ),
                data: (capabilities) {
                  if (!capabilities.products) {
                    return _ProductsUnavailableCard(
                      title: tr(
                        context,
                        ru: 'Каталог пока не включён',
                        zh: '商品目录尚未启用',
                      ),
                      message: tr(
                        context,
                        ru: 'Новая функция выключена на сервере. Данные текущих СП не изменяются.',
                        zh: '服务器尚未启用此功能，现有拼团数据不会改变。',
                      ),
                    );
                  }
                  return _buildEnabledContent(context, capabilities, state);
                },
              ),
            ],
          ),
        ),
        ScrollToTopButton(controller: _scrollController),
      ],
    );
  }

  Widget _buildEnabledContent(
    BuildContext context,
    SpOrganizerCapabilities capabilities,
    SpOrganizerProductsState state,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.embedded) ...[
          _ProductsHero(total: state.total),
          const SizedBox(height: 12),
          SpOrganizerNavigation(
            capabilities: capabilities,
            selected: SpOrganizerSection.products,
          ),
          const SizedBox(height: 12),
        ],
        if (widget.embedded)
          _catalogControls(context, state)
        else
          _ProductsToolbar(
            controller: _searchController,
            includeArchived: state.includeArchived,
            isLoading: state.isLoading,
            onChanged: _onSearchChanged,
            onArchivedChanged: (value) {
              ref
                  .read(spOrganizerProductsControllerProvider.notifier)
                  .setIncludeArchived(value);
            },
            onCreate: _showProductSheet,
          ),
        const SizedBox(height: 14),
        if (state.error != null && state.products.isEmpty)
          EmptyState(
            icon: Icons.error_outline_rounded,
            title: tr(context, ru: 'Не удалось загрузить товары', zh: '无法加载商品'),
            message: state.error!,
          )
        else if ((_loadScheduled || state.isLoading) && state.products.isEmpty)
          const AppSkeleton(kind: SkeletonKind.row)
        else if (state.products.isEmpty)
          _ProductsEmptyCard(onCreate: _showProductSheet)
        else ...[
          if (widget.embedded && !state.includeArchived)
            CargoProfileCard(
              children: [
                for (final (index, product) in state.products.indexed) ...[
                  if (index > 0) const CargoProfileDivider(),
                  SpWorkflowRow(
                    title: product.title,
                    subtitle: [
                      product.categoryName ??
                          tr(context, ru: 'Без категории', zh: '未分类'),
                      if (product.marketplaceCode case final sku?
                          when sku.isNotEmpty)
                        tr(
                          context,
                          ru: 'Арт. $sku',
                          be: 'Арт. $sku',
                          en: 'Art. $sku',
                          zh: '货号 $sku',
                        ),
                    ].join(' · '),
                    icon: 'procurementPhoto',
                    leading: product.imageUrl == null
                        ? null
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: SizedBox.square(
                              dimension: 46,
                              child: AppCachedMediaImage(
                                url: product.imageUrl!,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                    onTap: () =>
                        context.push('/sp-finance/products/${product.id}'),
                  ),
                ],
              ],
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final desktop = constraints.maxWidth >= 760;
                final cardWidth = desktop
                    ? (constraints.maxWidth - 12) / 2
                    : constraints.maxWidth;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: state.products
                      .map(
                        (product) => SizedBox(
                          width: cardWidth,
                          child: _ProductCard(
                            product: product,
                            onOpen: () => context.push(
                              '/sp-finance/products/${product.id}',
                            ),
                            onEdit: () => _showProductSheet(product: product),
                            onArchive: product.isArchived
                                ? () => _restoreProduct(product)
                                : () => _archiveProduct(product),
                          ),
                        ),
                      )
                      .toList(growable: false),
                );
              },
            ),
          if (state.hasMore) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: state.isLoadingMore
                  ? null
                  : () => ref
                        .read(spOrganizerProductsControllerProvider.notifier)
                        .loadMore(),
              icon: state.isLoadingMore
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded),
              label: Text(tr(context, ru: 'Показать ещё', zh: '加载更多')),
            ),
          ],
        ],
        if (widget.embedded)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => ref
                  .read(spOrganizerProductsControllerProvider.notifier)
                  .setIncludeArchived(!state.includeArchived),
              child: Text(
                state.includeArchived
                    ? tr(context, ru: 'Скрыть архивные', zh: '隐藏已归档商品')
                    : tr(context, ru: 'Показать архивные', zh: '显示已归档商品'),
              ),
            ),
          ),
      ],
    );
  }

  Widget _catalogControls(
    BuildContext context,
    SpOrganizerProductsState state,
  ) {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final repository = ref.read(spOrganizerRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 9,
          children: [
            Expanded(
              child: AppSearchField(
                controller: _searchController,
                hintText: label('Название или артикул', '名称或货号'),
                onChanged: _onSearchChanged,
              ),
            ),
            SpFinanceHeaderActionButton(
              tooltip: label('Категории', '类别'),
              onTap: () async {
                final result = await showSpCatalogCategories(
                  context,
                  repository,
                  selected: state.category,
                  filter: true,
                );
                if (!mounted || result == null) return;
                setState(() => _categoryName = result.name);
                await ref
                    .read(spOrganizerProductsControllerProvider.notifier)
                    .setCategory(result.value);
              },
              child: CargoIcon(
                'procurementFilter',
                width: 18,
                color: state.category == null
                    ? CargoDesign(context).ink
                    : CargoDesign(context).accent,
              ),
            ),
          ],
        ),
        if (state.category != null)
          SpWorkflowRow(
            title: _categoryName ?? label('Выбранная категория', '所选类别'),
            icon: 'procurementFilter',
            onTap: () => ref
                .read(spOrganizerProductsControllerProvider.notifier)
                .setCategory(null),
          ),
        Row(
          spacing: 9,
          children: [
            Expanded(
              child: SpWorkflowButton(
                label('Новый товар', '新商品'),
                icon: 'sp22Plus',
                onPressed: _showProductSheet,
              ),
            ),
            SpWorkflowButton(
              'Excel',
              outline: true,
              icon: 'procurementBlank',
              onPressed: () => showSpCatalogExport(
                context,
                repository,
                ref.read(apiClientProvider),
                category: state.category,
                categoryName:
                    _categoryName ?? label('Результаты поиска', '搜索结果'),
                query: state.query,
                filteredCount: state.total,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      ref.read(spOrganizerProductsControllerProvider.notifier).search(value);
    });
  }

  Future<void> _showProductSheet({SpOrganizerProduct? product}) async {
    if (_productSheetPending) return;
    _productSheetPending = true;
    try {
      final saved = await showSpFinanceModalSheet<bool>(
        context: context,
        builder: (context) => _ProductEditorSheet(product: product),
      );
      if (!mounted || saved != true) return;
      AppToast.show(
        context,
        product == null
            ? tr(context, ru: 'Товар добавлен', zh: '商品已添加')
            : tr(context, ru: 'Товар обновлён', zh: '商品已更新'),
      );
    } finally {
      _productSheetPending = false;
    }
  }

  Future<void> _archiveProduct(SpOrganizerProduct product) async {
    if (_busyProductIds.contains(product.id)) return;
    setState(() => _busyProductIds.add(product.id));
    try {
      final confirmed = await showSpFinanceConfirmationSheet(
        context: context,
        icon: Icons.archive_rounded,
        title: tr(context, ru: 'Перенести товар в архив?', zh: '将商品归档？'),
        message: tr(
          context,
          ru: '«${product.title}» останется в базе и его можно будет восстановить.',
          en: '"${product.title}" will remain in the base and can be restored.',
          be: '«${product.title}» застанецца ў базе, яго можна будзе аднавіць.',
          zh: '“${product.title}”仍会保留在数据库中，并可随时恢复。',
        ),
        confirmLabel: tr(context, ru: 'В архив', zh: '归档'),
        cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
      );
      if (!mounted || confirmed != true) return;
      await ref
          .read(spOrganizerProductsControllerProvider.notifier)
          .archiveProduct(product.id);
      if (!mounted) return;
      AppToast.show(
        context,
        tr(context, ru: 'Товар перенесён в архив', zh: '商品已归档'),
      );
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) setState(() => _busyProductIds.remove(product.id));
    }
  }

  Future<void> _restoreProduct(SpOrganizerProduct product) async {
    if (_busyProductIds.contains(product.id)) return;
    setState(() => _busyProductIds.add(product.id));
    try {
      await ref
          .read(spOrganizerProductsControllerProvider.notifier)
          .restoreProduct(product.id);
      if (!mounted) return;
      AppToast.show(
        context,
        tr(context, ru: 'Товар восстановлен', zh: '商品已恢复'),
      );
    } catch (error) {
      if (!mounted) return;
      _showError(error);
    } finally {
      if (mounted) setState(() => _busyProductIds.remove(product.id));
    }
  }

  void _showError(Object error) {
    AppToast.show(
      context,
      ErrorUtils.getErrorInfo(error).getMessage(context),
      isError: true,
    );
  }
}

class _ProductsHero extends StatelessWidget {
  final int total;

  const _ProductsHero({required this.total});

  @override
  Widget build(BuildContext context) {
    return SpAnimatedHeroSurface(
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: const Icon(
              Icons.inventory_2_rounded,
              color: Colors.white,
              size: 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(context, ru: 'Товары организатора', zh: '团长商品'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Gilroy',
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  tr(
                    context,
                    ru: 'Повторно используйте карточки товаров в новых закупках.',
                    zh: '在新的拼团中重复使用商品卡片。',
                  ),
                  style: TextStyle(
                    color: context.appSurface(const Color(0xE6FFFFFF)),
                    fontFamily: 'Gilroy',
                    fontSize: 13,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                SpHeroChip(
                  icon: Icons.inventory_rounded,
                  label: tr(
                    context,
                    ru: '$total товаров',
                    en: '$total goods',
                    be: '$total тавараў',
                    zh: '$total 件商品',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductsToolbar extends StatelessWidget {
  final TextEditingController controller;
  final bool includeArchived;
  final bool isLoading;
  final ValueChanged<String> onChanged;
  final ValueChanged<bool> onArchivedChanged;
  final VoidCallback onCreate;

  const _ProductsToolbar({
    required this.controller,
    required this.includeArchived,
    required this.isLoading,
    required this.onChanged,
    required this.onArchivedChanged,
    required this.onCreate,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                tr(context, ru: 'Каталог товаров', zh: '商品目录'),
                style: SpFinanceUi.sectionTitleStyle(context),
              ),
            ),
            Semantics(
              button: true,
              label: tr(context, ru: 'Добавить товар', zh: '添加商品'),
              child: Tooltip(
                excludeFromSemantics: true,
                message: tr(context, ru: 'Добавить товар', zh: '添加商品'),
                child: OutlinedButton.icon(
                  onPressed: isLoading ? null : onCreate,
                  style: procurementOutline(
                    context,
                    height: 42,
                    size: 13,
                    radius: 10,
                  ),
                  icon: CargoIcon(
                    'procurementPlus',
                    width: 17,
                    height: 17,
                    color: design.ink,
                  ),
                  label: Text(tr(context, ru: 'Добавить', zh: '添加')),
                ),
              ),
            ),
          ],
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: AppSearchField(
                controller: controller,
                onChanged: onChanged,
                textInputAction: TextInputAction.search,
                hintText: tr(
                  context,
                  ru: 'Название, артикул или ссылка',
                  zh: '名称、货号或链接',
                ),
                cargo: true,
                height: 46,
                radius: 11,
                cargoIcon: 'procurementSearch',
                prefixWidth: 36,
              ),
            ),
            SpFinanceHeaderActionButton(
              tooltip: tr(context, ru: 'Фильтры каталога', zh: '目录筛选'),
              onTap: () async {
                final result = await showSpChoice(
                  context,
                  title: tr(context, ru: 'Фильтры каталога', zh: '目录筛选'),
                  options: [
                    (false, tr(context, ru: 'Активные', zh: '活跃')),
                    (true, tr(context, ru: 'Включая архив', zh: '包括归档')),
                  ],
                  selected: includeArchived,
                );
                if (context.mounted && result != null) {
                  onArchivedChanged(result.$1);
                }
              },
              child: CargoIcon(
                'procurementFilter',
                width: 20,
                height: 20,
                color: design.ink,
              ),
            ),
          ],
        ),
        CargoProfileCard(
          children: [
            SwitchListTile.adaptive(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              dense: true,
              value: includeArchived,
              activeTrackColor: design.accent,
              onChanged: isLoading ? null : onArchivedChanged,
              title: Text(
                tr(context, ru: 'Показывать архив', zh: '显示归档'),
                style: design.text(14, FontWeight.w700, lineHeight: 19),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  final SpOrganizerProduct product;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onArchive;

  const _ProductCard({
    required this.product,
    required this.onOpen,
    required this.onEdit,
    required this.onArchive,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final subtitle = [
      if (product.marketplaceCode case final code?) code,
      if (product.barcode case final barcode?)
        tr(
          context,
          ru: 'артикул $barcode',
          en: 'articular $barcode',
          be: 'артыкул $barcode',
          zh: '货号 $barcode',
        ),
      if (product.isArchived) label('В архиве', '已归档'),
    ].join(' · ');
    return ProcurementTicket(
      title: product.title,
      subtitle: subtitle,
      leading: SizedBox.square(
        dimension: 52,
        child: Material(
          color: design.inset,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: design.border),
          ),
          child: product.imageUrl == null
              ? Center(
                  child: CargoIcon(
                    'procurementPhoto',
                    width: 20,
                    height: 20,
                    color: design.secondary,
                  ),
                )
              : AppCachedMediaImage(url: product.imageUrl!, fit: BoxFit.cover),
        ),
      ),
      trailing: PopupMenuButton<int>(
        tooltip: label('Действия с товаром', '商品操作'),
        padding: EdgeInsets.zero,
        color: design.surface,
        icon: CargoIcon(
          'procurementMore',
          width: 19,
          height: 19,
          color: design.ink,
        ),
        onSelected: (action) => action == 0 ? onEdit() : onArchive(),
        itemBuilder: (context) => [
          if (!product.isArchived)
            PopupMenuItem(value: 0, child: Text(label('Изменить', '编辑'))),
          PopupMenuItem(
            value: 1,
            child: Text(
              product.isArchived
                  ? label('Восстановить', '恢复')
                  : label('В архив', '归档'),
            ),
          ),
        ],
      ),
      metrics: [
        (label('Позиции в закупках', '采购中的商品'), '${product.itemsCount}'),
        (label('Последняя цена', '最近价格'), '—'),
      ],
      onOpen: onOpen,
    );
  }
}

class _ProductsEmptyCard extends StatelessWidget {
  final VoidCallback onCreate;

  const _ProductsEmptyCard({required this.onCreate});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        children: [
          Icon(Icons.inventory_2_outlined, color: context.brandInk, size: 40),
          const SizedBox(height: 12),
          Text(
            tr(context, ru: 'Каталог пока пуст', zh: '商品目录为空'),
            textAlign: TextAlign.center,
            style: SpFinanceUi.sectionTitleStyle(context),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              context,
              ru: 'Добавьте товар один раз, чтобы использовать его в следующих закупках.',
              zh: '添加一次商品，即可在之后的拼团中重复使用。',
            ),
            textAlign: TextAlign.center,
            style: SpFinanceUi.labelStyle(context),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded),
            label: Text(tr(context, ru: 'Добавить товар', zh: '添加商品')),
          ),
        ],
      ),
    );
  }
}

class _ProductsUnavailableCard extends StatelessWidget {
  final String title;
  final String message;

  const _ProductsUnavailableCard({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        children: [
          Icon(Icons.lock_clock_rounded, color: context.brandInk, size: 40),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: SpFinanceUi.sectionTitleStyle(context),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: SpFinanceUi.labelStyle(context),
          ),
        ],
      ),
    );
  }
}

Future<bool?> showSpCatalogProductEditor(
  BuildContext context,
  SpOrganizerProduct product,
) => showSpFinanceModalSheet<bool>(
  context: context,
  builder: (_) => _ProductEditorSheet(product: product),
);

class _ProductEditorSheet extends ConsumerStatefulWidget {
  final SpOrganizerProduct? product;

  const _ProductEditorSheet({this.product});

  @override
  ConsumerState<_ProductEditorSheet> createState() =>
      _ProductEditorSheetState();
}

class _ProductEditorSheetState extends ConsumerState<_ProductEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _sourceUrlController;
  late final TextEditingController _marketplaceController;
  late final TextEditingController _barcodeController;
  late final TextEditingController _descriptionController;
  _PickedProductImage? _pickedPhoto;
  _PickedProductImage? _pickedQr;
  SpCatalogCategory? _category;
  bool _removePhoto = false;
  bool _saving = false;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    final category = product?.categoryId;
    if (category != null) {
      _category = (value: '$category', name: product?.categoryName ?? '');
    }
    _titleController = TextEditingController(text: product?.title);
    _sourceUrlController = TextEditingController(text: product?.sourceUrl);
    _marketplaceController = TextEditingController(
      text: product?.marketplaceCode,
    );
    _barcodeController = TextEditingController(text: product?.barcode);
    _descriptionController = TextEditingController(text: product?.description);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _sourceUrlController.dispose();
    _marketplaceController.dispose();
    _barcodeController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isCreating = widget.product == null;
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return UnsavedFormGuard(
      controllers: [
        _titleController,
        _sourceUrlController,
        _marketplaceController,
        _barcodeController,
        _descriptionController,
      ],
      extraState:
          '${_pickedPhoto?.hashCode}:${_pickedQr?.hashCode}:${_category?.value}:$_removePhoto',
      isBusy: _saving,
      child: SpFinanceModalSurface(
        icon: isCreating ? Icons.add_box_rounded : Icons.edit_note_rounded,
        title: isCreating
            ? label('Новый товар', '新商品')
            : label('Изменить товар', '编辑商品'),
        maxHeightFactor: 0.96,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                ProcurementField(
                  controller: _titleController,
                  label: label('Название товара', '商品名称'),
                  validator: (value) => value?.trim().isNotEmpty == true
                      ? null
                      : label('Введите название товара', '请输入商品名称'),
                ),
                _ProductImagePickerCard(
                  key: const Key('sp-product-main-photo'),
                  isQr: false,
                  title:
                      _pickedPhoto == null &&
                          (_removePhoto || widget.product?.imageUrl == null)
                      ? label('Добавить фото', '添加照片')
                      : label('Фото товара', '商品图片'),
                  existingUrl: _removePhoto ? null : widget.product?.imageUrl,
                  picked: _pickedPhoto,
                  onPick: _pickPrimaryImage,
                  onClearPicked: _pickedPhoto == null
                      ? null
                      : () => setState(() => _pickedPhoto = null),
                ),
                CargoProfileCard(
                  children: [
                    SpWorkflowRow(
                      title: label('Категория', '类别'),
                      subtitle:
                          _category?.name ?? label('Без категории', '未分类'),
                      icon: 'procurementFilter',
                      onTap: () async {
                        final result = await showSpCatalogCategories(
                          context,
                          ref.read(spOrganizerRepositoryProvider),
                          selected: _category?.value,
                          filter: false,
                        );
                        if (mounted && result != null) {
                          setState(() => _category = result);
                        }
                      },
                    ),
                  ],
                ),
                ProcurementField(
                  controller: _marketplaceController,
                  label: label('Артикул', '货号'),
                ),
                ProcurementField(
                  controller: _barcodeController,
                  label: label('Штрихкод', '条形码'),
                  hint: label('Необязательно', '可选'),
                  suffix: IconButton(
                    key: const ValueKey('sp-product-barcode-scan-button'),
                    tooltip: label('Сканировать штрихкод', '扫描条形码'),
                    onPressed: _scanBarcode,
                    icon: Icon(
                      Icons.qr_code_scanner_rounded,
                      color: design.ink,
                      size: 18,
                    ),
                  ),
                ),
                CargoProfileCard(
                  children: [
                    ExpansionTile(
                      title: Text(
                        label('Описание и QR-код', '描述与二维码'),
                        style: design.text(14, FontWeight.w700, lineHeight: 19),
                      ),
                      shape: const Border(),
                      collapsedShape: const Border(),
                      minTileHeight: 38,
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [
                        ProcurementField(
                          controller: _sourceUrlController,
                          label: label('Ссылка на товар', '商品链接'),
                          keyboardType: TextInputType.url,
                          suffix: const Icon(Icons.link_rounded, size: 17),
                        ),
                        const SizedBox(height: 12),
                        ProcurementField(
                          controller: _descriptionController,
                          label: label('Описание', '描述'),
                          maxLines: 4,
                        ),
                        const SizedBox(height: 12),
                        _ProductImagePickerCard(
                          key: const Key('sp-product-qr-photo'),
                          isQr: true,
                          title: label('QR-код', '二维码'),
                          existingUrl: widget.product?.qrImageUrl,
                          picked: _pickedQr,
                          onPick: () => _pickImage(isQr: true),
                          onClearPicked: _pickedQr == null
                              ? null
                              : () => setState(() => _pickedQr = null),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (_saveError case final message?)
              Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: TextStyle(color: cargoProfileDanger(context)),
                ),
              ),
            ProcurementActions(
              cancelLabel: label('Отмена', '取消'),
              confirmLabel: _saving
                  ? label('Сохраняем…', '正在保存…')
                  : isCreating
                  ? label('Добавить товар', '添加商品')
                  : label('Сохранить', '保存'),
              onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
              onConfirm: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final mediaUrls = <String>[];
    var qrImageUrl = widget.product?.qrImageUrl;
    var writingProduct = false;
    try {
      if (_pickedPhoto case final image?) {
        final uploaded = await _uploadProductImage(image);
        if (!mounted) return;
        mediaUrls.add(uploaded);
      }
      if (_pickedQr case final image?) {
        qrImageUrl = await _uploadProductImage(image);
        if (!mounted) return;
      }
      final input = SpOrganizerProductInput(
        title: _titleController.text.trim(),
        sourceUrl: _sourceUrlController.text.trim(),
        marketplaceCode: _marketplaceController.text.trim(),
        barcode: _barcodeController.text.trim(),
        qrImageUrl: qrImageUrl,
        description: _descriptionController.text.trim(),
        mediaUrls: mediaUrls,
        categoryId: int.tryParse(_category?.value ?? ''),
        updateCategory: true,
        removePrimaryPhoto: _removePhoto && _pickedPhoto == null,
      );
      writingProduct = true;
      final controller = ref.read(
        spOrganizerProductsControllerProvider.notifier,
      );
      if (widget.product == null) {
        await controller.createProduct(input);
      } else {
        await controller.updateProduct(widget.product!.id, input);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final detail = ErrorUtils.getErrorInfo(error).getMessage(context);
      setState(() {
        _saveError = writingProduct
            ? detail
            : tr(
                context,
                ru: 'Не удалось загрузить изображение. $detail',
                en: 'Unable to download image. $detail',
                be: 'Немагчыма загрузіць малюнак. $detail',
                zh: '无法上传图片。$detail',
              );
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _scanBarcode() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final scannedCode = await showSpBarcodeScannerSheet(context);
    if (!mounted || scannedCode == null) return;

    final normalizedCode = scannedCode.trim();
    if (normalizedCode.isEmpty) return;
    _barcodeController.value = TextEditingValue(
      text: normalizedCode,
      selection: TextSelection.collapsed(offset: normalizedCode.length),
    );
  }

  Future<void> _pickPrimaryImage() async {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final action = await showSpFinanceModalSheet<String>(
      context: context,
      builder: (sheet) => CargoProfileSheet(
        title: label('Фото товара', '商品图片'),
        child: CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: label('Выбрать из галереи', '从相册选择'),
              icon: 'procurementPhoto',
              onTap: () => Navigator.of(sheet).pop('gallery'),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: label('Сделать фото', '拍照'),
              icon: 'sp22Scanner',
              onTap: () => Navigator.of(sheet).pop('camera'),
            ),
            if (_pickedPhoto != null ||
                (!_removePhoto && widget.product?.imageUrl != null)) ...[
              const CargoProfileDivider(),
              SpWorkflowRow(
                title: label('Удалить фото', '删除图片'),
                icon: 'procurementPhoto',
                onTap: () => Navigator.of(sheet).pop('remove'),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'remove') {
      setState(() {
        _pickedPhoto = null;
        _removePhoto = true;
      });
    } else {
      await _pickImage(
        isQr: false,
        source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
    }
  }

  Future<void> _pickImage({
    required bool isQr,
    ImageSource source = ImageSource.gallery,
  }) async {
    try {
      final file = await ImagePicker().pickImage(source: source);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      const maxSize = 20 * 1024 * 1024;
      if (bytes.isEmpty || bytes.length > maxSize) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                ru: 'Изображение должно быть не больше 20 МБ',
                zh: '图片大小不能超过 20 MB',
              ),
            ),
          ),
        );
        return;
      }
      final mimeType = _productImageMimeType(file);
      if (!_allowedProductImageTypes.contains(mimeType)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                ru: 'Поддерживаются JPEG, PNG, WebP и HEIC',
                zh: '支持 JPEG、PNG、WebP 和 HEIC',
              ),
            ),
          ),
        );
        return;
      }
      final image = _PickedProductImage(
        bytes: bytes,
        fileName: file.name,
        mimeType: mimeType,
      );
      setState(() {
        if (isQr) {
          _pickedQr = image;
        } else {
          _pickedPhoto = image;
        }
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    }
  }

  Future<String> _uploadProductImage(_PickedProductImage image) async {
    final url = await ref
        .read(spV2RepositoryProvider)
        .uploadMedia(
          bytes: image.bytes,
          fileName: image.fileName,
          mimeType: image.mimeType,
          type: 'sp-v2-product',
        );
    if (url == null || url.trim().isEmpty) {
      throw StateError('server returned an empty image URL');
    }
    return url;
  }
}

const _allowedProductImageTypes = {
  'image/jpeg',
  'image/png',
  'image/webp',
  'image/heic',
  'image/heif',
};

String _productImageMimeType(XFile file) {
  final explicit = file.mimeType?.trim().toLowerCase();
  if (explicit != null && explicit.isNotEmpty) return explicit;
  final name = file.name.toLowerCase();
  if (name.endsWith('.png')) return 'image/png';
  if (name.endsWith('.webp')) return 'image/webp';
  if (name.endsWith('.heic')) return 'image/heic';
  if (name.endsWith('.heif')) return 'image/heif';
  return 'image/jpeg';
}

class _PickedProductImage {
  final Uint8List bytes;
  final String fileName;
  final String mimeType;

  const _PickedProductImage({
    required this.bytes,
    required this.fileName,
    required this.mimeType,
  });
}

class _ProductImagePickerCard extends StatelessWidget {
  const _ProductImagePickerCard({
    super.key,
    required this.isQr,
    required this.title,
    required this.existingUrl,
    required this.picked,
    required this.onPick,
    required this.onClearPicked,
  });

  final bool isQr;
  final String title;
  final String? existingUrl;
  final _PickedProductImage? picked;
  final VoidCallback onPick;
  final VoidCallback? onClearPicked;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final formats = tr(
      context,
      ru: 'JPEG, PNG, WebP, HEIC · до 20 МБ',
      zh: 'JPEG、PNG、WebP、HEIC · 最大 20 MB',
    );
    return CargoProfileCard(
      children: [
        Semantics(
          button: true,
          hint: formats,
          child: InkWell(
            onTap: onPick,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                spacing: 10,
                children: [
                  if (picked != null || existingUrl?.isNotEmpty == true)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: SizedBox.square(
                        dimension: 34,
                        child: picked != null
                            ? Image.memory(picked!.bytes, fit: BoxFit.cover)
                            : AppCachedMediaImage(
                                url: existingUrl!,
                                fit: BoxFit.cover,
                              ),
                      ),
                    )
                  else if (isQr)
                    SizedBox.square(
                      dimension: 34,
                      child: Icon(
                        Icons.qr_code_2_rounded,
                        color: design.ink,
                        size: 20,
                      ),
                    )
                  else
                    const CargoProfileIcon('procurementPhoto'),
                  Expanded(
                    child: Text(
                      title,
                      style: design.text(15, FontWeight.w800, lineHeight: 20),
                    ),
                  ),
                  if (onClearPicked != null)
                    IconButton(
                      tooltip: tr(context, ru: 'Отменить выбор', zh: '取消选择'),
                      onPressed: onClearPicked,
                      icon: Icon(
                        Icons.undo_rounded,
                        size: 18,
                        color: design.ink,
                      ),
                    )
                  else
                    Icon(Icons.chevron_right, color: design.ink, size: 18),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
