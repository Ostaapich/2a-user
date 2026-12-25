import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import '../data/sp_workflow_repository.dart';
import 'sp_barcode_scanner_sheet.dart';
import 'sp_finance_ui.dart';
import 'sp_procurement_widgets.dart';
import 'sp_workflow_ui.dart';

part 'sp_purchase_workflow_delivery.dart';
part 'sp_purchase_workflow_orders.dart';
part 'sp_purchase_workflow_order_page.dart';

enum SpPurchaseWorkflowTab { orders, delivery, payments }

class SpPurchaseWorkflowView extends ConsumerStatefulWidget {
  const SpPurchaseWorkflowView({
    super.key,
    required this.purchase,
    required this.data,
    required this.onReload,
    required this.onAddOrder,
    required this.onOrderSelected,
    this.onEditItem,
    this.onSettings,
    this.snapshot = false,
    this.onRetry,
    this.onExport,
    this.initialTab,
    this.initialCustomer,
    this.addOnOpen = false,
    this.weighOnOpen = false,
  });

  final SpV2Purchase purchase;
  final SpWorkflow data;
  final VoidCallback onReload;
  final Future<void> Function({SpV2Customer? customer}) onAddOrder;
  final void Function(int customerId, bool delivery) onOrderSelected;
  final ValueChanged<SpV2Item>? onEditItem;
  final VoidCallback? onSettings;
  final bool snapshot;
  final VoidCallback? onRetry;
  final VoidCallback? onExport;
  final SpPurchaseWorkflowTab? initialTab;
  final int? initialCustomer;
  final bool addOnOpen;
  final bool weighOnOpen;

  @override
  ConsumerState<SpPurchaseWorkflowView> createState() =>
      _SpPurchaseWorkflowViewState();
}

class _SpPurchaseWorkflowViewState
    extends ConsumerState<SpPurchaseWorkflowView> {
  late SpWorkflow _data = widget.data;
  late SpPurchaseWorkflowTab _tab =
      widget.initialTab ?? SpPurchaseWorkflowTab.orders;
  late bool _weighing =
      !widget.snapshot &&
      widget.weighOnOpen &&
      widget.data.assembly?['received'] == true;
  bool _outstandingOnly = false;
  final _scroll = ScrollController();

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  CargoDesign get _design => CargoDesign(context);
  SpV2Purchase get _purchase => widget.purchase;
  bool get _closed =>
      _purchase.isArchived ||
      _purchase.status == 'completed' ||
      _purchase.status == 'cancelled';

  bool get _awaitsBuyout => const {
    'draft',
    'open',
    'closed_for_items',
    'purchasing',
  }.contains(_purchase.status);
  bool get _goodsReady =>
      _data.customers.isNotEmpty &&
      _data.json['missingPrices'] != true &&
      _data.customers.every(
        (row) =>
            spWorkflowInt(row, 'goodsDue') > 0 &&
            spWorkflowInt(row, 'goodsPaid') >= spWorkflowInt(row, 'goodsDue'),
      );

  @override
  void initState() {
    super.initState();
    if (widget.addOnOpen && !widget.snapshot) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _purchase.isAcceptingItems) _addOrder();
      });
    }
  }

  @override
  void didUpdateWidget(SpPurchaseWorkflowView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialTab != widget.initialTab ||
        oldWidget.weighOnOpen != widget.weighOnOpen) {
      _tab = widget.initialTab ?? SpPurchaseWorkflowTab.orders;
      _weighing =
          !widget.snapshot &&
          widget.weighOnOpen &&
          widget.data.assembly?['received'] == true;
    }

    if (oldWidget.data != widget.data && widget.data.version >= _data.version) {
      _data = widget.data;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<SpWorkflow> _update(Map<String, dynamic> command) async {
    final data = await ref.read(spWorkflowRepositoryProvider).update(
      _purchase.id,
      {'version': _data.version, ...command},
    );
    if (mounted) {
      setState(() => _data = data);
      widget.onReload();
    }
    return data;
  }

  Future<void> _reload() async {
    if (widget.snapshot) {
      widget.onRetry?.call();
      return;
    }
    final updated = await ref
        .read(spWorkflowRepositoryProvider)
        .load(_purchase.id);
    if (mounted) {
      setState(() => _data = updated);
      widget.onReload();
    }
  }

  String _money(int cents) =>
      '${procurementAmount(context, cents / 100, symbol: '', decimals: cents % 100 == 0 ? 0 : 2)} ₽';
  String _weight(int grams) =>
      '${procurementAmount(context, grams / 1000, symbol: '', decimals: grams % 1000 == 0 ? 0 : 3).replaceFirst(RegExp(r'(?<=,)0+$'), '').replaceFirst(RegExp(r'(,\d*?[1-9])0+$'), r'$1')} кг';
  String _name(Map<String, dynamic> row) => row['isOrganizerSelf'] == true
      ? _t('Я', '我')
      : row['name'] as String? ?? _t('Клиент', '客户');

  String get _stage {
    if (_purchase.isArchived) return _t('В архиве', '已归档');
    if (_closed) {
      return _purchase.status == 'completed'
          ? (_purchase.completedAt == null
                ? _t('Завершена', '已完成')
                : tr(
                    context,
                    ru: 'Завершена ${procurementDate(context, _purchase.completedAt!)}',
                    en: '${procurementDate(context, _purchase.completedAt!)} completed',
                    be: 'Завершана ${procurementDate(context, _purchase.completedAt!)}',
                    zh: '${procurementDate(context, _purchase.completedAt!)} 完成',
                  ))
          : _t('Отменена', '已取消');
    }
    if (_data.posting != null) {
      return _deliveryRemaining <= 0
          ? _t('Все оплаты получены', '已收齐款项')
          : _t('Доставка начислена', '已计运费');
    }
    if (_weighing) return _t('Сборка получена', '已收到包裹');
    if (_data.preview != null) return _t('Готово к начислению', '可计运费');
    if (_data.tracks.isNotEmpty && _data.weighed > 0) {
      return _data.weighed == _data.tracks.length
          ? _t('Веса внесены', '已记录重量')
          : tr(
              context,
              ru: 'Взвешено ${_data.weighed} из ${_data.tracks.length}',
              en: 'Weighted ${_data.weighed} out of ${_data.tracks.length}',
              be: 'Ўзважана ${_data.weighed} з ${_data.tracks.length}',
              zh: '已称重 ${_data.weighed}/${_data.tracks.length}',
            );
    }
    if (_data.assembly?['received'] == true) {
      return _t('Сборка получена', '已收到包裹');
    }
    if (_awaitsBuyout && _goodsReady) return _t('Готово к выкупу', '可以采购');
    if (_purchase.isAcceptingItems) return _t('Идёт сбор заказов', '正在收集订单');
    if (_awaitsBuyout) return _t('Ожидаем оплату товаров', '等待商品付款');
    return _t('Ждём сборку', '等待包裹');
  }

  int get _deliveryRemaining => _data.customers.fold(
    0,
    (sum, row) =>
        sum +
        math.max(
          0,
          spWorkflowInt(row, 'deliveryDue') -
              spWorkflowInt(row, 'deliveryPaid'),
        ),
  );
  bool get _canFinish =>
      _data.posting != null &&
      _data.posting?['fingerprint'] == _data.preview?['fingerprint'] &&
      _data.customers.isNotEmpty &&
      _data.customers.every(
        (row) =>
            spWorkflowInt(row, 'goodsPaid') >= spWorkflowInt(row, 'goodsDue') &&
            spWorkflowInt(row, 'deliveryPaid') ==
                spWorkflowInt(row, 'deliveryDue') &&
            spWorkflowInt(row, 'workPaid') >= spWorkflowInt(row, 'workDue'),
      );

  void _mutate(VoidCallback change) => setState(change);

  void _select(SpPurchaseWorkflowTab tab) {
    setState(() {
      _tab = tab;
      _weighing = false;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final customerId = widget.initialCustomer;
    if (customerId != null) {
      final customer = _data.customer(customerId);
      return AppRefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: cargoProfilePagePadding(context),
          physics: const AlwaysScrollableScrollPhysics(),
          children: customer == null
              ? [
                  SpPageHeader(
                    title: _t('Заказ', '订单'),
                    fallbackRoute: '/sp-finance/purchases/${_purchase.id}',
                  ),
                  const SizedBox(height: 13),
                  CargoProfileCard(
                    children: [
                      SpWorkflowRow(
                        title: _t('Заказ не найден', '未找到订单'),
                        icon: 'helpBox',
                      ),
                    ],
                  ),
                ]
              : _orderPage(
                  customer,
                  delivery: _tab == SpPurchaseWorkflowTab.payments,
                ),
        ),
      );
    }
    return AppRefreshIndicator(
      onRefresh: _reload,
      child: ListView(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: cargoProfilePagePadding(context),
        children: [
          SpPageHeader(
            title: tr(
              context,
              ru: 'СП №${_purchase.id}',
              zh: '采购 №${_purchase.id}',
              en: 'Group buy №${_purchase.id}',
              be: 'Сумесная закупка №${_purchase.id}',
            ),
            fallbackRoute: '/sp-finance',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                if (widget.onExport != null)
                  OutlinedButton.icon(
                    key: const ValueKey('sp-purchase-export'),
                    style: procurementOutline(context, height: 42, size: 13),
                    onPressed: widget.onExport,
                    icon: CargoIcon(
                      'procurementBlank',
                      width: 17,
                      height: 17,
                      color: _design.ink,
                    ),
                    label: const Text('Excel'),
                  ),
                if (widget.onSettings != null)
                  SpFinanceHeaderActionButton(
                    buttonKey: const ValueKey('sp-purchase-management'),
                    tooltip: _t('Настройки этой СП', '采购设置'),
                    onTap: widget.onSettings,
                    child: CargoIcon(
                      'sp22More',
                      width: 18,
                      height: 18,
                      color: _design.ink,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          CargoProfileCard(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      _purchase.title,
                      style: _design.text(17, FontWeight.w800, lineHeight: 21),
                    ),
                    Text(
                      _stage,
                      style: _design.text(
                        13,
                        FontWeight.w600,
                        lineHeight: 17,
                        color: _design.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          SpWorkflowSegments(
            options: [
              (SpPurchaseWorkflowTab.orders, _t('Заказы', '订单')),
              (SpPurchaseWorkflowTab.delivery, _t('Доставка', '配送')),
              (SpPurchaseWorkflowTab.payments, _t('Оплаты', '付款')),
            ],
            selected: _tab,
            onSelected: _select,
          ),
          const SizedBox(height: 13),
          if (widget.snapshot) ...[
            _snapshotBanner(),
            if (_tab == SpPurchaseWorkflowTab.orders) ...[
              const SizedBox(height: 13),
              _title(_t('Клиенты в СП', '采购客户')),
              const SizedBox(height: 13),
              CargoProfileCard(
                children: [
                  for (final (index, customer) in _data.customers.indexed) ...[
                    if (index > 0) const CargoProfileDivider(),
                    SpWorkflowRow(
                      title: _name(customer),
                      subtitle: procurementPositions(
                        context,
                        spWorkflowInt(customer, 'items'),
                      ),
                      onTap: () => _showOrder(customer),
                    ),
                  ],
                ],
              ),
            ],
          ] else
            ...switch (_tab) {
              SpPurchaseWorkflowTab.orders => _orders(),
              SpPurchaseWorkflowTab.delivery => _delivery(),
              SpPurchaseWorkflowTab.payments => _payments(),
            },
        ],
      ),
    );
  }

  Widget _snapshotBanner() => CargoProfileCard(
    children: [
      SpWorkflowRow(
        title: _t('Расчёты по СП временно недоступны', '采购计算暂不可用'),
        subtitle: _t(
          'Сохранённые заказы доступны. Нажмите, чтобы обновить.',
          '可查看已保存订单，点击刷新。',
        ),
        icon: 'trackReviewRefresh',
        onTap: widget.onRetry,
      ),
    ],
  );

  Widget _title(String label) =>
      Text(label, style: _design.text(17, FontWeight.w800, lineHeight: 22));

  Widget _metric(String label, String value, {Color? color}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Text(
            label,
            style: _design.text(
              13,
              FontWeight.w600,
              lineHeight: 18,
              color: _design.secondary,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: _design.text(
              14,
              FontWeight.w800,
              lineHeight: 19,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _summary(
    String title,
    String subtitle,
    String value, {
    List<Widget> details = const [],
  }) => CargoProfileCard(
    hasEdgeCutouts: details.isNotEmpty,
    children: [
      ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
        child: ColoredBox(
          color: _design.inset,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: _design.text(
                          16,
                          FontWeight.w800,
                          lineHeight: 21,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: _design.text(
                          12,
                          FontWeight.w600,
                          lineHeight: 16,
                          color: _design.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 118, minHeight: 72),
                decoration: BoxDecoration(
                  color: _design.accent,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(13),
                  ),
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: 18,
                  horizontal: 12,
                ),
                alignment: Alignment.center,
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: _design.text(
                    21,
                    FontWeight.w800,
                    color: _design.onAccent,
                    lineHeight: 26,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (details.isNotEmpty) ...[
        CargoPerforation(
          background: _design.background,
          height: 10,
          lineInset: 12,
        ),
        ...details,
      ],
    ],
  );

  Widget _sheet(
    String title,
    Widget body, {
    Widget? footer,
    bool keyboard = false,
    String? subtitle,
  }) => SpFinanceModalSurface(
    icon: Icons.inventory_2_outlined,
    title: title,
    subtitle: subtitle,
    showCloseButton: false,
    keyboardAware: keyboard,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
    body: SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: body,
    ),
    footer: footer,
  );

  Widget _accept(String label, VoidCallback? callback) =>
      SpWorkflowButton(label, onPressed: callback);

  Future<void> _simpleAction(
    String title,
    String message,
    String confirm,
    Map<String, dynamic> command,
  ) async {
    await showSpFinanceModalSheet<void>(
      context: context,
      builder: (sheet) {
        bool saving = false;
        String? error;
        return StatefulBuilder(
          builder: (context, notify) => _sheet(
            title,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Text(
                  message,
                  style: _design.text(14, FontWeight.w600, lineHeight: 19),
                ),
                if (error != null) _error(error!),
              ],
            ),
            footer: ProcurementActions(
              cancelLabel: _t('Отмена', '取消'),
              confirmLabel: confirm,
              onCancel: saving ? null : () => Navigator.of(sheet).pop(),
              onConfirm: saving
                  ? null
                  : () async {
                      notify(() {
                        saving = true;
                        error = null;
                      });
                      try {
                        await _update(command);
                        if (sheet.mounted) Navigator.of(sheet).pop();
                      } catch (failure) {
                        if (sheet.mounted) {
                          notify(() {
                            saving = false;
                            error = _message(failure);
                          });
                        }
                      }
                    },
            ),
          ),
        );
      },
    );
  }

  String _message(Object error) {
    final body = error is DioException ? error.response?.data : null;
    final code = body is Map ? body['code'] : null;
    return switch (code) {
      'SP_WORKFLOW_STALE' || 'SP_QUOTE_CHANGED' => _t(
        'Данные изменились. Закройте окно и обновите закупку.',
        '数据已变更。关闭窗口后刷新采购。',
      ),
      'SP_RECEIPT_EXCEEDS_BALANCE' => _t(
        'Сумма больше остатка клиента. Проверьте историю оплат.',
        '金额超过客户余额。请查看付款记录。',
      ),
      'SP_BALANCES_REMAIN' => _t(
        'Сверьте начисления и остатки клиентов перед завершением.',
        '请核对客户费用和余额后再完成。',
      ),
      'SP_WEIGHT_CUSTOMERS_CHANGED' => _t(
        'Выберите клиентов для трека и заново проверьте чистый вес.',
        '请为运单选择客户并重新核对净重。',
      ),
      'SP_INVOICE_NOT_FOUND' => _t(
        'Накладная больше недоступна. Найдите и выберите другую.',
        '此运单已不可用。请查找并选择另一张。',
      ),
      'SP_PURCHASE_CLOSED' => _t(
        'Изменения в этой покупке недоступны.',
        '此采购无法修改。',
      ),
      _ => ErrorUtils.getErrorInfo(error).getMessage(context),
    };
  }

  Widget _error(String message) => Text(
    message,
    style: _design.text(
      13,
      FontWeight.w700,
      color: cargoProfileDanger(context),
    ),
  );

  int? _toFixed(String text, int scale) {
    final value = text.trim().replaceAll(' ', '').replaceAll(',', '.');
    final parts = value.split('.');
    if (parts.isEmpty ||
        parts.length > 2 ||
        !RegExp(r'^\d+$').hasMatch(parts.first)) {
      return null;
    }
    final integral = int.tryParse(parts.first);
    final fractional = parts.length == 2 ? parts.last : '';
    if (integral == null ||
        integral > 1000000000 ||
        fractional.length > scale ||
        (fractional.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fractional))) {
      return null;
    }
    return integral * math.pow(10, scale).toInt() +
        (int.tryParse(fractional.padRight(scale, '0')) ?? 0);
  }
}
