part of 'sp_purchase_workflow.dart';

extension _PurchaseOrderPage on _SpPurchaseWorkflowViewState {
  List<Widget> _orderPage(
    Map<String, dynamic> customer, {
    required bool delivery,
  }) {
    final customerId = spWorkflowInt(customer, 'customerId');
    final items = _purchase.items
        .where(
          (item) =>
              item.customer?.id == customerId &&
              !const {'cancelled', 'not_purchased'}.contains(item.status),
        )
        .toList();
    final due = spWorkflowInt(customer, 'deliveryDue');
    final paid = spWorkflowInt(customer, 'deliveryPaid');
    final goodsDue = spWorkflowInt(customer, 'goodsDue');
    final goodsPaid = spWorkflowInt(customer, 'goodsPaid');
    final workDue = spWorkflowInt(customer, 'workDue');
    final workPaid = spWorkflowInt(customer, 'workPaid');
    final separate = _data.json['workMode'] == 'separate';
    final receipts = _data.receipts
        .where((row) => row['customerId'] == customerId)
        .toList();
    final canAdd =
        !_closed &&
        !widget.snapshot &&
        _purchase.isAcceptingItems &&
        items.firstOrNull?.customer != null;
    final canPayGoods = !_closed && !widget.snapshot && goodsDue > goodsPaid;
    final canPayDelivery = !_closed && !widget.snapshot && due > paid;
    final amountEntered =
        !widget.snapshot &&
        (_purchase.currency != 'CNY' || _purchase.purchaseRate > 0);
    final fallback =
        '/sp-finance/purchases/${_purchase.id}?tab=${delivery ? 'payments' : 'orders'}';

    return [
      SpPageHeader(
        title: _name(customer),
        fallbackRoute: fallback,
        trailing: canAdd && (items.length > 1 || goodsPaid > 0)
            ? SpFinanceHeaderActionButton(
                tooltip: _t('Ещё', '更多'),
                onTap: () => showSpFinanceModalSheet<void>(
                  context: context,
                  builder: (sheet) => CargoProfileSheet(
                    title: _name(customer),
                    child: CargoProfileCard(
                      children: [
                        SpWorkflowRow(
                          title: _t('Добавить ещё товар', '再添加商品'),
                          icon: 'sp22Plus',
                          onTap: () {
                            Navigator.of(sheet).pop();
                            widget.onAddOrder(customer: items.first.customer);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                child: CargoIcon(
                  'sp22More',
                  width: 18,
                  height: 18,
                  color: _design.ink,
                ),
              )
            : null,
      ),
      const SizedBox(height: 17),
      _OrderContextCard(
        title: _purchase.title,
        subtitle: tr(
          context,
          ru: 'СП №${_purchase.id}',
          zh: '采购 №${_purchase.id}',
          en: 'Group buy №${_purchase.id}',
          be: 'Сумесная закупка №${_purchase.id}',
        ),
      ),
      const SizedBox(height: 17),
      if (widget.snapshot) ...[_snapshotBanner(), const SizedBox(height: 17)],
      if (!delivery || widget.snapshot) ...[
        if (items.isNotEmpty)
          CargoProfileCard(
            children: [
              for (final (index, item) in items.indexed) ...[
                if (index > 0) const CargoProfileDivider(),
                _orderItem(item, amountEntered),
              ],
            ],
          ),
        if (canAdd && items.length == 1 && goodsPaid == 0) ...[
          const SizedBox(height: 17),
          SpWorkflowButton(
            _t('Добавить ещё товар', '再添加商品'),
            icon: 'sp22Plus',
            onPressed: () => widget.onAddOrder(customer: items.first.customer),
          ),
        ],
        if (!widget.snapshot) ...[
          const SizedBox(height: 17),
          _title(_t('Оплата товара', '商品付款')),
          const SizedBox(height: 17),
          _summary(
            _t('Стоимость товаров', '商品金额'),
            goodsPaid > 0
                ? tr(
                    context,
                    ru: 'Получено ${_money(goodsPaid)}',
                    en: 'Received ${_money(goodsPaid)}',
                    be: 'Атрымана ${_money(goodsPaid)}',
                    zh: '已收 ${_money(goodsPaid)}',
                  )
                : '',
            amountEntered ? _money(goodsDue) : '—',
          ),
          if (canPayGoods) ...[
            const SizedBox(height: 17),
            SpWorkflowButton(
              _t('Записать оплату товара', '记录商品付款'),
              icon: 'sp22Wallet',
              onPressed: () => _recordPayment(customer, 'goods'),
            ),
          ],
          if (_data.posting == null) ...[
            const SizedBox(height: 17),
            Text(
              _t('Доставка будет рассчитана после взвешивания.', '称重完成后将计算运费。'),
              style: _design.text(
                13,
                FontWeight.w600,
                lineHeight: 18,
                color: _design.secondary,
              ),
            ),
          ],
        ],
      ] else ...[
        if (canPayDelivery && !separate) ...[
          SpWorkflowButton(
            _t('Записать оплату', '记录付款'),
            icon: 'sp22Wallet',
            onPressed: () => _recordPayment(customer, 'delivery'),
          ),
          const SizedBox(height: 17),
        ],
        _summary(
          due < paid
              ? _t('Переплата за доставку', '多付运费')
              : _t('Остаток за доставку', '配送余额'),
          separate
              ? tr(
                  context,
                  ru: 'Начислено ${_money(due)} · получено ${_money(paid)}',
                  en: 'Assessed ${_money(due)} · Received ${_money(paid)}',
                  be: 'Налічана ${_money(due)} · атрымана ${_money(paid)}',
                  zh: '应付 ${_money(due)} · 已收 ${_money(paid)}',
                )
              : _weight(spWorkflowInt(customer, 'grams')),
          _money((due - paid).abs()),
          details: separate
              ? const []
              : [
                  _metric(_t('Начислено', '应付'), _money(due)),
                  const CargoProfileDivider(),
                  _metric(_t('Получено', '已收'), _money(paid)),
                ],
        ),
        if (canPayDelivery && separate) ...[
          const SizedBox(height: 17),
          SpWorkflowButton(
            _t('Записать оплату доставки', '记录运费付款'),
            icon: 'sp22Wallet',
            onPressed: () => _recordPayment(customer, 'delivery'),
          ),
        ],
      ],
      if (!widget.snapshot &&
          (workDue > 0 || workPaid > 0 || (separate && !_closed))) ...[
        const SizedBox(height: 17),
        _summary(
          _t('Отдельная оплата работы', '独立服务费'),
          workPaid > 0
              ? tr(
                  context,
                  ru: 'Получено ${_money(workPaid)}',
                  en: 'Received ${_money(workPaid)}',
                  be: 'Атрымана ${_money(workPaid)}',
                  zh: '已收 ${_money(workPaid)}',
                )
              : _t('Оплата ещё не записана', '尚未记录服务费'),
          _money(workDue),
        ),
        if (!_closed) ...[
          const SizedBox(height: 17),
          SpWorkflowButton(
            workDue > workPaid
                ? _t('Записать оплату работы', '记录服务费付款')
                : _t('Указать оплату работы', '填写服务费用'),
            outline: true,
            icon: 'sp22Wallet',
            onPressed: workDue > workPaid
                ? () => _recordPayment(customer, 'work')
                : separate
                ? () => _numberAction(
                    _t('Оплата работы организатора', '组织者服务费'),
                    _t('Сумма за работу', '服务费金额'),
                    _t('Сохранить', '保存'),
                    initial: workDue,
                    command: (value) => {
                      'action': 'work',
                      'customerId': customerId,
                      'amount': value,
                    },
                  )
                : null,
          ),
        ],
      ],
      if (receipts.isNotEmpty) ...[
        const SizedBox(height: 17),
        _title(_t('История оплат', '付款记录')),
        const SizedBox(height: 17),
        CargoProfileCard(
          children: [
            for (final (index, receipt) in receipts.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              SpWorkflowRow(
                title: _receiptTitle('${receipt['kind']}'),
                subtitle: _receiptDate(receipt['date']),
                icon: receipt['kind'] == 'goods'
                    ? 'procurementCheck'
                    : 'sp22Wallet',
                trailing: Text(
                  _money(spWorkflowInt(receipt, 'amount')),
                  style: _design.text(14, FontWeight.w800, lineHeight: 18),
                ),
              ),
            ],
          ],
        ),
      ],
    ];
  }

  String _receiptDate(Object? value) {
    final date = value is String ? DateTime.tryParse(value) : null;
    return date == null ? '—' : procurementDate(context, date);
  }

  Widget _orderItem(SpV2Item item, bool rubleTotal) {
    final symbol = _purchase.currency == 'CNY' && !rubleTotal ? '¥' : '₽';
    final unit = rubleTotal
        ? (item.clientPriceRub > 0
              ? item.clientPriceRub
              : item.clientPriceYuan *
                    (item.purchaseRate ?? _purchase.purchaseRate))
        : item.clientPriceForCurrency(_purchase.currency);
    String money(double amount) =>
        '${procurementAmount(context, amount, symbol: '', decimals: amount == amount.roundToDouble() ? 0 : 2)} $symbol';
    final edit = !_closed && !widget.snapshot ? widget.onEditItem : null;
    final total = Text(
      money(unit * item.quantity),
      style: _design.text(14, FontWeight.w800, lineHeight: 18),
    );
    return SpWorkflowRow(
      title: item.title,
      icon: 'helpBox',
      subtitle: tr(
        context,
        ru: '${item.quantity} шт. × ${money(unit)}',
        zh: '${item.quantity} 件 × ${money(unit)}',
        en: '${item.quantity} pcs × ${money(unit)}',
        be: '${item.quantity} шт. × ${money(unit)}',
      ),
      trailing: edit == null
          ? total
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                total,
                IconButton(
                  tooltip: _t('Редактировать товар', '编辑商品'),
                  onPressed: () => edit(item),
                  icon: CargoIcon(
                    'profileEdit',
                    width: 18,
                    height: 18,
                    color: _design.ink,
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _editPurchaseCost(SpV2Item item) async {
    final saved = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (_) => _SpPurchaseCostSheet(purchase: _purchase, item: item),
    );
    if (mounted && saved == true) await _reload();
  }
}

class _SpPurchaseCostSheet extends ConsumerStatefulWidget {
  const _SpPurchaseCostSheet({required this.purchase, required this.item});
  final SpV2Purchase purchase;
  final SpV2Item item;

  @override
  ConsumerState<_SpPurchaseCostSheet> createState() =>
      _SpPurchaseCostSheetState();
}

class _SpPurchaseCostSheetState extends ConsumerState<_SpPurchaseCostSheet> {
  late final _price = TextEditingController(text: _initialText());
  bool _saving = false;
  String? _error;

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  String _initialText() {
    final value = widget.item.purchasePriceForCurrency(
      widget.purchase.currency,
    );
    return value > 0 ? value.toString().replaceAll('.', ',') : '';
  }

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    final raw = _price.text
        .trim()
        .replaceAll(RegExp(r'[ \u00a0\u202f]'), '')
        .replaceAll(',', '.');
    final amount = double.tryParse(raw);
    if (amount == null ||
        !amount.isFinite ||
        amount < 0 ||
        amount > 1000000000 ||
        !RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(raw)) {
      setState(
        () => _error = _t(
          'Введите цену за штуку с точностью до двух знаков.',
          '请输入单价，最多两位小数。',
        ),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = ref.read(spV2RepositoryProvider);
    try {
      await repository.updateItem(
        widget.item.id,
        purchasePrice: amount,
        currency: widget.purchase.currency,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      if (error is DioException &&
          (error.response == null ||
              (error.response?.statusCode ?? 0) >= 500)) {
        try {
          final purchase = await repository.getPurchase(widget.purchase.id);
          if (!mounted) return;
          final item = purchase.items
              .where((item) => item.id == widget.item.id)
              .firstOrNull;
          if (amount > 0 &&
              item?.purchasePriceForCurrency(widget.purchase.currency) ==
                  amount) {
            Navigator.of(context).pop(true);
            return;
          }
        } catch (_) {}
      }
      if (mounted) {
        setState(
          () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final item = widget.item;
    final metadata = [
      tr(
        context,
        ru: '${item.quantity} шт.',
        zh: '${item.quantity} 件',
        en: '${item.quantity} pcs',
        be: '${item.quantity} шт.',
      ),
      if (item.customer case final customer?) customer.fullName,
    ].join(' · ');
    return PopScope(
      canPop: !_saving,
      child: SpFinanceModalSurface(
        title: _t('Себестоимость товара', '商品成本'),
        icon: Icons.inventory_2_outlined,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        keyboardAware: true,
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              _OrderContextCard(title: item.title, subtitle: metadata),
              SpProcurementField(
                controller: _price,
                title: _t('Цена выкупа за шт.', '采购单价'),
                suffixText: widget.purchase.currency == 'CNY' ? '¥' : '₽',
                enabled: !_saving,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              Text(
                _t(
                  'Сумму используем в расчёте заработка по СП.',
                  '该金额用于计算采购收益。',
                ),
                style: design.text(
                  13,
                  FontWeight.w600,
                  lineHeight: 18,
                  color: design.secondary,
                ),
              ),
              if (_error case final error?)
                Text(
                  error,
                  style: TextStyle(color: cargoProfileDanger(context)),
                ),
            ],
          ),
        ),
        footer: SpWorkflowButton(
          _t('Сохранить', '保存'),
          icon: 'procurementCheck',
          onPressed: _saving ? null : _save,
        ),
      ),
    );
  }
}

class _OrderContextCard extends StatelessWidget {
  const _OrderContextCard({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      constraints: const BoxConstraints(minHeight: 60),
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: BorderRadius.circular(14),
      ),
      child: SpWorkflowRow(
        title: title,
        subtitle: subtitle,
        leading: Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: design.surface,
            borderRadius: BorderRadius.circular(9),
          ),
          child: CargoIcon('helpBox', width: 18, height: 18, color: design.ink),
        ),
      ),
    );
  }
}
