import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_search_field.dart';
import 'sp_status_text.dart';
import '../../../core/utils/commerce_text.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../training/presentation/training_target.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/services/agent_domain_resolver.dart';
import '../../auth/data/auth_provider.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/utils/file_download_helper.dart';
import '../../../core/utils/image_compressor.dart';
import '../../../core/utils/locale_text.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../data/sp_organizer_export_xlsx.dart';
import '../data/sp_organizer_export_models.dart';
import '../data/sp_organizer_provider.dart';
import '../data/sp_organizer_models.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import '../data/sp_v2_repository.dart';
import '../data/sp_workflow_repository.dart';
import 'sp_finance_ui.dart';
import 'sp_purchase_workflow.dart';
import 'sp_workflow_dates.dart';
import 'sp_workflow_settings.dart';
import 'sp_workflow_customer.dart';
import 'sp_catalog_categories.dart';
import 'package:uuid/uuid.dart';
import 'sp_workflow_ui.dart';
import 'sp_organizer_catalog_item_sheet.dart';
import 'sp_organizer_previous_purchase_import_sheet.dart';
import 'sp_organizer_purchase_blank_import_sheet.dart';
import 'sp_organizer_purchase_kind.dart';
import 'sp_organizer_track_import_sheet.dart';
import 'sp_organizer_workspace_panel.dart';
import 'sp_organizer_participants_panel.dart';
import 'sp_purchase_client_sections_editor.dart';
import 'sp_purchase_status_dates.dart';
import 'sp_v2_bulk_actions_sheet.dart';
import 'sp_procurement_widgets.dart';

part 'sp_purchase_detail_workflow.dart';
part 'sp_purchase_order_item.dart';
part 'sp_workflow_product_editor.dart';

enum _PurchaseDetailTab { items, participants, finance, tracks, settings }

class SpV2PurchaseDetailScreen extends ConsumerStatefulWidget {
  final int purchaseId;

  const SpV2PurchaseDetailScreen({
    super.key,
    required this.purchaseId,
    this.workflowTab,
    this.workflowCustomer,
    this.addOrderOnOpen = false,
    this.weighOnOpen = false,
    this.workflow = false,
  });

  final SpPurchaseWorkflowTab? workflowTab;
  final int? workflowCustomer;
  final bool addOrderOnOpen;
  final bool weighOnOpen;
  final bool workflow;

  @override
  ConsumerState<SpV2PurchaseDetailScreen> createState() =>
      _SpV2PurchaseDetailScreenState();
}

class _SpV2PurchaseDetailScreenState
    extends ConsumerState<SpV2PurchaseDetailScreen> {
  final _scrollController = ScrollController();
  _PurchaseDetailTab _selectedTab = _PurchaseDetailTab.items;
  bool _isExporting = false;
  bool _isUpdatingPurchaseStatus = false;
  final Set<int> _updatingItemStatusIds = <int>{};
  final Set<String> _updatingPaymentKeys = <String>{};
  bool _archivingPurchase = false;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detail = ref.watch(spV2PurchaseDetailProvider(widget.purchaseId));
    final organizerCapabilities = ref
        .watch(spOrganizerCapabilitiesProvider)
        .asData
        ?.value;
    final pagePadding = cargoProfilePagePadding(context);

    return detail.when(
      loading: () => HelpPageList(
        controller: _scrollController,
        children: [
          SpPageHeader(
            title: tr(context, ru: 'Закупка', zh: '采购'),
            fallbackRoute: '/sp-finance',
          ),
          const SizedBox(height: 17),
          AppSkeleton(
            kind: SkeletonKind.detail,
            label: tr(context, ru: 'Загружаем закупку', zh: '正在加载采购'),
          ),
        ],
      ),
      error: (error, _) => HelpPageList(
        controller: _scrollController,
        children: [
          SpPageHeader(
            title: tr(context, ru: 'Закупка', zh: '采购'),
            fallbackRoute: '/sp-finance',
          ),
          const SizedBox(height: 17),
          HelpStateCard(
            title: tr(context, ru: 'Не удалось открыть закупку', zh: '无法打开采购'),
            message: ErrorUtils.getErrorInfo(error).getMessage(context),
            onRetry: () =>
                ref.invalidate(spV2PurchaseDetailProvider(widget.purchaseId)),
          ),
        ],
      ),
      data: (purchase) {
        final activeTab = _selectedTab;
        final canExport = organizerCapabilities?.purchaseExport == true;
        void edit() => _showEditPurchaseSheet(
          purchase,
          purchaseKindsEnabled: organizerCapabilities?.purchaseKinds == true,
        );
        void closeOrOpen() => _updateStatus(
          purchase.isAcceptingItems ? 'closed_for_items' : 'open',
        );

        if (widget.workflow && purchase.kind == 'group') {
          return _buildGroupWorkflow(purchase, canExport: canExport);
        }

        return AppRefreshIndicator(
          onRefresh: () async {
            ref.invalidate(spV2PurchaseDetailProvider(widget.purchaseId));
            ref.invalidate(spOrganizerParticipantsProvider(widget.purchaseId));
            ref.invalidate(
              spOrganizerCalculationPreviewProvider(widget.purchaseId),
            );
            await ref.read(
              spV2PurchaseDetailProvider(widget.purchaseId).future,
            );
          },
          child: ListView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: pagePadding,
            children: [
              SpPageHeader(
                title: tr(
                  context,
                  ru: 'СП №${purchase.id}',
                  be: 'Сумесная закупка №${purchase.id}',
                  en: 'Group buy №${purchase.id}',
                  zh: '采购 №${purchase.id}',
                ),
                fallbackRoute: '/sp-finance',
                trailing: purchase.isArchived
                    ? null
                    : SpFinanceHeaderActionButton(
                        buttonKey: const ValueKey('sp-purchase-management'),
                        tooltip: tr(
                          context,
                          ru: 'Управление закупкой',
                          zh: '采购管理',
                        ),
                        onTap: () => _showManagement(
                          purchase,
                          onEdit: edit,
                          onExport: canExport && !_isExporting
                              ? () => _exportPurchase(purchase)
                              : null,
                          onToggle: closeOrOpen,
                        ),
                        child: CargoIcon(
                          'sp22More',
                          width: 18,
                          height: 18,
                          color: CargoDesign(context).ink,
                        ),
                      ),
              ),
              const SizedBox(height: 13),
              CargoProfileCard(
                children: [
                  SpWorkflowRow(
                    title: purchase.title,
                    subtitle: [
                      spOrganizerPurchaseKindLabel(context, purchase.kind),
                      purchase.isArchived
                          ? tr(context, ru: 'В архиве', zh: '已归档')
                          : spStatusText(
                              context,
                              purchase.status,
                              fallback: purchase.statusLabel,
                            ),
                      procurementPositions(context, purchase.stats.itemsCount),
                    ].join(' · '),
                    showChevron: false,
                  ),
                ],
              ),
              const SizedBox(height: 13),
              _TabsBar(
                selectedTab: activeTab,
                onChanged: (tab) => setState(() => _selectedTab = tab),
              ),
              const SizedBox(height: 17),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: switch (activeTab) {
                  _PurchaseDetailTab.items => _ItemsTab(
                    key: const ValueKey('items'),
                    purchase: purchase,
                    onAddItem: () => _showAddItemSheet(purchase),
                    onBulkPrice: () => _showBulkClientPriceSheet(
                      purchase,
                      atomicBulkEnabled:
                          organizerCapabilities?.bulkOperations == true,
                    ),
                    onBulkDelivery: () => _showBulkDeliverySheet(
                      purchase,
                      atomicBulkEnabled:
                          organizerCapabilities?.bulkOperations == true,
                    ),
                    onBulkManage: organizerCapabilities?.bulkOperations == true
                        ? () => _showBulkActionsSheet(purchase)
                        : null,
                    onEditItem: (item) => _showEditItemSheet(purchase, item),
                    onTogglePurchased: _toggleItemPurchased,
                    onToggleGoodsPaid: (item) =>
                        _toggleItemPayment(purchase, item, 'goods_payment'),
                    onToggleDeliveryPaid: (item) =>
                        _toggleItemPayment(purchase, item, 'delivery_payment'),
                  ),
                  _PurchaseDetailTab.participants => _CustomersTab(
                    key: const ValueKey('participants'),
                    purchase: purchase,
                    allowAdd: organizerCapabilities?.participants == true,
                    onCustomerTap: _showCustomerSheet,
                  ),
                  _PurchaseDetailTab.finance => _FinanceTab(
                    key: const ValueKey('finance'),
                    purchase: purchase,
                    onToggleCustomerGoodsPaid: _toggleCustomerGoodsPaid,
                    onToggleCustomerDeliveryPaid: _toggleCustomerDeliveryPaid,
                    onToggleCustomerExtraPaid: _toggleCustomerExtraPaid,
                    onAddExpense: _showExpenseSheet,
                    onBulkDelivery: (purchase) => _showBulkDeliverySheet(
                      purchase,
                      atomicBulkEnabled:
                          organizerCapabilities?.bulkOperations == true,
                    ),
                  ),
                  _PurchaseDetailTab.tracks => _TracksTab(
                    key: const ValueKey('tracks'),
                    purchase: purchase,
                  ),
                  _PurchaseDetailTab.settings => _PurchaseSettingsTab(
                    key: const ValueKey('settings'),
                    purchase: purchase,
                    purchaseId: widget.purchaseId,
                    showCalculation:
                        organizerCapabilities?.calculationProfiles == true,
                    showFulfillment:
                        organizerCapabilities?.fulfillmentOverview == true,
                    onEdit: edit,
                    onEditRate: () => _showRateSheet(purchase),
                    onExport: canExport && !_isExporting
                        ? () => _exportPurchase(purchase)
                        : null,
                    onToggle: closeOrOpen,
                  ),
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showManagement(
    SpV2Purchase purchase, {
    required VoidCallback onEdit,
    required VoidCallback? onExport,
    required VoidCallback onToggle,
  }) async {
    final route = '/sp-finance/purchases/${purchase.id}';
    final domain =
        ref.read(authProvider).userDomain ??
        ref.read(currentAgentDomainProvider);
    final host = domain == null ? null : 'cabinet.$domain';
    final link = AgentDomainResolver.agentDomainFromHost(host) == null
        ? route
        : Uri.https(host!, route).toString();
    await showSpFinanceModalSheet<void>(
      context: context,
      builder: (sheetContext) {
        void open(VoidCallback action) {
          Navigator.of(sheetContext).pop();
          action();
        }

        return CargoProfileSheet(
          title: tr(sheetContext, ru: 'Управление закупкой', zh: '采购管理'),
          child: CargoProfileCard(
            children: [
              SpSettingRow(
                key: const ValueKey('sp-purchase-edit'),
                title: tr(
                  sheetContext,
                  ru: 'Редактировать закупку',
                  zh: '编辑采购',
                ),
                icon: 'profileEdit',
                onTap: () => open(onEdit),
              ),
              const CargoProfileDivider(),
              SpSettingRow(
                title: tr(sheetContext, ru: 'Скопировать ссылку', zh: '复制链接'),
                icon: 'copy',
                onTap: () => open(() async {
                  await Clipboard.setData(ClipboardData(text: link));
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        tr(context, ru: 'Ссылка скопирована', zh: '链接已复制'),
                      ),
                    ),
                  );
                }),
              ),
              if (onExport != null) ...[
                const CargoProfileDivider(),
                SpSettingRow(
                  key: const ValueKey('sp-purchase-export'),
                  title: tr(
                    sheetContext,
                    ru: 'Экспортировать закупку',
                    zh: '导出采购',
                  ),
                  icon: 'procurementBlank',
                  onTap: () => open(onExport),
                ),
              ],
              const CargoProfileDivider(),
              SpSettingRow(
                title: purchase.isAcceptingItems
                    ? tr(sheetContext, ru: 'Закрыть приём', zh: '停止接收')
                    : tr(sheetContext, ru: 'Открыть приём', zh: '开放接收'),
                icon: 'profileLock',
                onTap: () => open(onToggle),
              ),
              const CargoProfileDivider(),
              SpSettingRow(
                title: tr(sheetContext, ru: 'Удалить покупку', zh: '删除采购'),
                onTap: () => open(() => _archivePurchase(purchase)),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _archivePurchase(SpV2Purchase purchase) async {
    if (_archivingPurchase) return;
    _archivingPurchase = true;
    try {
      final confirmed = await showSpFinanceConfirmationSheet(
        context: context,
        icon: Icons.archive_rounded,
        title: tr(context, ru: 'Удалить покупку?', zh: '删除采购？'),
        message: tr(
          context,
          ru: '«${purchase.title}» переместится в архив. Заказы, оплаты и история сохранятся.',
          en: '"${purchase.title}" will be moved to the archives. Orders, fees, and history will be preserved.',
          be: '«${purchase.title}» перамясціцца ў архіў. Заказы, аплаты і гісторыя захавацца.',
          zh: '“${purchase.title}”将移至归档。订单、付款和历史记录会保留。',
        ),
        confirmLabel: tr(context, ru: 'В архив', zh: '归档'),
        cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
        destructive: true,
      );
      if (!mounted || confirmed != true) return;
      await ref.read(spV2RepositoryProvider).archivePurchase(purchase.id);
      if (!mounted) return;
      _refreshDetail();
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(tr(context, ru: 'Покупка в архиве', zh: '采购已归档')),
        ),
      );
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/sp-finance');
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      _archivingPurchase = false;
    }
  }

  Future<void> _showAddItemSheet(
    SpV2Purchase purchase, {
    SpV2Customer? customer,
  }) async {
    final created = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) =>
          _AddItemSheet(purchase: purchase, customer: customer),
    );
    if (!mounted || created != true) return;
    ref.invalidate(spWorkflowProvider(widget.purchaseId));
    ref.invalidate(spV2PurchaseDetailProvider(widget.purchaseId));
    unawaited(
      ref.read(spV2PurchasesControllerProvider.notifier).load(silent: true),
    );
  }

  Future<void> _exportPurchase(SpV2Purchase purchase) async {
    if (_isExporting) return;
    setState(() => _isExporting = true);
    try {
      final export = await ref
          .read(spOrganizerRepositoryProvider)
          .getPurchaseExport(purchase.id);
      if (!mounted) return;
      final bytes = buildSpOrganizerPurchaseXlsx(
        export,
        languageCode: Localizations.localeOf(context).languageCode,
      );
      final saved = await downloadFile(bytes: bytes, fileName: export.fileName);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            saved
                ? tr(
                    context,
                    ru: 'Экспортировано товаров: ${export.totalRows}',
                    en: 'Exports of goods: ${export.totalRows}',
                    be: 'Экспартавана тавараў: ${export.totalRows}',
                    zh: '已导出商品：${export.totalRows}',
                  )
                : tr(context, ru: 'Не удалось сохранить файл', zh: '无法保存文件'),
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(context, ru: 'Не удалось экспортировать закупку', zh: '无法导出采购'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _showEditItemSheet(SpV2Purchase purchase, SpV2Item item) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _EditItemSheet(purchase: purchase, item: item),
    );
    if (!mounted || updated != true) return;
    ref.invalidate(spWorkflowProvider(widget.purchaseId));
    ref.invalidate(spV2PurchaseDetailProvider(widget.purchaseId));
    unawaited(
      ref.read(spV2PurchasesControllerProvider.notifier).load(silent: true),
    );
  }

  Future<void> _showBulkClientPriceSheet(
    SpV2Purchase purchase, {
    bool atomicBulkEnabled = false,
  }) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _BulkClientPriceSheet(
        purchase: purchase,
        atomicBulkEnabled: atomicBulkEnabled,
      ),
    );
    if (!mounted || updated != true) return;
    _refreshDetail();
  }

  Future<void> _showBulkDeliverySheet(
    SpV2Purchase purchase, {
    bool atomicBulkEnabled = false,
  }) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _BulkDeliverySheet(
        purchase: purchase,
        atomicBulkEnabled: atomicBulkEnabled,
      ),
    );
    if (!mounted || updated != true) return;
    _refreshDetail();
  }

  Future<void> _showBulkActionsSheet(SpV2Purchase purchase) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => SpV2BulkActionsSheet(purchase: purchase),
    );
    if (!mounted || updated != true) return;
    _refreshDetail();
    unawaited(
      ref.read(spV2PurchasesControllerProvider.notifier).load(silent: true),
    );
  }

  Future<void> _showCustomerSheet(
    SpV2Purchase purchase,
    SpV2Customer customer,
  ) async {
    await showSpFinanceModalSheet<void>(
      context: context,
      builder: (context) => _CustomerDetailSheet(
        purchase: purchase,
        customer: customer,
        onToggleGoodsPaid: _toggleCustomerGoodsPaid,
        onToggleDeliveryPaid: _toggleCustomerDeliveryPaid,
        onToggleExtraPaid: _toggleCustomerExtraPaid,
        onEditCustomer: _showEditCustomerSheet,
        onEditShipment: _showShipmentSheet,
      ),
    );
  }

  Future<void> _showEditCustomerSheet(SpV2Customer customer) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _EditCustomerSheet(customer: customer),
    );
    if (!mounted || updated != true) return;
    ref.invalidate(spV2CustomersProvider);
    _refreshDetail();
  }

  Future<void> _showExpenseSheet(SpV2Purchase purchase) async {
    final created = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _AddExpenseSheet(purchase: purchase),
    );
    if (!mounted || created != true) return;
    _refreshDetail();
  }

  Future<void> _showRateSheet(SpV2Purchase purchase) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _PurchaseRateSheet(purchase: purchase),
    );
    if (!mounted || updated != true) return;
    _refreshDetail();
  }

  Future<void> _showEditPurchaseSheet(
    SpV2Purchase purchase, {
    required bool purchaseKindsEnabled,
  }) async {
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _EditPurchaseSheet(
        purchase: purchase,
        purchaseKindsEnabled: purchaseKindsEnabled,
      ),
    );
    if (!mounted || updated != true) return;
    _refreshDetail();
  }

  Future<void> _showShipmentSheet(
    SpV2Purchase purchase,
    SpV2Customer customer,
  ) async {
    SpV2CustomerShipment? shipment;
    for (final entry in purchase.shipments) {
      if (entry.spCustomerId == customer.id) {
        shipment = entry;
        break;
      }
    }
    final updated = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (context) => _EditShipmentSheet(
        purchase: purchase,
        customer: customer,
        shipment: shipment,
      ),
    );
    if (!mounted || updated != true) return;
    _refreshDetail();
  }

  Future<void> _updateStatus(String status) async {
    if (_isUpdatingPurchaseStatus) return;
    _isUpdatingPurchaseStatus = true;
    try {
      await ref
          .read(spV2RepositoryProvider)
          .updatePurchase(
            widget.purchaseId,
            status: status,
            isAcceptingItems: status == 'open',
          );
      if (!mounted) return;
      ref.invalidate(spV2PurchaseDetailProvider(widget.purchaseId));
      unawaited(
        ref.read(spV2PurchasesControllerProvider.notifier).load(silent: true),
      );
    } catch (error) {
      if (!mounted) return;
      _showActionError(error, action: 'обновить статус СП');
    } finally {
      _isUpdatingPurchaseStatus = false;
    }
  }

  Future<void> _toggleItemPurchased(SpV2Item item) async {
    if (!_updatingItemStatusIds.add(item.id)) return;
    try {
      await ref
          .read(spV2RepositoryProvider)
          .updateItem(
            item.id,
            status: item.isPurchased ? 'approved' : 'purchased',
          );
      if (!mounted) return;
      _refreshDetail();
    } catch (error) {
      if (!mounted) return;
      _showActionError(error, action: 'обновить статус товара');
    } finally {
      _updatingItemStatusIds.remove(item.id);
    }
  }

  Future<void> _toggleItemPayment(
    SpV2Purchase purchase,
    SpV2Item item,
    String type,
  ) async {
    final actionKey = 'item:${item.id}:$type';
    if (!_updatingPaymentKeys.add(actionKey)) return;
    final isPaid = type == 'goods_payment'
        ? item.isGoodsPaid
        : item.isDeliveryPaid;
    try {
      await ref
          .read(spV2RepositoryProvider)
          .setItemPayment(
            item.id,
            type: type,
            paid: !isPaid,
            amountRub: type == 'goods_payment'
                ? _goodsPaymentAmountRub(item, purchase)
                : _deliveryPaymentAmountRub(item),
          );
      if (!mounted) return;
      _refreshDetail();
    } catch (error) {
      if (!mounted) return;
      _showActionError(
        error,
        action: type == 'goods_payment'
            ? 'отметить оплату товара'
            : 'отметить оплату доставки',
      );
    } finally {
      _updatingPaymentKeys.remove(actionKey);
    }
  }

  Future<void> _toggleCustomerGoodsPaid(
    SpV2Purchase purchase,
    SpV2Customer customer,
  ) async {
    await _toggleCustomerPayment(purchase, customer, 'goods_payment');
  }

  Future<void> _toggleCustomerDeliveryPaid(
    SpV2Purchase purchase,
    SpV2Customer customer,
  ) async {
    await _toggleCustomerPayment(purchase, customer, 'delivery_payment');
  }

  Future<void> _toggleCustomerExtraPaid(
    SpV2Purchase purchase,
    SpV2Customer customer,
  ) async {
    final actionKey = 'customer:${customer.id}:extra_payment';
    if (!_updatingPaymentKeys.add(actionKey)) return;
    final finance = _PurchaseFinance.fromPurchase(
      purchase,
    ).forCustomer(customer.id);
    if (finance == null || finance.extraDueRub <= 0) {
      _updatingPaymentKeys.remove(actionKey);
      return;
    }
    try {
      await ref
          .read(spV2RepositoryProvider)
          .setCustomerPayment(
            customer.id,
            purchaseId: purchase.id,
            type: 'extra_payment',
            paid: !finance.allExtraPaid,
            amountRub: finance.extraDueRub,
          );
      if (!mounted) return;
      _refreshDetail();
    } catch (error) {
      if (!mounted) return;
      _showActionError(error, action: 'отметить оплату доп. расходов');
    } finally {
      _updatingPaymentKeys.remove(actionKey);
    }
  }

  Future<void> _toggleCustomerPayment(
    SpV2Purchase purchase,
    SpV2Customer customer,
    String type,
  ) async {
    final actionKey = 'customer:${customer.id}:$type';
    if (!_updatingPaymentKeys.add(actionKey)) return;
    final items = purchase.items
        .where((item) => item.customer?.id == customer.id)
        .toList(growable: false);
    if (items.isEmpty) {
      _updatingPaymentKeys.remove(actionKey);
      return;
    }

    final allPaid = items.every(
      (item) =>
          type == 'goods_payment' ? item.isGoodsPaid : item.isDeliveryPaid,
    );
    final nextPaid = !allPaid;
    final repository = ref.read(spV2RepositoryProvider);
    try {
      if (items.any((item) => item.updatedAt == null)) {
        _refreshDetail();
        _showActionError(
          StateError('missing-version'),
          action: 'отметить оплату клиента',
        );
        return;
      }
      await repository.setCustomerItemsPayment(
        customer.id,
        purchaseId: purchase.id,
        type: type,
        paid: nextPaid,
        items: items
            .map(
              (item) => (
                id: item.id,
                expectedUpdatedAt: item.updatedAt!,
                amountRub: type == 'goods_payment'
                    ? _goodsPaymentAmountRub(item, purchase)
                    : _deliveryPaymentAmountRub(item),
              ),
            )
            .toList(growable: false),
      );
      if (!mounted) return;
      _refreshDetail();
    } catch (error) {
      if (!mounted) return;
      _showActionError(
        error,
        action: type == 'goods_payment'
            ? 'отметить оплату товаров клиента'
            : 'отметить оплату доставки клиента',
      );
    } finally {
      _updatingPaymentKeys.remove(actionKey);
      if (mounted) _refreshDetail();
    }
  }

  void _refreshDetail() {
    ref.invalidate(spV2PurchaseDetailProvider(widget.purchaseId));
    unawaited(
      ref.read(spV2PurchasesControllerProvider.notifier).load(silent: true),
    );
  }

  void _showActionError(Object error, {required String action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_spActionErrorMessage(context, error, action: action)),
      ),
    );
  }
}

String _spActionErrorMessage(
  BuildContext context,
  Object error, {
  required String action,
}) {
  if ((error is DioException &&
          error.response?.data is Map &&
          (error.response?.data as Map)['code'] == 'SP_BULK_ITEMS_STALE') ||
      (error is StateError && error.message == 'missing-version')) {
    return tr(
      context,
      ru: 'Данные товаров изменились. Обновите закупку и повторите действие.',
      zh: '商品数据已改变，请刷新采购后重试。',
    );
  }
  if ((error is StateError && error.message == 'atomic-bulk-unavailable') ||
      (error is DioException && error.response?.statusCode == 404)) {
    return tr(
      context,
      ru: 'Действие сейчас недоступно. Обновите закупку; если проблема повторится, обратитесь в поддержку.',
      zh: '此操作暂不可用，请刷新采购。如果问题持续，请联系支持。',
    );
  }
  return tr(
    context,
    ru: 'Не удалось $action. Данные сохранены в форме. Проверьте соединение и повторите попытку.',
    en: 'Failed to $action. Your entries are still in the form. Check your connection and try again.',
    be: 'Не атрымалася $action. Даныя захаваны ў форме. Праверце злучэнне і паўтарыце спробу.',
    zh: '操作失败，表单内容已保留。请检查网络后重试。',
  );
}

String _currencySymbol(String currency) => currency == 'RUB' ? '₽' : '¥';

String _formatRub(double value) => '${value.toStringAsFixed(0)} ₽';

int? _readPositiveInt(String value) {
  final parsed = int.tryParse(value.trim());
  return parsed != null && parsed > 0 ? parsed : null;
}

double? _readDecimalInput(String value) {
  final normalized = value.trim().replaceAll(',', '.');
  if (normalized.isEmpty) return null;
  return double.tryParse(normalized);
}

double _itemBaseRub(SpV2Item item, SpV2Purchase purchase) {
  final quantity = item.quantity <= 0 ? 1 : item.quantity;
  if (purchase.currency == 'RUB') {
    return item.clientPriceRub * quantity;
  }
  if (item.clientPriceRub > 0) return item.clientPriceRub * quantity;
  if (purchase.purchaseRate > 0 && item.clientPriceYuan > 0) {
    return item.clientPriceYuan * purchase.purchaseRate * quantity;
  }
  return 0;
}

double _itemCostRub(SpV2Item item, SpV2Purchase purchase) {
  final quantity = item.quantity <= 0 ? 1 : item.quantity;
  if (item.costPriceRub > 0) return item.costPriceRub * quantity;
  if (purchase.purchaseRate > 0 && item.purchasePriceYuan > 0) {
    return item.purchasePriceYuan * purchase.purchaseRate * quantity;
  }
  return 0;
}

double _itemProfitRub(SpV2Item item, SpV2Purchase purchase) {
  final goods = _itemBaseRub(item, purchase);
  final cost = _itemCostRub(item, purchase);
  final goodsMargin = goods - cost;
  final deliveryMargin =
      item.shippingCostRub > 0 || item.shippingCostActualRub > 0
      ? item.shippingCostRub - item.shippingCostActualRub
      : 0.0;
  return goodsMargin + deliveryMargin;
}

double? _itemTotalRubWithClientPrice(
  SpV2Item item,
  SpV2Purchase purchase,
  double clientPrice,
) {
  final quantity = item.quantity <= 0 ? 1 : item.quantity;
  final goodsRub = purchase.currency == 'RUB'
      ? clientPrice * quantity
      : purchase.purchaseRate > 0
      ? clientPrice * purchase.purchaseRate * quantity
      : null;
  if (goodsRub == null) return null;
  return goodsRub + item.shippingCostRub + item.additionalExpensesRub;
}

double? _goodsPaymentAmountRub(SpV2Item item, SpV2Purchase purchase) {
  final value = _itemBaseRub(item, purchase);
  return value > 0 ? value : null;
}

double? _deliveryPaymentAmountRub(SpV2Item item) {
  return item.shippingCostRub > 0 ? item.shippingCostRub : null;
}

double _itemGoodsPaidRub(SpV2Item item, SpV2Purchase purchase) {
  final paid = item.payments
      .where((payment) => payment.type == 'goods_payment' && payment.isPaid)
      .fold<double>(0, (sum, payment) => sum + payment.amountRub);
  if (paid > 0) return paid;
  return item.isGoodsPaid ? _itemBaseRub(item, purchase) : 0;
}

double _itemDeliveryPaidRub(SpV2Item item) {
  final paid = item.payments
      .where((payment) => payment.type == 'delivery_payment' && payment.isPaid)
      .fold<double>(0, (sum, payment) => sum + payment.amountRub);
  if (paid > 0) return paid;
  return item.isDeliveryPaid ? item.shippingCostRub : 0;
}

double _itemTotalRub(SpV2Item item, SpV2Purchase purchase) {
  if (item.totalDueRub > 0) return item.totalDueRub;
  return _itemBaseRub(item, purchase) +
      item.shippingCostRub +
      item.additionalExpensesRub;
}

String _digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

String _telegramUsername(String value) {
  var username = value.trim();
  if (username.startsWith('https://t.me/')) {
    username = username.replaceFirst('https://t.me/', '');
  }
  if (username.startsWith('http://t.me/')) {
    username = username.replaceFirst('http://t.me/', '');
  }
  if (username.startsWith('@')) username = username.substring(1);
  return username.split('/').first.trim();
}

Future<void> _launchContactUrl(
  BuildContext context,
  String value,
  Uri Function(String value) uriBuilder, {
  Uri Function(String value)? fallbackBuilder,
  String? copyValue,
  String copyMessage = 'Контакт скопирован',
}) async {
  final prepared = value.trim();
  if (prepared.isEmpty) return;
  try {
    final primary = uriBuilder(prepared);
    final opened = await launchUrl(
      primary,
      mode: LaunchMode.externalApplication,
    );
    if (opened) return;
    if (fallbackBuilder != null) {
      final fallbackOpened = await launchUrl(
        fallbackBuilder(prepared),
        mode: LaunchMode.externalApplication,
      );
      if (fallbackOpened) return;
    }
  } catch (_) {
    // Если диплинк не поддержан, ниже дадим безопасный fallback через копирование.
  }

  await Clipboard.setData(ClipboardData(text: copyValue ?? prepared));
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(copyMessage)));
}

Uri? _normalizeExternalLink(String value) {
  var prepared = value.trim();
  if (prepared.isEmpty) return null;
  if (!prepared.contains('://')) {
    prepared = 'https://$prepared';
  }
  final uri = Uri.tryParse(prepared);
  if (uri == null || uri.host.trim().isEmpty) return null;
  return uri;
}

Future<void> _openExternalLink(BuildContext context, String value) async {
  final uri = _normalizeExternalLink(value);
  if (uri == null) {
    await Clipboard.setData(ClipboardData(text: value.trim()));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            context,
            ru: 'Ссылка скопирована',
            en: 'Reference Copyed',
            be: 'Спасылка скапіравана',
            zh: '复制参考资料',
          ),
        ),
      ),
    );
    return;
  }

  try {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (opened) return;
  } catch (_) {
    // Если система не смогла открыть ссылку, ниже даём fallback.
  }

  await Clipboard.setData(ClipboardData(text: uri.toString()));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        tr(
          context,
          ru: 'Ссылка скопирована',
          en: 'Reference Copyed',
          be: 'Спасылка скапіравана',
          zh: '复制参考资料',
        ),
      ),
    ),
  );
}

List<PhotoItem> _spMediaPhotos(List<SpV2Media> media) {
  return media
      .where((entry) => entry.url.trim().isNotEmpty)
      .map(
        (entry) => PhotoItem(
          id: entry.id,
          url: ApiConfig.getMediaUrl(entry.url),
          date: DateTime.now(),
        ),
      )
      .toList(growable: false);
}

void _openSpMediaGallery(
  BuildContext context,
  List<SpV2Media> media, {
  int initialIndex = 0,
}) {
  final photos = _spMediaPhotos(media);
  if (photos.isEmpty) return;
  final safeIndex = initialIndex.clamp(0, photos.length - 1).toInt();
  Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PhotoViewerScreen(
        item: photos[safeIndex],
        allPhotos: photos,
        initialIndex: safeIndex,
      ),
    ),
  );
}

class _CustomerContactActions extends StatelessWidget {
  final SpV2Customer customer;
  final VoidCallback? onEdit;

  const _CustomerContactActions({required this.customer, this.onEdit});

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[];
    final phone = customer.phone?.trim();
    if (phone != null && phone.isNotEmpty) {
      actions.add(
        _ContactActionChip(
          icon: Icons.call_rounded,
          label: tr(
            context,
            ru: 'Позвонить',
            en: 'Call',
            be: 'Патэлефанаваць',
            zh: '调调',
          ),
          onTap: () => _launchContactUrl(
            context,
            phone,
            (value) => Uri(scheme: 'tel', path: value),
            copyMessage: 'Телефон скопирован',
          ),
        ),
      );
    }
    final telegram = customer.telegram?.trim();
    if (telegram != null && telegram.isNotEmpty) {
      actions.add(
        _ContactActionChip(
          icon: Icons.send_rounded,
          label: 'Telegram',
          onTap: () async {
            final username = _telegramUsername(telegram);
            await _launchContactUrl(
              context,
              username,
              (value) => Uri.parse('tg://resolve?domain=$value'),
              fallbackBuilder: (value) => Uri.parse('https://t.me/$value'),
              copyValue: username.isEmpty ? telegram : '@$username',
              copyMessage: 'Telegram скопирован',
            );
          },
        ),
      );
    }
    final whatsapp = customer.whatsapp?.trim().isNotEmpty == true
        ? customer.whatsapp!.trim()
        : phone;
    if (whatsapp != null && whatsapp.isNotEmpty) {
      actions.add(
        _ContactActionChip(
          icon: Icons.chat_bubble_rounded,
          label: 'WhatsApp',
          onTap: () => _launchContactUrl(
            context,
            _digitsOnly(whatsapp),
            (value) => Uri.parse('https://wa.me/$value'),
            copyValue: whatsapp,
            copyMessage: 'WhatsApp/телефон скопирован',
          ),
        ),
      );
    }
    final wechat = customer.wechat?.trim();
    if (wechat != null && wechat.isNotEmpty) {
      actions.add(
        _ContactActionChip(
          icon: Icons.forum_rounded,
          label: 'WeChat',
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: wechat));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tr(
                    context,
                    ru: 'WeChat скопирован',
                    en: 'WeChat copied',
                    be: 'WeChat скапіраваны',
                    zh: 'WeChat 复制',
                  ),
                ),
              ),
            );
          },
        ),
      );
    }
    final vk = customer.vk?.trim();
    if (vk != null && vk.isNotEmpty) {
      actions.add(
        _ContactActionChip(
          icon: Icons.alternate_email_rounded,
          label: 'VK',
          onTap: () => _launchContactUrl(
            context,
            vk,
            (value) => value.startsWith('http')
                ? Uri.parse(value)
                : Uri.parse('https://vk.com/$value'),
            copyValue: vk,
            copyMessage: 'VK скопирован',
          ),
        ),
      );
    }
    final max = customer.max?.trim();
    if (max != null && max.isNotEmpty) {
      actions.add(
        _ContactActionChip(
          icon: Icons.forum_rounded,
          label: 'MAX',
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: max));
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  tr(
                    context,
                    ru: 'MAX контакт скопирован',
                    en: 'MAX contact copied',
                    be: 'MAX кантакт скапіраваны',
                    zh: '复制MAX 联系人',
                  ),
                ),
              ),
            );
          },
        ),
      );
    }
    if (onEdit != null) {
      actions.add(
        _ContactActionChip(
          icon: Icons.edit_rounded,
          label: tr(
            context,
            ru: 'Изменить',
            en: 'Edit',
            be: 'Змяніць',
            zh: '编辑编辑',
          ),
          onTap: onEdit!,
        ),
      );
    }

    if (actions.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 8, children: actions);
  }
}

class _ContactActionChip extends StatelessWidget {
  final IconData icon;
  final String? label;
  final VoidCallback onTap;

  const _ContactActionChip({
    required this.icon,
    required this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.brandPrimary.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: label == null ? 10 : 12,
            vertical: 9,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: context.brandInk),
              if (label != null) ...[
                const SizedBox(width: 6),
                Text(
                  label!,
                  style: TextStyle(
                    color: context.brandInk,
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PurchaseLifecycleCard extends StatelessWidget {
  final SpV2Purchase purchase;

  const _PurchaseLifecycleCard({required this.purchase});

  @override
  Widget build(BuildContext context) {
    final stage = spPurchaseCreationStageForStatus(purchase.status);
    final fallbackStageAt = purchase.updatedAt ?? purchase.createdAt;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.route_rounded, color: context.brandInk, size: 20),
              const SizedBox(width: 8),
              Text(
                tr(
                  context,
                  ru: 'Этапы закупки',
                  en: 'Procurement phases',
                  be: 'Этапы закупкі',
                  zh: '采购阶段',
                ),
                style: TextStyle(
                  color: context.appInk,
                  fontFamily: 'Gilroy',
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SpPurchaseLifecycleSummary(
            currentStage: stage,
            startedAt: purchase.startedAt ?? purchase.createdAt,
            dispatchedFromChinaAt:
                purchase.dispatchedFromChinaAt ??
                (purchase.status == 'in_transit' ? fallbackStageAt : null),
            completedAt:
                purchase.completedAt ??
                (stage == SpPurchaseCreationStage.delivered
                    ? fallbackStageAt
                    : null),
          ),
        ],
      ),
    );
  }
}

class _EditPurchaseSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;
  final bool purchaseKindsEnabled;

  const _EditPurchaseSheet({
    required this.purchase,
    required this.purchaseKindsEnabled,
  });

  @override
  ConsumerState<_EditPurchaseSheet> createState() => _EditPurchaseSheetState();
}

class _EditPurchaseSheetState extends ConsumerState<_EditPurchaseSheet> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final SpPurchaseCreationStage _initialStage;
  late SpPurchaseCreationTimelineValue _timeline;
  late String _kind;
  late String _currency;
  late SpV2ClientCardSections _clientCardSections;
  bool _isSaving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.purchase.title);
    _descriptionController = TextEditingController(
      text: widget.purchase.description ?? '',
    );
    _kind = widget.purchase.kind;
    _currency = widget.purchase.currency;
    _clientCardSections = widget.purchase.clientCardSections;
    _initialStage = spPurchaseCreationStageForStatus(widget.purchase.status);
    _timeline = SpPurchaseCreationTimelineValue.fromExisting(
      status: widget.purchase.status,
      startedAt: widget.purchase.startedAt,
      dispatchedFromChinaAt: widget.purchase.dispatchedFromChinaAt,
      completedAt: widget.purchase.completedAt,
      createdAt: widget.purchase.createdAt,
      updatedAt: widget.purchase.updatedAt,
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UnsavedFormGuard(
    controllers: [_titleController, _descriptionController],
    extraState:
        '$_kind:$_currency:${_timeline.stage}:${_timeline.startedAt}:${_timeline.dispatchedFromChinaAt}:${_timeline.completedAt}:${_clientCardSections.toJson()}',
    isBusy: _isSaving,
    child: SpFinanceModalSurface(
      icon: Icons.edit_calendar_rounded,
      title: tr(context, ru: 'Редактировать закупку', zh: '编辑采购'),
      showCloseButton: false,
      keyboardAware: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            ProcurementField(
              controller: _titleController,
              label: tr(context, ru: 'Название закупки', zh: '采购名称'),
            ),
            ProcurementField(
              controller: _descriptionController,
              label: tr(context, ru: 'Комментарий', zh: '备注'),
              maxLines: 4,
            ),
            if (widget.purchaseKindsEnabled)
              SpOrganizerPurchaseKindSelector(
                value: _kind,
                onChanged: (value) => setState(() => _kind = value),
              ),
            SpCurrencySelector(
              value: _currency,
              onChanged: (value) => setState(() => _currency = value),
            ),
            SpPurchaseStatusDatesEditor(
              value: _timeline,
              onChanged: (value) => setState(() {
                _timeline = value;
                _error = null;
              }),
            ),
            SpPurchaseClientSectionsEditor(
              value: _clientCardSections,
              onChanged: (value) => setState(() {
                _clientCardSections = value;
                _error = null;
              }),
            ),
            if (_error != null)
              CargoProfileNotice(
                title: tr(context, ru: 'Не удалось сохранить', zh: '无法保存'),
                message: _error!,
              ),
          ],
        ),
      ),
      footer: ProcurementActions(
        confirmKey: const Key('sp-purchase-edit-save'),
        cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
        confirmLabel: _isSaving
            ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
            : tr(context, ru: 'Сохранить', zh: '保存'),
        onCancel: _isSaving ? null : () => Navigator.of(context).maybePop(),
        onConfirm: _isSaving ? null : _save,
      ),
    ),
  );

  Future<void> _save() async {
    if (_isSaving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Укажите название СП');
      return;
    }
    setState(() {
      _isSaving = true;
      _error = null;
    });
    try {
      final stageChanged = _timeline.stage != _initialStage;
      final status = stageChanged
          ? _timeline.backendStatus
          : widget.purchase.status;
      await ref
          .read(spV2RepositoryProvider)
          .updatePurchaseLifecycle(
            widget.purchase.id,
            title: title,
            kind: widget.purchaseKindsEnabled ? _kind : null,
            description: _descriptionController.text.trim(),
            status: status,
            currency: _currency,
            isAcceptingItems: status == 'open',
            startedAt: _timeline.startedAt,
            dispatchedFromChinaAt: _timeline.dispatchedFromChinaAt,
            completedAt: _timeline.completedAt,
            clientCardSections: _clientCardSections,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _PurchaseRateSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;

  const _PurchaseRateSheet({required this.purchase});

  @override
  ConsumerState<_PurchaseRateSheet> createState() => _PurchaseRateSheetState();
}

class _PurchaseRateSheetState extends ConsumerState<_PurchaseRateSheet> {
  late final TextEditingController _rateController;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _rateController = TextEditingController(
      text: widget.purchase.purchaseRate > 0
          ? widget.purchase.purchaseRate.toString()
          : '',
    );
  }

  @override
  void dispose() {
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => UnsavedFormGuard(
    controllers: [_rateController],
    isBusy: _saving,
    child: SpFinanceModalSurface(
      icon: Icons.currency_exchange_rounded,
      title: tr(context, ru: 'Курс юаня', zh: '人民币汇率'),
      keyboardAware: true,
      showCloseButton: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            ProcurementField(
              controller: _rateController,
              label: tr(context, ru: 'Курс юаня, ₽ за ¥', zh: '人民币汇率（₽/¥）'),
              hint: tr(context, ru: '12,80', zh: '12.80'),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
            ),
            CargoProfileNotice(
              title: tr(context, ru: 'Что пересчитается', zh: '汇率影响范围'),
              message: tr(
                context,
                ru: 'Курс применяется к рублёвым итогам, оплатам и прибыли. Цены в юанях сохраняются.',
                zh: '汇率用于计算卢布总额、付款和利润。人民币价格保持不变。',
              ),
              icon: 'menuPayment',
              error: false,
            ),
            if (_error != null)
              CargoProfileNotice(
                title: tr(context, ru: 'Проверьте курс', zh: '请检查汇率'),
                message: _error!,
              ),
          ],
        ),
      ),
      footer: ProcurementActions(
        cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
        confirmLabel: _saving
            ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
            : tr(context, ru: 'Сохранить курс', zh: '保存汇率'),
        onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
        onConfirm: _saving ? null : _save,
      ),
    ),
  );

  Future<void> _save() async {
    if (_saving) return;
    final rate = double.tryParse(
      _rateController.text.trim().replaceAll(',', '.'),
    );
    if (rate == null || !rate.isFinite || rate <= 0) {
      setState(
        () => _error = tr(
          context,
          ru: 'Укажите курс юаня больше 0.',
          zh: '请输入大于 0 的人民币汇率。',
        ),
      );
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      await ref
          .read(spV2RepositoryProvider)
          .updatePurchase(widget.purchase.id, purchaseRate: rate);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _TabsBar extends StatelessWidget {
  const _TabsBar({required this.selectedTab, required this.onChanged});

  final _PurchaseDetailTab selectedTab;
  final ValueChanged<_PurchaseDetailTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      key: const ValueKey('sp-purchase-section-navigation'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        SpWorkflowSegments<_PurchaseDetailTab>(
          options: [
            (_PurchaseDetailTab.items, tr(context, ru: 'Товары', zh: '商品')),
            (_PurchaseDetailTab.tracks, tr(context, ru: 'Доставка', zh: '配送')),
            (_PurchaseDetailTab.finance, tr(context, ru: 'Оплаты', zh: '付款')),
          ],
          selected: selectedTab,
          onSelected: onChanged,
          wrapOption: (tab, select, child) => TrainingTarget(
            id: 'organizer.tab.${tab.name}',
            onActivate: select,
            child: child,
          ),
        ),
        Row(
          spacing: 8,
          children: [
            for (final (tab, label) in [
              (
                _PurchaseDetailTab.participants,
                tr(context, ru: 'Участники', zh: '参与者'),
              ),
              (
                _PurchaseDetailTab.settings,
                tr(context, ru: 'Настройки', zh: '设置'),
              ),
            ])
              Expanded(
                child: TrainingTarget(
                  id: 'organizer.tab.${tab.name}',
                  onActivate: () => onChanged(tab),
                  child: Semantics(
                    selected: selectedTab == tab,
                    child: OutlinedButton(
                      style: design.outline(
                        fill: selectedTab == tab
                            ? design.muted
                            : design.surface,
                        height: 42,
                        radius: 11,
                      ),
                      onPressed: () => onChanged(tab),
                      child: Text(label, textAlign: TextAlign.center),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _PurchaseSettingsTab extends StatelessWidget {
  const _PurchaseSettingsTab({
    super.key,
    required this.purchase,
    required this.purchaseId,
    required this.showCalculation,
    required this.showFulfillment,
    required this.onEdit,
    required this.onEditRate,
    required this.onExport,
    required this.onToggle,
  });

  final SpV2Purchase purchase;
  final int purchaseId;
  final bool showCalculation;
  final bool showFulfillment;
  final VoidCallback onEdit;
  final VoidCallback onEditRate;
  final VoidCallback? onExport;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Text(
          label('Настройки', '设置'),
          style: SpFinanceUi.sectionTitleStyle(context),
        ),
        CargoProfileCard(
          children: [
            SpSettingRow(
              title: label('Название закупки', '采购名称'),
              value: purchase.title,
              icon: 'profileEdit',
              onTap: purchase.isArchived ? null : onEdit,
            ),
            if (purchase.currency == 'CNY') ...[
              const CargoProfileDivider(),
              SpSettingRow(
                title: label('Курс расчёта', '结算汇率'),
                value: purchase.purchaseRate > 0
                    ? '1 ¥ = ${procurementAmount(context, purchase.purchaseRate, symbol: '')} ₽'
                    : label('Не указан', '未设置'),
                icon: 'menuPayment',
                onTap: purchase.isArchived ? null : onEditRate,
              ),
            ],
            const CargoProfileDivider(),
            SpSettingRow(
              title: label('Этапы и даты', '阶段和日期'),
              icon: 'procurementCalendar',
              onTap: () => showSpFinanceModalSheet<void>(
                context: context,
                builder: (context) => CargoProfileSheet(
                  title: label('Этапы и даты', '阶段和日期'),
                  footer: purchase.isArchived
                      ? null
                      : OutlinedButton(
                          style: procurementOutline(context),
                          onPressed: () {
                            Navigator.of(context).pop();
                            onEdit();
                          },
                          child: Text(label('Редактировать', '编辑')),
                        ),
                  child: _PurchaseLifecycleCard(purchase: purchase),
                ),
              ),
            ),
            const CargoProfileDivider(),
            SpSettingRow(
              title: label('Видимость данных для клиентов', '客户可见数据'),
              icon: 'menuProfile',
              onTap: purchase.isArchived ? null : onEdit,
            ),
          ],
        ),
        if (onExport != null)
          SpSettingRow(
            title: label('Экспортировать закупку', '导出采购'),
            icon: 'procurementBlank',
            onTap: onExport,
          ),
        if (!purchase.isArchived)
          OutlinedButton(
            style: procurementOutline(context),
            onPressed: onToggle,
            child: Text(
              purchase.isAcceptingItems
                  ? label('Закрыть приём', '停止接收')
                  : label('Открыть приём', '开放接收'),
            ),
          ),
        if (!purchase.isArchived && (showCalculation || showFulfillment))
          SpOrganizerWorkspacePanel(
            purchaseId: purchaseId,
            showCalculation: showCalculation,
            showFulfillment: showFulfillment,
          ),
      ],
    );
  }
}

class _ItemsTab extends StatelessWidget {
  final SpV2Purchase purchase;
  final VoidCallback onAddItem;
  final VoidCallback onBulkPrice;
  final VoidCallback onBulkDelivery;
  final VoidCallback? onBulkManage;
  final ValueChanged<SpV2Item> onEditItem;
  final ValueChanged<SpV2Item> onTogglePurchased;
  final ValueChanged<SpV2Item> onToggleGoodsPaid;
  final ValueChanged<SpV2Item> onToggleDeliveryPaid;

  const _ItemsTab({
    super.key,
    required this.purchase,
    required this.onAddItem,
    required this.onBulkPrice,
    required this.onBulkDelivery,
    required this.onBulkManage,
    required this.onEditItem,
    required this.onTogglePurchased,
    required this.onToggleGoodsPaid,
    required this.onToggleDeliveryPaid,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final items = purchase.items;
    final add = commerceText(context, 'Добавить товар');
    final addIcon = CargoIcon(
      'procurementPlus',
      width: 17,
      height: 17,
      color: items.isEmpty ? design.onAccent : design.ink,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                tr(context, ru: 'Товары', zh: '商品'),
                style: SpFinanceUi.sectionTitleStyle(context),
              ),
            ),
            if (!purchase.isArchived && items.isNotEmpty)
              OutlinedButton.icon(
                key: const ValueKey('sp-add-item-tab-action'),
                onPressed: onAddItem,
                icon: addIcon,
                label: Text(tr(context, ru: 'Добавить', zh: '添加')),
                style: procurementOutline(
                  context,
                  height: 42,
                  size: 13,
                  radius: 10,
                ),
              ),
          ],
        ),
        if (items.isEmpty) ...[
          HelpStateCard(
            icon: 'helpBox',
            title: tr(context, ru: 'Товаров пока нет', zh: '暂无商品'),
            message: purchase.isArchived
                ? null
                : tr(
                    context,
                    ru: 'Добавьте первую позицию в закупку.',
                    zh: '请添加第一个商品。',
                  ),
          ),
          if (!purchase.isArchived)
            FilledButton.icon(
              key: const ValueKey('sp-add-item-tab-action'),
              onPressed: onAddItem,
              icon: addIcon,
              label: Text(add),
              style: procurementFilled(context),
            ),
        ] else ...[
          if (!purchase.isArchived)
            SpSettingRow(
              title: tr(context, ru: 'Массовые действия', zh: '批量操作'),
              icon: 'menuJoint',
              onTap: () => showSpFinanceModalSheet<void>(
                context: context,
                builder: (context) => CargoProfileSheet(
                  title: tr(context, ru: 'Массовые действия', zh: '批量操作'),
                  child: CargoProfileCard(
                    children: [
                      if (onBulkManage != null)
                        SpSettingRow(
                          title: tr(
                            context,
                            ru: 'Статус, перенос и архив',
                            zh: '状态、转移和归档',
                          ),
                          onTap: () {
                            Navigator.of(context).pop();
                            onBulkManage!();
                          },
                        ),
                      SpSettingRow(
                        title: tr(context, ru: 'Цена для клиента', zh: '客户价格'),
                        onTap: () {
                          Navigator.of(context).pop();
                          onBulkPrice();
                        },
                      ),
                      const CargoProfileDivider(),
                      SpSettingRow(
                        title: tr(
                          context,
                          ru: 'Распределить доставку',
                          zh: '分摊运费',
                        ),
                        onTap: () {
                          Navigator.of(context).pop();
                          onBulkDelivery();
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          for (final item in items)
            _ItemCard(
              item: item,
              purchase: purchase,
              onTap: () => onEditItem(item),
              onTogglePurchased: () => onTogglePurchased(item),
              onToggleGoodsPaid: () => onToggleGoodsPaid(item),
              onToggleDeliveryPaid: () => onToggleDeliveryPaid(item),
            ),
        ],
      ],
    );
  }
}

enum _BulkClientPriceMode { same, percent, fixed }

class _BulkClientPriceSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;
  final bool atomicBulkEnabled;

  const _BulkClientPriceSheet({
    required this.purchase,
    required this.atomicBulkEnabled,
  });

  @override
  ConsumerState<_BulkClientPriceSheet> createState() =>
      _BulkClientPriceSheetState();
}

class _BulkClientPriceSheetState extends ConsumerState<_BulkClientPriceSheet> {
  final _percentController = TextEditingController(text: '10');
  final _fixedController = TextEditingController();
  _BulkClientPriceMode _mode = _BulkClientPriceMode.percent;
  bool _onlyEmpty = true;
  bool _isSaving = false;

  @override
  void dispose() {
    _percentController.dispose();
    _fixedController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final symbol = _currencySymbol(widget.purchase.currency);
    final eligible = _eligibleItems().length;

    return UnsavedFormGuard(
      controllers: [_percentController, _fixedController],
      isBusy: _isSaving,
      extraState: _mode.name,
      child: SpFinanceModalSurface(
        icon: Icons.payments_outlined,
        title: tr(context, ru: 'Цена для клиента', zh: '客户价格'),
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),

        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            SpInfoNotice(
              title: tr(
                context,
                ru: 'На что влияет расчёт',
                en: 'What is affected by the calculation',
                be: 'На што ўплывае разлік',
                zh: '受计算影响的程度',
              ),
              message: tr(
                context,
                ru: 'Будет заполнено поле «Цена клиента за 1 шт.» у выбранных товаров. Финансы и прибыль пересчитаются от новой цены клиента.',
                en: 'The client\'s account for 1 unit will be filled in from the selected items. Finances and profits will be converted from the customer\'s new price.',
                be: 'Будзе запоўнена поле «Цана кліента за 1 шт.» у выбраных тавараў. Фінансы і прыбытак пералічацца ад новай цэны кліента.',
                zh: '1个单位的客户账户将从选定项目中填入,资金和利润将从客户的新价格中转换。',
              ),
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: 12),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'Без наценки',
                en: 'No margin',
                be: 'Без нацэнкі',
                zh: '无差幅度',
              ),
              subtitle: tr(
                context,
                ru: 'Цена клиента = цена выкупа',
                en: 'Client price = purchase price',
                be: 'Кошт кліента = цана выкупу',
                zh: '客户价格=购买价格',
              ),
              icon: Icons.price_check_rounded,
              selected: _mode == _BulkClientPriceMode.same,
              onTap: () => setState(() => _mode = _BulkClientPriceMode.same),
            ),
            const SizedBox(height: 8),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'Добавить процент',
                en: 'Add percentage',
                be: 'Дадаць працэнт',
                zh: '增加百分比',
              ),
              subtitle: tr(
                context,
                ru: 'Например, цена выкупа +10%',
                en: 'For example, purchase price +10%',
                be: 'Напрыклад, цана выкупу +10%',
                zh: '例如，采购价 +10%',
              ),
              icon: Icons.percent_rounded,
              selected: _mode == _BulkClientPriceMode.percent,
              onTap: () => setState(() => _mode = _BulkClientPriceMode.percent),
            ),
            if (_mode == _BulkClientPriceMode.percent) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _percentController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: SpFinanceUi.inputDecoration(
                  context,
                  labelText: tr(
                    context,
                    ru: 'Наценка',
                    en: 'The margin',
                    be: 'Насенка',
                    zh: '差差差幅度',
                  ),
                  suffixText: '%',
                ),
              ),
            ],
            const SizedBox(height: 8),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'Добавить фиксированно',
                en: 'Add fixed',
                be: 'Дадаць фіксавана',
                zh: '添加固定',
              ),
              subtitle: tr(
                context,
                ru: 'Например, к каждому товару +20 $symbol',
                en: 'For example, for each item +20 $symbol',
                be: 'Напрыклад, да кожнага тавару +20 $symbol',
                zh: '例如,每个项目+20 $symbol',
              ),
              icon: Icons.add_card_rounded,
              selected: _mode == _BulkClientPriceMode.fixed,
              onTap: () => setState(() => _mode = _BulkClientPriceMode.fixed),
            ),
            if (_mode == _BulkClientPriceMode.fixed) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _fixedController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: SpFinanceUi.inputDecoration(
                  context,
                  labelText: tr(
                    context,
                    ru: 'Фиксированная наценка',
                    en: 'Fixed margin',
                    be: 'Фіксаваная нацэнка',
                    zh: '固定比差',
                  ),
                  suffixText: symbol,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _onlyEmpty,
                activeThumbColor: context.brandPrimary,
                onChanged: (value) => setState(() => _onlyEmpty = value),
                title: Text(
                  tr(
                    context,
                    ru: 'Только пустые цены клиента',
                    en: 'Only empty client prices',
                    be: 'Толькі пустыя цэны кліента',
                    zh: '只有空客户端价格',
                  ),
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w900,
                  ),
                ),
                subtitle: Text(
                  tr(
                    context,
                    ru: 'Если выключить — пересчитаем все товары с ценой выкупа.',
                    en: 'Turn this off to recalculate all items with a purchase price.',
                    be: 'Калі адключыць, пералічым усе тавары з цаной выкупу.',
                    zh: '关闭后将重新计算所有已填写采购价的商品。',
                  ),
                  style: SpFinanceUi.labelStyle(context),
                ),
              ),
            ),
            const SizedBox(height: 8),
            _FinanceMiniMetric(
              label: tr(
                context,
                ru: 'Будет обновлено',
                en: 'To be updated',
                be: 'будзе абноўлена',
                zh: '有待更新',
              ),
              value: '$eligible товаров',
              warning: eligible == 0,
            ),
          ],
        ),
        footer: ProcurementActions(
          cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
          confirmLabel: _isSaving
              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
              : tr(context, ru: 'Проставить цены', zh: '保存价格'),
          onCancel: _isSaving ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _isSaving ? null : _save,
        ),
      ),
    );
  }

  List<SpV2Item> _eligibleItems() {
    return widget.purchase.items
        .where((item) {
          final purchasePrice = item.purchasePriceForCurrency(
            widget.purchase.currency,
          );
          if (purchasePrice <= 0) return false;
          if (!_onlyEmpty) return true;
          return item.clientPriceForCurrency(widget.purchase.currency) <= 0;
        })
        .toList(growable: false);
  }

  double? _clientPriceFor(SpV2Item item) {
    final base = item.purchasePriceForCurrency(widget.purchase.currency);
    if (base <= 0) return null;
    final value = switch (_mode) {
      _BulkClientPriceMode.same => base,
      _BulkClientPriceMode.percent =>
        base * (1 + ((_readDecimalInput(_percentController.text) ?? 0) / 100)),
      _BulkClientPriceMode.fixed =>
        base + (_readDecimalInput(_fixedController.text) ?? 0),
    };
    return double.parse(value.clamp(0, double.infinity).toStringAsFixed(2));
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final items = _eligibleItems();
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Нет товаров с ценой выкупа для обновления',
              en: 'No purchase items for renewal',
              be: 'Няма тавараў з цаной выкупу для абнаўлення',
              zh: '没有用于续展的购置项目',
            ),
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final repository = ref.read(spV2RepositoryProvider);
      final canApplyAtomically =
          widget.atomicBulkEnabled &&
          items.every((item) => item.updatedAt != null);
      if (canApplyAtomically) {
        await repository.applyBulkItemUpdates(
          widget.purchase.id,
          operation: 'client_price',
          items: items
              .map((item) {
                final clientPrice = _clientPriceFor(item)!;
                return SpV2BulkItemUpdate(
                  id: item.id,
                  expectedUpdatedAt: item.updatedAt!,
                  clientPriceRub: widget.purchase.currency == 'RUB'
                      ? clientPrice
                      : null,
                  clientPriceYuan: widget.purchase.currency == 'RUB'
                      ? null
                      : clientPrice,
                  totalDueRub: _itemTotalRubWithClientPrice(
                    item,
                    widget.purchase,
                    clientPrice,
                  ),
                );
              })
              .toList(growable: false),
        );
      } else {
        throw StateError('atomic-bulk-unavailable');
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _spActionErrorMessage(
              context,
              error,
              action: 'массово проставить цены клиента',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

enum _BulkDeliveryMode { weight, items, units, customers }

class _BulkDeliverySheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;
  final bool atomicBulkEnabled;

  const _BulkDeliverySheet({
    required this.purchase,
    required this.atomicBulkEnabled,
  });

  @override
  ConsumerState<_BulkDeliverySheet> createState() => _BulkDeliverySheetState();
}

class _BulkDeliverySheetState extends ConsumerState<_BulkDeliverySheet> {
  final _actualTotalController = TextEditingController();
  final _clientTotalController = TextEditingController();
  _BulkDeliveryMode _mode = _BulkDeliveryMode.customers;
  bool _onlyEmpty = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (_hasWeights) _mode = _BulkDeliveryMode.weight;
    _actualTotalController.addListener(_rebuildPreview);
    _clientTotalController.addListener(_rebuildPreview);
  }

  @override
  void dispose() {
    _actualTotalController.removeListener(_rebuildPreview);
    _clientTotalController.removeListener(_rebuildPreview);
    _actualTotalController.dispose();
    _clientTotalController.dispose();
    super.dispose();
  }

  bool get _hasWeights =>
      widget.purchase.items.any((item) => item.actualWeightKg > 0);

  void _rebuildPreview() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final items = _targetItems();
    final actualTotal = _readDecimalInput(_actualTotalController.text) ?? 0;
    final clientTotal = _readDecimalInput(_clientTotalController.text) ?? 0;
    final actualMap = _allocate(actualTotal, items);
    final clientMap = _allocate(clientTotal, items);
    final margin = clientTotal - actualTotal;

    return UnsavedFormGuard(
      controllers: [_actualTotalController, _clientTotalController],
      isBusy: _isSaving,
      extraState: _mode.name,
      child: SpFinanceModalSurface(
        icon: Icons.local_shipping_outlined,
        title: tr(context, ru: 'Распределить доставку', zh: '分摊运费'),
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),

        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            SpInfoNotice(
              title: tr(
                context,
                ru: 'Как это работает',
                en: 'How it works',
                be: 'Як гэта працуе',
                zh: '如何运作',
              ),
              message: tr(
                context,
                ru: '«Доставка оплачена СП» — ваша себестоимость. «Доставка клиенту» — сумма, которую платят клиенты. Разница попадёт в расчётную прибыль организатора.',
                en: 'The delivery is paid for by the group buy, your cost. The delivery to the client is the amount paid by the customers. The difference will be in the organization\'s estimated profit.',
                be: '«Дастаўка аплачана СП» - ваша сабекошт. «Дастаўкі кліенту» - сума, якую плацяць кліенты. Розніца патрапіць у разліковую прыбытак арганізатара.',
                zh: '交付由集体购买支付,费用由你们支付。交付给客户的是客户支付的数额。差额在于组织的估计利润。',
              ),
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _actualTotalController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: tr(
                        context,
                        ru: 'СП оплатил',
                        en: 'JP paid',
                        be: 'СП аплаціў',
                        zh: '支付JPP',
                      ),
                      hintText: tr(
                        context,
                        ru: 'Себестоимость',
                        en: 'Cost price',
                        be: 'Сумяшчальнасць',
                        zh: '成本价格',
                      ),
                      suffixText: '₽',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _clientTotalController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: tr(
                        context,
                        ru: 'Клиентам',
                        en: 'Clients',
                        be: 'Кліентам',
                        zh: '客户',
                      ),
                      hintText: tr(
                        context,
                        ru: 'К оплате',
                        en: 'Amount due',
                        be: 'Да аплаты',
                        zh: '应付金额',
                      ),
                      suffixText: '₽',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'По весу товаров',
                en: 'By weight of goods',
                be: 'Па вазе тавараў',
                zh: '按货物重量计',
              ),
              subtitle: _hasWeights
                  ? 'Чем больше фактический вес, тем больше доля'
                  : 'Сначала заполните фактический вес у товаров',
              icon: Icons.scale_rounded,
              selected: _mode == _BulkDeliveryMode.weight,
              enabled: _hasWeights,
              onTap: () => setState(() => _mode = _BulkDeliveryMode.weight),
            ),
            const SizedBox(height: 8),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'Поровну по товарам',
                en: 'Equalization of goods',
                be: 'Параўнанне па таварах',
                zh: '货物衡平',
              ),
              subtitle: tr(
                context,
                ru: 'Каждая позиция получит одинаковую долю',
                en: 'Each entry will get the same share',
                be: 'Кожная пазіцыя атрымае аднолькавую долю',
                zh: '每个条目将获得相同的份额',
              ),
              icon: Icons.inventory_2_rounded,
              selected: _mode == _BulkDeliveryMode.items,
              onTap: () => setState(() => _mode = _BulkDeliveryMode.items),
            ),
            const SizedBox(height: 8),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'По количеству штук',
                en: 'By number of units',
                be: 'Па колькасці штук',
                zh: '按单位数分列的单位数',
              ),
              subtitle: tr(
                context,
                ru: 'Доля зависит от количества в товаре',
                en: 'The share depends on the quantity of goods',
                be: 'Доля залежыць ад колькасці ў тавары',
                zh: '份额取决于货物数量',
              ),
              icon: Icons.tag_rounded,
              selected: _mode == _BulkDeliveryMode.units,
              onTap: () => setState(() => _mode = _BulkDeliveryMode.units),
            ),
            const SizedBox(height: 8),
            _BulkModeTile(
              title: tr(
                context,
                ru: 'Поровну по клиентам',
                en: 'I\'ll straighten it out',
                be: 'Параўнаць па кліентам',
                zh: '我会解决的',
              ),
              subtitle: tr(
                context,
                ru: 'Сначала делим между клиентами, потом внутри клиента по его товарам',
                en: 'Split between customers first, then between each customer’s items',
                be: 'Спачатку дзелім паміж кліентамі, потым паміж таварамі кожнага кліента',
                zh: '先按客户分摊，再分摊至各客户的商品',
              ),
              icon: Icons.groups_rounded,
              selected: _mode == _BulkDeliveryMode.customers,
              onTap: () => setState(() => _mode = _BulkDeliveryMode.customers),
            ),
            const SizedBox(height: 12),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _onlyEmpty,
                activeThumbColor: context.brandPrimary,
                onChanged: (value) => setState(() => _onlyEmpty = value),
                title: Text(
                  tr(
                    context,
                    ru: 'Только пустые суммы доставки',
                    en: 'Only empty delivery amounts',
                    be: 'Толькі пустыя сумы дастаўкі',
                    zh: '仅空发件数量',
                  ),
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w900,
                  ),
                ),
                subtitle: Text(
                  tr(
                    context,
                    ru: 'Если выключить — текущие суммы доставки будут пересчитаны.',
                    en: 'If you turn it off, the current delivery will be recosted.',
                    be: 'Калі выключыць — бягучыя сумы дастаўкі будуць пералічаны.',
                    zh: '如果您关掉它, 将会重计当前交付的费用 。',
                  ),
                  style: SpFinanceUi.labelStyle(context),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _FinanceMiniMetric(
                    label: tr(
                      context,
                      ru: 'Будет обновлено',
                      en: 'To be updated',
                      be: 'будзе абноўлена',
                      zh: '有待更新',
                    ),
                    value: '${items.length} товаров',
                    warning: items.isEmpty,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FinanceMiniMetric(
                    label: tr(
                      context,
                      ru: 'Доход на доставке',
                      en: 'Delivery income',
                      be: 'Даход на дастаўцы',
                      zh: '交付收入',
                    ),
                    value: _formatRub(margin),
                    positive: margin > 0,
                    warning: margin < 0,
                  ),
                ),
              ],
            ),
            if (items.isNotEmpty && (actualTotal > 0 || clientTotal > 0)) ...[
              const SizedBox(height: 12),
              Text(
                tr(
                  context,
                  ru: 'Превью распределения',
                  en: 'Excess distribution',
                  be: 'Прэв\'ю размеркавання',
                  zh: '超额分配',
                ),
                style: SpFinanceUi.sectionTitleStyle(
                  context,
                ).copyWith(fontSize: 16),
              ),
              const SizedBox(height: 8),
              ...items
                  .take(5)
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DeliveryPreviewTile(
                        item: item,
                        actualRub: actualMap[item.id] ?? 0,
                        clientRub: clientMap[item.id] ?? 0,
                      ),
                    ),
                  ),
              if (items.length > 5)
                Text(
                  tr(
                    context,
                    ru: 'И ещё ${items.length - 5} товаров будут рассчитаны при сохранении.',
                    en: 'And another ${items.length - 5} items will be saved.',
                    be: 'І яшчэ ${items.length - 5} тавараў будуць разлічаны пры захаванні.',
                    zh: '还有${items.length - 5}项将会被保存',
                  ),
                  style: SpFinanceUi.labelStyle(context),
                ),
            ],
          ],
        ),
        footer: ProcurementActions(
          cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
          confirmLabel: _isSaving
              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
              : tr(context, ru: 'Проставить доставку', zh: '保存运费'),
          onCancel: _isSaving ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _isSaving ? null : _save,
        ),
      ),
    );
  }

  List<SpV2Item> _targetItems() {
    return widget.purchase.items
        .where((item) {
          if (!_onlyEmpty) return true;
          return item.shippingCostRub <= 0 || item.shippingCostActualRub <= 0;
        })
        .toList(growable: false);
  }

  Map<int, double> _allocate(double total, List<SpV2Item> items) {
    if (total <= 0 || items.isEmpty) {
      return {for (final item in items) item.id: 0};
    }
    if (_mode == _BulkDeliveryMode.customers) {
      return _allocateByCustomers(total, items);
    }
    return _allocateByWeight(total, items, _weightForMode);
  }

  double _weightForMode(SpV2Item item) {
    return switch (_mode) {
      _BulkDeliveryMode.weight => item.actualWeightKg,
      _BulkDeliveryMode.units =>
        (item.quantity <= 0 ? 1 : item.quantity).toDouble(),
      _BulkDeliveryMode.items || _BulkDeliveryMode.customers => 1,
    };
  }

  Map<int, double> _allocateByCustomers(double total, List<SpV2Item> items) {
    final groups = <int, List<SpV2Item>>{};
    for (final item in items) {
      final key = item.customer?.id ?? -item.id;
      groups.putIfAbsent(key, () => <SpV2Item>[]).add(item);
    }
    final fakeGroupItems = groups.entries
        .map((entry) => _DeliveryGroupShare(entry.key))
        .toList(growable: false);
    final groupShares = _allocateShares(
      total,
      fakeGroupItems,
      (_) => 1,
      (group) => group.id,
    );

    final result = <int, double>{};
    for (final entry in groups.entries) {
      final groupItems = entry.value;
      final groupTotal = groupShares[entry.key] ?? 0;
      final hasGroupWeights = groupItems.any((item) => item.actualWeightKg > 0);
      result.addAll(
        _allocateByWeight(
          groupTotal,
          groupItems,
          hasGroupWeights ? (item) => item.actualWeightKg : (_) => 1,
        ),
      );
    }
    return result;
  }

  Map<int, double> _allocateByWeight(
    double total,
    List<SpV2Item> items,
    double Function(SpV2Item item) weightFor,
  ) {
    return _allocateShares(total, items, weightFor, (item) => item.id);
  }

  Map<int, double> _allocateShares<T>(
    double total,
    List<T> entries,
    double Function(T entry) weightFor,
    int Function(T entry) idFor,
  ) {
    if (entries.isEmpty) return {};
    final weights = entries.map((entry) => weightFor(entry)).toList();
    final totalWeight = weights.fold<double>(
      0,
      (sum, weight) => sum + (weight > 0 ? weight : 0),
    );
    final safeWeights = totalWeight > 0
        ? weights.map((weight) => weight > 0 ? weight : 0).toList()
        : List<double>.filled(entries.length, 1);
    final safeTotal = totalWeight > 0 ? totalWeight : entries.length.toDouble();
    final result = <int, double>{};
    var distributed = 0.0;
    for (var index = 0; index < entries.length; index += 1) {
      final id = idFor(entries[index]);
      final value = index == entries.length - 1
          ? total - distributed
          : total * safeWeights[index] / safeTotal;
      final rounded = double.parse(value.toStringAsFixed(2));
      result[id] = rounded < 0 ? 0 : rounded;
      distributed += result[id] ?? 0;
    }
    return result;
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final items = _targetItems();
    final actualTotal = _readDecimalInput(_actualTotalController.text) ?? 0;
    final clientTotal = _readDecimalInput(_clientTotalController.text) ?? 0;
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Нет товаров для обновления доставки',
              en: 'No items to update delivery',
              be: 'Няма тавараў для абнаўлення дастаўкі',
              zh: '无项目更新交付情况',
            ),
          ),
        ),
      );
      return;
    }
    if (actualTotal <= 0 && clientTotal <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Укажите хотя бы одну сумму доставки',
              en: 'Give at least one delivery amount',
              be: 'Пакажыце хоць бы адну суму дастаўкі',
              zh: '至少给一个交付额',
            ),
          ),
        ),
      );
      return;
    }
    if (_mode == _BulkDeliveryMode.weight && !_hasWeights) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Для распределения по весу заполните вес товаров',
              en: 'For weight distribution, fill in the weight of the goods',
              be: 'Для размеркавання па вазе запоўніце вага тавараў',
              zh: '重量分配,填充货物重量',
            ),
          ),
        ),
      );
      return;
    }

    final actualMap = _allocate(actualTotal, items);
    final clientMap = _allocate(clientTotal, items);

    setState(() => _isSaving = true);
    try {
      final repository = ref.read(spV2RepositoryProvider);
      double actualFor(SpV2Item item) =>
          _onlyEmpty && item.shippingCostActualRub > 0
          ? item.shippingCostActualRub
          : actualMap[item.id] ?? 0;
      double clientFor(SpV2Item item) => _onlyEmpty && item.shippingCostRub > 0
          ? item.shippingCostRub
          : clientMap[item.id] ?? 0;
      final canApplyAtomically =
          widget.atomicBulkEnabled &&
          items.every((item) => item.updatedAt != null);
      if (canApplyAtomically) {
        await repository.applyBulkItemUpdates(
          widget.purchase.id,
          operation: 'delivery',
          items: items
              .map((item) {
                final clientRub = clientFor(item);
                return SpV2BulkItemUpdate(
                  id: item.id,
                  expectedUpdatedAt: item.updatedAt!,
                  shippingCostActualRub: actualFor(item),
                  shippingCostRub: clientRub,
                  totalDueRub:
                      _itemBaseRub(item, widget.purchase) +
                      clientRub +
                      item.additionalExpensesRub,
                );
              })
              .toList(growable: false),
        );
      } else {
        throw StateError('atomic-bulk-unavailable');
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _spActionErrorMessage(
              context,
              error,
              action: 'массово рассчитать доставку',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _DeliveryGroupShare {
  final int id;

  const _DeliveryGroupShare(this.id);
}

class _DeliveryPreviewTile extends StatelessWidget {
  final SpV2Item item;
  final double actualRub;
  final double clientRub;

  const _DeliveryPreviewTile({
    required this.item,
    required this.actualRub,
    required this.clientRub,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: context.brandPrimary.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.inventory_2_rounded,
              color: context.brandInk,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SpFinanceUi.sectionTitleStyle(
                    context,
                  ).copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  item.customer?.fullName ?? 'Клиент не указан',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: SpFinanceUi.labelStyle(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                tr(
                  context,
                  ru: 'СП ${_formatRub(actualRub)}',
                  en: 'Group buy ${_formatRub(actualRub)}',
                  be: 'СП ${_formatRub(actualRub)}',
                  zh: '集团买${_formatRub(actualRub)}',
                ),
                style: SpFinanceUi.labelStyle(context),
              ),
              const SizedBox(height: 2),
              Text(
                tr(
                  context,
                  ru: 'Клиент ${_formatRub(clientRub)}',
                  en: 'Client ${_formatRub(clientRub)}',
                  be: 'Кліент ${_formatRub(clientRub)}',
                  zh: '客户 ${_formatRub(clientRub)}',
                ),
                style: TextStyle(
                  color: context.brandInk,
                  fontFamily: 'Gilroy',
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BulkModeTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final bool enabled;

  const _BulkModeTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final color = enabled ? design.ink : design.secondary;
    return Semantics(
      selected: selected,
      enabled: enabled,
      button: true,
      child: Material(
        color: selected ? design.inset : design.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: design.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              spacing: 10,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: design.muted,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, color: color, size: 19),
                ),
                Expanded(
                  child: Column(
                    spacing: 3,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: design.text(
                          15,
                          FontWeight.w800,
                          color: color,
                          lineHeight: 19,
                        ),
                      ),
                      Text(subtitle, style: SpFinanceUi.labelStyle(context)),
                    ],
                  ),
                ),
                Icon(
                  selected ? Icons.check_circle_outline : Icons.circle_outlined,
                  size: 19,
                  color: selected ? design.accent : design.secondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  final SpV2Item item;
  final SpV2Purchase purchase;
  final VoidCallback onTap;
  final VoidCallback? onTogglePurchased;
  final VoidCallback? onToggleGoodsPaid;
  final VoidCallback? onToggleDeliveryPaid;
  final bool showClientPrice;
  final bool showFinance;
  final bool showDelivery;

  const _ItemCard({
    required this.item,
    required this.purchase,
    required this.onTap,
    this.onTogglePurchased,
    this.onToggleGoodsPaid,
    this.onToggleDeliveryPaid,
    this.showClientPrice = true,
    this.showFinance = true,
    this.showDelivery = true,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    String rubles(double price) =>
        '${procurementAmount(context, price, symbol: '', decimals: 0)} ₽';
    final quantity = item.quantity <= 0 ? 1 : item.quantity;
    final customer =
        item.customer?.fullName ?? label('Клиент не указан', '未设置客户');
    final actions = <(String, VoidCallback)>[
      if (!purchase.isArchived) (label('Изменить', '编辑'), onTap),
      if (item.sourceUrl?.trim().isNotEmpty == true)
        (
          label('Открыть у поставщика', '在供应商页面打开'),
          () => _openExternalLink(context, item.sourceUrl!),
        ),
      if (!purchase.isArchived && onTogglePurchased != null)
        (
          item.isPurchased
              ? label('Снять отметку о выкупе', '撤销已购买')
              : label('Отметить выкуп', '标记为已购买'),
          onTogglePurchased!,
        ),
      if (!purchase.isArchived && showFinance && onToggleGoodsPaid != null)
        (
          item.isGoodsPaid
              ? label('Снять отметку об оплате товара', '撤销商品已付款')
              : label('Товар оплачен', '商品已付款'),
          onToggleGoodsPaid!,
        ),
      if (!purchase.isArchived &&
          showFinance &&
          showDelivery &&
          onToggleDeliveryPaid != null)
        (
          item.isDeliveryPaid
              ? label('Снять отметку об оплате доставки', '撤销运费已付款')
              : label('Доставка оплачена', '运费已付款'),
          onToggleDeliveryPaid!,
        ),
    ];
    return CargoProfileCard(
      hasEdgeCutouts: true,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            spacing: 10,
            children: [
              _ItemPreviewImage(item: item),
              Expanded(
                child: InkWell(
                  onTap: purchase.isArchived ? null : onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      Text(
                        item.title,
                        style: design.text(15, FontWeight.w800, lineHeight: 20),
                      ),
                      Text(
                        tr(
                          context,
                          ru: '$customer · $quantity шт.',
                          zh: '$customer · $quantity 件',
                          en: '$customer · $quantity pcs',
                          be: '$customer · $quantity шт.',
                        ),
                        style: design.text(
                          12,
                          FontWeight.w700,
                          color: design.secondary,
                          lineHeight: 17,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<int>(
                padding: EdgeInsets.zero,
                tooltip: label('Действия с товаром', '商品操作'),
                color: design.surface,
                icon: CargoIcon(
                  'procurementMore',
                  width: 19,
                  height: 19,
                  color: design.ink,
                ),
                onSelected: (index) => actions[index].$2(),
                itemBuilder: (context) => [
                  for (final (index, action) in actions.indexed)
                    PopupMenuItem(
                      value: index,
                      child: Text(
                        action.$1,
                        style: design.text(14, FontWeight.w700),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        CargoPerforation(
          background: procurementPageBackground(design),
          height: 10,
          lineInset: 12,
          strokeWidth: 1,
        ),
        ProcurementMetrics([
          (label('Себестоимость', '成本'), rubles(_itemCostRub(item, purchase))),
          if (showClientPrice)
            (label('Клиенту', '向客户收取'), rubles(_itemBaseRub(item, purchase))),
          if (showFinance)
            (label('Прибыль', '利润'), rubles(_itemProfitRub(item, purchase))),
        ]),
      ],
    );
  }
}

class _ItemPreviewImage extends StatelessWidget {
  final SpV2Item item;

  const _ItemPreviewImage({required this.item});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final firstMedia = item.media.isNotEmpty ? item.media.first : null;
    if (firstMedia == null || firstMedia.url.trim().isEmpty) {
      return Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: design.inset,
          border: Border.all(color: design.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Center(
          child: CargoIcon(
            'procurementPhoto',
            width: 20,
            height: 20,
            color: design.secondary,
          ),
        ),
      );
    }

    final previewUrl = ApiConfig.getMediaUrl(
      (firstMedia.thumbnailUrl?.trim().isNotEmpty == true
              ? firstMedia.thumbnailUrl
              : firstMedia.url)!
          .trim(),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openSpMediaGallery(context, item.media),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 52,
              height: 52,
              child: AppCachedMediaImage(
                url: previewUrl,
                fit: BoxFit.cover,
                memCacheWidth: 180,
                memCacheHeight: 180,
              ),
            ),
          ),
          if (item.media.length > 1)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: context.brandPrimary,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  '+${item.media.length - 1}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Gilroy',
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ItemMediaStrip extends StatelessWidget {
  final List<SpV2Media> media;

  const _ItemMediaStrip({required this.media});

  @override
  Widget build(BuildContext context) {
    final photos = _spMediaPhotos(media);
    if (photos.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 74,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          final photo = photos[index];
          return GestureDetector(
            onTap: () =>
                _openSpMediaGallery(context, media, initialIndex: index),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                width: 92,
                height: 74,
                child: AppCachedMediaImage(
                  url: photo.url,
                  fit: BoxFit.cover,
                  memCacheWidth: 220,
                  memCacheHeight: 180,
                ),
              ),
            ),
          );
        },
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemCount: photos.length,
      ),
    );
  }
}

class _CustomersTab extends ConsumerWidget {
  const _CustomersTab({
    super.key,
    required this.purchase,
    required this.allowAdd,
    required this.onCustomerTap,
  });

  final SpV2Purchase purchase;
  final bool allowAdd;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onCustomerTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final registered = allowAdd
        ? ref.watch(spOrganizerParticipantsProvider(purchase.id))
        : null;
    final customers = <int, SpV2Customer>{
      for (final participant
          in registered?.value?.participants ??
              const <SpOrganizerParticipant>[])
        if (!participant.isArchived && participant.customer.id > 0)
          participant.customer.id: spOrganizerCustomerAsLegacy(
            participant.customer,
          ),
      for (final item in purchase.items)
        if (item.customer case final customer?) customer.id: customer,
    };
    final finance = _PurchaseFinance.fromPurchase(purchase);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Row(
          key: const ValueKey('sp-participants-heading'),
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                label('Участники', '参与者'),
                style: design.text(19, FontWeight.w800, lineHeight: 24),
              ),
            ),
            if (allowAdd && !purchase.isArchived)
              SpOrganizerParticipantAddButton(purchaseId: purchase.id),
          ],
        ),
        if (registered?.hasError == true)
          HelpStateCard(
            icon: 'menuProfile',
            title: label('Не удалось загрузить участников', '无法加载参与者'),
            message: ErrorUtils.getErrorInfo(
              registered!.error!,
            ).getMessage(context),
            onRetry: () =>
                ref.invalidate(spOrganizerParticipantsProvider(purchase.id)),
          )
        else if (registered?.isLoading == true && customers.isEmpty)
          AppSkeleton(
            kind: SkeletonKind.row,
            label: label('Загружаем участников', '正在加载参与者'),
          )
        else if (customers.isEmpty)
          HelpStateCard(
            icon: 'menuProfile',
            title: label('Участников пока нет', '暂无参与者'),
            message: label('Добавьте участника закупки.', '请添加采购参与者。'),
          ),
        for (final customer in customers.values)
          Builder(
            builder: (context) {
              final totals = finance.forCustomer(customer.id);
              final due = totals?.totalDueRub ?? 0;
              final paid = totals?.totalPaidRub ?? 0;
              final balance = (due - paid).clamp(0.0, double.infinity);
              final hasFinance = purchase.clientCardSections.showFinance;
              return ProcurementTicket(
                title: customer.fullName,
                subtitle: procurementPositions(
                  context,
                  totals?.itemsCount ?? 0,
                ),
                onOpen: () => onCustomerTap(purchase, customer),
                status: hasFinance && due > 0
                    ? Text(
                        balance > 0
                            ? label('Есть остаток', '有待付款')
                            : label('Оплачено', '已付款'),
                        style: design.text(
                          13,
                          FontWeight.w700,
                          lineHeight: 17,
                          color: design.statusInk(
                            balance > 0 ? 'in_assembly' : 'delivered',
                          ),
                        ),
                      )
                    : null,
                metrics: hasFinance
                    ? [
                        (
                          label('Начислено', '应付'),
                          procurementRubles(context, due),
                        ),
                        (
                          label('Получено', '已收'),
                          procurementRubles(context, paid),
                        ),
                        (
                          label('Остаток', '余额'),
                          procurementRubles(context, balance),
                        ),
                      ]
                    : const [],
              );
            },
          ),
      ],
    );
  }
}

class _CustomerDetailSheet extends StatelessWidget {
  final SpV2Purchase purchase;
  final SpV2Customer customer;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onToggleGoodsPaid;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onToggleDeliveryPaid;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onToggleExtraPaid;
  final Future<void> Function(SpV2Customer customer) onEditCustomer;
  final Future<void> Function(SpV2Purchase purchase, SpV2Customer customer)
  onEditShipment;

  const _CustomerDetailSheet({
    required this.purchase,
    required this.customer,
    required this.onToggleGoodsPaid,
    required this.onToggleDeliveryPaid,
    required this.onToggleExtraPaid,
    required this.onEditCustomer,
    required this.onEditShipment,
  });

  @override
  Widget build(BuildContext context) {
    final items = purchase.items
        .where((item) => item.customer?.id == customer.id)
        .toList(growable: false);
    final customerFinance = _PurchaseFinance.fromPurchase(
      purchase,
    ).forCustomer(customer.id);
    final totalDue =
        customerFinance?.totalDueRub ??
        items.fold<double>(
          0,
          (sum, item) => sum + _itemTotalRub(item, purchase),
        );
    final totalWeight = items.fold<double>(
      0,
      (sum, item) => sum + item.actualWeightKg,
    );
    final allGoodsPaid =
        items.isNotEmpty && items.every((item) => item.isGoodsPaid);
    final allDeliveryPaid =
        items.isNotEmpty && items.every((item) => item.isDeliveryPaid);
    final hasExtraDue = (customerFinance?.extraDueRub ?? 0) > 0;
    final allExtraPaid = customerFinance?.allExtraPaid ?? false;
    final clientSections = purchase.clientCardSections;
    SpV2CustomerShipment? shipment;
    for (final entry in purchase.shipments) {
      if (entry.spCustomerId == customer.id) {
        shipment = entry;
        break;
      }
    }

    return SpFinanceModalSurface(
      icon: Icons.person_outline_rounded,
      title: customer.fullName,
      keyboardAware: false,
      showCloseButton: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      subtitle: clientSections.showFinance
          ? tr(
              context,
              ru: 'К оплате ${_formatRub(totalDue)}',
              en: 'Payable ${_formatRub(totalDue)}',
              be: 'Да аплаты ${_formatRub(totalDue)}',
              zh: '应付 ${_formatRub(totalDue)}',
            )
          : null,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _InfoChip(
                icon: Icons.shopping_bag_rounded,
                label: tr(
                  context,
                  ru: '${items.length} товаров',
                  en: '${items.length} goods',
                  be: '${items.length} тавараў',
                  zh: '${items.length}货物',
                ),
              ),
              _InfoChip(
                icon: Icons.monitor_weight_rounded,
                label: totalWeight > 0
                    ? '${totalWeight.toStringAsFixed(2)} кг'
                    : 'Вес не задан',
              ),
              if (clientSections.showFinance)
                _InfoChip(
                  icon: Icons.payments_rounded,
                  label: tr(
                    context,
                    ru: 'Итого ${_formatRub(totalDue)}',
                    en: 'Total ${_formatRub(totalDue)}',
                    be: 'Усяго ${_formatRub(totalDue)}',
                    zh: '共计 ${_formatRub(totalDue)}',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _CustomerContactActions(
            customer: customer,
            onEdit: () async {
              Navigator.of(context).pop();
              await onEditCustomer(customer);
            },
          ),
          if (clientSections.showTariff) ...[
            const SizedBox(height: 12),
            _ClientTariffSummaryTile(purchase: purchase),
          ],
          if (clientSections.showDelivery) ...[
            const SizedBox(height: 12),
            _ShipmentSummaryTile(
              shipment: shipment,
              onTap: purchase.isArchived
                  ? null
                  : () async {
                      Navigator.of(context).pop();
                      await onEditShipment(purchase, customer);
                    },
            ),
          ],
          if (!purchase.isArchived && clientSections.showFinance) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _CustomerPayButton(
                    label: allGoodsPaid ? 'Товары оплачены' : 'Отметить товары',
                    selected: allGoodsPaid,
                    onTap: () => onToggleGoodsPaid(purchase, customer),
                  ),
                ),
                if (clientSections.showDelivery) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _CustomerPayButton(
                      label: allDeliveryPaid
                          ? 'Доставка оплачена'
                          : 'Отметить доставку',
                      selected: allDeliveryPaid,
                      onTap: () => onToggleDeliveryPaid(purchase, customer),
                    ),
                  ),
                ],
              ],
            ),
          ],
          if (!purchase.isArchived &&
              clientSections.showFinance &&
              hasExtraDue) ...[
            const SizedBox(height: 8),
            _CustomerPayButton(
              label: allExtraPaid
                  ? 'Доп. расходы оплачены'
                  : 'Отметить доп. расходы',
              selected: allExtraPaid,
              onTap: () => onToggleExtraPaid(purchase, customer),
            ),
          ],
          if ((clientSections.showDelivery &&
                  (customer.deliveryAddress?.isNotEmpty == true ||
                      customer.city?.isNotEmpty == true)) ||
              customer.comment?.isNotEmpty == true) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: SpFinanceUi.softDecoration(context),
              child: Text(
                [
                  if (clientSections.showDelivery &&
                      customer.city?.isNotEmpty == true)
                    'Город: ${customer.city}',
                  if (clientSections.showDelivery &&
                      customer.deliveryAddress?.isNotEmpty == true)
                    'Адрес: ${customer.deliveryAddress}',
                  if (customer.comment?.isNotEmpty == true)
                    'Комментарий: ${customer.comment}',
                ].join('\n'),
                style: SpFinanceUi.bodyStyle(context),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(
            tr(
              context,
              ru: 'Товары клиента',
              en: 'Client goods',
              be: 'Тавары кліента',
              zh: '客户商品',
            ),
            style: SpFinanceUi.sectionTitleStyle(context),
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            _TabEmptyCard(
              icon: Icons.shopping_bag_outlined,
              title: tr(
                context,
                ru: 'Товаров нет',
                en: 'No goods',
                be: 'Няма тавараў',
                zh: '无货物',
              ),
              message: tr(
                context,
                ru: 'У этого клиента пока нет товаров в текущей СП.',
                en: 'This customer has no items in the current group buy yet.',
                be: 'У гэтага кліента пакуль няма тавараў у бягучай закупцы.',
                zh: '此客户在当前团购中暂无商品。',
              ),
            )
          else
            ...items.map(
              (item) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _ItemCard(
                  item: item,
                  purchase: purchase,
                  onTap: () {},
                  showClientPrice: clientSections.showCustomPrice,
                  showFinance: clientSections.showFinance,
                  showDelivery: clientSections.showDelivery,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditCustomerSheet extends ConsumerStatefulWidget {
  final SpV2Customer customer;

  const _EditCustomerSheet({required this.customer});

  @override
  ConsumerState<_EditCustomerSheet> createState() => _EditCustomerSheetState();
}

class _EditCustomerSheetState extends ConsumerState<_EditCustomerSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _telegramController;
  late final TextEditingController _whatsappController;
  late final TextEditingController _wechatController;
  late final TextEditingController _vkController;
  late final TextEditingController _maxController;
  late final TextEditingController _cityController;
  late final TextEditingController _addressController;
  late final TextEditingController _commentController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final customer = widget.customer;
    _nameController = TextEditingController(text: customer.fullName);
    _phoneController = TextEditingController(text: customer.phone ?? '');
    _emailController = TextEditingController(text: customer.email ?? '');
    _telegramController = TextEditingController(text: customer.telegram ?? '');
    _whatsappController = TextEditingController(text: customer.whatsapp ?? '');
    _wechatController = TextEditingController(text: customer.wechat ?? '');
    _vkController = TextEditingController(text: customer.vk ?? '');
    _maxController = TextEditingController(text: customer.max ?? '');
    _cityController = TextEditingController(text: customer.city ?? '');
    _addressController = TextEditingController(
      text: customer.deliveryAddress ?? '',
    );
    _commentController = TextEditingController(text: customer.comment ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _telegramController.dispose();
    _whatsappController.dispose();
    _wechatController.dispose();
    _vkController.dispose();
    _maxController.dispose();
    _cityController.dispose();
    _addressController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Введите имя клиента',
              en: 'Enter client name',
              be: 'Увядзіце імя кліента',
              zh: '输入客户端名',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(spV2RepositoryProvider)
          .updateCustomer(
            widget.customer.id,
            fullName: name,
            phone: _optional(_phoneController),
            email: _optional(_emailController),
            telegram: _optional(_telegramController),
            whatsapp: _optional(_whatsappController),
            wechat: _optional(_wechatController),
            vk: _optional(_vkController),
            max: _optional(_maxController),
            city: _optional(_cityController),
            deliveryAddress: _optional(_addressController),
            comment: _optional(_commentController),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedFormGuard(
      controllers: [
        _nameController,
        _phoneController,
        _telegramController,
        _whatsappController,
        _wechatController,
        _vkController,
        _emailController,
        _cityController,
        _addressController,
        _commentController,
        _maxController,
      ],
      isBusy: _saving,
      child: SpFinanceModalSurface(
        icon: Icons.edit_outlined,
        title: tr(context, ru: 'Редактировать клиента', zh: '编辑客户'),
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),

        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            TextField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'ФИО / имя клиента',
                  en: 'FIO / customer name',
                  be: 'ПІБ / імя кліента',
                  zh: 'FIO / 客户姓名',
                ),
                prefixIcon: Icons.person_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Телефон',
                  en: 'Phone',
                  be: 'Тэлефон',
                  zh: '电话',
                ),
                prefixIcon: Icons.call_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: 'Email',
                prefixIcon: Icons.mail_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _telegramController,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Telegram / ник',
                  en: 'Telegram / Nick',
                  be: 'Telegram / нік',
                  zh: '电报/尼克',
                ),
                prefixIcon: Icons.send_rounded,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _whatsappController,
                    textInputAction: TextInputAction.next,
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: 'WhatsApp',
                      prefixIcon: Icons.chat_bubble_rounded,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _wechatController,
                    textInputAction: TextInputAction.next,
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: 'WeChat',
                      prefixIcon: Icons.forum_rounded,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _vkController,
                    textInputAction: TextInputAction.next,
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: 'VK',
                      prefixIcon: Icons.alternate_email_rounded,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _maxController,
                    textInputAction: TextInputAction.next,
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: 'MAX',
                      prefixIcon: Icons.forum_rounded,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _cityController,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Город',
                  en: 'City',
                  be: 'Горад',
                  zh: '市市',
                ),
                prefixIcon: Icons.location_city_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _addressController,
              minLines: 2,
              maxLines: 4,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Адрес доставки',
                  en: 'Address of delivery',
                  be: 'Адрас дастаўкі',
                  zh: '交货地址',
                ),
                prefixIcon: Icons.location_on_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _commentController,
              minLines: 2,
              maxLines: 4,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Комментарий',
                  en: 'Comment',
                  be: 'Каментар',
                  zh: '注释',
                ),
                prefixIcon: Icons.notes_rounded,
              ),
            ),
          ],
        ),
        footer: ProcurementActions(
          cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
          confirmLabel: _saving
              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
              : tr(context, ru: 'Сохранить клиента', zh: '保存客户'),
          onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _saving ? null : _save,
        ),
      ),
    );
  }
}

class _ClientTariffSummaryTile extends StatelessWidget {
  final SpV2Purchase purchase;

  const _ClientTariffSummaryTile({required this.purchase});

  @override
  Widget build(BuildContext context) {
    final isCny = purchase.currency == 'CNY';
    final hasRate = purchase.purchaseRate > 0;
    final subtitle = isCny
        ? hasRate
              ? 'Курс СП: ${purchase.purchaseRate.toStringAsFixed(2)} ₽ за ¥'
              : 'Курс юаня пока не указан'
        : 'Расчёт закупки ведётся сразу в рублях';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: context.brandPrimary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.calculate_rounded,
              color: context.brandInk,
              size: 21,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Тариф и расчёт',
                    en: 'Rate and calculation',
                    be: 'Тарыф і разлік',
                    zh: '费率和计算法',
                  ),
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: context.appSecondaryInk,
                    fontFamily: 'Gilroy',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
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

class _ShipmentSummaryTile extends StatelessWidget {
  final SpV2CustomerShipment? shipment;
  final VoidCallback? onTap;

  const _ShipmentSummaryTile({required this.shipment, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = shipment?.status ?? 'draft';
    final hasData = shipment != null;
    return Material(
      color: context.appInset(const Color(0xFFF8FAFC)),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
          ),
          child: Row(
            children: [
              Icon(Icons.local_shipping_rounded, color: context.brandInk),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(
                        context,
                        ru: 'Отправка клиенту',
                        en: 'Sending to client',
                        be: 'Адпраўка кліенту',
                        zh: '发送到客户端',
                      ),
                      style: SpFinanceUi.sectionTitleStyle(
                        context,
                      ).copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      hasData
                          ? [
                                  spStatusText(
                                    context,
                                    status,
                                    fallback: SpV2ShipmentStatusInfo.labelFor(
                                      status,
                                    ),
                                  ),
                                  shipment?.carrierName,
                                  shipment?.trackingNumber,
                                ]
                                .whereType<String>()
                                .where((v) => v.isNotEmpty)
                                .join(' · ')
                          : 'ТК, трек отправки и стоимость можно заполнить позже',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: SpFinanceUi.labelStyle(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, color: context.brandInk),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditShipmentSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;
  final SpV2Customer customer;
  final SpV2CustomerShipment? shipment;

  const _EditShipmentSheet({
    required this.purchase,
    required this.customer,
    this.shipment,
  });

  @override
  ConsumerState<_EditShipmentSheet> createState() => _EditShipmentSheetState();
}

class _EditShipmentSheetState extends ConsumerState<_EditShipmentSheet> {
  late String _status;
  late final TextEditingController _carrierController;
  late final TextEditingController _trackingController;
  late final TextEditingController _costController;
  late final TextEditingController _commentController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final shipment = widget.shipment;
    _status = shipment?.status ?? 'draft';
    _carrierController = TextEditingController(
      text: shipment?.carrierName ?? '',
    );
    _trackingController = TextEditingController(
      text: shipment?.trackingNumber ?? '',
    );
    _costController = TextEditingController(
      text: shipment != null && shipment.costRub > 0
          ? shipment.costRub.toStringAsFixed(2)
          : '',
    );
    _commentController = TextEditingController(text: shipment?.comment ?? '');
  }

  @override
  void dispose() {
    _carrierController.dispose();
    _trackingController.dispose();
    _costController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  double? _readCost() {
    final value = _costController.text.trim();
    if (value.isEmpty) return null;
    return double.tryParse(value.replaceAll(',', '.'));
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(spV2RepositoryProvider)
          .upsertShipment(
            widget.purchase.id,
            customerId: widget.customer.id,
            status: _status,
            carrierName: _optional(_carrierController),
            trackingNumber: _optional(_trackingController),
            costRub: _readCost(),
            comment: _optional(_commentController),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedFormGuard(
      controllers: [
        _trackingController,
        _carrierController,
        _costController,
        _commentController,
      ],
      isBusy: _saving,
      extraState: _status,
      child: SpFinanceModalSurface(
        icon: Icons.local_shipping_outlined,
        title: tr(context, ru: 'Отправка клиенту', zh: '发货给客户'),
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),

        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: SpV2ShipmentStatusInfo.all
                  .map((status) {
                    final selected = status.code == _status;
                    return ChoiceChip(
                      label: Text(
                        spStatusText(
                          context,
                          status.code,
                          fallback: status.label,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) => setState(() => _status = status.code),
                      selectedColor: context.brandPrimary.withValues(
                        alpha: 0.15,
                      ),
                      backgroundColor: context.appInset(
                        const Color(0xFFF8FAFC),
                      ),
                      side: BorderSide(
                        color: selected
                            ? context.brandPrimary.withValues(alpha: 0.25)
                            : Colors.black.withValues(alpha: 0.04),
                      ),
                      labelStyle: TextStyle(
                        color: selected
                            ? context.brandPrimary
                            : context.appSecondaryInk,
                        fontFamily: 'Gilroy',
                        fontWeight: FontWeight.w800,
                      ),
                    );
                  })
                  .toList(growable: false),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _carrierController,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Транспортная компания',
                  en: 'Carrier',
                  be: 'Транспартная кампанія',
                  zh: '载载器',
                ),
                hintText: tr(
                  context,
                  ru: 'СДЭК, Почта, Boxberry...',
                  en: 'CDEK, Post Office, Boxberry…',
                  be: 'СДЭК, Пошта, Boxberry...',
                  zh: 'CDEK 邮局 邮局 Boxberry...',
                ),
                prefixIcon: Icons.local_shipping_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _trackingController,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Трек отправки клиенту',
                  en: 'Track sent to client',
                  be: 'Трэк адпраўкі кліенту',
                  zh: '向客户端发送音轨',
                ),
                prefixIcon: Icons.numbers_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _costController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Стоимость отправки',
                  en: 'Cost of shipment',
                  be: 'Кошт адпраўкі',
                  zh: '运费(运费)',
                ),
                suffixText: '₽',
                prefixIcon: Icons.payments_rounded,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _commentController,
              minLines: 2,
              maxLines: 4,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: tr(
                  context,
                  ru: 'Комментарий',
                  en: 'Comment',
                  be: 'Каментар',
                  zh: '注释',
                ),
                prefixIcon: Icons.notes_rounded,
              ),
            ),
          ],
        ),
        footer: ProcurementActions(
          cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
          confirmLabel: _saving
              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
              : tr(context, ru: 'Сохранить отправку', zh: '保存发货'),
          onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _saving ? null : _save,
        ),
      ),
    );
  }
}

class _CustomerPayButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CustomerPayButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? const Color(0xFF16A34A) : context.brandPrimary;
    return Material(
      color: color.withValues(alpha: selected ? 0.12 : 0.08),
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: SizedBox(
          height: 42,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FinanceTab extends StatelessWidget {
  final SpV2Purchase purchase;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onToggleCustomerGoodsPaid;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onToggleCustomerDeliveryPaid;
  final void Function(SpV2Purchase purchase, SpV2Customer customer)
  onToggleCustomerExtraPaid;
  final void Function(SpV2Purchase purchase) onAddExpense;
  final void Function(SpV2Purchase purchase) onBulkDelivery;

  const _FinanceTab({
    super.key,
    required this.purchase,
    required this.onToggleCustomerGoodsPaid,
    required this.onToggleCustomerDeliveryPaid,
    required this.onToggleCustomerExtraPaid,
    required this.onAddExpense,
    required this.onBulkDelivery,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final finance = _PurchaseFinance.fromPurchase(purchase);
    final cost = purchase.items.fold<double>(
      0,
      (sum, item) => sum + _itemCostRub(item, purchase),
    );
    final delivery = purchase.items.fold<double>(
      0,
      (sum, item) => sum + item.shippingCostActualRub,
    );
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    String rubles(double number) => procurementRubles(context, number);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        ProcurementBalance(
          title: label('Осталось получить', '待收款'),
          amount: rubles(finance.totalRemainingRub),
          rows: [
            (label('Начислено', '应收'), rubles(finance.totalDueRub)),
            (label('Оплачено', '已付'), rubles(finance.totalPaidRub)),
            (
              label('Себестоимость', '成本'),
              rubles(
                purchase.directory.available
                    ? purchase.directory.costRub
                    : cost + delivery,
              ),
            ),
            (label('Расчётная прибыль', '预计利润'), rubles(finance.profitRub)),
          ],
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                label('Расходы', '费用'),
                style: SpFinanceUi.sectionTitleStyle(context),
              ),
            ),
            if (!purchase.isArchived)
              OutlinedButton.icon(
                style: procurementOutline(
                  context,
                  height: 42,
                  radius: 10,
                  size: 13,
                ),
                onPressed: () => onAddExpense(purchase),
                icon: CargoIcon(
                  'procurementPlus',
                  width: 17,
                  height: 17,
                  color: design.ink,
                ),
                label: Text(label('Добавить', '添加')),
              ),
          ],
        ),
        CargoProfileCard(
          children: [
            CargoProfileDatum(label('Товары', '商品'), rubles(cost)),
            const CargoProfileDivider(),
            InkWell(
              onTap: purchase.isArchived
                  ? null
                  : () => onBulkDelivery(purchase),
              child: CargoProfileDatum(
                label('Доставка', '运费'),
                rubles(delivery),
              ),
            ),
            for (final expense in finance.globalExpenses) ...[
              const CargoProfileDivider(),
              CargoProfileDatum(expense.title, rubles(expense.amountRub)),
            ],
          ],
        ),
        Text(
          label('Оплаты по клиентам', '客户付款'),
          style: SpFinanceUi.sectionTitleStyle(context),
        ),
        if (finance.customers.isEmpty)
          HelpStateCard(
            icon: 'menuProfile',
            title: label('Клиентов пока нет', '暂无客户'),
            message: label(
              'Добавьте товары клиентов, чтобы видеть их оплаты.',
              '添加客户商品后即可查看付款。',
            ),
          )
        else
          for (final entry in finance.customers)
            _CustomerFinanceCard(
              finance: entry,
              readOnly: purchase.isArchived,
              onToggleGoodsPaid: () =>
                  onToggleCustomerGoodsPaid(purchase, entry.customer),
              onToggleDeliveryPaid: () =>
                  onToggleCustomerDeliveryPaid(purchase, entry.customer),
              onToggleExtraPaid: () =>
                  onToggleCustomerExtraPaid(purchase, entry.customer),
            ),
      ],
    );
  }
}

class _PurchaseFinance {
  final double goodsDueRub;
  final double goodsPaidRub;
  final double deliveryDueRub;
  final double deliveryPaidRub;
  final double extraDueRub;
  final double extraPaidRub;
  final double profitRub;
  final List<SpV2Expense> globalExpenses;
  final List<_CustomerFinance> customers;

  const _PurchaseFinance({
    required this.goodsDueRub,
    required this.goodsPaidRub,
    required this.deliveryDueRub,
    required this.deliveryPaidRub,
    required this.extraDueRub,
    required this.extraPaidRub,
    required this.profitRub,
    required this.globalExpenses,
    required this.customers,
  });

  double get totalDueRub => goodsDueRub + deliveryDueRub + extraDueRub;
  double get totalPaidRub => goodsPaidRub + deliveryPaidRub + extraPaidRub;
  double get totalRemainingRub =>
      (totalDueRub - totalPaidRub).clamp(0, double.infinity).toDouble();

  _CustomerFinance? forCustomer(int customerId) {
    for (final customer in customers) {
      if (customer.customer.id == customerId) return customer;
    }
    return null;
  }

  factory _PurchaseFinance.fromPurchase(SpV2Purchase purchase) {
    final customerMap = <int, _CustomerFinanceBuilder>{};
    var goodsDue = 0.0;
    var goodsPaid = 0.0;
    var deliveryDue = 0.0;
    var deliveryPaid = 0.0;
    var extraDue = 0.0;
    var profitRub = 0.0;

    for (final item in purchase.items) {
      final customer = item.customer;
      if (customer == null) continue;
      final quantity = item.quantity <= 0 ? 1 : item.quantity;
      final goods = _itemBaseRub(item, purchase);
      final goodsPaidItem = _itemGoodsPaidRub(item, purchase);
      final delivery = item.shippingCostRub;
      final deliveryPaidItem = _itemDeliveryPaidRub(item);
      final extra = item.additionalExpensesRub;

      goodsDue += goods;
      goodsPaid += goodsPaidItem;
      deliveryDue += delivery;
      deliveryPaid += deliveryPaidItem;
      extraDue += extra;
      profitRub += _itemProfitRub(item, purchase);

      final builder = customerMap.putIfAbsent(
        customer.id,
        () => _CustomerFinanceBuilder(customer),
      );
      builder.itemsCount += 1;
      builder.unitsCount += quantity;
      builder.goodsDueRub += goods;
      builder.goodsPaidRub += goodsPaidItem;
      builder.deliveryDueRub += delivery;
      builder.deliveryPaidRub += deliveryPaidItem;
      builder.extraDueRub += extra;
      builder.weightKg += item.actualWeightKg;
      builder.allGoodsPaid = builder.allGoodsPaid && item.isGoodsPaid;
      builder.allDeliveryPaid = builder.allDeliveryPaid && item.isDeliveryPaid;
    }

    final builders = customerMap.values.toList(growable: false);
    final globalExpenses = purchase.expenses
        .where((expense) => expense.scope == 'purchase')
        .toList(growable: false);
    for (final expense in globalExpenses) {
      extraDue += expense.amountRub;
      if (builders.isEmpty) continue;
      final totalWeight = builders.fold<double>(
        0,
        (sum, b) => sum + b.weightKg,
      );
      final totalItems = builders.fold<int>(0, (sum, b) => sum + b.itemsCount);
      final totalUnits = builders.fold<int>(0, (sum, b) => sum + b.unitsCount);
      final totalGoods = builders.fold<double>(
        0,
        (sum, b) => sum + b.goodsDueRub,
      );
      for (final builder in builders) {
        builder.extraDueRub += _allocatedExpenseShare(
          expense,
          builder,
          customersCount: builders.length,
          totalWeight: totalWeight,
          totalItems: totalUnits > 0 ? totalUnits : totalItems,
          totalGoods: totalGoods,
        );
      }
    }

    for (final payment in purchase.payments) {
      if (payment.type != 'extra_payment' || !payment.isPaid) continue;
      final customerId = payment.spCustomerId;
      if (customerId == null) continue;
      final builder = customerMap[customerId];
      if (builder == null) continue;
      builder.extraPaidRub += payment.amountRub;
    }

    return _PurchaseFinance(
      goodsDueRub: goodsDue,
      goodsPaidRub: goodsPaid,
      deliveryDueRub: deliveryDue,
      deliveryPaidRub: deliveryPaid,
      extraDueRub: extraDue,
      extraPaidRub: customerMap.values.fold<double>(
        0,
        (sum, builder) => sum + builder.extraPaidRub,
      ),
      profitRub: profitRub,
      globalExpenses: globalExpenses,
      customers: customerMap.values
          .map((builder) => builder.build())
          .toList(growable: false),
    );
  }
}

double _allocatedExpenseShare(
  SpV2Expense expense,
  _CustomerFinanceBuilder builder, {
  required int customersCount,
  required double totalWeight,
  required int totalItems,
  required double totalGoods,
}) {
  if (expense.amountRub <= 0 || customersCount <= 0) return 0;
  switch (expense.allocationMethod) {
    case 'by_weight':
      if (totalWeight > 0 && builder.weightKg > 0) {
        return expense.amountRub * builder.weightKg / totalWeight;
      }
      return expense.amountRub / customersCount;
    case 'by_item_count':
      if (totalItems > 0 && builder.itemsCount > 0) {
        return expense.amountRub * builder.itemsCount / totalItems;
      }
      return expense.amountRub / customersCount;
    case 'by_purchase_amount':
      if (totalGoods > 0 && builder.goodsDueRub > 0) {
        return expense.amountRub * builder.goodsDueRub / totalGoods;
      }
      return expense.amountRub / customersCount;
    case 'manual':
    case 'equal':
    default:
      return expense.amountRub / customersCount;
  }
}

class _CustomerFinanceBuilder {
  final SpV2Customer customer;
  int itemsCount = 0;
  int unitsCount = 0;
  double goodsDueRub = 0;
  double goodsPaidRub = 0;
  double deliveryDueRub = 0;
  double deliveryPaidRub = 0;
  double extraDueRub = 0;
  double extraPaidRub = 0;
  double weightKg = 0;
  bool allGoodsPaid = true;
  bool allDeliveryPaid = true;

  _CustomerFinanceBuilder(this.customer);

  _CustomerFinance build() {
    return _CustomerFinance(
      customer: customer,
      itemsCount: itemsCount,
      goodsDueRub: goodsDueRub,
      goodsPaidRub: goodsPaidRub,
      deliveryDueRub: deliveryDueRub,
      deliveryPaidRub: deliveryPaidRub,
      extraDueRub: extraDueRub,
      extraPaidRub: extraPaidRub,
      allGoodsPaid: itemsCount > 0 && allGoodsPaid,
      allDeliveryPaid: itemsCount > 0 && allDeliveryPaid,
      allExtraPaid: extraDueRub <= 0 || extraPaidRub >= extraDueRub - 0.01,
    );
  }
}

class _CustomerFinance {
  final SpV2Customer customer;
  final int itemsCount;
  final double goodsDueRub;
  final double goodsPaidRub;
  final double deliveryDueRub;
  final double deliveryPaidRub;
  final double extraDueRub;
  final double extraPaidRub;
  final bool allGoodsPaid;
  final bool allDeliveryPaid;
  final bool allExtraPaid;

  const _CustomerFinance({
    required this.customer,
    required this.itemsCount,
    required this.goodsDueRub,
    required this.goodsPaidRub,
    required this.deliveryDueRub,
    required this.deliveryPaidRub,
    required this.extraDueRub,
    required this.extraPaidRub,
    required this.allGoodsPaid,
    required this.allDeliveryPaid,
    required this.allExtraPaid,
  });

  double get totalDueRub => goodsDueRub + deliveryDueRub + extraDueRub;
  double get totalPaidRub => goodsPaidRub + deliveryPaidRub + extraPaidRub;
}

class _AddExpenseSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;

  const _AddExpenseSheet({required this.purchase});

  @override
  ConsumerState<_AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends ConsumerState<_AddExpenseSheet> {
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _commentController = TextEditingController();
  String _allocationMethod = 'equal';
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  double? _readAmount() {
    return double.tryParse(_amountController.text.replaceAll(',', '.').trim());
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    final amount = _readAmount();
    if (title.isEmpty || amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Укажите название и сумму расхода',
              en: 'Please specify the name and amount of the flow',
              be: 'Пакажыце назву і суму расходу',
              zh: '请具体说明流量的名称和数量',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(spV2RepositoryProvider)
          .createExpense(
            widget.purchase.id,
            CreateSpV2ExpenseInput(
              title: title,
              amountRub: amount,
              allocationMethod: _allocationMethod,
              comment: _commentController.text.trim(),
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _spActionErrorMessage(
              context,
              error,
              action: 'добавить общий расход',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return UnsavedFormGuard(
      controllers: [_titleController, _amountController, _commentController],
      extraState: _allocationMethod,
      isBusy: _saving,
      child: CargoProfileSheet(
        title: label('Добавить расход', '添加费用'),
        footer: ProcurementActions(
          cancelLabel: label('Отмена', '取消'),
          confirmLabel: _saving
              ? label('Добавляем…', '正在添加…')
              : label('Добавить', '添加'),
          onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _saving ? null : _save,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            TextField(
              controller: _titleController,
              textInputAction: TextInputAction.next,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: label('Название расхода', '费用名称'),
              ),
            ),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: label('Сумма, ₽', '金额，₽'),
              ),
            ),
            CargoProfileCard(
              children: [
                SpSettingRow(
                  title: label('Распределение', '分摊方式'),
                  value: _expenseAllocationLabel(context, _allocationMethod),
                  onTap: () async {
                    final result = await showSpChoice(
                      context,
                      title: label('Распределение', '分摊方式'),
                      options: [
                        for (final method in SpV2ExpenseAllocationInfo.all)
                          (
                            method.code,
                            _expenseAllocationLabel(context, method.code),
                          ),
                      ],
                      selected: _allocationMethod,
                    );
                    if (mounted && result != null) {
                      setState(() => _allocationMethod = result.$1);
                    }
                  },
                ),
              ],
            ),
            TextField(
              controller: _commentController,
              maxLines: 3,
              minLines: 1,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: label('Комментарий', '备注'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _expenseAllocationLabel(BuildContext context, String code) => tr(
    context,
    ru: SpV2ExpenseAllocationInfo.labelFor(code),
    zh: switch (code) {
      'by_weight' => '按重量分摊',
      'by_item_count' => '按商品数量分摊',
      'by_purchase_amount' => '按商品金额分摊',
      _ => '由客户平摊',
    },
  );
}

class _FinanceMiniMetric extends StatelessWidget {
  final String label;
  final String value;
  final bool positive;
  final bool warning;

  const _FinanceMiniMetric({
    required this.label,
    required this.value,
    this.positive = false,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = positive
        ? const Color(0xFF16A34A)
        : warning
        ? context.brandPrimary
        : context.appInk;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: SpFinanceUi.softDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: SpFinanceUi.labelStyle(context)),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontFamily: 'Gilroy',
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerFinanceCard extends StatelessWidget {
  final _CustomerFinance finance;
  final bool readOnly;
  final VoidCallback onToggleGoodsPaid;
  final VoidCallback onToggleDeliveryPaid;
  final VoidCallback onToggleExtraPaid;

  const _CustomerFinanceCard({
    required this.finance,
    required this.readOnly,
    required this.onToggleGoodsPaid,
    required this.onToggleDeliveryPaid,
    required this.onToggleExtraPaid,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final balance = (finance.totalDueRub - finance.totalPaidRub)
        .clamp(0, double.infinity)
        .toDouble();
    final status = balance <= 0
        ? label('Оплачено', '已付')
        : finance.totalPaidRub > 0
        ? label('Частично оплачено', '部分付款')
        : label('Не оплачено', '未付款');
    return ProcurementTicket(
      title: finance.customer.fullName,
      status: Text(
        status,
        style: design.text(
          13,
          FontWeight.w700,
          color: design.statusInk(balance <= 0 ? 'delivered' : 'in_assembly'),
          lineHeight: 17,
        ),
      ),
      metrics: [
        (
          label('Оплачено', '已付'),
          procurementRubles(context, finance.totalPaidRub),
        ),
        (label('Остаток', '待付'), procurementRubles(context, balance)),
      ],
      onOpen: () => showSpFinanceModalSheet<void>(
        context: context,
        builder: (context) => CargoProfileSheet(
          title: finance.customer.fullName,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              _CustomerFinanceLine(
                title: label('Товары', '商品'),
                dueRub: finance.goodsDueRub,
                paidRub: finance.goodsPaidRub,
              ),
              if (!readOnly)
                _CustomerPayButton(
                  label: finance.allGoodsPaid
                      ? label('Товар оплачен', '商品已付款')
                      : label('Оплатить товар', '标记商品已付款'),
                  selected: finance.allGoodsPaid,
                  onTap: () {
                    Navigator.of(context).pop();
                    onToggleGoodsPaid();
                  },
                ),
              _CustomerFinanceLine(
                title: label('Доставка', '运费'),
                dueRub: finance.deliveryDueRub,
                paidRub: finance.deliveryPaidRub,
              ),
              if (!readOnly)
                _CustomerPayButton(
                  label: finance.allDeliveryPaid
                      ? label('Доставка оплачена', '运费已付款')
                      : label('Оплатить доставку', '标记运费已付款'),
                  selected: finance.allDeliveryPaid,
                  onTap: () {
                    Navigator.of(context).pop();
                    onToggleDeliveryPaid();
                  },
                ),
              if (finance.extraDueRub > 0) ...[
                _CustomerFinanceLine(
                  title: label('Доп. расходы', '附加费用'),
                  dueRub: finance.extraDueRub,
                  paidRub: finance.extraPaidRub,
                ),
                if (!readOnly)
                  _CustomerPayButton(
                    label: finance.allExtraPaid
                        ? label('Доп. расходы оплачены', '附加费用已付款')
                        : label('Оплатить доп. расходы', '标记附加费用已付款'),
                    selected: finance.allExtraPaid,
                    onTap: () {
                      Navigator.of(context).pop();
                      onToggleExtraPaid();
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerFinanceLine extends StatelessWidget {
  final String title;
  final double dueRub;
  final double paidRub;

  const _CustomerFinanceLine({
    required this.title,
    required this.dueRub,
    required this.paidRub,
  });

  @override
  Widget build(BuildContext context) {
    final remaining = (dueRub - paidRub).clamp(0, double.infinity).toDouble();
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                color: context.appInk,
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            '${_formatRub(paidRub)} / ${_formatRub(dueRub)}',
            style: SpFinanceUi.labelStyle(context),
          ),
          if (remaining > 0) ...[
            const SizedBox(width: 8),
            Text(
              tr(
                context,
                ru: 'ост. ${_formatRub(remaining)}',
                en: '${_formatRub(remaining)} left',
                be: 'Засталося: ${_formatRub(remaining)}',
                zh: '剩余 ${_formatRub(remaining)}',
              ),
              style: TextStyle(
                color: context.brandInk,
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TracksTab extends StatelessWidget {
  final SpV2Purchase purchase;

  const _TracksTab({super.key, required this.purchase});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final tracks = purchase.items
        .expand((item) => item.tracks.map((track) => (item, track)))
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Text(
          label('Треки', '运单'),
          style: SpFinanceUi.sectionTitleStyle(context),
        ),
        if (tracks.isEmpty)
          HelpStateCard(
            icon: 'procurementDelivery',
            title: label('Треки ещё не привязаны', '暂无关联运单'),
            message: label(
              'После выкупа привяжите трек к товару.',
              '商品购买后可关联运单。',
            ),
          ),
        for (final (item, track) in tracks)
          ProcurementTicket(
            title: track.trackNumber,
            subtitle: [
              item.title,
              if (item.customer case final customer?) customer.fullName,
            ].join(' · '),
            status: Text(
              spStatusText(context, track.status),
              style: design.text(
                13,
                FontWeight.w700,
                color: design.statusInk(track.status),
                lineHeight: 17,
              ),
            ),
            onOpen: () => context.push(
              Uri(
                path: '/tracks',
                queryParameters: {'trackId': '${track.id}', 'view': 'singles'},
              ).toString(),
            ),
            metrics: [
              (
                label('Количество', '数量'),
                tr(
                  context,
                  ru: '${item.quantity} шт.',
                  zh: '${item.quantity} 件',
                  en: '${item.quantity} pcs',
                  be: '${item.quantity} шт.',
                ),
              ),
              (
                label('Вес', '重量'),
                item.actualWeightKg > 0
                    ? label(
                        '${item.actualWeightKg} кг',
                        '${item.actualWeightKg} kg',
                      )
                    : '—',
              ),
            ],
          ),
      ],
    );
  }
}

class _TabEmptyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  const _TabEmptyCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        children: [
          Icon(icon, color: context.brandInk, size: 34),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.appInk,
              fontFamily: 'Gilroy',
              fontSize: 17,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: context.appSecondaryInk,
              fontFamily: 'Gilroy',
              fontSize: 13,
              height: 1.25,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _InfoChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: context.brandInk, size: 15),
          const SizedBox(width: 6),
          Flexible(child: Text(label, style: SpFinanceUi.labelStyle(context))),
        ],
      ),
    );
    return content;
  }
}

class _StatusSelectTile extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _StatusSelectTile({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => CargoProfileCard(
    children: [
      SpWorkflowRow(
        title: label,
        subtitle: tr(context, ru: 'Статус товара', zh: '商品状态'),
        icon: 'helpInfo',
        onTap: onTap,
      ),
    ],
  );
}

class _ItemStatusSheet extends StatelessWidget {
  final String selectedStatus;

  const _ItemStatusSheet({required this.selectedStatus});

  @override
  Widget build(BuildContext context) {
    return SpFinanceModalSurface(
      icon: Icons.checklist_rounded,
      title: tr(context, ru: 'Статус товара', zh: '商品状态'),
      keyboardAware: false,
      showCloseButton: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),

      body: ListView.separated(
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        itemCount: SpV2ItemStatusInfo.all.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final status = SpV2ItemStatusInfo.all[index];
          final design = CargoDesign(context);
          final selected = selectedStatus == status.code;
          return OutlinedButton(
            style: procurementOutline(context, height: 44, radius: 11).copyWith(
              backgroundColor: WidgetStatePropertyAll(
                selected ? design.inset : design.surface,
              ),
            ),
            onPressed: () => Navigator.of(context).pop(status.code),
            child: Row(
              spacing: 10,
              children: [
                Icon(
                  selected ? Icons.check_circle_outline : Icons.circle_outlined,
                  size: 18,
                  color: design.statusInk(status.code),
                ),
                Expanded(
                  child: Text(
                    spStatusText(context, status.code, fallback: status.label),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EditItemCustomerSelect extends StatelessWidget {
  const _EditItemCustomerSelect({
    required this.customers,
    required this.selectedCustomerId,
    required this.fallbackCustomer,
    required this.onChanged,
  });

  final List<SpV2Customer>? customers;
  final int? selectedCustomerId;
  final SpV2Customer? fallbackCustomer;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final fallback = fallbackCustomer;
    final options = [
      ...?customers,
      if (fallback != null &&
          customers?.any((customer) => customer.id == fallback.id) != true)
        fallback,
    ];
    final selected =
        options
            .where((customer) => customer.id == selectedCustomerId)
            .firstOrNull ??
        fallback;
    final canSelect = customers != null && options.isNotEmpty;
    return CargoProfileCard(
      children: [
        SpWorkflowRow(
          title: tr(context, ru: 'Клиент товара', zh: '商品所属客户'),
          subtitle:
              selected?.fullName ??
              tr(context, ru: 'Клиент не указан', zh: '未设置客户'),
          icon: 'menuProfile',
          onTap: canSelect
              ? () async {
                  final customer = await showSpCustomerPickerSheet(
                    context: context,
                    customers: options,
                    selectedCustomerId: selected?.id,
                  );
                  if (!context.mounted || customer == null) return;
                  onChanged(customer.id);
                }
              : null,
        ),
        if (canSelect)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Text(
              tr(
                context,
                ru: 'Оплаты, фото и расходы переносятся вместе с товаром.',
                zh: '付款、照片和费用会随商品一起转移。',
              ),
              style: SpFinanceUi.labelStyle(context),
            ),
          ),
      ],
    );
  }
}

class _LinkTextField extends StatelessWidget {
  final TextEditingController controller;
  final String labelText;

  const _LinkTextField({required this.controller, required this.labelText});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final link = value.text.trim();
        return TextField(
          controller: controller,
          keyboardType: TextInputType.url,
          decoration: SpFinanceUi.inputDecoration(context, labelText: labelText)
              .copyWith(
                suffixIcon: link.isEmpty
                    ? null
                    : IconButton(
                        tooltip: tr(
                          context,
                          ru: 'Открыть ссылку',
                          en: 'Open Link',
                          be: 'Адкрыць спасылку',
                          zh: '打开链接',
                        ),
                        icon: Icon(
                          Icons.open_in_new_rounded,
                          color: context.brandInk,
                        ),
                        onPressed: () => _openExternalLink(context, link),
                      ),
              ),
        );
      },
    );
  }
}

class _PickedSpImage {
  final Uint8List bytes;
  final String fileName;
  final String? mimeType;

  const _PickedSpImage({
    required this.bytes,
    required this.fileName,
    this.mimeType,
  });
}

String _spFileNameWithExtension(String fileName, String extension) {
  final cleanExtension = extension.startsWith('.')
      ? extension.substring(1)
      : extension;
  if (cleanExtension.isEmpty) return fileName;

  final dotIndex = fileName.lastIndexOf('.');
  final baseName = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
  return '$baseName.$cleanExtension';
}

String? _mimeTypeForName(String fileName) {
  final lower = fileName.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  if (lower.endsWith('.heic')) return 'image/heic';
  if (lower.endsWith('.heif')) return 'image/heif';
  return null;
}

Future<_PickedSpImage> _compressSpItemImage(_PickedSpImage image) async {
  const maxMultipartSafeBytes = 9 * 1024 * 1024;
  var compressed = await ImageCompressor.compressForUpload(
    image.bytes,
    sourceName: image.fileName,
  );
  if (compressed.bytes.lengthInBytes > maxMultipartSafeBytes) {
    compressed = await ImageCompressor.compressForUpload(
      image.bytes,
      sourceName: image.fileName,
      maxSide: 1600,
      quality: 75,
    );
  }
  if (compressed.bytes.lengthInBytes > maxMultipartSafeBytes) {
    throw Exception('фото не удалось сжать до 10 MB');
  }

  return _PickedSpImage(
    bytes: compressed.bytes,
    fileName: _spFileNameWithExtension(image.fileName, compressed.extension),
    mimeType: compressed.mimeType,
  );
}

Future<List<_PickedSpImage>> _pickSpItemImages(BuildContext context) async {
  try {
    final pickedFiles = await ImagePicker().pickMultiImage(imageQuality: 92);
    final images = <_PickedSpImage>[];
    for (final file in pickedFiles) {
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) continue;
      images.add(
        _PickedSpImage(
          bytes: bytes,
          fileName: file.name,
          mimeType: _mimeTypeForName(file.name),
        ),
      );
    }
    return images;
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
    }
    return const [];
  }
}

Future<List<String>?> _uploadSpItemImages(
  BuildContext context,
  SpV2Repository repository,
  List<_PickedSpImage> images,
) async {
  if (images.isEmpty) return const [];

  final mediaUrls = <String>[];
  try {
    for (final image in images) {
      final uploadImage = await _compressSpItemImage(image);
      final url = await repository.uploadMedia(
        bytes: uploadImage.bytes,
        fileName: uploadImage.fileName,
        mimeType: uploadImage.mimeType,
      );
      if (!context.mounted) return null;
      if (url == null || url.trim().isEmpty) {
        throw Exception('сервер не вернул URL изображения');
      }
      mediaUrls.add(url);
    }
    return mediaUrls;
  } catch (error) {
    debugPrint('SP v2 item image upload failed: $error');
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Не удалось загрузить фото товара. Товар не сохранён.',
              en: 'Could not download a photo of the goods. The goods are not saved.',
              be: 'Немагчыма загрузіць фота тавару. Тавар не захаваны.',
              zh: '无法下载货物的照片。 货物没有保存 。',
            ),
          ),
        ),
      );
    }
    return null;
  }
}

class _PickedImagesBlock extends StatelessWidget {
  final List<_PickedSpImage> images;
  final List<SpV2Media> savedMedia;
  final VoidCallback onPick;
  final ValueChanged<int> onRemove;

  const _PickedImagesBlock({
    required this.images,
    required this.onPick,
    required this.onRemove,
    this.savedMedia = const [],
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final count = savedMedia.length + images.length;
    final title = tr(context, ru: 'Изображения товара', zh: '商品图片');
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SpFinanceUi.softDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  count == 0 ? title : '$title ($count)',
                  style: SpFinanceUi.sectionTitleStyle(
                    context,
                  ).copyWith(fontSize: 16),
                ),
              ),
              TextButton.icon(
                onPressed: onPick,
                icon: const Icon(Icons.add_photo_alternate_rounded, size: 18),
                label: Text(tr(context, ru: 'Добавить', zh: '添加')),
                style: TextButton.styleFrom(
                  foregroundColor: design.accent,
                  textStyle: design.text(13, FontWeight.w800),
                ),
              ),
            ],
          ),
          if (count == 0)
            Text(
              tr(
                context,
                ru: 'Можно прикрепить фото или скрин товара из WeChat/магазина.',
                zh: '可附上商品照片、微信或网店截图。',
              ),
              style: design.text(
                12,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 15,
              ),
            ),
          if (savedMedia.isNotEmpty) _ItemMediaStrip(media: savedMedia),
          if (images.isNotEmpty) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemBuilder: (context, index) {
                  final image = images[index];
                  return Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.memory(
                          image.bytes,
                          width: 92,
                          height: 82,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 5,
                        right: 5,
                        child: GestureDetector(
                          onTap: () => onRemove(index),
                          child: Container(
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.close_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemCount: images.length,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AddItemSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;

  const _AddItemSheet({required this.purchase, this.customer});
  final SpV2Customer? customer;

  @override
  ConsumerState<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends ConsumerState<_AddItemSheet> {
  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _customerTelegramController = TextEditingController();
  final _customerWhatsappController = TextEditingController();
  final _customerWechatController = TextEditingController();
  final _titleController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _sourceUrlController = TextEditingController();
  final _sellerInfoController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _purchasePriceController = TextEditingController();
  final _clientPriceController = TextEditingController();
  final _shippingActualController = TextEditingController();
  final _shippingClientController = TextEditingController();
  final List<_PickedSpImage> _pickedImages = [];
  late int? _selectedCustomerId = widget.customer?.id;
  late bool _useExistingCustomer = widget.customer != null;
  bool _showCustomerContacts = false;
  bool _showDelivery = false;
  bool _showDetails = false;
  bool _isSaving = false;
  bool _importSheetPending = false;
  @override
  void dispose() {
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _customerTelegramController.dispose();
    _customerWhatsappController.dispose();
    _customerWechatController.dispose();
    _titleController.dispose();
    _quantityController.dispose();
    _sourceUrlController.dispose();
    _sellerInfoController.dispose();
    _descriptionController.dispose();
    _purchasePriceController.dispose();
    _clientPriceController.dispose();
    _shippingActualController.dispose();
    _shippingClientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final customers = ref.watch(spV2CustomersProvider);
    final capabilities = ref
        .watch(spOrganizerCapabilitiesProvider)
        .asData
        ?.value;
    final trackImportEnabled = capabilities?.trackImport == true;
    final purchaseBlankImportEnabled =
        capabilities?.purchaseBlankImport == true;
    final previousPurchaseImportEnabled =
        capabilities?.previousPurchaseImport == true;
    final hasImports =
        trackImportEnabled ||
        purchaseBlankImportEnabled ||
        previousPurchaseImportEnabled;
    final currency = widget.purchase.currency;
    final priceSuffix = _currencySymbol(currency);
    final design = CargoDesign(context);
    final customerOptions = customers.value ?? const <SpV2Customer>[];
    final selectedCustomer = customerOptions
        .where((customer) => customer.id == _selectedCustomerId)
        .firstOrNull;

    return UnsavedFormGuard(
      controllers: [
        _customerNameController,
        _customerPhoneController,
        _customerTelegramController,
        _customerWhatsappController,
        _customerWechatController,
        _titleController,
        _quantityController,
        _sourceUrlController,
        _sellerInfoController,
        _descriptionController,
        _purchasePriceController,
        _clientPriceController,
        _shippingActualController,
        _shippingClientController,
      ],
      extraState:
          '$_selectedCustomerId:${_pickedImages.length}:$_useExistingCustomer',
      isBusy: _isSaving,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => FocusScope.of(context).unfocus(),
        child: SpFinanceModalSurface(
          key: const ValueKey('add-item-modal'),
          icon: Icons.add_shopping_cart_rounded,
          title: commerceText(context, 'Добавить товар'),
          maxHeightFactor: 0.94,
          keyboardAware: true,
          body: SingleChildScrollView(
            key: const ValueKey('add-item-form-list'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.zero,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (currency == 'CNY' && widget.purchase.purchaseRate <= 0) ...[
                  SpInfoNotice(
                    title: commerceText(context, 'Курс юаня пока не указан'),
                    message: commerceText(
                      context,
                      'Товар можно добавить сейчас. Рублёвые итоги и оплаты появятся после указания курса в настройках СП.',
                    ),
                    icon: Icons.currency_exchange_rounded,
                  ),
                  const SizedBox(height: 12),
                ],
                ProcurementField(
                  controller: _titleController,
                  label: tr(context, ru: 'Название товара', zh: '商品名称'),
                ),
                const SizedBox(height: 12),
                Column(
                  key: const ValueKey('add-item-customer-section'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_useExistingCustomer)
                      _SelectedAddItemCustomer(
                        key: const ValueKey('add-item-selected-customer'),
                        customer: selectedCustomer,
                        onTap: () => _selectExistingCustomer(customerOptions),
                      )
                    else
                      ProcurementField(
                        controller: _customerNameController,
                        label: tr(context, ru: 'Участник', zh: '参与者姓名 *'),
                        hint: tr(context, ru: 'Имя участника', zh: '参与者姓名'),
                        suffix: customerOptions.isEmpty
                            ? null
                            : IconButton(
                                key: const ValueKey(
                                  'add-item-existing-customer-mode',
                                ),
                                tooltip: tr(
                                  context,
                                  ru: 'Выбрать участника',
                                  zh: '选择参与者',
                                ),
                                onPressed: () =>
                                    _selectExistingCustomer(customerOptions),
                                icon: CargoIcon(
                                  'procurementDown',
                                  color: design.ink,
                                  width: 17,
                                  height: 17,
                                ),
                              ),
                      ),
                    if (_useExistingCustomer)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          key: const ValueKey('add-item-new-customer-mode'),
                          onPressed: () => setState(() {
                            _useExistingCustomer = false;
                            _selectedCustomerId = null;
                          }),
                          child: Text(
                            tr(context, ru: 'Новый участник', zh: '新建参与者'),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Column(
                  key: const ValueKey('add-item-product-section'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    ProcurementField(
                      controller: _sourceUrlController,
                      label: tr(context, ru: 'Ссылка на товар', zh: '商品链接'),
                      keyboardType: TextInputType.url,
                      suffix: const Icon(Icons.link_rounded, size: 17),
                    ),
                    ProcurementField(
                      controller: _sellerInfoController,
                      label: tr(context, ru: 'Характеристики', zh: '规格'),
                      maxLines: 3,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Column(
                  key: const ValueKey('add-item-prices-section'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final fields = [
                          ProcurementField(
                            controller: _quantityController,
                            label: tr(context, ru: 'Количество', zh: '数量'),
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                          ),
                          ProcurementField(
                            controller: _purchasePriceController,
                            label: tr(
                              context,
                              ru: 'Цена выкупа, $priceSuffix',
                              en: 'Price of the purchase, $priceSuffix',
                              be: 'Кошт выкупу, $priceSuffix',
                              zh: '采购价（$priceSuffix）',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ];
                        if (MediaQuery.textScalerOf(context).scale(13) > 20 &&
                            constraints.maxWidth < 360) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 12,
                            children: fields,
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 8,
                          children: [
                            for (final field in fields) Expanded(child: field),
                          ],
                        );
                      },
                    ),
                    ProcurementField(
                      controller: _clientPriceController,
                      label: tr(
                        context,
                        ru: 'Цена участнику, $priceSuffix',
                        en: 'Participants\'Price $priceSuffix',
                        be: 'Кошт удзельніку, $priceSuffix',
                        zh: '参与者价格（$priceSuffix）',
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (!_useExistingCustomer) ...[
                  _AddItemOptionalSection(
                    key: const ValueKey('add-item-customer-contacts'),
                    title: commerceText(context, 'Контакты участника'),
                    subtitle: commerceText(
                      context,
                      'Телефон и мессенджеры — необязательно',
                    ),
                    icon: Icons.chat_bubble_outline_rounded,
                    expanded: _showCustomerContacts,
                    onToggle: () => setState(
                      () => _showCustomerContacts = !_showCustomerContacts,
                    ),
                    child: Column(
                      spacing: 10,
                      children: [
                        ProcurementField(
                          controller: _customerPhoneController,
                          label: commerceText(context, 'Телефон'),
                          keyboardType: TextInputType.phone,
                        ),
                        ProcurementField(
                          controller: _customerTelegramController,
                          label: 'Telegram',
                        ),
                        ProcurementField(
                          controller: _customerWhatsappController,
                          label: 'WhatsApp',
                        ),
                        ProcurementField(
                          controller: _customerWechatController,
                          label: 'WeChat',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                _AddItemOptionalSection(
                  key: const ValueKey('add-item-details-section'),
                  title: commerceText(context, 'Параметры и комментарий'),
                  subtitle: tr(context, ru: 'Комментарий и фото', zh: '备注和照片'),
                  icon: Icons.tune_rounded,
                  expanded: _showDetails,
                  onToggle: () => setState(() => _showDetails = !_showDetails),
                  child: Column(
                    spacing: 10,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ProcurementField(
                        controller: _descriptionController,
                        label: commerceText(context, 'Комментарий'),
                        maxLines: 4,
                      ),
                      _PickedImagesBlock(
                        images: _pickedImages,
                        onPick: _pickImages,
                        onRemove: (index) =>
                            setState(() => _pickedImages.removeAt(index)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _AddItemOptionalSection(
                  key: const ValueKey('add-item-delivery-section'),
                  title: commerceText(context, 'Доставка'),
                  subtitle: commerceText(context, 'Можно заполнить позже'),
                  icon: Icons.local_shipping_outlined,
                  expanded: _showDelivery,
                  onToggle: () =>
                      setState(() => _showDelivery = !_showDelivery),
                  child: Column(
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final actualField = TextField(
                            controller: _shippingActualController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: SpFinanceUi.inputDecoration(
                              context,
                              labelText: commerceText(context, 'Оплачено СП'),
                              hintText: commerceText(context, 'Себестоимость'),
                              suffixText: '₽',
                            ),
                          );
                          final clientField = TextField(
                            controller: _shippingClientController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: SpFinanceUi.inputDecoration(
                              context,
                              labelText: commerceText(
                                context,
                                'Начислить участнику',
                              ),
                              hintText: commerceText(context, 'К оплате'),
                              suffixText: '₽',
                            ),
                          );
                          if (constraints.maxWidth < 400) {
                            return Column(
                              children: [
                                actualField,
                                const SizedBox(height: 9),
                                clientField,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: actualField),
                              const SizedBox(width: 9),
                              Expanded(child: clientField),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 9),
                      _AddItemHelperLine(
                        icon: Icons.info_outline_rounded,
                        text: commerceText(
                          context,
                          'Разница между начислением участнику и фактической оплатой попадёт в прибыль.',
                        ),
                      ),
                    ],
                  ),
                ),
                if (hasImports) ...[
                  Material(
                    type: MaterialType.transparency,
                    child: ExpansionTile(
                      title: Text(tr(context, ru: 'Импорт товара', zh: '导入商品')),
                      children: [
                        Column(
                          children: [
                            if (trackImportEnabled) ...[
                              _ItemImportEntry(
                                valueKey: 'track-import-entry',
                                icon: Icons.qr_code_2_rounded,
                                title: commerceText(
                                  context,
                                  'Добавить из трека',
                                ),
                                subtitle: commerceText(
                                  context,
                                  'Фото, название, количество и трек-номер перенесутся в СП.',
                                ),
                                onTap: _openTrackImport,
                              ),
                              const SizedBox(height: 9),
                            ],
                            if (previousPurchaseImportEnabled) ...[
                              _ItemImportEntry(
                                valueKey: 'previous-purchase-import-entry',
                                icon: Icons.history_rounded,
                                title: commerceText(
                                  context,
                                  'Из прошлой закупки',
                                ),
                                subtitle: commerceText(
                                  context,
                                  'Карточка, фото и цены за единицу заполнятся автоматически.',
                                ),
                                onTap: _openPreviousPurchaseImport,
                              ),
                              const SizedBox(height: 9),
                            ],
                            if (purchaseBlankImportEnabled) ...[
                              _ItemImportEntry(
                                valueKey: 'purchase-blank-import-entry',
                                icon: Icons.receipt_long_outlined,
                                title: commerceText(
                                  context,
                                  'Из бланка выкупа',
                                ),
                                subtitle: commerceText(
                                  context,
                                  'Фото, ссылка, параметры, количество и цена выкупа перенесутся автоматически.',
                                ),
                                onTap: _openPurchaseBlankImport,
                              ),
                              const SizedBox(height: 9),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
          footer: ProcurementActions(
            confirmKey: const ValueKey('add-item-submit'),
            cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
            confirmLabel: _isSaving
                ? tr(context, ru: 'Добавляем…', zh: '正在添加…')
                : commerceText(context, 'Добавить товар'),
            onCancel: _isSaving ? null : () => Navigator.of(context).maybePop(),
            onConfirm: _isSaving ? null : _save,
          ),
        ),
      ),
    );
  }

  Future<void> _selectExistingCustomer(List<SpV2Customer> customers) async {
    final selected = await showSpCustomerPickerSheet(
      context: context,
      customers: customers,
      selectedCustomerId: _selectedCustomerId,
    );
    if (!mounted || selected == null) return;
    setState(() {
      _selectedCustomerId = selected.id;
      _useExistingCustomer = true;
    });
  }

  Future<void> _pickImages() async {
    final picked = await _pickSpItemImages(context);
    if (!mounted || picked.isEmpty) return;
    setState(() => _pickedImages.addAll(picked));
  }

  Future<void> _openPurchaseBlankImport() => _openImportSheet(
    () => showSpOrganizerPurchaseBlankImportSheet(
      context: context,
      purchaseId: widget.purchase.id,
    ),
  );

  Future<void> _openTrackImport() => _openImportSheet(
    () => showSpOrganizerTrackImportSheet(
      context: context,
      purchaseId: widget.purchase.id,
    ),
  );

  Future<void> _openPreviousPurchaseImport() => _openImportSheet(
    () => showSpOrganizerPreviousPurchaseImportSheet(
      context: context,
      purchaseId: widget.purchase.id,
    ),
  );

  Future<void> _openImportSheet(Future<bool?> Function() showSheet) async {
    if (_importSheetPending) return;
    _importSheetPending = true;
    try {
      final imported = await showSheet();
      if (!mounted || imported != true) return;
      Navigator.of(context).pop(true);
    } finally {
      _importSheetPending = false;
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final title = _titleController.text.trim();
    final customerName = _customerNameController.text.trim();
    final quantity = _readPositiveInt(_quantityController.text);
    if (title.isEmpty ||
        (!_useExistingCustomer && customerName.isEmpty) ||
        (_useExistingCustomer && _selectedCustomerId == null)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(commerceText(context, 'Укажите клиента и товар')),
        ),
      );
      return;
    }
    if (quantity == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            commerceText(context, 'Количество должно быть больше 0'),
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final repository = ref.read(spV2RepositoryProvider);
      final mediaUrls = await _uploadSpItemImages(
        context,
        repository,
        _pickedImages,
      );
      if (!mounted || mediaUrls == null) return;

      await repository.createItem(
        widget.purchase.id,
        CreateSpV2ItemInput(
          spCustomerId: _useExistingCustomer ? _selectedCustomerId : null,
          customerName: _useExistingCustomer ? null : customerName,
          customerPhone: _useExistingCustomer
              ? null
              : _customerPhoneController.text.trim(),
          customerTelegram: _useExistingCustomer
              ? null
              : _customerTelegramController.text.trim(),
          customerWhatsapp: _useExistingCustomer
              ? null
              : _customerWhatsappController.text.trim(),
          customerWechat: _useExistingCustomer
              ? null
              : _customerWechatController.text.trim(),
          title: title,
          sourceUrl: _sourceUrlController.text.trim(),
          sellerInfo: _sellerInfoController.text.trim(),
          description: _descriptionController.text.trim(),
          quantity: quantity,
          currency: widget.purchase.currency,
          purchasePrice: _readDouble(_purchasePriceController.text),
          clientPriceYuan: widget.purchase.currency == 'CNY'
              ? _readDouble(_clientPriceController.text)
              : null,
          clientPriceRub: widget.purchase.currency == 'RUB'
              ? _readDouble(_clientPriceController.text)
              : null,
          shippingCostActualRub: _readDouble(_shippingActualController.text),
          shippingCostRub: _readDouble(_shippingClientController.text),
          mediaUrls: mediaUrls,
        ),
      );
      if (!mounted) return;
      ref.invalidate(spV2CustomersProvider);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _spActionErrorMessage(context, error, action: 'сохранить товар'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  double? _readDouble(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }
}

Future<SpV2Customer?> showSpCustomerPickerSheet({
  required BuildContext context,
  required List<SpV2Customer> customers,
  int? selectedCustomerId,
}) {
  return showSpFinanceModalSheet<SpV2Customer>(
    context: context,
    builder: (context) => _SpCustomerPickerSheet(
      customers: customers,
      selectedCustomerId: selectedCustomerId,
    ),
  );
}

class _SpCustomerPickerSheet extends StatefulWidget {
  final List<SpV2Customer> customers;
  final int? selectedCustomerId;

  const _SpCustomerPickerSheet({
    required this.customers,
    this.selectedCustomerId,
  });

  @override
  State<_SpCustomerPickerSheet> createState() => _SpCustomerPickerSheetState();
}

class _SpCustomerPickerSheetState extends State<_SpCustomerPickerSheet> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.customers
        : widget.customers
              .where(
                (customer) =>
                    _customerSearchText(customer).toLowerCase().contains(query),
              )
              .toList(growable: false);

    return SpFinanceModalSurface(
      key: const ValueKey('add-item-customer-picker-modal'),
      icon: Icons.people_alt_outlined,
      title: commerceText(context, 'Выбрать участника'),
      subtitle: tr(
        context,
        ru: 'Найдите клиента по имени, телефону или мессенджеру. Всего: ${widget.customers.length}.',
        en: 'Find a customer by name, phone or messenger. Total: ${widget.customers.length}.',
        be: 'Знайдзіце кліента па імі, тэлефоне або мессенджеру. Усяго: ${widget.customers.length}.',
        zh: '按姓名、电话或即时通讯账号搜索客户，共${widget.customers.length}位。',
      ),
      maxHeightFactor: 0.88,
      keyboardAware: true,
      body: Column(
        children: [
          const SizedBox(height: 14),
          AppSearchField(
            key: const ValueKey('add-item-customer-search'),
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            autofocus: true,
            hintText: commerceText(context, 'Имя, телефон, Telegram, WeChat…'),
            onClear: () => setState(() => _query = ''),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? const _CustomerPickerEmptyState()
                : ListView.separated(
                    key: const ValueKey('add-item-customer-results'),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final customer = filtered[index];
                      return _CustomerPickerTile(
                        customer: customer,
                        selected: customer.id == widget.selectedCustomerId,
                        onTap: () => Navigator.of(context).pop(customer),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _SelectedAddItemCustomer extends StatelessWidget {
  final SpV2Customer? customer;
  final VoidCallback onTap;

  const _SelectedAddItemCustomer({
    super.key,
    required this.customer,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(
          tr(context, ru: 'Участник', zh: '参与者'),
          style: design.text(13, FontWeight.w700, lineHeight: 17),
        ),
        OutlinedButton(
          style: procurementOutline(context, height: 48, radius: 11),
          onPressed: onTap,
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  customer?.fullName ??
                      commerceText(context, 'Выберите участника'),
                  style: design.text(15, FontWeight.w700, lineHeight: 20),
                ),
              ),
              CargoIcon(
                'procurementDown',
                color: design.ink,
                width: 17,
                height: 17,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerPickerTile extends StatelessWidget {
  final SpV2Customer customer;
  final bool selected;
  final VoidCallback onTap;

  const _CustomerPickerTile({
    required this.customer,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final contact = _customerPrimaryContact(customer);
    return Material(
      color: selected
          ? context.brandPrimary.withValues(alpha: 0.08)
          : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        key: ValueKey('add-item-customer-result-${customer.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? context.brandPrimary
                  : context.appBorder(const Color(0xFFE1E5ED)),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.brandPrimary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  _customerInitials(context, customer.fullName),
                  style: TextStyle(
                    color: context.brandInk,
                    fontFamily: 'Gilroy',
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer.fullName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.appInk,
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (contact != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        contact,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SpFinanceUi.labelStyle(context),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.chevron_right_rounded,
                color: selected
                    ? const Color(0xFF16A34A)
                    : context.appSecondaryInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerPickerEmptyState extends StatelessWidget {
  const _CustomerPickerEmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.person_search_rounded,
              size: 42,
              color: context.brandInk,
            ),
            const SizedBox(height: 10),
            Text(
              commerceText(context, 'Участник не найден'),
              style: TextStyle(
                color: context.appInk,
                fontFamily: 'Gilroy',
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              commerceText(
                context,
                'Проверьте запрос или добавьте нового клиента.',
              ),
              textAlign: TextAlign.center,
              style: SpFinanceUi.labelStyle(context),
            ),
          ],
        ),
      ),
    );
  }
}

String _customerSearchText(SpV2Customer customer) {
  return [
    customer.fullName,
    customer.phone,
    customer.email,
    customer.telegram,
    customer.whatsapp,
    customer.wechat,
    customer.vk,
    customer.max,
  ].whereType<String>().join(' ');
}

String? _customerPrimaryContact(SpV2Customer customer) {
  for (final value in [
    customer.phone,
    customer.telegram,
    customer.whatsapp,
    customer.wechat,
    customer.email,
  ]) {
    if (value != null && value.trim().isNotEmpty) return value.trim();
  }
  return null;
}

String _customerInitials(BuildContext context, String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .toList(growable: false);
  if (parts.isEmpty) return commerceText(context, 'К');
  return parts.map((part) => part.substring(0, 1).toUpperCase()).join();
}

class _AddItemOptionalSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool expanded;
  final VoidCallback onToggle;
  final Widget child;

  const _AddItemOptionalSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.expanded,
    required this.onToggle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: SpFinanceUi.cardDecoration(context),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: context.brandPrimary.withValues(alpha: 0.09),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, size: 20, color: context.brandInk),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyle(
                              color: context.appInk,
                              fontFamily: 'Gilroy',
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitle,
                            style: SpFinanceUi.labelStyle(context),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: expanded ? 0.5 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: context.appSecondaryInk,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstChild: const SizedBox(width: double.infinity),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: child,
            ),
            crossFadeState: expanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 180),
            sizeCurve: Curves.easeOutCubic,
          ),
        ],
      ),
    );
  }
}

class _AddItemHelperLine extends StatelessWidget {
  final IconData icon;
  final String text;

  const _AddItemHelperLine({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: context.brandInk),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: SpFinanceUi.labelStyle(context))),
        ],
      ),
    );
  }
}

class _ItemImportEntry extends StatelessWidget {
  final String valueKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ItemImportEntry({
    required this.valueKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.brandPrimary.withValues(alpha: 0.07),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        key: ValueKey(valueKey),
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: context.brandPrimary.withValues(alpha: 0.22),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.brandPrimary,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: context.appInk,
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontFamily: 'Gilroy',
                        fontSize: 12,
                        height: 1.25,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 16,
                color: context.brandInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditItemSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;
  final SpV2Item item;

  const _EditItemSheet({required this.purchase, required this.item});

  @override
  ConsumerState<_EditItemSheet> createState() => _EditItemSheetState();
}

class _EditItemSheetState extends ConsumerState<_EditItemSheet> {
  late String _status;
  int? _selectedCustomerId;
  late final TextEditingController _titleController;
  late final TextEditingController _quantityController;
  late final TextEditingController _sourceUrlController;
  late final TextEditingController _sellerInfoController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _trackController;
  late final TextEditingController _purchasePriceController;
  late final TextEditingController _clientPriceController;
  late final TextEditingController _weightController;
  late final TextEditingController _shippingController;
  late final TextEditingController _shippingActualController;
  late final TextEditingController _expensesController;
  late final TextEditingController _totalController;
  final List<_PickedSpImage> _pickedImages = [];
  bool _manualTotalEnabled = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _status = widget.item.status;
    _selectedCustomerId = widget.item.customer?.id;
    _titleController = TextEditingController(text: widget.item.title);
    _quantityController = TextEditingController(
      text: (widget.item.quantity <= 0 ? 1 : widget.item.quantity).toString(),
    )..addListener(_syncAutoTotal);
    _sourceUrlController = TextEditingController(
      text: widget.item.sourceUrl ?? '',
    );
    _sellerInfoController = TextEditingController(
      text: widget.item.sellerInfo ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.item.description ?? widget.item.comment ?? '',
    );
    _trackController = TextEditingController(
      text: widget.item.tracks.isNotEmpty
          ? widget.item.tracks.first.trackNumber
          : '',
    );
    _purchasePriceController = TextEditingController(
      text: widget.item.purchasePriceForCurrency(widget.purchase.currency) > 0
          ? widget.item
                .purchasePriceForCurrency(widget.purchase.currency)
                .toStringAsFixed(widget.purchase.currency == 'RUB' ? 0 : 2)
          : '',
    );
    _clientPriceController = TextEditingController(
      text: widget.item.clientPriceForCurrency(widget.purchase.currency) > 0
          ? widget.item
                .clientPriceForCurrency(widget.purchase.currency)
                .toStringAsFixed(widget.purchase.currency == 'RUB' ? 0 : 2)
          : '',
    );
    _weightController = TextEditingController(
      text: widget.item.actualWeightKg > 0
          ? widget.item.actualWeightKg.toStringAsFixed(3)
          : '',
    );
    _shippingController = TextEditingController(
      text: widget.item.shippingCostRub > 0
          ? widget.item.shippingCostRub.toStringAsFixed(2)
          : '',
    )..addListener(_syncAutoTotal);
    _shippingActualController = TextEditingController(
      text: widget.item.shippingCostActualRub > 0
          ? widget.item.shippingCostActualRub.toStringAsFixed(2)
          : '',
    );
    _expensesController = TextEditingController(
      text: widget.item.additionalExpensesRub > 0
          ? widget.item.additionalExpensesRub.toStringAsFixed(2)
          : '',
    )..addListener(_syncAutoTotal);
    _totalController = TextEditingController(
      text: widget.item.totalDueRub > 0
          ? widget.item.totalDueRub.toStringAsFixed(2)
          : '',
    );
    _clientPriceController.addListener(_syncAutoTotal);
    final autoTotal = _calculateAutoTotal();
    _manualTotalEnabled =
        widget.item.totalDueRub > 0 &&
        (widget.item.totalDueRub - autoTotal).abs() > 0.01;
    if (!_manualTotalEnabled) {
      _syncAutoTotal();
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _quantityController.dispose();
    _sourceUrlController.dispose();
    _sellerInfoController.dispose();
    _descriptionController.dispose();
    _trackController.dispose();
    _purchasePriceController.dispose();
    _clientPriceController.dispose();
    _weightController.dispose();
    _shippingController.dispose();
    _shippingActualController.dispose();
    _expensesController.dispose();
    _totalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final priceSuffix = _currencySymbol(widget.purchase.currency);
    final autoTotal = _calculateAutoTotal();
    final customers = ref.watch(spV2CustomersProvider);

    return UnsavedFormGuard(
      controllers: [
        _titleController,
        _quantityController,
        _sourceUrlController,
        _sellerInfoController,
        _descriptionController,
        _trackController,
        _purchasePriceController,
        _clientPriceController,
        _weightController,
        _shippingController,
        _shippingActualController,
        _expensesController,
        _totalController,
      ],
      extraState:
          '$_selectedCustomerId:${_pickedImages.length}:$_status:$_manualTotalEnabled',
      isBusy: _isSaving,
      child: SpFinanceModalSurface(
        icon: Icons.edit_outlined,
        title: tr(context, ru: 'Редактировать товар', zh: '编辑商品'),
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),

        body: ListView(
          padding: const EdgeInsets.only(top: 8),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _titleController,
                    textInputAction: TextInputAction.next,
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: commerceText(context, 'Что купить'),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: 104,
                  child: TextField(
                    controller: _quantityController,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: commerceText(context, 'Кол-во'),
                      suffixText: commerceText(context, 'шт.'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _LinkTextField(
              controller: _sourceUrlController,
              labelText: commerceText(context, 'Ссылка на товар'),
            ),
            const SizedBox(height: 10),
            _StatusSelectTile(
              label: spStatusText(
                context,
                _status,
                fallback: SpV2ItemStatusInfo.labelFor(_status),
              ),
              onTap: _selectStatus,
            ),
            const SizedBox(height: 10),
            _EditItemCustomerSelect(
              customers: customers.asData?.value,
              selectedCustomerId: _selectedCustomerId,
              fallbackCustomer: widget.item.customer,
              onChanged: (value) => setState(() => _selectedCustomerId = value),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _trackController,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: commerceText(context, 'Трек-номер'),
                hintText: commerceText(
                  context,
                  'Опционально, если товар уже привязан к складу',
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (widget.purchase.currency == 'CNY' &&
                widget.purchase.purchaseRate <= 0) ...[
              CargoProfileNotice(
                title: tr(
                  context,
                  ru: 'Курс юаня пока не указан',
                  zh: '尚未设置人民币汇率',
                ),
                message: tr(
                  context,
                  ru: 'Для расчёта суммы в рублях укажите курс в настройках закупки.',
                  zh: '请在采购设置中填写汇率，以计算卢布金额。',
                ),
                icon: 'menuPayment',
                error: false,
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _purchasePriceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: commerceText(context, 'Выкуп за 1 шт.'),
                      suffixText: priceSuffix,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _clientPriceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: commerceText(context, 'Клиент за 1 шт.'),
                      suffixText: priceSuffix,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _PickedImagesBlock(
              images: _pickedImages,
              savedMedia: widget.item.media,
              onPick: _pickImages,
              onRemove: (index) =>
                  setState(() => _pickedImages.removeAt(index)),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _sellerInfoController,
              minLines: 2,
              maxLines: 3,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: commerceText(
                  context,
                  'Данные продавца / параметры товара',
                ),
                hintText: commerceText(
                  context,
                  'Размер, цвет, модель, продавец, заметки из WeChat',
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descriptionController,
              minLines: 2,
              maxLines: 4,
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: commerceText(context, 'Комментарий'),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _weightController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: commerceText(context, 'Фактический вес'),
                suffixText: commerceText(context, 'кг'),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _shippingActualController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: commerceText(context, 'Доставка оплачена СП'),
                      hintText: commerceText(context, 'Себестоимость'),
                      suffixText: '₽',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _shippingController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      labelText: commerceText(context, 'Доставка клиенту'),
                      hintText: commerceText(context, 'К оплате клиентом'),
                      suffixText: '₽',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _expensesController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: commerceText(context, 'Доп. расходы'),
                suffixText: '₽',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _totalController,
              enabled: _manualTotalEnabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: SpFinanceUi.inputDecoration(
                context,
                labelText: _manualTotalEnabled
                    ? commerceText(
                        context,
                        'Итого к оплате — ручная корректировка',
                      )
                    : commerceText(context, 'Итого к оплате — авторасчёт'),
                hintText: _formatRub(autoTotal),
                suffixText: '₽',
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: SpFinanceUi.softDecoration(context),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tr(
                        context,
                        ru: 'Авто: цена клиента × количество + доставка + доп. расходы = ${_formatRub(autoTotal)}',
                        en: 'Auto: client price × quantity + delivery + expense = ${_formatRub(autoTotal)}',
                        be: 'Аўто: кошт кліента × колькасць + дастаўка + дап. выдаткі = ${_formatRub(autoTotal)}',
                        zh: '自动：客户单价 × 数量 + 运费 + 额外费用 = ${_formatRub(autoTotal)}',
                      ),
                      style: SpFinanceUi.labelStyle(context),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _manualTotalEnabled = !_manualTotalEnabled;
                      if (!_manualTotalEnabled) _syncAutoTotal();
                    }),
                    child: Text(
                      _manualTotalEnabled
                          ? commerceText(context, 'Вернуть авто')
                          : commerceText(context, 'Скорректировать'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        footer: ProcurementActions(
          cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
          confirmLabel: _isSaving
              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
              : tr(context, ru: 'Сохранить', zh: '保存'),
          onCancel: _isSaving ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _isSaving ? null : _save,
        ),
      ),
    );
  }

  void _syncAutoTotal() {
    if (_manualTotalEnabled) return;
    final total = _calculateAutoTotal();
    final text = total > 0 ? total.toStringAsFixed(2) : '';
    if (_totalController.text != text) {
      _totalController.text = text;
    }
  }

  double _calculateAutoTotal() {
    final clientPrice = _readDouble(_clientPriceController.text) ?? 0;
    final quantity = _readPositiveInt(_quantityController.text) ?? 1;
    final clientRub = widget.purchase.currency == 'RUB'
        ? clientPrice
        : clientPrice * widget.purchase.purchaseRate;
    return clientRub * quantity +
        (_readDouble(_shippingController.text) ?? 0) +
        (_readDouble(_expensesController.text) ?? 0);
  }

  Future<void> _selectStatus() async {
    FocusScope.of(context).unfocus();
    final selected = await showSpFinanceModalSheet<String>(
      context: context,
      builder: (context) => _ItemStatusSheet(selectedStatus: _status),
    );
    if (!mounted || selected == null || selected == _status) return;
    setState(() => _status = selected);
  }

  Future<void> _pickImages() async {
    final picked = await _pickSpItemImages(context);
    if (!mounted || picked.isEmpty) return;
    setState(() => _pickedImages.addAll(picked));
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final quantity = _readPositiveInt(_quantityController.text);
    if (quantity == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            commerceText(context, 'Количество должно быть больше 0'),
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final repository = ref.read(spV2RepositoryProvider);
      final mediaUrls = await _uploadSpItemImages(
        context,
        repository,
        _pickedImages,
      );
      if (!mounted || mediaUrls == null) return;

      await repository.updateItem(
        widget.item.id,
        spCustomerId: _selectedCustomerId,
        title: _titleController.text.trim(),
        sourceUrl: _sourceUrlController.text.trim(),
        sellerInfo: _sellerInfoController.text.trim(),
        description: _descriptionController.text.trim(),
        comment: _descriptionController.text.trim(),
        quantity: quantity,
        status: _status,
        trackNumber: _trackController.text.trim().isEmpty
            ? null
            : _trackController.text.trim(),
        currency: widget.purchase.currency,
        purchasePrice: _readDouble(_purchasePriceController.text),
        clientPrice: _readDouble(_clientPriceController.text),
        actualWeightKg: _readDouble(_weightController.text),
        shippingCostRub: _readDouble(_shippingController.text),
        shippingCostActualRub: _readDouble(_shippingActualController.text),
        additionalExpensesRub: _readDouble(_expensesController.text),
        totalDueRub: _manualTotalEnabled
            ? _readDouble(_totalController.text)
            : _calculateAutoTotal(),
        mediaUrls: mediaUrls,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _spActionErrorMessage(
              context,
              error,
              action: 'сохранить изменения',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  double? _readDouble(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }
}
