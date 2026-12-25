import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/utils/error_utils.dart';
import '../../help/presentation/help_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/ui/app_toast.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import 'sp_finance_ui.dart';

enum _BulkAction { status, customer, purchase, archive }

class SpV2BulkActionsSheet extends ConsumerStatefulWidget {
  final SpV2Purchase purchase;

  const SpV2BulkActionsSheet({super.key, required this.purchase});

  @override
  ConsumerState<SpV2BulkActionsSheet> createState() =>
      _SpV2BulkActionsSheetState();
}

class _SpV2BulkActionsSheetState extends ConsumerState<SpV2BulkActionsSheet> {
  late Future<SpV2BulkOptions> _optionsFuture;
  final _archiveReasonController = TextEditingController();
  _BulkAction _action = _BulkAction.status;
  int _sourceCustomerId = -1;
  String? _targetStatus;
  int? _targetCustomerId;
  int? _targetPurchaseId;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _optionsFuture = ref
        .read(spV2RepositoryProvider)
        .getBulkOptions(widget.purchase.id);
  }

  @override
  void dispose() {
    _archiveReasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = tr(context, ru: 'Массовые действия', zh: '批量操作');
    return FutureBuilder<SpV2BulkOptions>(
      future: _optionsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done ||
            !snapshot.hasData) {
          final error = snapshot.error;
          return SpFinanceModalSurface(
            icon: Icons.done_all_rounded,
            title: title,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            body: error == null
                ? AppSkeleton(
                    kind: SkeletonKind.form,
                    label: tr(context, ru: 'Загружаем действия', zh: '正在加载操作'),
                  )
                : HelpStateCard(
                    title: tr(
                      context,
                      ru: 'Не удалось загрузить действия',
                      zh: '无法加载操作',
                    ),
                    message: ErrorUtils.getErrorInfo(error).getMessage(context),
                    onRetry: () => setState(() {
                      _optionsFuture = ref
                          .read(spV2RepositoryProvider)
                          .getBulkOptions(widget.purchase.id);
                    }),
                  ),
          );
        }
        final options = snapshot.data!;
        _ensureTargets(options);
        final selectedItems = _selectedItems();
        final affectedItems = _affectedItems(selectedItems);
        final canApply =
            affectedItems.isNotEmpty &&
            affectedItems.length <= options.maxItems &&
            affectedItems.every((item) => item.updatedAt != null) &&
            _hasTarget();

        return UnsavedFormGuard(
          controllers: [_archiveReasonController],
          extraState:
              '$_sourceCustomerId:$_action:$_targetStatus:$_targetCustomerId:$_targetPurchaseId',
          isBusy: _isSaving,
          child: SpFinanceModalSurface(
            icon: Icons.done_all_rounded,
            title: title,
            keyboardAware: true,
            showCloseButton: false,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            body: ListView(
              padding: EdgeInsets.zero,
              children: [
                _SectionLabel('Какие товары'),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _sourceCustomerId,
                  isExpanded: true,
                  decoration: SpFinanceUi.inputDecoration(
                    context,
                    labelText: tr(
                      context,
                      ru: 'Область действия',
                      en: 'Scope',
                      be: 'Вобласць дзеяння',
                      zh: '范围 范围 范围',
                    ),
                  ),
                  items: [
                    DropdownMenuItem(
                      value: -1,
                      child: Text(
                        tr(
                          context,
                          ru: 'Вся закупка · ${widget.purchase.items.length}',
                          en: 'Entire group buy · ${widget.purchase.items.length}',
                          be: 'Уся закупка · ${widget.purchase.items.length}',
                          zh: '全部团购 · ${widget.purchase.items.length}',
                        ),
                      ),
                    ),
                    ..._sourceCustomers().map(
                      (customer) => DropdownMenuItem(
                        value: customer.id,
                        child: Text(
                          '${customer.fullName} · ${_itemsCountFor(customer.id)}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: _isSaving
                      ? null
                      : (value) =>
                            setState(() => _sourceCustomerId = value ?? -1),
                ),
                const SizedBox(height: 16),
                _SectionLabel('Что сделать'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _ActionChoice(
                      label: tr(
                        context,
                        ru: 'Статус',
                        en: 'Status',
                        be: 'Статус',
                        zh: '状况现状状况状况',
                      ),
                      icon: Icons.flag_rounded,
                      selected: _action == _BulkAction.status,
                      onTap: () => setState(() => _action = _BulkAction.status),
                    ),
                    _ActionChoice(
                      label: tr(
                        context,
                        ru: 'Клиент',
                        en: 'Client',
                        be: 'Кліент',
                        zh: '客户',
                      ),
                      icon: Icons.person_rounded,
                      selected: _action == _BulkAction.customer,
                      onTap: () =>
                          setState(() => _action = _BulkAction.customer),
                    ),
                    _ActionChoice(
                      label: tr(
                        context,
                        ru: 'Закупка',
                        en: 'Procurement',
                        be: 'Закупка',
                        zh: '采购',
                      ),
                      icon: Icons.drive_file_move_rounded,
                      selected: _action == _BulkAction.purchase,
                      onTap: () =>
                          setState(() => _action = _BulkAction.purchase),
                    ),
                    _ActionChoice(
                      label: tr(
                        context,
                        ru: 'В архив',
                        en: 'Archive',
                        be: 'У архіве',
                        zh: '归档',
                      ),
                      icon: Icons.archive_rounded,
                      selected: _action == _BulkAction.archive,
                      destructive: true,
                      onTap: () =>
                          setState(() => _action = _BulkAction.archive),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                _buildTargetField(options),
                const SizedBox(height: 14),
                _BulkPreview(items: affectedItems, maxItems: options.maxItems),
                if (affectedItems.any((item) => item.updatedAt == null)) ...[
                  const SizedBox(height: 10),
                  const _InlineWarning(
                    'Обновите экран: часть товаров не содержит версии для безопасного атомарного изменения.',
                  ),
                ],
              ],
            ),
            footer: ProcurementActions(
              cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
              confirmLabel: _isSaving
                  ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                  : _buttonLabel(affectedItems.length),
              onCancel: _isSaving
                  ? null
                  : () => Navigator.of(context).maybePop(),
              onConfirm: _isSaving || !canApply
                  ? null
                  : () => _apply(options, affectedItems),
              danger: _action == _BulkAction.archive,
            ),
          ),
        );
      },
    );
  }

  Widget _buildTargetField(SpV2BulkOptions options) {
    switch (_action) {
      case _BulkAction.status:
        if (options.statuses.isEmpty) {
          return const _InlineWarning(
            'Справочник статусов пока недоступен. Изменение статуса отключено.',
          );
        }
        return DropdownButtonFormField<String>(
          key: const ValueKey('bulk-target-status'),
          initialValue: _targetStatus,
          isExpanded: true,
          decoration: SpFinanceUi.inputDecoration(
            context,
            labelText: tr(
              context,
              ru: 'Новый статус',
              en: 'New status',
              be: 'Новы статус',
              zh: '新地位',
            ),
          ),
          items: options.statuses
              .map(
                (status) => DropdownMenuItem(
                  value: status.code,
                  child: Text(status.nameRu),
                ),
              )
              .toList(growable: false),
          onChanged: _isSaving
              ? null
              : (value) => setState(() => _targetStatus = value),
        );
      case _BulkAction.customer:
        if (options.customers.isEmpty) {
          return const _InlineWarning('Нет доступных активных клиентов.');
        }
        return DropdownButtonFormField<int>(
          key: const ValueKey('bulk-target-customer'),
          initialValue: _targetCustomerId,
          isExpanded: true,
          decoration: SpFinanceUi.inputDecoration(
            context,
            labelText: tr(
              context,
              ru: 'Перенести клиенту',
              en: 'Transfer client',
              be: 'Перанесці кліенту',
              zh: '转账客户端',
            ),
          ),
          items: options.customers
              .map(
                (customer) => DropdownMenuItem(
                  value: customer.id,
                  child: Text(customer.name),
                ),
              )
              .toList(growable: false),
          onChanged: _isSaving
              ? null
              : (value) => setState(() => _targetCustomerId = value),
        );
      case _BulkAction.purchase:
        if (options.purchases.isEmpty) {
          return const _InlineWarning(
            'Нет другой активной закупки, которая принимает товары.',
          );
        }
        return DropdownButtonFormField<int>(
          key: const ValueKey('bulk-target-purchase'),
          initialValue: _targetPurchaseId,
          isExpanded: true,
          decoration: SpFinanceUi.inputDecoration(
            context,
            labelText: tr(
              context,
              ru: 'Перенести в закупку',
              en: 'Transfer to procurement',
              be: 'Перанесці ў закупку',
              zh: '转入采购',
            ),
          ),
          items: options.purchases
              .map(
                (purchase) => DropdownMenuItem(
                  value: purchase.id,
                  child: Text(purchase.title, overflow: TextOverflow.ellipsis),
                ),
              )
              .toList(growable: false),
          onChanged: _isSaving
              ? null
              : (value) => setState(() => _targetPurchaseId = value),
        );
      case _BulkAction.archive:
        return TextField(
          controller: _archiveReasonController,
          enabled: !_isSaving,
          maxLength: 2000,
          maxLines: 2,
          decoration: SpFinanceUi.inputDecoration(
            context,
            labelText: tr(
              context,
              ru: 'Причина (необязательно)',
              en: 'Reason (optional)',
              be: 'Прычына (неабавязкова)',
              zh: '原因(可选择)',
            ),
            hintText: tr(
              context,
              ru: 'Например: клиент отказался',
              en: 'For example, the client refused',
              be: 'Напрыклад: кліент адмовіўся',
              zh: '例如,客户拒绝',
            ),
          ),
        );
    }
  }

  void _ensureTargets(SpV2BulkOptions options) {
    _targetStatus ??= options.statuses.firstOrNull?.code;
    _targetCustomerId ??= options.customers.firstOrNull?.id;
    _targetPurchaseId ??= options.purchases.firstOrNull?.id;
  }

  List<SpV2Customer> _sourceCustomers() {
    final customers = <int, SpV2Customer>{};
    for (final item in widget.purchase.items) {
      final customer = item.customer;
      if (customer != null) customers[customer.id] = customer;
    }
    final result = customers.values.toList()
      ..sort((left, right) => left.fullName.compareTo(right.fullName));
    return result;
  }

  int _itemsCountFor(int customerId) => widget.purchase.items
      .where((item) => item.customer?.id == customerId)
      .length;

  List<SpV2Item> _selectedItems() {
    if (_sourceCustomerId < 0) return widget.purchase.items;
    return widget.purchase.items
        .where((item) => item.customer?.id == _sourceCustomerId)
        .toList(growable: false);
  }

  List<SpV2Item> _affectedItems(List<SpV2Item> selected) {
    return selected
        .where((item) {
          return switch (_action) {
            _BulkAction.status => item.status != _targetStatus,
            _BulkAction.customer => item.customer?.id != _targetCustomerId,
            _BulkAction.purchase || _BulkAction.archive => true,
          };
        })
        .toList(growable: false);
  }

  bool _hasTarget() {
    return switch (_action) {
      _BulkAction.status => _targetStatus != null,
      _BulkAction.customer => _targetCustomerId != null,
      _BulkAction.purchase => _targetPurchaseId != null,
      _BulkAction.archive => true,
    };
  }

  String _buttonLabel(int count) {
    if (count == 0) return 'Нет изменений';
    return switch (_action) {
      _BulkAction.status => 'Изменить статус · $count',
      _BulkAction.customer => 'Перенести клиенту · $count',
      _BulkAction.purchase => 'Перенести в закупку · $count',
      _BulkAction.archive => 'Архивировать · $count',
    };
  }

  Future<void> _apply(SpV2BulkOptions options, List<SpV2Item> items) async {
    if (_isSaving) return;
    if (items.isEmpty ||
        items.length > options.maxItems ||
        items.any((item) => item.updatedAt == null)) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      if (_action == _BulkAction.archive) {
        final confirmed = await showSpFinanceConfirmationSheet(
          context: context,
          icon: Icons.archive_rounded,
          title: tr(
            context,
            ru: 'Убрать товары из активной закупки?',
            en: 'Remove items from the active group buy?',
            be: 'Прыбраць тавары з актыўнай закупкі?',
            zh: '从当前团购移除商品？',
          ),
          message: tr(
            context,
            ru: 'Будет архивировано товаров: ${items.length}. Данные, оплаты, фото и связи не удаляются.',
            en: 'Goods will be stored: ${items.length}. Data, fees, photographs and communications are not removed.',
            be: 'Будзе архівавана тавараў: ${items.length}. Дадзеныя, аплаты, фота і сувязі не выдаляюцца.',
            zh: '货物将储存:${items.length}. 数据、收费、照片和通信不删除。',
          ),
          confirmLabel: 'В архив',
          destructive: true,
        );
        if (!mounted || confirmed != true) return;
      }
      final result = await ref
          .read(spV2RepositoryProvider)
          .applyBulkItemUpdates(
            widget.purchase.id,
            operation: switch (_action) {
              _BulkAction.status => 'status',
              _BulkAction.customer => 'customer',
              _BulkAction.purchase => 'purchase',
              _BulkAction.archive => 'archive',
            },
            targetStatus: _action == _BulkAction.status ? _targetStatus : null,
            targetCustomerId: _action == _BulkAction.customer
                ? _targetCustomerId
                : null,
            targetPurchaseId: _action == _BulkAction.purchase
                ? _targetPurchaseId
                : null,
            archiveReason: _action == _BulkAction.archive
                ? _archiveReasonController.text.trim()
                : null,
            items: items
                .map(
                  (item) => SpV2BulkItemUpdate(
                    id: item.id,
                    expectedUpdatedAt: item.updatedAt!,
                  ),
                )
                .toList(growable: false),
          );
      if (!mounted) return;
      AppToast.show(context, 'Обновлено товаров: ${result.updatedCount}');
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      AppToast.show(context, _bulkErrorMessage(error), isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;

  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: SpFinanceUi.sectionTitleStyle(context).copyWith(fontSize: 16),
    );
  }
}

class _ActionChoice extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final bool destructive;
  final VoidCallback onTap;

  const _ActionChoice({
    required this.label,
    required this.icon,
    required this.selected,
    this.destructive = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = destructive
        ? const Color(0xFFDC2626)
        : context.brandPrimary;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      avatar: Icon(
        icon,
        size: 18,
        color: selected ? Colors.white : activeColor,
      ),
      label: Text(label),
      selectedColor: activeColor,
      backgroundColor: activeColor.withValues(alpha: 0.08),
      side: BorderSide(
        color: activeColor.withValues(alpha: selected ? 0 : 0.18),
      ),
      labelStyle: TextStyle(
        color: selected ? Colors.white : context.appInk,
        fontFamily: 'Gilroy',
        fontWeight: FontWeight.w800,
      ),
      showCheckmark: false,
    );
  }
}

class _BulkPreview extends StatelessWidget {
  final List<SpV2Item> items;
  final int maxItems;

  const _BulkPreview({required this.items, required this.maxItems});

  @override
  Widget build(BuildContext context) {
    final dueRub = items.fold<double>(0, (sum, item) => sum + item.totalDueRub);
    final tracks = items.fold<int>(0, (sum, item) => sum + item.tracks.length);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: SpFinanceUi.cardDecoration(
        context,
        color: context.brandPrimary.withValues(alpha: 0.045),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(
              context,
              ru: 'Предпросмотр',
              en: 'Preview',
              be: 'Перадпрагляд',
              zh: '预览',
            ),
            style: TextStyle(
              color: context.appInk,
              fontFamily: 'Gilroy',
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _PreviewChip(
                icon: Icons.inventory_2_rounded,
                label: tr(
                  context,
                  ru: '${items.length} товаров',
                  en: '${items.length} goods',
                  be: '${items.length} тавараў',
                  zh: '${items.length}货物',
                ),
                warning: items.length > maxItems,
              ),
              _PreviewChip(
                icon: Icons.payments_outlined,
                label: '${dueRub.toStringAsFixed(2)} ₽',
              ),
              _PreviewChip(
                icon: Icons.local_shipping_outlined,
                label: tr(
                  context,
                  ru: '$tracks треков',
                  en: '$tracks parcels',
                  be: '$tracks трэкаў',
                  zh: '$tracks个包裹',
                ),
              ),
            ],
          ),
          if (items.length > maxItems) ...[
            const SizedBox(height: 10),
            Text(
              tr(
                context,
                ru: 'За одну команду можно изменить не более $maxItems товаров. Выберите одного клиента.',
                en: 'You can change no more than $maxItems items for one command. Select one customer.',
                be: 'За адну каманду можна змяніць не больш $maxItems тавараў. Выберыце аднаго кліента.',
                zh: '您可以为一个命令更改不超过$maxItems项。请选择一个客户端。',
              ),
              style: const TextStyle(
                color: Color(0xFFB45309),
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool warning;

  const _PreviewChip({
    required this.icon,
    required this.label,
    this.warning = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = warning ? const Color(0xFFB45309) : context.brandPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineWarning extends StatelessWidget {
  final String message;

  const _InlineWarning(this.message);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: Color(0xFFB45309)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Color(0xFF92400E),
                fontFamily: 'Gilroy',
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _bulkErrorMessage(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map) {
      final code = data['code'];
      if (code == 'SP_BULK_ITEMS_STALE') {
        return 'Данные изменились после предпросмотра. Обновите экран и повторите.';
      }
      if (code == 'SP_BULK_TARGET_INVALID') {
        return 'Выбранный клиент, статус или закупка больше недоступны.';
      }
      if (code == 'SP_BULK_ITEMS_ARCHIVED') {
        return 'В выборке есть архивные товары. Обновите экран.';
      }
    }
  }
  return 'Не удалось выполнить массовое действие';
}
