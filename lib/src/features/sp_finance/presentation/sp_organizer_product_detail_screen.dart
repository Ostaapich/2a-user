import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_search_field.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../help/presentation/help_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/utils/locale_text.dart';
import '../data/sp_organizer_models.dart';
import '../data/sp_organizer_provider.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import 'sp_finance_ui.dart';
import 'sp_organizer_purchase_kind.dart';
import 'sp_workflow_ui.dart';
import 'sp_workflow_customer.dart';
import 'sp_organizer_catalog_item_sheet.dart';
import 'sp_organizer_products_screen.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import '../../../core/network/api_config.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_viewer_screen.dart';

class SpOrganizerProductDetailScreen extends ConsumerStatefulWidget {
  final int productId;
  final bool compact;

  const SpOrganizerProductDetailScreen({
    super.key,
    required this.productId,
    this.compact = false,
  });

  @override
  ConsumerState<SpOrganizerProductDetailScreen> createState() =>
      _SpOrganizerProductDetailScreenState();
}

class _SpOrganizerProductDetailScreenState
    extends ConsumerState<SpOrganizerProductDetailScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  late SpOrganizerProductDetailQuery _query;
  bool _showHistory = false;

  @override
  void initState() {
    super.initState();
    _query = SpOrganizerProductDetailQuery(productId: widget.productId);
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
    final bottomPad = AppLayout.bottomScrollPadding(context);
    final compact = widget.compact && !_showHistory;

    return Stack(
      children: [
        AppRefreshIndicator(
          onRefresh: () async {
            ref.invalidate(spOrganizerProductDetailProvider(_query));
            await ref.read(spOrganizerProductDetailProvider(_query).future);
          },
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              16,
              cargoProfilePagePadding(context).top,
              16,
              bottomPad + 20,
            ),
            children: [
              SpPageHeader(
                title: compact
                    ? tr(context, ru: 'Товар', zh: '商品')
                    : tr(context, ru: 'Карточка товара', zh: '商品详情'),
                trailing: !widget.compact
                    ? null
                    : SpFinanceHeaderActionButton(
                        tooltip: _showHistory
                            ? tr(context, ru: 'Карточка товара', zh: '商品详情')
                            : tr(context, ru: 'Ещё', zh: '更多'),
                        onTap: _showHistory
                            ? () => setState(() => _showHistory = false)
                            : _showActions,
                        child: CargoIcon(
                          'sp22More',
                          width: 18,
                          color: CargoDesign(context).ink,
                        ),
                      ),
                fallbackRoute: '/sp-finance/products',
              ),
              const SizedBox(height: 17),
              capabilitiesAsync.when(
                loading: () => const AppSkeleton(kind: SkeletonKind.product),
                error: (_, _) => _ProductDetailUnavailable(
                  message: tr(
                    context,
                    ru: 'Каталог временно недоступен. Текущие СП продолжают работать.',
                    zh: '商品目录暂不可用，现有拼团仍可正常使用。',
                  ),
                ),
                data: (capabilities) {
                  if (!capabilities.products) {
                    return _ProductDetailUnavailable(
                      message: tr(
                        context,
                        ru: 'Карточка товара пока выключена на сервере.',
                        zh: '服务器尚未启用商品详情。',
                      ),
                    );
                  }
                  return _buildEnabledContent(context, capabilities);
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
  ) {
    final detailAsync = ref.watch(spOrganizerProductDetailProvider(_query));
    return detailAsync.when(
      loading: () => const AppSkeleton(kind: SkeletonKind.product),
      error: (error, _) => HelpStateCard(
        title: tr(context, ru: 'Карточка товара недоступна', zh: '商品详情不可用'),
        message: ErrorUtils.getErrorInfo(error).getMessage(context),
        onRetry: () => ref.invalidate(spOrganizerProductDetailProvider(_query)),
      ),
      data: (detail) => widget.compact && !_showHistory
          ? _compactContent(detail.product)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProductDetailHero(
                  product: detail.product,
                  summary: detail.summary,
                ),
                const SizedBox(height: 17),
                Text(
                  tr(context, ru: 'Информация о товаре', zh: '商品信息'),
                  style: SpFinanceUi.sectionTitleStyle(context),
                ),
                const SizedBox(height: 17),
                _ProductFactsCard(
                  product: detail.product,
                  onOpenSource: detail.product.sourceUrl == null
                      ? null
                      : () => _openSource(detail.product.sourceUrl!),
                ),
                const SizedBox(height: 12),
                _HistoryToolbar(
                  controller: _searchController,
                  query: _query,
                  detail: detail,
                  onSearchChanged: _onSearchChanged,
                  onScopeChanged: (scope) =>
                      _changeQuery(_query.copyWith(scope: scope, page: 1)),
                  onStatusChanged: (status) =>
                      _changeQuery(_query.copyWith(status: status, page: 1)),
                  onSortChanged: (sort) =>
                      _changeQuery(_query.copyWith(sortBy: sort, page: 1)),
                ),
                const SizedBox(height: 12),
                if (detail.history.items.isEmpty)
                  EmptyState(
                    icon: Icons.inventory_2_outlined,
                    title: tr(context, ru: 'История пока пуста', zh: '暂无使用历史'),
                    message: tr(
                      context,
                      ru: 'Позиции этого товара из закупок появятся здесь.',
                      zh: '采购中使用该商品的明细会显示在这里。',
                    ),
                  )
                else
                  ...detail.history.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ProductHistoryCard(
                        item: item,
                        status: detail.statusOptions
                            .where((option) => option.code == item.status)
                            .firstOrNull,
                      ),
                    ),
                  ),
                if (detail.history.totalPages > 1)
                  _HistoryPagination(
                    page: detail.history.page,
                    totalPages: detail.history.totalPages,
                    onPrevious: detail.history.page > 1
                        ? () => _changeQuery(
                            _query.copyWith(page: detail.history.page - 1),
                          )
                        : null,
                    onNext: detail.history.hasMore
                        ? () => _changeQuery(
                            _query.copyWith(page: detail.history.page + 1),
                          )
                        : null,
                  ),
                const SizedBox(height: 17),
                _ProductSummaryGrid(summary: detail.summary),
                const SizedBox(height: 17),
                SpInfoNotice(
                  icon: Icons.history_rounded,
                  title: tr(
                    context,
                    ru: 'Полная история использования',
                    zh: '完整使用历史',
                  ),
                  message: tr(
                    context,
                    ru: 'Показатели считаются на сервере по всем связанным закупкам. Архивные позиции сохраняются и не удаляются.',
                    zh: '指标由服务器按所有关联采购计算，归档明细会保留且不会删除。',
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
    );
  }

  Widget _compactContent(SpOrganizerProduct product) {
    final design = CargoDesign(context);
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final url = product.sourceUrl;
    final host = url == null ? null : Uri.tryParse(url)?.host;
    final marketplace = host == null || host.isEmpty
        ? null
        : host.contains('1688.com')
        ? '1688'
        : host.replaceFirst(RegExp(r'^www\.'), '');
    final image = product.imageUrl;
    final hasPhoto = image != null && image.isNotEmpty;
    final metadata = [
      product.categoryName ?? t('Без категории', '未分类'),
      if (product.marketplaceCode case final code? when code.isNotEmpty)
        tr(
          context,
          ru: 'арт. $code',
          zh: '货号 $code',
          en: 'SKU $code',
          be: 'арт. $code',
        ),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        CargoProfileCard(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 11,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(9),
                    child: SizedBox.square(
                      dimension: 72,
                      child: hasPhoto
                          ? InkWell(
                              onTap: () => _openPhotos(product),
                              child: AppCachedMediaImage(
                                url: image,
                                fit: BoxFit.cover,
                              ),
                            )
                          : ColoredBox(
                              color: design.inset,
                              child: Center(
                                child: CargoIcon(
                                  'procurementPhoto',
                                  width: 24,
                                  color: design.ink,
                                ),
                              ),
                            ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          product.title,
                          style: design.text(
                            17,
                            FontWeight.w800,
                            lineHeight: 21,
                          ),
                        ),
                        Text(
                          metadata,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            lineHeight: 18,
                            color: design.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (!product.isArchived)
          SpWorkflowButton(
            t('Добавить в СП', '添加到采购'),
            icon: 'sp22Plus',
            onPressed: () => _addToPurchase(product),
          ),
        CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: t('Категория', '类别'),
              subtitle: product.categoryName ?? t('Без категории', '未分类'),
              icon: 'procurementFilter',
              onTap: product.isArchived ? null : () => _edit(product),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Площадка', '平台'),
              subtitle: marketplace ?? t('Ссылка не указана', '尚无链接'),
              icon: 'sp22Exchange',
              onTap: url == null
                  ? (product.isArchived ? null : () => _edit(product))
                  : () => _openSource(url),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Фотографии', '图片'),
              subtitle: hasPhoto
                  ? t('Основное фото', '主图')
                  : t('Фото пока нет', '暂无图片'),
              icon: 'procurementPhoto',
              onTap: hasPhoto
                  ? () => _openPhotos(product)
                  : (product.isArchived ? null : () => _edit(product)),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _showActions() async {
    final product = ref
        .read(spOrganizerProductDetailProvider(_query))
        .asData
        ?.value
        .product;
    if (product == null) return;
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final action = await showSpFinanceModalSheet<String>(
      context: context,
      waitForExit: true,
      builder: (sheet) => CargoProfileSheet(
        title: t('Товар', '商品'),
        child: CargoProfileCard(
          children: [
            if (!product.isArchived) ...[
              SpWorkflowRow(
                title: t('Изменить товар', '编辑商品'),
                icon: 'profileEdit',
                onTap: () => Navigator.of(sheet).pop('edit'),
              ),
              const CargoProfileDivider(),
            ],
            SpWorkflowRow(
              title: t('История использования', '使用历史'),
              icon: 'supportChatClock',
              onTap: () => Navigator.of(sheet).pop('history'),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: product.isArchived
                  ? t('Восстановить', '恢复')
                  : t('В архив', '归档'),
              icon: 'procurementBlank',
              onTap: () => Navigator.of(sheet).pop('archive'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'history') {
      setState(() => _showHistory = true);
      return;
    }
    if (action == 'edit') {
      await _edit(product);
      return;
    }
    if (!product.isArchived) {
      final confirmed = await showSpFinanceConfirmationSheet(
        context: context,
        icon: Icons.archive_outlined,
        title: t('Перенести товар в архив?', '将商品归档？'),
        message: t('Товар можно будет восстановить из архива.', '可从归档恢复商品。'),
        confirmLabel: t('В архив', '归档'),
        cancelLabel: t('Отмена', '取消'),
      );
      if (!mounted || confirmed != true) return;
    }
    try {
      final controller = ref.read(
        spOrganizerProductsControllerProvider.notifier,
      );
      if (product.isArchived) {
        await controller.restoreProduct(product.id);
      } else {
        await controller.archiveProduct(product.id);
      }
      if (mounted) ref.invalidate(spOrganizerProductDetailProvider(_query));
    } catch (error) {
      if (mounted) {
        AppToast.show(
          context,
          ErrorUtils.getErrorInfo(error).getMessage(context),
          isError: true,
        );
      }
    }
  }

  Future<void> _edit(SpOrganizerProduct product) async {
    final saved = await showSpCatalogProductEditor(context, product);
    if (mounted && saved == true) {
      ref.invalidate(spOrganizerProductDetailProvider(_query));
      AppToast.show(context, tr(context, ru: 'Товар обновлён', zh: '商品已更新'));
    }
  }

  void _openPhotos(SpOrganizerProduct product) {
    final photos =
        <String>{
              if (product.primaryMedia case final primary?) primary.url,
              ...product.media.map((item) => item.url),
              if (product.qrImageUrl case final qr?) qr,
            }
            .where((url) => url.isNotEmpty)
            .map(
              (url) => PhotoItem(
                url: ApiConfig.getMediaUrl(url),
                date: product.updatedAt ?? DateTime.now(),
              ),
            )
            .toList();
    if (photos.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PhotoViewerScreen(item: photos.first, allPhotos: photos),
      ),
    );
  }

  Future<void> _addToPurchase(SpOrganizerProduct product) async {
    final repository = ref.read(spV2RepositoryProvider);
    final query = TextEditingController();
    var results = repository.getPurchasesPage(
      const SpV2PurchaseDirectoryQuery(status: 'open', limit: 40),
    );
    SpV2Purchase? purchase;
    try {
      purchase = await showSpFinanceModalSheet<SpV2Purchase>(
        context: context,
        waitForExit: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, update) {
            String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
            void search(String value) => update(
              () => results = repository.getPurchasesPage(
                SpV2PurchaseDirectoryQuery(
                  status: 'open',
                  query: value,
                  limit: 40,
                ),
              ),
            );
            return SpFinanceModalSurface(
              title: t('Выбрать СП', '选择采购'),
              icon: Icons.add_box_outlined,
              showCloseButton: false,
              keyboardAware: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    AppSearchField(
                      cargo: true,
                      controller: query,
                      hintText: t('Название закупки', '采购名称'),
                      onChanged: (_) {},
                      onSubmitted: search,
                      trailingAction: IconButton(
                        tooltip: t('Найти закупку', '查找采购'),
                        onPressed: () => search(query.text),
                        icon: const Icon(Icons.search),
                      ),
                    ),
                    FutureBuilder(
                      future: results,
                      builder: (context, state) {
                        if (state.hasError) {
                          return SpWorkflowButton(
                            t('Повторить', '重试'),
                            outline: true,
                            onPressed: () => search(query.text),
                          );
                        }
                        if (!state.hasData) {
                          return const AppSkeleton(kind: SkeletonKind.row);
                        }
                        final purchases = state.data!.purchases
                            .where((item) => item.isAcceptingItems)
                            .toList();
                        if (purchases.isEmpty) {
                          return Text(
                            t('Открытые закупки не найдены', '没有正在接单的采购'),
                          );
                        }
                        return CargoProfileCard(
                          children: [
                            for (final (index, item) in purchases.indexed) ...[
                              if (index > 0) const CargoProfileDivider(),
                              SpWorkflowRow(
                                title: item.title,
                                subtitle: tr(
                                  context,
                                  ru: 'СП №${item.id}',
                                  en: 'Group buy №${item.id}',
                                  be: 'СП No${item.id}',
                                  zh: '组购买 No ${item.id}',
                                ),
                                icon: 'helpBox',
                                onTap: () => Navigator.of(sheet).pop(item),
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    } finally {
      query.dispose();
    }
    if (!mounted || purchase == null) return;
    final customer = await showSpOrderCustomer(context, repository);
    if (!mounted || customer == null) return;
    final saved = await showSpOrganizerCatalogItemSheet(
      context: context,
      purchaseId: purchase.id,
      customer: customer,
      product: product,
    );
    if (mounted && saved == true) {
      ref.invalidate(spOrganizerProductDetailProvider(_query));
    }
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _changeQuery(_query.copyWith(query: value.trim(), page: 1));
    });
  }

  void _changeQuery(SpOrganizerProductDetailQuery query) {
    if (query == _query) return;
    setState(() => _query = query);
  }

  Future<void> _openSource(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      AppToast.show(
        context,
        tr(context, ru: 'Ссылка товара некорректна', zh: '商品链接无效'),
        isError: true,
      );
      return;
    }
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted || opened) return;
    AppToast.show(
      context,
      tr(context, ru: 'Не удалось открыть ссылку', zh: '无法打开链接'),
      isError: true,
    );
  }
}

class _ProductDetailHero extends StatelessWidget {
  const _ProductDetailHero({required this.product, required this.summary});

  final SpOrganizerProduct product;
  final SpOrganizerProductUsageSummary summary;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ProcurementTicket(
      title: product.title,
      subtitle: [
        product.marketplaceCode,
        product.barcode,
      ].whereType<String>().join(' · '),
      leading: SizedBox.square(
        dimension: 52,
        child: Material(
          color: design.inset,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: design.border),
          ),
          clipBehavior: Clip.antiAlias,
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
      metrics: [
        (
          tr(context, ru: 'Позиции в закупках', zh: '采购中的商品'),
          '${summary.itemsCount}',
        ),
        (tr(context, ru: 'Покупатели', zh: '买家'), '${summary.customersCount}'),
      ],
    );
  }
}

class _ProductSummaryGrid extends StatelessWidget {
  final SpOrganizerProductUsageSummary summary;

  const _ProductSummaryGrid({required this.summary});

  @override
  Widget build(BuildContext context) {
    final metrics = [
      (
        tr(context, ru: 'Средняя цена', zh: '平均售价'),
        _rub(context, summary.averageClientPriceRub),
        Icons.sell_outlined,
      ),
      (
        tr(context, ru: 'Средняя себестоимость', zh: '平均成本'),
        _rub(context, summary.averageCostRub),
        Icons.receipt_long_outlined,
      ),
      (
        tr(context, ru: 'Оборот', zh: '成交额'),
        _rub(context, summary.turnoverRub),
        Icons.payments_outlined,
      ),
      (
        tr(context, ru: 'Прибыль', zh: '利润'),
        _rub(context, summary.profitRub),
        Icons.trending_up_rounded,
      ),
      (
        tr(context, ru: 'Закупки', zh: '采购'),
        '${summary.purchasesCount}',
        Icons.shopping_bag_outlined,
      ),
      (
        tr(context, ru: 'Клиенты', zh: '客户'),
        '${summary.customersCount}',
        Icons.people_alt_outlined,
      ),
      (
        tr(context, ru: 'Количество', zh: '数量'),
        '${summary.totalQuantity}',
        Icons.numbers_rounded,
      ),
      (
        tr(context, ru: 'Общий вес', zh: '总重量'),
        '${_decimal(context, summary.totalWeightKg)} кг',
        Icons.scale_outlined,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 4 : 2;
        final cardWidth = (constraints.maxWidth - (columns - 1) * 8) / columns;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: metrics
              .map(
                (metric) => SizedBox(
                  width: cardWidth,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: SpFinanceUi.cardDecoration(context),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(metric.$3, color: context.brandInk, size: 20),
                        const SizedBox(height: 8),
                        Text(
                          metric.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appInk,
                            fontFamily: 'Gilroy',
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          metric.$1,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: SpFinanceUi.labelStyle(context),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .toList(growable: false),
        );
      },
    );
  }
}

class _ProductFactsCard extends StatelessWidget {
  final SpOrganizerProduct product;
  final VoidCallback? onOpenSource;

  const _ProductFactsCard({required this.product, required this.onOpenSource});

  @override
  Widget build(BuildContext context) {
    final facts = <(IconData, String, String)>[
      if (product.marketplaceCode != null)
        (
          Icons.storefront_outlined,
          tr(context, ru: 'Маркетплейс / артикул', zh: '平台 / 货号'),
          product.marketplaceCode!,
        ),
      if (product.barcode != null)
        (
          Icons.qr_code_2_rounded,
          tr(context, ru: 'Штрихкод', zh: '条码'),
          product.barcode!,
        ),
      if (product.qrImageUrl != null)
        (
          Icons.qr_code_scanner_rounded,
          tr(context, ru: 'QR-код', zh: '二维码'),
          tr(context, ru: 'Изображение сохранено', zh: '图片已保存'),
        ),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, ru: 'Информация о товаре', zh: '商品信息'),
            style: SpFinanceUi.sectionTitleStyle(context),
          ),
          if (product.description != null) ...[
            const SizedBox(height: 8),
            Text(product.description!, style: SpFinanceUi.bodyStyle(context)),
          ],
          if (facts.isNotEmpty) ...[
            const SizedBox(height: 12),
            ...facts.map(
              (fact) => Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(fact.$1, color: context.brandInk, size: 19),
                    const SizedBox(width: 9),
                    SizedBox(
                      width: 112,
                      child: Text(
                        fact.$2,
                        style: SpFinanceUi.labelStyle(context),
                      ),
                    ),
                    Expanded(
                      child: SelectableText(
                        fact.$3,
                        style: SpFinanceUi.bodyStyle(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (onOpenSource != null) ...[
            const SizedBox(height: 4),
            OutlinedButton.icon(
              onPressed: onOpenSource,
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(
                tr(context, ru: 'Открыть товар у поставщика', zh: '打开供应商商品'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HistoryToolbar extends StatelessWidget {
  final TextEditingController controller;
  final SpOrganizerProductDetailQuery query;
  final SpOrganizerProductDetail detail;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<String> onScopeChanged;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<String> onSortChanged;

  const _HistoryToolbar({
    required this.controller,
    required this.query,
    required this.detail,
    required this.onSearchChanged,
    required this.onScopeChanged,
    required this.onStatusChanged,
    required this.onSortChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'История по закупкам', zh: '采购使用历史'),
                  style: SpFinanceUi.sectionTitleStyle(context),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: SpFinanceUi.softDecoration(context),
                child: Text(
                  '${detail.history.total}',
                  style: SpFinanceUi.labelStyle(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppSearchField(
            controller: controller,
            onChanged: onSearchChanged,
            textInputAction: TextInputAction.search,
            hintText: tr(
              context,
              ru: 'Закупка, клиент или название позиции',
              zh: '采购、客户或商品名称',
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _HistoryMenuChip(
                label: _scopeLabel(context, query.scope),
                icon: Icons.archive_outlined,
                options: const ['active', 'archived', 'all'],
                optionLabel: (value) => _scopeLabel(context, value),
                onSelected: onScopeChanged,
              ),
              _HistoryMenuChip(
                label: query.status == null
                    ? tr(context, ru: 'Все статусы', zh: '全部状态')
                    : detail.statusOptions
                              .where((status) => status.code == query.status)
                              .map((status) => _statusName(context, status))
                              .firstOrNull ??
                          query.status!,
                icon: Icons.flag_outlined,
                options: <String>[
                  _allStatusesValue,
                  ...detail.statusOptions.map((e) => e.code),
                ],
                optionLabel: (value) {
                  if (value == _allStatusesValue) {
                    return tr(context, ru: 'Все статусы', zh: '全部状态');
                  }
                  final option = detail.statusOptions
                      .where((status) => status.code == value)
                      .firstOrNull;
                  return option == null ? value : _statusName(context, option);
                },
                onSelected: (value) =>
                    onStatusChanged(value == _allStatusesValue ? null : value),
              ),
              _HistoryMenuChip(
                label: _sortLabel(context, query.sortBy),
                icon: Icons.sort_rounded,
                options: const [
                  'createdAt',
                  'quantity',
                  'clientPriceRub',
                  'costPriceRub',
                ],
                optionLabel: (value) => _sortLabel(context, value),
                onSelected: onSortChanged,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryMenuChip<T> extends StatelessWidget {
  final String label;
  final IconData icon;
  final List<T> options;
  final String Function(T value) optionLabel;
  final ValueChanged<T> onSelected;

  const _HistoryMenuChip({
    required this.label,
    required this.icon,
    required this.options,
    required this.optionLabel,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<T>(
      tooltip: label,
      onSelected: onSelected,
      itemBuilder: (context) => options
          .map(
            (value) =>
                PopupMenuItem<T>(value: value, child: Text(optionLabel(value))),
          )
          .toList(growable: false),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: SpFinanceUi.softDecoration(context),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: context.brandInk, size: 16),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 180),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SpFinanceUi.labelStyle(context),
              ),
            ),
            const SizedBox(width: 3),
            const Icon(Icons.expand_more_rounded, size: 17),
          ],
        ),
      ),
    );
  }
}

class _ProductHistoryCard extends StatelessWidget {
  final SpOrganizerProductHistoryItem item;
  final SpOrganizerProductHistoryStatus? status;

  const _ProductHistoryCard({required this.item, required this.status});

  @override
  Widget build(BuildContext context) {
    final accent =
        SpFinanceUi.parseHexColor(status?.color) ?? context.brandPrimary;
    final rate = item.purchaseRate > 0
        ? item.purchaseRate
        : item.purchase.purchaseRate;
    final clientUnitRub = item.clientPriceRub > 0
        ? item.clientPriceRub
        : item.clientPriceYuan * rate;
    final costUnitRub = item.costPriceRub > 0
        ? item.costPriceRub
        : item.purchasePriceYuan * rate;
    final clientTotal = clientUnitRub * item.quantity;
    final costTotal = costUnitRub * item.quantity;
    final profitTotal = clientTotal - costTotal;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push('/sp-finance/purchases/${item.purchase.id}'),
        borderRadius: BorderRadius.circular(24),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: SpFinanceUi.cardDecoration(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: context.brandPrimary.withValues(alpha: 0.09),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      spOrganizerPurchaseKindIcon(item.purchase.kind),
                      color: context.brandInk,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.purchase.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: SpFinanceUi.sectionTitleStyle(context),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          item.customer.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: SpFinanceUi.bodyStyle(context),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  _HistoryBadge(
                    label: item.statusLabel,
                    icon: Icons.flag_outlined,
                    color: accent,
                  ),
                  _HistoryBadge(
                    label: item.purchase.statusLabel,
                    icon: Icons.shopping_bag_outlined,
                  ),
                  _HistoryBadge(
                    label: tr(
                      context,
                      ru: '${item.quantity} шт.',
                      be: '${item.quantity} шт.',
                      en: '${item.quantity} pcs',
                      zh: '${item.quantity} 件',
                    ),
                    icon: Icons.numbers_rounded,
                  ),
                  if (item.createdAt != null)
                    _HistoryBadge(
                      label: DateFormat(
                        'dd.MM.yyyy',
                      ).format(item.createdAt!.toLocal()),
                      icon: Icons.calendar_today_outlined,
                    ),
                  if (item.isArchived)
                    _HistoryBadge(
                      label: tr(context, ru: 'Архив', zh: '归档'),
                      icon: Icons.archive_outlined,
                      color: context.appSecondaryInk,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxWidth < 360;
                  final children = [
                    Expanded(
                      child: _HistoryMetric(
                        label: tr(context, ru: 'Цена клиенту', zh: '客户价'),
                        value: _rub(context, clientTotal),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HistoryMetric(
                        label: tr(context, ru: 'Себестоимость', zh: '成本'),
                        value: _rub(context, costTotal),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HistoryMetric(
                        label: tr(context, ru: 'Маржа', zh: '利润'),
                        value: _rub(context, profitTotal),
                      ),
                    ),
                  ];
                  if (!compact) return Row(children: children);
                  return Column(
                    children: [
                      Row(children: children.take(3).toList()),
                      const SizedBox(height: 8),
                      _HistoryMetric(
                        label: tr(context, ru: 'Маржа', zh: '利润'),
                        value: _rub(context, profitTotal),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HistoryBadge extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color? color;

  const _HistoryBadge({required this.label, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final accent = color ?? context.brandPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: accent,
              fontFamily: 'Gilroy',
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryMetric extends StatelessWidget {
  final String label;
  final String value;

  const _HistoryMetric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: SpFinanceUi.softDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.appInk,
              fontFamily: 'Gilroy',
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SpFinanceUi.labelStyle(context),
          ),
        ],
      ),
    );
  }
}

class _HistoryPagination extends StatelessWidget {
  final int page;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  const _HistoryPagination({
    required this.page,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton.outlined(
          tooltip: tr(context, ru: 'Предыдущая страница', zh: '上一页'),
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: Text(
            tr(
              context,
              ru: 'Страница $page из $totalPages',
              en: 'Page $page of $totalPages',
              be: 'Старонка $page з $totalPages',
              zh: '第 $page / $totalPages 页',
            ),
            textAlign: TextAlign.center,
            style: SpFinanceUi.bodyStyle(context),
          ),
        ),
        IconButton.outlined(
          tooltip: tr(context, ru: 'Следующая страница', zh: '下一页'),
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

class _ProductDetailUnavailable extends StatelessWidget {
  final String message;

  const _ProductDetailUnavailable({required this.message});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: Icons.inventory_2_outlined,
      title: tr(context, ru: 'Карточка недоступна', zh: '商品详情不可用'),
      message: message,
    );
  }
}

String _scopeLabel(BuildContext context, String value) {
  return switch (value) {
    'active' => tr(context, ru: 'Активные позиции', zh: '有效明细'),
    'archived' => tr(context, ru: 'Архивные позиции', zh: '归档明细'),
    _ => tr(context, ru: 'Вся история', zh: '全部历史'),
  };
}

String _sortLabel(BuildContext context, String value) {
  return switch (value) {
    'quantity' => tr(context, ru: 'По количеству', zh: '按数量'),
    'clientPriceRub' => tr(context, ru: 'По цене клиенту', zh: '按客户价'),
    'costPriceRub' => tr(context, ru: 'По себестоимости', zh: '按成本'),
    _ => tr(context, ru: 'Сначала новые', zh: '最新优先'),
  };
}

String _statusName(
  BuildContext context,
  SpOrganizerProductHistoryStatus status,
) {
  final locale = Localizations.localeOf(context).languageCode;
  if (locale == 'zh' && status.nameZh?.isNotEmpty == true) {
    return status.nameZh!;
  }
  return status.nameRu;
}

const _allStatusesValue = '__all__';

String _rub(BuildContext context, double value) {
  final locale = Localizations.localeOf(context).languageCode == 'zh'
      ? 'zh_CN'
      : 'ru_RU';
  final format = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: value.abs() >= 100 ? 0 : 2,
  );
  return '${format.format(value)} ₽';
}

String _decimal(BuildContext context, double value) {
  final locale = Localizations.localeOf(context).languageCode == 'zh'
      ? 'zh_CN'
      : 'ru_RU';
  return NumberFormat('0.###', locale).format(value);
}
