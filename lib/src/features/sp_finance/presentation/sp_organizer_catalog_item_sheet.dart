import '../../../core/ui/app_search_field.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_cached_media_image.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/utils/locale_text.dart';
import '../data/sp_organizer_models.dart';
import '../data/sp_organizer_provider.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import 'sp_barcode_scanner_sheet.dart';
import 'sp_finance_ui.dart';
import 'sp_catalog_categories.dart';
import 'sp_workflow_ui.dart';

Future<bool?> showSpOrganizerCatalogItemSheet({
  required BuildContext context,
  required int purchaseId,
  SpV2Customer? customer,
  SpOrganizerProduct? product,
  SpBarcodeScannerLauncher barcodeScanner = showSpBarcodeScannerSheet,
}) {
  return showSpFinanceModalSheet<bool>(
    context: context,
    builder: (context) => _SpOrganizerCatalogItemSheet(
      purchaseId: purchaseId,
      customer: customer,
      product: product,
      barcodeScanner: barcodeScanner,
    ),
  );
}

class _SpOrganizerCatalogItemSheet extends ConsumerStatefulWidget {
  final int purchaseId;
  final SpV2Customer? customer;
  final SpOrganizerProduct? product;
  final SpBarcodeScannerLauncher barcodeScanner;

  const _SpOrganizerCatalogItemSheet({
    required this.purchaseId,
    this.customer,
    this.product,
    required this.barcodeScanner,
  });

  @override
  ConsumerState<_SpOrganizerCatalogItemSheet> createState() =>
      _SpOrganizerCatalogItemSheetState();
}

class _SpOrganizerCatalogItemSheetState
    extends ConsumerState<_SpOrganizerCatalogItemSheet> {
  final _searchController = TextEditingController();
  final _quantityController = TextEditingController(text: '1');
  final _purchasePriceController = TextEditingController();
  final _clientPriceController = TextEditingController();
  Timer? _searchDebounce;
  List<SpOrganizerProduct> _products = const [];
  SpOrganizerProduct? _selectedProduct;
  late int? _selectedCustomerId = widget.customer?.id;
  String? _category;
  bool _loading = true;
  bool _saving = false;
  int _loadRevision = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.product case final product?) {
      _selectedProduct = product;
      _loading = false;
    } else {
      _loadProducts();
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _quantityController.dispose();
    _purchasePriceController.dispose();
    _clientPriceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final purchaseAsync = ref.watch(
      spV2PurchaseDetailProvider(widget.purchaseId),
    );
    final participantsAsync = ref.watch(
      spOrganizerParticipantsProvider(widget.purchaseId),
    );
    final purchase = purchaseAsync.asData?.value;
    final participants =
        participantsAsync.asData?.value.participants ?? const [];

    return PopScope(
      canPop: !_saving,
      child: SpFinanceModalSurface(
        icon: Icons.inventory_2_outlined,
        title: tr(context, ru: 'Добавить из каталога', zh: '从商品目录添加'),
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.zero,
          children: [
            if (widget.product case final product?)
              _CatalogProductTile(
                product: product,
                selected: true,
                onTap: () {},
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      key: const ValueKey('sp-catalog-search-field'),
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      hintText: tr(
                        context,
                        ru: 'Найти товар в каталоге',
                        zh: '在商品目录中搜索',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    height: 48,
                    child: IconButton(
                      key: const ValueKey('sp-catalog-barcode-scan-button'),
                      tooltip: tr(
                        context,
                        ru: 'Сканировать штрихкод',
                        zh: '扫描条形码',
                      ),
                      onPressed: _scanBarcode,
                      icon: Icon(
                        Icons.qr_code_scanner_rounded,
                        color: context.brandInk,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.customer != null) ...[
                SpWorkflowRow(
                  title: widget.customer!.fullName,
                  icon: 'menuProfile',
                  subtitle: tr(context, ru: 'Категория товара', zh: '商品类别'),
                  onTap: () async {
                    final category = await showSpCatalogCategories(
                      context,
                      ref.read(spOrganizerRepositoryProvider),
                      selected: _category,
                      filter: true,
                    );
                    if (!mounted || category == null) return;
                    _category = category.value;
                    await _loadProducts();
                  },
                ),
                const SizedBox(height: 12),
              ],
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                _CatalogNotice(
                  icon: Icons.error_outline_rounded,
                  message: tr(
                    context,
                    ru: 'Не удалось загрузить каталог',
                    zh: '无法加载商品目录',
                  ),
                  actionLabel: tr(context, ru: 'Повторить', zh: '重试'),
                  onAction: _loadProducts,
                )
              else if (_products.isEmpty)
                _CatalogNotice(
                  icon: Icons.inventory_2_outlined,
                  message: tr(
                    context,
                    ru: 'Подходящие товары не найдены',
                    zh: '未找到合适的商品',
                  ),
                )
              else
                ..._products.map(
                  (product) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _CatalogProductTile(
                      product: product,
                      selected: _selectedProduct?.id == product.id,
                      onTap: () => setState(() {
                        _selectedProduct = product;
                      }),
                    ),
                  ),
                ),
            ],
            if (_selectedProduct != null) ...[
              const SizedBox(height: 6),
              Text(
                tr(context, ru: 'Параметры позиции', zh: '明细参数'),
                style: SpFinanceUi.sectionTitleStyle(context),
              ),
              const SizedBox(height: 10),
              if (widget.customer != null)
                const SizedBox.shrink()
              else if (participantsAsync.isLoading)
                const Center(child: CircularProgressIndicator())
              else if (participants.isEmpty)
                _CatalogNotice(
                  icon: Icons.person_add_alt_rounded,
                  message: tr(
                    context,
                    ru: 'Сначала добавьте в закупку себя или клиента.',
                    zh: '请先将自己或客户添加到采购中。',
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  initialValue: _selectedCustomerId,
                  isExpanded: true,
                  decoration: SpFinanceUi.inputDecoration(
                    context,
                    labelText: tr(context, ru: 'Участник', zh: '参与者'),
                    prefixIcon: Icons.person_outline_rounded,
                  ),
                  items: participants
                      .map(
                        (participant) => DropdownMenuItem(
                          value: participant.spCustomerId,
                          child: Text(
                            participant.customer.displayName,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (value) {
                    setState(() => _selectedCustomerId = value);
                  },
                ),
              const SizedBox(height: 10),
              TextField(
                controller: _quantityController,
                keyboardType: TextInputType.number,
                decoration: SpFinanceUi.inputDecoration(
                  context,
                  labelText: tr(context, ru: 'Количество', zh: '数量'),
                  suffixText: tr(context, ru: 'шт.', zh: '件'),
                ),
              ),
              const SizedBox(height: 10),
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
                        labelText: tr(context, ru: 'Цена выкупа', zh: '采购价'),
                        suffixText: _currencySymbol(purchase?.currency),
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
                        labelText: tr(context, ru: 'Цена клиента', zh: '客户价'),
                        suffixText: _currencySymbol(purchase?.currency),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
        footer: ProcurementActions(
          cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
          confirmLabel: _saving
              ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
              : tr(context, ru: 'Добавить в закупку', zh: '添加到采购'),
          onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
          onConfirm:
              !_saving &&
                  purchase != null &&
                  _selectedProduct != null &&
                  _selectedCustomerId != null
              ? () => _save(purchase)
              : null,
        ),
      ),
    );
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), _loadProducts);
  }

  Future<void> _scanBarcode() async {
    _searchDebounce?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    final scannedCode = await widget.barcodeScanner(context);
    if (!mounted || scannedCode == null) return;

    final normalizedCode = scannedCode.trim();
    if (normalizedCode.isEmpty) return;
    _searchController.value = TextEditingValue(
      text: normalizedCode,
      selection: TextSelection.collapsed(offset: normalizedCode.length),
    );
    await _loadProducts();
    if (!mounted) return;

    SpOrganizerProduct? exactMatch;
    for (final product in _products) {
      if (product.barcode?.trim() == normalizedCode ||
          product.marketplaceCode?.trim() == normalizedCode) {
        exactMatch = product;
        break;
      }
    }
    if (exactMatch != null) {
      setState(() => _selectedProduct = exactMatch);
    }
  }

  Future<void> _loadProducts() async {
    final requestRevision = ++_loadRevision;
    final requestedQuery = _searchController.text;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(spOrganizerRepositoryProvider)
          .getCatalogPage(
            query: requestedQuery,
            page: 1,
            limit: 40,
            category: _category,
          );
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() {
        _products = page.items;
        _loading = false;
        if (_selectedProduct != null &&
            !_products.any((item) => item.id == _selectedProduct!.id)) {
          _selectedProduct = null;
        }
      });
    } catch (error) {
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _save(SpV2Purchase purchase) async {
    if (_saving) return;
    final quantity = int.tryParse(_quantityController.text.trim());
    if (quantity == null || quantity <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Количество должно быть больше нуля',
              zh: '数量必须大于零',
            ),
          ),
        ),
      );
      return;
    }
    final product = _selectedProduct!;
    setState(() => _saving = true);
    try {
      await ref
          .read(spV2RepositoryProvider)
          .createItem(
            purchase.id,
            CreateSpV2ItemInput(
              spCustomerId: _selectedCustomerId,
              spProductId: product.id,
              title: product.title,
              sourceUrl: product.sourceUrl,
              description: product.description,
              quantity: quantity,
              currency: purchase.currency,
              purchasePrice: _readDouble(_purchasePriceController.text),
              clientPriceYuan: purchase.currency == 'CNY'
                  ? _readDouble(_clientPriceController.text)
                  : null,
              clientPriceRub: purchase.currency == 'RUB'
                  ? _readDouble(_clientPriceController.text)
                  : null,
            ),
          );
      if (!mounted) return;
      ref.invalidate(spV2PurchaseDetailProvider(purchase.id));
      await ref
          .read(spOrganizerProductsControllerProvider.notifier)
          .load(silent: true);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${tr(context, ru: 'Не удалось добавить товар', zh: '无法添加商品')}: $error',
          ),
        ),
      );
    }
  }

  String _currencySymbol(String? currency) => currency == 'RUB' ? '₽' : '¥';

  double? _readDouble(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    return normalized.isEmpty ? null : double.tryParse(normalized);
  }
}

class _CatalogProductTile extends StatelessWidget {
  final SpOrganizerProduct product;
  final bool selected;
  final VoidCallback onTap;

  const _CatalogProductTile({
    required this.product,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? context.brandPrimary.withValues(alpha: 0.08)
          : context.appInset(const Color(0xFFF8FAFC)),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? context.brandPrimary
                  : context.appBorder(const Color(0xFFE7EAF0)),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: product.imageUrl == null
                      ? Container(
                          color: context.brandPrimary.withValues(alpha: 0.08),
                          child: Icon(
                            Icons.inventory_2_outlined,
                            color: context.brandInk,
                          ),
                        )
                      : AppCachedMediaImage(
                          url: product.imageUrl!,
                          fit: BoxFit.cover,
                        ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: SpFinanceUi.bodyStyle(
                        context,
                      ).copyWith(fontWeight: FontWeight.w900),
                    ),
                    if (product.marketplaceCode != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        product.marketplaceCode!,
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
                    : Icons.radio_button_unchecked_rounded,
                color: selected
                    ? context.brandPrimary
                    : context.appSecondaryInk,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogNotice extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _CatalogNotice({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        children: [
          Icon(icon, color: context.brandInk),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: SpFinanceUi.labelStyle(context)),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}
