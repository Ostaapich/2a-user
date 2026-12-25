part of 'sp_purchase_workflow.dart';

extension _PurchaseOrders on _SpPurchaseWorkflowViewState {
  List<Widget> _orders() {
    if (_purchase.status == 'completed') {
      return [
        CargoProfileCard(children: [_earningsLine()]),
        const SizedBox(height: 13),
        CargoProfileCard(
          children: [
            _metric(
              _t('Доставка оплачена', '运费已付'),
              _money(_data.total('deliveryPaid')),
            ),
            if (_purchase.startedAt case final date?) ...[
              const CargoProfileDivider(),
              _metric(_t('Начало СП', '采购开始'), procurementDate(context, date)),
            ],
            if (_purchase.plannedCompletionAt case final date?) ...[
              const CargoProfileDivider(),
              _metric(
                _t('Плановое окончание', '计划完成'),
                procurementDate(context, date),
              ),
            ],
            if (_purchase.completedAt case final date?) ...[
              const CargoProfileDivider(),
              _metric(
                _t('Завершение СП', '采购完成'),
                procurementDate(context, date),
              ),
            ],
          ],
        ),
      ];
    }
    if (_data.customers.isEmpty) {
      return [
        CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: _t('Добавьте первый заказ', '添加首个订单'),
              subtitle: _t(
                'Выберите клиента и внесите товары из переписки.',
                '选择客户并录入会话中的商品。',
              ),
              icon: 'helpBox',
            ),
          ],
        ),
        const SizedBox(height: 13),
        _accept(_t('Добавить заказ', '添加订单'), _closed ? null : _addOrder),
      ];
    }
    final ready = _awaitsBuyout && _goodsReady;
    return [
      if (!_closed && (_purchase.isAcceptingItems || ready))
        SpWorkflowButton(
          ready ? _t('Отметить выкуп', '标记已采购') : _t('Добавить заказ', '添加订单'),
          icon: ready ? 'procurementCheck' : 'sp22Plus',
          onPressed: ready ? _markPurchased : _addOrder,
        )
      else if (!_closed && !_awaitsBuyout)
        CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: _t('Товары выкуплены', '商品已采购'),
              subtitle: _t(
                'Доставку рассчитаем после получения груза.',
                '收到货物后计算配送费用。',
              ),
              icon: 'procurementCheck',
              onTap: () => _select(SpPurchaseWorkflowTab.delivery),
            ),
            if (_data.assembly == null) ...[
              const CargoProfileDivider(),
              SpWorkflowRow(
                title: _t('Привязать сборку', '关联包裹'),
                icon: 'helpBox',
                onTap: _pickAssembly,
              ),
            ],
          ],
        ),
      const SizedBox(height: 17),
      Row(
        children: [
          Expanded(child: _title(_t('Клиенты в СП', '采购客户'))),
          if (!_closed && ready && _purchase.isAcceptingItems)
            OutlinedButton.icon(
              style: procurementOutline(context, height: 42, size: 13),
              onPressed: _addOrder,
              icon: CargoIcon('sp22Plus', width: 16, color: _design.ink),
              label: Text(_t('Заказ', '订单')),
            ),
        ],
      ),
      const SizedBox(height: 17),
      for (final (index, customer) in _data.customers.indexed) ...[
        if (index > 0) const SizedBox(height: 13),
        CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: _name(customer),
              subtitle:
                  '${procurementPositions(context, spWorkflowInt(customer, 'items'))} · ${_money(spWorkflowInt(customer, 'goodsDue'))}',
              trailing: _paymentBadge(
                spWorkflowInt(customer, 'goodsPaid'),
                spWorkflowInt(customer, 'goodsDue'),
                goods: true,
              ),
              onTap: () => _showOrder(customer),
            ),
            if (!ready && _purchase.isAcceptingItems) ...[
              const CargoProfileDivider(),
              for (final item
                  in _purchase.items
                      .where(
                        (row) => row.customer?.id == customer['customerId'],
                      )
                      .take(1))
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
                  child: Text(
                    tr(
                      context,
                      ru: '${item.title} · ${item.quantity} шт.',
                      zh: '${item.title} · ${item.quantity} 件',
                      en: '${item.title} · ${item.quantity} pcs',
                      be: '${item.title} · ${item.quantity} шт.',
                    ),
                    style: _design.text(
                      13,
                      FontWeight.w600,
                      color: _design.secondary,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ],
    ];
  }

  Future<void> _addOrder() async {
    await widget.onAddOrder();
    if (mounted) await _reload();
  }

  Future<void> _markPurchased() => _simpleAction(
    _t('Отметить выкуп', '标记已采购'),
    _t(
      'Оплата товаров записана. После выкупа можно привязать сборку.',
      '商品付款已记录，采购完成后可关联包裹。',
    ),
    _t('Товары выкуплены', '商品已采购'),
    {'action': 'purchased'},
  );

  Widget _paymentBadge(int paid, int due, {bool goods = false}) {
    final complete = due > 0 && paid >= due;
    final label = complete
        ? (goods ? _t('Товар оплачен', '商品已付款') : _t('Оплачено', '已付款'))
        : paid > 0
        ? _t('Частично оплачено', '部分付款')
        : _t('Ожидаем оплату', '等待付款');
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 104),
      child: Text(
        label,
        textAlign: TextAlign.end,
        style: _design.text(
          12,
          FontWeight.w700,
          lineHeight: 17,
          color: _design.statusInk(complete ? 'delivered' : 'in_assembly'),
        ),
      ),
    );
  }

  void _showOrder(Map<String, dynamic> customer, {bool delivery = false}) {
    widget.onOrderSelected(spWorkflowInt(customer, 'customerId'), delivery);
  }

  List<Widget> _payments() {
    if (_data.posting == null) {
      return [
        CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: _t('Доставка ещё не начислена', '尚未计算运费'),
              subtitle: _t(
                'Суммы по клиентам появятся после взвешивания и расчёта.',
                '称重并计算后将显示各客户应付金额。',
              ),
              icon: 'helpBox',
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: _t('Открыть доставку', '打开配送'),
              onTap: () => _select(SpPurchaseWorkflowTab.delivery),
            ),
          ],
        ),
        const SizedBox(height: 17),
        _title(_t('Оплата товаров', '商品付款')),
        const SizedBox(height: 13),
        CargoProfileCard(
          children: [
            for (final (index, customer) in _data.customers.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              SpWorkflowRow(
                title: _name(customer),
                subtitle: _money(spWorkflowInt(customer, 'goodsDue')),
                trailing: _paymentBadge(
                  spWorkflowInt(customer, 'goodsPaid'),
                  spWorkflowInt(customer, 'goodsDue'),
                  goods: true,
                ),
                onTap: () => _showOrder(customer),
              ),
            ],
          ],
        ),
      ];
    }
    return [
      _summary(
        _t('Осталось получить', '待收款'),
        _t('Оплата доставки', '运费付款'),
        _money(_deliveryRemaining),
        details: [
          Padding(
            padding: const EdgeInsets.fromLTRB(23, 6, 23, 10),
            child: Row(
              spacing: 11,
              children: [
                Expanded(
                  child: _paymentColumn(
                    _t('Начислено', '应付'),
                    _money(_data.total('deliveryDue')),
                  ),
                ),
                SizedBox(
                  height: 26,
                  child: VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: _design.border,
                  ),
                ),
                Expanded(
                  child: _paymentColumn(
                    _t('Получено', '已收'),
                    _money(_data.total('deliveryPaid')),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Column(
              children: [const CargoProfileDivider(), _earningsLine()],
            ),
          ),
        ],
      ),
      if (_canFinish && !_closed) ...[
        const SizedBox(height: 13),
        _accept(_t('Завершить СП', '完成采购'), _finish),
      ],
      const SizedBox(height: 15),
      SpWorkflowSegments(
        options: [
          (false, _t('Все клиенты', '所有客户')),
          (true, _t('Есть остаток', '有余额')),
        ],
        selected: _outstandingOnly,
        onSelected: (value) => _mutate(() => _outstandingOnly = value),
      ),
      const SizedBox(height: 13),
      _title(_t('Доставка по клиентам', '客户配送费用')),
      const SizedBox(height: 13),
      CargoProfileCard(
        children: [
          for (final (index, customer)
              in _data.customers
                  .where(
                    (row) =>
                        !_outstandingOnly ||
                        spWorkflowInt(row, 'deliveryPaid') !=
                            spWorkflowInt(row, 'deliveryDue'),
                  )
                  .indexed) ...[
            if (index > 0) const CargoProfileDivider(),
            _deliveryPaymentRow(customer),
          ],
        ],
      ),
    ];
  }

  Widget _paymentColumn(String title, String value, {bool trailing = false}) =>
      Column(
        crossAxisAlignment: trailing
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          Text(
            title,
            textAlign: trailing ? TextAlign.end : TextAlign.start,
            style: _design.text(
              trailing ? 11 : 12,
              FontWeight.w700,
              lineHeight: trailing ? 15 : 16,
              color: _design.secondary,
            ),
          ),
          Text(
            value,
            textAlign: trailing ? TextAlign.end : TextAlign.start,
            style: _design.text(16, FontWeight.w800, lineHeight: 21),
          ),
        ],
      );

  Widget _deliveryPaymentRow(Map<String, dynamic> customer) {
    final due = spWorkflowInt(customer, 'deliveryDue');
    final paid = spWorkflowInt(customer, 'deliveryPaid');
    final remain = due - paid;
    final canRecord = remain > 0 && !_closed;
    final subtitle = remain == 0
        ? _t('Доставка оплачена', '运费已支付')
        : paid > 0
        ? tr(
            context,
            ru: 'Начислено ${_money(due)} · получено ${_money(paid)}',
            en: 'Assessed ${_money(due)} · Received ${_money(paid)}',
            be: 'Налічана ${_money(due)} · атрымана ${_money(paid)}',
            zh: '应付 ${_money(due)} · 已收 ${_money(paid)}',
          )
        : tr(
            context,
            ru: 'Начислено ${_money(due)}',
            en: 'Assessed ${_money(due)}',
            be: 'Налічана ${_money(due)}',
            zh: '应付 ${_money(due)}',
          );
    final status = remain > 0
        ? _t('Осталось', '余额')
        : remain < 0
        ? _t('Переплата', '多付款')
        : _t('Получено', '已收');
    return Column(
      children: [
        InkWell(
          onTap: () => _showOrder(customer, delivery: true),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 7,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        _name(customer),
                        style: _design.text(
                          15,
                          FontWeight.w800,
                          lineHeight: 20,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: _design.text(
                          12,
                          FontWeight.w600,
                          lineHeight: 16,
                          color: remain == 0
                              ? _design.statusInk('delivered')
                              : _design.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                _paymentColumn(
                  status,
                  _money(remain == 0 ? paid : remain.abs()),
                  trailing: true,
                ),
              ],
            ),
          ),
        ),
        InkWell(
          onTap: canRecord
              ? () => _recordPayment(customer, 'delivery')
              : () => _showOrder(customer, delivery: true),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 43),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 3),
              child: Row(
                spacing: 8,
                children: [
                  CargoIcon(
                    canRecord ? 'sp22Wallet' : 'supportChatClock',
                    width: 15,
                    height: 15,
                    color: _design.ink,
                  ),
                  Expanded(
                    child: Text(
                      canRecord
                          ? _t('Записать оплату', '记录付款')
                          : _t('История оплат', '付款记录'),
                      style: _design.text(13, FontWeight.w800, lineHeight: 17),
                    ),
                  ),
                  CargoIcon(
                    'sp22Next',
                    width: 15,
                    height: 15,
                    color: _design.ink,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _receiptTitle(String kind) => switch (kind) {
    'goods' => _t('Оплата товара', '商品付款'),
    'work' => _t('Оплата работы', '服务费付款'),
    _ => _t('Оплата доставки', '运费付款'),
  };

  Future<void> _recordPayment(
    Map<String, dynamic> customer,
    String kind,
  ) async {
    final due = spWorkflowInt(customer, '${kind}Due');
    final paid = spWorkflowInt(customer, '${kind}Paid');
    final balance = due - paid;
    if (balance <= 0) return;
    final field = TextEditingController(
      text: (balance / 100).toStringAsFixed(balance % 100 == 0 ? 0 : 2),
    );
    final operation = const Uuid().v4();
    final today = DateUtils.dateOnly(DateTime.now());
    var date = today;
    var inFlight = false;
    var unknown = false;
    String? error;
    try {
      await showSpFinanceModalSheet<void>(
        context: context,
        waitForExit: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, notify) {
            final value = _toFixed(field.text, 2);
            return PopScope(
              canPop: !inFlight && !unknown,
              child: _sheet(
                kind == 'goods'
                    ? _t('Записать оплату товара', '记录商品付款')
                    : _t('Записать оплату', '记录付款'),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Text(
                      tr(
                        context,
                        ru: '${_name(customer)} · ${_receiptTitle(kind)} · СП №${_purchase.id}',
                        en: '${_name(customer)} · ${_receiptTitle(kind)} · Group buy №${_purchase.id}',
                        be: '${_name(customer)} · ${_receiptTitle(kind)} · Сумесная закупка №${_purchase.id}',
                        zh: '${_name(customer)} · ${_receiptTitle(kind)} · 团购 №${_purchase.id}',
                      ),
                      style: _design.text(
                        14,
                        FontWeight.w600,
                        lineHeight: 19,
                        color: _design.secondary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: _design.inset,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        spacing: 8,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _design.surface,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: CargoIcon(
                              'sp22Wallet',
                              width: 17,
                              height: 17,
                              color: _design.ink,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              tr(
                                context,
                                ru: 'К оплате ${_money(balance)}',
                                en: 'Payable ${_money(balance)}',
                                be: 'Да аплаты ${_money(balance)}',
                                zh: '应付 ${_money(balance)}',
                              ),
                              style: _design.text(
                                15,
                                FontWeight.w800,
                                lineHeight: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SpProcurementField(
                      controller: field,
                      title: _t('Получено', '实收'),
                      enabled: !inFlight && !unknown,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => notify(() => error = null),
                    ),
                    if (kind != 'goods' && !unknown)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 5,
                        children: [
                          Text(
                            _t('Дата', '日期'),
                            style: _design.text(
                              13,
                              FontWeight.w700,
                              lineHeight: 17,
                            ),
                          ),
                          OutlinedButton(
                            style:
                                procurementOutline(
                                  context,
                                  height: 48,
                                  size: 15,
                                ).copyWith(
                                  alignment: Alignment.centerLeft,
                                  padding: const WidgetStatePropertyAll(
                                    EdgeInsets.symmetric(horizontal: 11),
                                  ),
                                  shape: WidgetStatePropertyAll(
                                    RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                  ),
                                ),
                            onPressed: inFlight
                                ? null
                                : () async {
                                    final picked = await showDatePicker(
                                      context: context,
                                      initialDate: date,
                                      firstDate: DateTime(2000),
                                      lastDate: today,
                                    );
                                    if (sheet.mounted && picked != null) {
                                      notify(() => date = picked);
                                    }
                                  },
                            child: Text(
                              DateFormat.yMMMMd(
                                AppCopy.languageOf(context),
                              ).format(date),
                              style: _design.text(
                                15,
                                FontWeight.w700,
                                lineHeight: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (!unknown &&
                        value != null &&
                        value > 0 &&
                        value < balance)
                      Text(
                        tr(
                          context,
                          ru: 'После записи останется ${_money(balance - value)}.',
                          en: 'After the recording, ${_money(balance - value)} remains.',
                          be: 'Пасля запісу застанецца ${_money(balance - value)}.',
                          zh: '记录后余额为 ${_money(balance - value)}。',
                        ),
                        style: _design.text(
                          14,
                          FontWeight.w600,
                          lineHeight: 19,
                          color: _design.secondary,
                        ),
                      ),
                    if (unknown)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _design.dark
                              ? _design.inset
                              : const Color(0xFFFFF0D1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 10,
                          children: [
                            Container(
                              width: 31,
                              height: 31,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _design.surface,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: CargoIcon(
                                'supportChatClock',
                                width: 20,
                                height: 20,
                                color: _design.statusInk('in_assembly'),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 2,
                                children: [
                                  Text(
                                    _t('Статус оплаты уточняется', '正在核实付款状态'),
                                    style: _design.text(
                                      15,
                                      FontWeight.w800,
                                      lineHeight: 19,
                                      color: _design.statusInk('in_assembly'),
                                    ),
                                  ),
                                  Text(
                                    _t(
                                      'Проверим, сохранилась ли запись.',
                                      '请检查记录是否已保存。',
                                    ),
                                    style: _design.text(
                                      13,
                                      FontWeight.w600,
                                      lineHeight: 18,
                                      color: _design.secondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (error != null) _error(error!),
                  ],
                ),
                keyboard: true,
                footer: SpWorkflowButton(
                  unknown
                      ? _t('Проверить историю', '查看付款记录')
                      : _t('Сохранить оплату', '保存付款'),
                  icon: unknown ? 'trackReviewRefresh' : 'procurementCheck',
                  outline: unknown,
                  onPressed: inFlight
                      ? null
                      : () async {
                          if (!unknown &&
                              (value == null ||
                                  value <= 0 ||
                                  value > balance)) {
                            notify(
                              () => error = _t(
                                'Введите сумму в пределах остатка.',
                                '请输入不超过余额的金额。',
                              ),
                            );
                            return;
                          }
                          notify(() {
                            inFlight = true;
                            error = null;
                          });
                          try {
                            if (unknown) {
                              await _reload();
                              if (!sheet.mounted) return;
                              if (!_data.receipts.any(
                                (row) => row['key'] == operation,
                              )) {
                                notify(() {
                                  inFlight = false;
                                  unknown = false;
                                  error = _t(
                                    'Запись пока не найдена. Можно повторить сохранение.',
                                    '尚未找到记录，可重试保存。',
                                  );
                                });
                                return;
                              }
                            } else {
                              await _update({
                                'action': 'receipt',
                                'key': operation,
                                'customerId': customer['customerId'],
                                'kind': kind,
                                'amount': value,
                                'date': spDateOnly(date),
                              });
                            }
                            if (sheet.mounted) Navigator.of(sheet).pop();
                          } catch (failure) {
                            if (!sheet.mounted) return;
                            final status = failure is DioException
                                ? failure.response?.statusCode
                                : null;
                            notify(() {
                              inFlight = false;
                              unknown =
                                  unknown || status == null || status >= 500;
                              error = unknown ? null : _message(failure);
                            });
                          }
                        },
                ),
              ),
            );
          },
        ),
      );
    } finally {
      field.dispose();
    }
  }

  Widget _earningsLine() {
    final value = _data.earnings[_closed ? 'actual' : 'expected'];
    return InkWell(
      onTap: _showEarnings,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(7, 8, 3, 12),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                _closed
                    ? _t('Заработок по СП', '采购收益')
                    : _t('Расчётный заработок', '预计收益'),
                style: _design.text(15, FontWeight.w800, lineHeight: 19),
              ),
            ),
            Text(
              value is num ? _money(value.toInt()) : '—',
              style: _design.text(14, FontWeight.w800, lineHeight: 18),
            ),
            CargoIcon('sp22Next', width: 15, height: 15, color: _design.ink),
          ],
        ),
      ),
    );
  }

  Future<void> _showEarnings() => showSpFinanceModalSheet<void>(
    context: context,
    builder: (sheet) {
      final earnings = _data.earnings;
      final missing = spWorkflowRows(earnings, 'missingCosts');
      return _sheet(
        _t('Заработок по СП', '采购收益'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            if (missing.isNotEmpty) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: _design.dark ? _design.inset : const Color(0xFFFFF0D1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SpWorkflowRow(
                  title: _t('Укажите цены выкупа', '请填写采购价格'),
                  subtitle: _t(
                    'Они нужны для расчёта заработка по СП.',
                    '采购价格用于计算采购收益。',
                  ),
                  icon: 'procurementBlank',
                ),
              ),
              CargoProfileCard(
                children: [
                  for (final (index, row) in missing.indexed) ...[
                    if (index > 0) const CargoProfileDivider(),
                    SpWorkflowRow(
                      title: '${row['title']}',
                      subtitle: [
                        if (_data.customer(spWorkflowInt(row, 'customerId'))
                            case final customer?)
                          _name(customer),
                        tr(
                          context,
                          ru: '${row['quantity']} шт.',
                          zh: '${row['quantity']} 件',
                          en: '${row['quantity']} pcs',
                          be: '${row['quantity']} шт.',
                        ),
                      ].join(' · '),
                      icon: 'helpBox',
                      onTap:
                          _purchase.isArchived ||
                              _purchase.status == 'cancelled'
                          ? null
                          : () {
                              final item = _purchase.items
                                  .where((item) => item.id == row['itemId'])
                                  .firstOrNull;
                              if (item == null) return;
                              Navigator.of(sheet).pop();
                              _editPurchaseCost(item);
                            },
                    ),
                  ],
                ],
              ),
            ] else ...[
              _summary(
                _closed
                    ? _t('Фактический заработок', '实际收益')
                    : _t('Расчётный заработок', '预计收益'),
                tr(
                  context,
                  ru: 'СП №${_purchase.id}',
                  zh: '采购 №${_purchase.id}',
                  en: 'Group buy №${_purchase.id}',
                  be: 'Сумесная закупка №${_purchase.id}',
                ),
                earnings['expected'] == null
                    ? '—'
                    : _money(
                        spWorkflowInt(
                          earnings,
                          _closed ? 'actual' : 'expected',
                        ),
                      ),
              ),
              CargoProfileCard(
                children: [
                  SpWorkflowRow(title: _t('Из чего сложился итог', '收益构成')),
                  _metric(
                    _t('На товарах', '商品'),
                    _money(spWorkflowInt(earnings, 'goodsMargin')),
                  ),
                  const CargoProfileDivider(),
                  _metric(
                    _t('На доставке', '配送'),
                    earnings['deliveryMargin'] == null
                        ? '—'
                        : _money(spWorkflowInt(earnings, 'deliveryMargin')),
                  ),
                  if (spWorkflowInt(earnings, 'work') > 0)
                    _metric(
                      _t('За работу', '服务费'),
                      _money(spWorkflowInt(earnings, 'work')),
                    ),
                ],
              ),
              CargoProfileCard(
                children: [
                  SpWorkflowRow(
                    title: _t('По фактическим поступлениям', '按实收金额'),
                  ),
                  _metric(
                    _t('Получено от клиентов', '客户已付'),
                    _money(spWorkflowInt(earnings, 'received')),
                  ),
                  const CargoProfileDivider(),
                  _metric(
                    _t('Фактические расходы', '实际支出'),
                    earnings['costs'] == null
                        ? '—'
                        : _money(spWorkflowInt(earnings, 'costs')),
                  ),
                  const CargoProfileDivider(),
                  _metric(
                    _t('Текущий итог', '当前结果'),
                    earnings['actual'] == null
                        ? '—'
                        : _money(spWorkflowInt(earnings, 'actual')),
                  ),
                ],
              ),
              if (_deliveryRemaining > 0)
                Text(
                  tr(
                    context,
                    ru: 'Ещё не получено ${_money(_deliveryRemaining)} за доставку.',
                    en: 'I haven\'t received ${_money(_deliveryRemaining)} for deliveries yet.',
                    be: 'Яшчэ не атрымана ${_money(_deliveryRemaining)} за дастаўку.',
                    zh: '还有 ${_money(_deliveryRemaining)} 运费未收。',
                  ),
                ),
            ],
          ],
        ),
        footer: SpWorkflowButton(
          _t('Готово', '完成'),
          outline: true,
          onPressed: () => Navigator.of(sheet).pop(),
        ),
      );
    },
  );

  Future<void> _finish() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final first = _purchase.startedAt == null
        ? DateTime(2000)
        : DateUtils.dateOnly(_purchase.startedAt!.toLocal());
    final date = await showDatePicker(
      context: context,
      firstDate: first.isAfter(today) ? today : first,
      lastDate: today,
      initialDate: today,
      helpText: _t('Дата фактического завершения', '实际完成日期'),
    );
    if (!mounted || date == null) return;
    await _simpleAction(
      _t('Завершить СП', '完成采购'),
      tr(
        context,
        ru: 'Дата фактического завершения · ${procurementDate(context, date)}',
        en: 'Date of actual completion · ${procurementDate(context, date)}',
        be: 'Дата фактычнага завяршэння · ${procurementDate(context, date)}',
        zh: '实际完成日期 · ${procurementDate(context, date)}',
      ),
      _t('Завершить СП', '完成采购'),
      {'action': 'finish', 'date': spDateOnly(date)},
    );
  }
}
