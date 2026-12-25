part of 'sp_purchase_workflow.dart';

extension _PurchaseDelivery on _SpPurchaseWorkflowViewState {
  List<Widget> _delivery() {
    if (_weighing && !_closed) return _weighingContent();
    final assembly = _data.assembly;
    final preview = _data.preview;
    final posting = _data.posting;
    final invoice = _data.invoice;
    if (assembly == null) {
      return [
        CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: _t('Привяжите одну сборку', '关联一个包裹'),
              subtitle: _t(
                'Стоимость доставки 2A и вес по накладной подтянутся из счёта.',
                '将从账单读取 2A 运费和运单重量。',
              ),
              icon: 'helpBox',
            ),
          ],
        ),
        const SizedBox(height: 13),
        _accept(
          _t('Привязать сборку', '关联包裹'),
          _closed || _awaitsBuyout ? null : _pickAssembly,
        ),
      ];
    }
    final sourceChanged =
        posting != null && posting['invoiceId'] != invoice?['id'];
    if (posting != null && !sourceChanged) {
      final chargedRows = spWorkflowRows(posting, 'rows');
      final cost =
          spWorkflowInt(posting, 'sourceCost') +
          spWorkflowInt(posting, 'cityCost');
      return [
        _accept(
          _t('Перейти к оплатам', '转到付款'),
          () => _select(SpPurchaseWorkflowTab.payments),
        ),
        const SizedBox(height: 13),
        _summary(
          _t('Начислено клиентам', '已计客户费用'),
          tr(
            context,
            ru: '${_weight(chargedRows.fold(0, (sum, row) => sum + spWorkflowInt(row, 'grams')))} чистого веса',
            en: '${_weight(chargedRows.fold(0, (sum, row) => sum + spWorkflowInt(row, 'grams')))} net weight',
            be: '${_weight(chargedRows.fold(0, (sum, row) => sum + spWorkflowInt(row, 'grams')))} чыстай вагі',
            zh: '${_weight(chargedRows.fold(0, (sum, row) => sum + spWorkflowInt(row, 'grams')))} 净重',
          ),
          _money(_data.total('deliveryDue')),
        ),
        const SizedBox(height: 13),
        CargoProfileCard(
          children: [
            _metric(_t('Себестоимость доставки', '配送成本'), _money(cost)),
            const CargoProfileDivider(),
            _metric(
              _t('Наценка организатора', '组织者加价'),
              _money(_data.total('deliveryDue') - cost),
            ),
          ],
        ),
        const SizedBox(height: 13),
        _assemblySummary(assembly, invoice),
        const SizedBox(height: 13),
        if (!_closed)
          SpWorkflowButton(
            _t('Корректировка расчёта', '调整计算'),
            outline: true,
            onPressed: _correctDelivery,
          ),
      ];
    }
    return [
      if (assembly['received'] == true) ...[
        _accept(
          _canPreview(preview)
              ? _t('Проверить начисления', '核对费用')
              : _t('Внести чистый вес', '填写净重'),
          _closed
              ? null
              : (_canPreview(preview)
                    ? () => _reviewCharges(preview!)
                    : () => _mutate(() => _weighing = true)),
        ),
        const SizedBox(height: 13),
      ],
      _assemblySummary(assembly, invoice),
      if (sourceChanged && !_closed) ...[
        const SizedBox(height: 13),
        Text(
          _t(
            'Прежние начисления действуют, пока вы не подтвердите новый расчёт. Полученные оплаты сохраняются.',
            '确认新计算前，原费用仍然有效。已收付款会保留。',
          ),
        ),
      ],
      if (_canPreview(preview)) ...[
        const SizedBox(height: 13),
        ..._quote(preview!),
      ] else ...[
        if (invoice == null || spWorkflowInt(invoice, 'cost') <= 0) ...[
          const SizedBox(height: 13),
          CargoProfileCard(
            children: [
              SpWorkflowRow(
                icon: 'procurementBlank',
                title: _data.json['multipleInvoices'] == true
                    ? _t('Найдено несколько счетов 2A', '找到多张 2A 账单')
                    : _t('Суммы по счёту пока нет', '账单金额尚未生成'),
                subtitle: _t(
                  'Выберите нужную накладную или обновите данные сборки.',
                  '请选择所需运单，或刷新包裹信息。',
                ),
                onTap: _reload,
              ),
            ],
          ),
        ],
        if (_data.tracks.isNotEmpty &&
            _data.weighed > 0 &&
            _data.weighed < _data.tracks.length) ...[
          const SizedBox(height: 13),
          CargoProfileCard(
            children: [
              SpWorkflowRow(
                title: tr(
                  context,
                  ru: 'Чистый вес пока ${_weight(_data.total('grams'))}',
                  en: 'The net weight is still ${_weight(_data.total('grams'))}',
                  be: 'Чысты вага пакуль ${_weight(_data.total('grams'))}',
                  zh: '当前净重 ${_weight(_data.total('grams'))}',
                ),
                subtitle: _t(
                  'Взвесьте товары по оставшимся трекам, чтобы распределить доставку на всех.',
                  '请为剩余运单称重，以分摊配送费。',
                ),
                icon: 'sp22Scale',
                onTap: _closed ? null : () => _mutate(() => _weighing = true),
              ),
            ],
          ),
        ],
      ],
      const SizedBox(height: 13),
      _title(_t('Расходы на доставку', '运费支出')),
      const SizedBox(height: 12),
      CargoProfileCard(
        children: [
          SpWorkflowRow(
            title: _t('Доставка до моего города', '配送到我的城市'),
            subtitle: _data.cityCost > 0
                ? _money(_data.cityCost)
                : _t('Добавить расход', '添加支出'),
            icon: 'sp22Wallet',
            onTap: _closed ? null : _editCity,
          ),
          const CargoProfileDivider(),
          SpWorkflowRow(
            title: _t('Цена доставки', '配送价格'),
            subtitle: _ruleLabel(_data.rule['mode'] as String? ?? 'cost'),
            icon: 'sp22Exchange',
            onTap: _closed ? null : _editRule,
          ),
        ],
      ),
    ];
  }

  bool _canPreview(Map<String, dynamic>? preview) => preview != null;

  Widget _assemblySummary(
    Map<String, dynamic> assembly,
    Map<String, dynamic>? invoice,
  ) => CargoProfileCard(
    children: [
      SpWorkflowRow(
        title: _t('Доставка 2A', '2A 运费'),
        subtitle: [
          assembly['number'],
          if (invoice != null) invoice['number'],
        ].join(' · '),
        icon: 'helpBox',
        trailing: invoice == null
            ? null
            : Text(
                _money(spWorkflowInt(invoice, 'cost')),
                style: _design.text(17, FontWeight.w800, lineHeight: 21),
              ),
      ),
      if (invoice != null) ...[
        const CargoProfileDivider(),
        _metric(
          _t('Вес по накладной', '运单重量'),
          invoice['grossKg'] == null
              ? '—'
              : tr(
                  context,
                  ru: '${invoice['grossKg']} кг брутто',
                  en: '${invoice['grossKg']} kg gross',
                  be: '${invoice['grossKg']} кг брута',
                  zh: '${invoice['grossKg']} kg 毛重',
                ),
        ),
        const CargoProfileDivider(),
        _metric(_t('Счёт 2A', '2A 账单'), '${invoice['number']}'),
      ],
      if (!_closed && !_awaitsBuyout) ...[
        const CargoProfileDivider(),
        SpWorkflowRow(
          title: _t('Изменить накладную', '更换运单'),
          icon: 'profileEdit',
          onTap: _pickAssembly,
        ),
      ],
    ],
  );

  List<Widget> _quote(Map<String, dynamic> preview) => [
    _summary(
      _t('К оплате клиентами', '客户应付'),
      _weight(spWorkflowInt(preview, 'totalWeight')),
      _money(spWorkflowInt(preview, 'due')),
    ),
    const SizedBox(height: 13),
    CargoProfileCard(
      children: [
        _metric(
          _t('Доставка 2A', '2A 运费'),
          _money(spWorkflowInt(preview, 'sourceCost')),
        ),
        const CargoProfileDivider(),
        _metric(
          _t('Доставка до моего города', '配送到我的城市'),
          _money(spWorkflowInt(preview, 'cityCost')),
        ),
        const CargoProfileDivider(),
        _metric(
          _t('Себестоимость доставки', '配送成本'),
          _money(spWorkflowInt(preview, 'totalCost')),
        ),
        const CargoProfileDivider(),
        _metric(
          _t('Наценка организатора', '组织者加价'),
          _money(spWorkflowInt(preview, 'margin')),
        ),
      ],
    ),
    const SizedBox(height: 13),
    CargoProfileCard(
      children: [
        SpWorkflowRow(
          title: _t('Чистый вес', '净重'),
          subtitle: tr(
            context,
            ru: '${_data.customers.length} клиента взвешены',
            en: '${_data.customers.length} clients weighed',
            be: '${_data.customers.length} кліента ўзважаныя',
            zh: '已为 ${_data.customers.length} 位客户称重',
          ),
          icon: 'sp22Scale',
          trailing: Text(_weight(spWorkflowInt(preview, 'totalWeight'))),
          onTap: _closed ? null : () => _mutate(() => _weighing = true),
        ),
        const CargoProfileDivider(),
        SpWorkflowRow(
          title: _t('Тариф для клиентов', '客户配送费率'),
          subtitle: _ruleLabel(_data.rule['mode'] as String? ?? 'cost'),
          icon: 'sp22Exchange',
          onTap: _closed ? null : _editRule,
        ),
      ],
    ),
  ];

  List<Widget> _weighingContent() => [
    Row(
      spacing: 8,
      children: [
        Expanded(
          child: SpWorkflowButton(
            _t('Сканировать трек', '扫描运单'),
            height: 49,
            icon: 'sp22Scanner',
            onPressed: _scanAssemblyTrack,
          ),
        ),
        SpFinanceHeaderActionButton(
          tooltip: _t('Найти трек', '查找运单'),
          onTap: _findAssemblyTrack,
          child: CargoIcon(
            'sp22Search',
            width: 18,
            height: 18,
            color: _design.ink,
          ),
        ),
      ],
    ),
    const SizedBox(height: 13),
    _summary(
      _t('Чистый вес', '净重'),
      tr(
        context,
        ru: 'Взвешено ${_data.weighed} из ${_data.tracks.length} треков',
        en: 'Weighted ${_data.weighed} out of ${_data.tracks.length} parcels',
        be: 'Узважана ${_data.weighed} з ${_data.tracks.length} трэкаў',
        zh: '已称重 ${_data.weighed}/${_data.tracks.length} 个运单',
      ),
      _weight(_data.total('grams')),
    ),
    const SizedBox(height: 13),
    CargoProfileCard(
      children: [
        for (final (index, track) in _data.tracks.indexed) ...[
          if (index > 0) const CargoProfileDivider(),
          SpWorkflowRow(
            title: '${track['trackNumber']}',
            icon: track['grams'] == null ? 'sp22Scale' : 'procurementCheck',
            subtitle: spWorkflowRows(
              track,
              'customers',
            ).map(_name).join(_t(' и ', '和')),
            trailing: Text(
              track['grams'] == null
                  ? _t('Внести вес', '填写重量')
                  : _weight(spWorkflowInt(track, 'grams')),
              style: _design.text(13, FontWeight.w800, lineHeight: 17),
            ),
            onTap: _closed ? null : () => _editTrack(track),
          ),
        ],
      ],
    ),
    const SizedBox(height: 13),
    Text(
      _t('Взвесьте товары без общей упаковки.', '称重时请去除公共包装。'),
      style: _design.text(13, FontWeight.w600, color: _design.secondary),
    ),
    if (_data.weighed == _data.tracks.length && _data.tracks.isNotEmpty) ...[
      const SizedBox(height: 13),
      SpWorkflowButton(
        _t('Итоги по клиентам', '客户汇总'),
        outline: true,
        onPressed: _weightTotals,
      ),
      const SizedBox(height: 13),
      _accept(
        _t('Перейти к расчёту доставки', '转到运费计算'),
        () => _mutate(() => _weighing = false),
      ),
    ],
  ];

  Future<void> _scanAssemblyTrack() async {
    final code = await showSpBarcodeScannerSheet(context, track: true);
    if (!mounted || code == null) return;
    if (code.isEmpty) {
      await _findAssemblyTrack();
      return;
    }
    final track = _data.tracks
        .where(
          (row) =>
              '${row['trackNumber']}'.toUpperCase() ==
              code.trim().toUpperCase(),
        )
        .firstOrNull;
    if (track != null) {
      await _editTrack(track);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_t('Трек не найден в этой сборке', '此包裹内未找到运单')),
        ),
      );
    }
  }

  Future<void> _findAssemblyTrack() async {
    final query = TextEditingController();
    try {
      final result = await showSpFinanceModalSheet<Map<String, dynamic>>(
        context: context,
        waitForExit: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, update) {
            final number = query.text.trim().toUpperCase();
            final tracks = _data.tracks
                .where(
                  (track) =>
                      '${track['trackNumber']}'.toUpperCase().contains(number),
                )
                .toList();
            return _sheet(
              _t('Найти трек', '查找运单'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  AppSearchField(
                    cargo: true,
                    controller: query,
                    hintText: _t('Трек-номер', '运单号'),
                    onChanged: (_) => update(() {}),
                  ),
                  if (tracks.isEmpty)
                    Text(_t('Трек не найден в этой сборке', '此包裹内未找到运单'))
                  else
                    CargoProfileCard(
                      children: [
                        for (final (index, track) in tracks.indexed) ...[
                          if (index > 0) const CargoProfileDivider(),
                          SpWorkflowRow(
                            title: '${track['trackNumber']}',
                            icon: 'sp22Scale',
                            subtitle: spWorkflowRows(
                              track,
                              'customers',
                            ).map(_name).join(' · '),
                            onTap: () => Navigator.of(sheet).pop(track),
                          ),
                        ],
                      ],
                    ),
                ],
              ),
              keyboard: true,
            );
          },
        ),
      );
      if (mounted && result != null) await _editTrack(result);
    } finally {
      query.dispose();
    }
  }

  Future<void> _pickAssembly() async {
    final text = TextEditingController();
    final repository = ref.read(spWorkflowRepositoryProvider);
    final initial = _data;
    final purchaseId = _purchase.id;
    final changing = initial.assembly != null;
    Future<List<Map<String, dynamic>>> results = repository.findAssemblies(
      purchaseId,
      '',
    );
    Map<String, dynamic>? selected;
    Map<String, dynamic>? selectedInvoice;
    String? error;
    var saving = false;
    try {
      await showSpFinanceModalSheet<void>(
        context: context,
        waitForExit: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, notify) => _sheet(
            changing
                ? _t('Изменить накладную', '更换运单')
                : _t('Выбрать сборку', '选择包裹'),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                AppSearchField(
                  controller: text,
                  hintText: _t('Номер сборки или накладной', '包裹或运单号'),
                  cargo: true,
                  onChanged: (value) {
                    if (saving) return;
                    notify(() {
                      selected = null;
                      selectedInvoice = null;
                      error = null;
                      results = repository.findAssemblies(purchaseId, value);
                    });
                  },
                ),
                FutureBuilder(
                  future: results,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const AppSkeleton(kind: SkeletonKind.row);
                    }
                    if (snap.hasError) return _error(_message(snap.error!));
                    final assemblies = snap.data ?? const [];
                    if (assemblies.isEmpty) {
                      return Text(_t('Сборки не найдены', '未找到包裹'));
                    }
                    return CargoProfileCard(
                      children: [
                        for (final (index, row) in assemblies.indexed) ...[
                          if (index > 0) const CargoProfileDivider(),
                          SpWorkflowRow(
                            title: '${row['number']}',
                            selected: selected?['id'] == row['id'],
                            icon: 'helpBox',
                            subtitle: row['status'] == 'delivered'
                                ? _t('Сборка получена', '已收到包裹')
                                : null,
                            onTap: saving
                                ? null
                                : () => notify(() {
                                    selected = row;
                                    final invoices = spWorkflowRows(
                                      row,
                                      'invoices',
                                    );
                                    final matching = invoices
                                        .where(
                                          (invoice) =>
                                              '${invoice['invoiceNumber']}'
                                                  .toLowerCase() ==
                                              text.text.trim().toLowerCase(),
                                        )
                                        .firstOrNull;
                                    selectedInvoice =
                                        matching ??
                                        (invoices.length == 1
                                            ? invoices.single
                                            : null);
                                  }),
                          ),
                          if (selected?['id'] == row['id'] &&
                              spWorkflowRows(row, 'invoices').length > 1)
                            for (final invoice in spWorkflowRows(
                              row,
                              'invoices',
                            )) ...[
                              const CargoProfileDivider(),
                              SpWorkflowRow(
                                title: '${invoice['invoiceNumber']}',
                                icon: 'procurementBlank',
                                selected:
                                    selectedInvoice?['id'] == invoice['id'],
                                onTap: saving
                                    ? null
                                    : () => notify(
                                        () => selectedInvoice = invoice,
                                      ),
                              ),
                            ],
                        ],
                      ],
                    );
                  },
                ),
                if (changing &&
                    selected != null &&
                    selected!['id'] != initial.assembly?['id'] &&
                    initial.weighed > 0)
                  Text(
                    _t(
                      'Вес сохранится только для треков, которые есть в новой сборке.',
                      '仅保留新包裹中已有运单的重量。',
                    ),
                  ),
                if (error != null) _error(error!),
              ],
            ),
            keyboard: true,
            footer: _accept(
              changing
                  ? _t('Сохранить накладную', '保存运单')
                  : selected == null
                  ? _t('Привязать сборку', '关联包裹')
                  : tr(
                      context,
                      ru: 'Привязать ${selected!['number']}',
                      en: 'Tie ${selected!['number']}',
                      be: 'Прывязаць ${selected!['number']}',
                      zh: '关联 ${selected!['number']}',
                    ),
              selected == null ||
                      saving ||
                      (spWorkflowRows(selected!, 'invoices').length > 1 &&
                          selectedInvoice == null)
                  ? null
                  : () async {
                      if (saving) return;
                      notify(() {
                        saving = true;
                        error = null;
                      });
                      final assemblyId = selected!['id'];
                      final invoiceId = selectedInvoice?['id'];
                      try {
                        await _update({
                          'action': 'link',
                          'version': initial.version,
                          'assemblyId': assemblyId,
                          if (invoiceId != null) 'invoiceId': invoiceId,
                          if (changing) 'replace': true,
                        });
                        if (sheet.mounted) Navigator.of(sheet).pop();
                      } catch (failure) {
                        if (failure is DioException &&
                            (failure.response?.statusCode ?? 500) >= 500) {
                          try {
                            final latest = await repository.load(purchaseId);
                            if (latest.version > initial.version &&
                                latest.assembly?['id'] == assemblyId &&
                                latest.invoice?['id'] == invoiceId) {
                              if (mounted) {
                                _mutate(() => _data = latest);
                                widget.onReload();
                              }
                              if (sheet.mounted) Navigator.of(sheet).pop();
                              return;
                            }
                          } on DioException {
                            // Keep the selection so the organizer can retry.
                          }
                        }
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
        ),
      );
    } finally {
      text.dispose();
    }
  }

  Future<void> _editTrack(Map<String, dynamic> track) async {
    final customers = spWorkflowRows(track, 'customers');
    if (customers.isEmpty) {
      await _assignOrders(track);
      return;
    }
    final fields = {
      for (final row in customers)
        spWorkflowInt(row, 'customerId'): TextEditingController(
          text: row['grams'] == null
              ? ''
              : _weight(
                  spWorkflowInt(row, 'grams'),
                ).replaceAll(' кг', '').replaceAll('\u00a0', ''),
        ),
    };
    var saving = false;
    String? error;
    try {
      await showSpFinanceModalSheet<void>(
        context: context,
        waitForExit: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, notify) {
            final values = {
              for (final entry in fields.entries)
                entry.key: _toFixed(entry.value.text, 3),
            };
            final grams = values.values.whereType<int>().fold(
              0,
              (sum, value) => sum + value,
            );
            return _sheet(
              _t('Чистый вес трека', '运单净重'),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  for (final row in customers)
                    SpProcurementField(
                      controller: fields[spWorkflowInt(row, 'customerId')]!,
                      title: _name(row),
                      hint: _t('Введите вес, кг', '输入重量（kg）'),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => notify(() => error = null),
                    ),
                  if (customers.length > 1)
                    CargoProfileCard(
                      children: [
                        _metric(_t('Всего в треке', '运单总重'), _weight(grams)),
                      ],
                    ),
                  if (error != null) _error(error!),
                ],
              ),
              keyboard: true,
              subtitle:
                  '${track['trackNumber']} · ${_data.assembly?['number']}',
              footer: _accept(
                grams > 0
                    ? tr(
                        context,
                        ru: 'Сохранить вес ${_weight(grams)}',
                        en: 'Save Weight ${_weight(grams)}',
                        be: 'Захаваць вагу ${_weight(grams)}',
                        zh: '保存 ${_weight(grams)}',
                      )
                    : _t('Сохранить вес', '保存重量'),
                saving
                    ? null
                    : () async {
                        if (values.values.any(
                          (value) =>
                              value == null || value <= 0 || value > 10000000,
                        )) {
                          notify(
                            () => error = _t(
                              'Укажите чистый вес каждого клиента.',
                              '请填写每位客户的净重。',
                            ),
                          );
                          return;
                        }
                        notify(() {
                          saving = true;
                          error = null;
                        });
                        try {
                          await _update({
                            'action': 'weight',
                            'trackId': track['id'],
                            'allocations': [
                              for (final entry in values.entries)
                                {'customerId': entry.key, 'grams': entry.value},
                            ],
                          });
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
            );
          },
        ),
      );
    } finally {
      for (final controller in fields.values) {
        controller.dispose();
      }
    }
  }

  Future<void> _assignOrders(Map<String, dynamic> track) async {
    final selected = <int>{};
    var saving = false;
    String? error;
    await showSpFinanceModalSheet<void>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (context, notify) => _sheet(
          _t('У трека ещё нет заказа', '运单尚未关联订单'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Text(
                _t(
                  'Выберите, к каким заказам относятся товары, чтобы вес попал нужным клиентам.',
                  '请选择运单中的订单，以便正确分配净重。',
                ),
              ),
              CargoProfileCard(
                children: [
                  for (final item in _purchase.items.where(
                    (item) =>
                        item.status != 'cancelled' &&
                        item.status != 'not_purchased',
                  ))
                    CheckboxListTile(
                      value: selected.contains(item.id),
                      title: Text(item.title),
                      subtitle: Text(item.customer?.fullName ?? ''),
                      onChanged: saving
                          ? null
                          : (on) => notify(() {
                              if (on == true) {
                                selected.add(item.id);
                              } else {
                                selected.remove(item.id);
                              }
                            }),
                    ),
                ],
              ),
              if (error != null) _error(error!),
            ],
          ),
          subtitle: '${track['trackNumber']}',
          footer: _accept(
            _t('Выбрать заказы', '选择订单'),
            saving || selected.isEmpty
                ? null
                : () async {
                    notify(() => saving = true);
                    try {
                      await _update({
                        'action': 'assign',
                        'trackId': track['id'],
                        'itemIds': selected.toList(),
                      });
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
      ),
    );
  }

  Future<void> _weightTotals() => showSpFinanceModalSheet<void>(
    context: context,
    builder: (sheet) => _sheet(
      _t('Итоги по клиентам', '客户重量汇总'),
      CargoProfileCard(
        children: [
          _metric(_t('Чистый вес СП', '采购净重'), _weight(_data.total('grams'))),
          for (final row in _data.customers) ...[
            const CargoProfileDivider(),
            _metric(_name(row), _weight(spWorkflowInt(row, 'grams'))),
          ],
        ],
      ),
      footer: SpWorkflowButton(
        _t('Готово', '完成'),
        outline: true,
        onPressed: () => Navigator.of(sheet).pop(),
      ),
    ),
  );

  Future<void> _editCity() => _numberAction(
    _t('Доставка до моего города', '配送到我的城市'),
    _t('Стоимость для всего груза', '整批货物费用'),
    _t('Сохранить расход', '保存支出'),
    initial: _data.cityCost,
    hint: _t(
      'Этот расход добавится к счёту 2A и распределится по чистому весу.',
      '此费用将计入 2A 运费并按净重分配。',
    ),
    command: (value) => {'action': 'city', 'amount': value},
  );

  String _ruleLabel(String rule) => switch (rule) {
    'percent' => _t('Процент к себестоимости', '按成本百分比'),
    'assembly' || 'customer' => _t('Фиксированная надбавка', '固定加价'),
    'per_kg' => _t('Свой тариф за кг', '每千克自定义费率'),
    _ => _t('По себестоимости', '按成本'),
  };

  Future<void> _editRule() async {
    final current = _data.rule['mode'] as String? ?? 'cost';
    final result = await showSpChoice(
      context,
      title: _t('Цена доставки для клиентов', '客户配送价格'),
      options: [
        for (final mode in ['cost', 'percent', 'assembly', 'per_kg'])
          (mode, _ruleLabel(mode)),
      ],
      selected: current == 'customer' ? 'assembly' : current,
    );
    if (!mounted || result == null) return;
    var mode = result.$1;
    if (mode == 'assembly') {
      final scope = await showSpChoice(
        context,
        title: _t('Фиксированная надбавка', '固定加价'),
        options: [
          ('assembly', _t('На всю сборку', '整批包裹')),
          ('customer', _t('На клиента', '每位客户')),
        ],
        selected: current == 'customer' ? 'customer' : 'assembly',
      );
      if (!mounted || scope == null) return;
      mode = scope.$1;
    }
    if (mode == 'cost') {
      await _simpleAction(
        _t('Цена доставки для клиентов', '客户配送价格'),
        _t(
          'Расходы распределятся пропорционально чистому весу.',
          '费用将按净重比例分配。',
        ),
        _t('Сохранить цену', '保存价格'),
        {
          'action': 'rule',
          'rule': {'mode': mode, 'value': 0},
        },
      );
    } else {
      await _numberAction(
        _ruleLabel(mode),
        mode == 'percent'
            ? _t('Наценка за доставку, %', '配送加价，%')
            : mode == 'per_kg'
            ? _t('Тариф за кг чистого веса, ₽', '每千克净重费率，₽')
            : _t('Размер надбавки, ₽', '加价金额，₽'),
        _t('Сохранить цену', '保存价格'),
        initial: mode == current ? spWorkflowInt(_data.rule, 'value') : 0,
        command: (value) => {
          'action': 'rule',
          'rule': {'mode': mode, 'value': value},
        },
      );
    }
  }

  Future<void> _reviewCharges(Map<String, dynamic> preview) async {
    var saving = false;
    String? error;
    await showSpFinanceModalSheet<void>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (context, notify) => _sheet(
          _t('Начислить доставку', '计算运费'),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              CargoProfileCard(
                children: [
                  for (final row in spWorkflowRows(preview, 'rows'))
                    _metric(
                      _name(
                        _data.customer(spWorkflowInt(row, 'customerId')) ??
                            const {},
                      ),
                      _money(spWorkflowInt(row, 'due')),
                    ),
                ],
              ),
              Text(
                _t(
                  'После начисления суммы появятся во вкладке «Оплаты».',
                  '费用将在“付款”中显示。',
                ),
              ),
              if (error != null) _error(error!),
            ],
          ),
          footer: ProcurementActions(
            cancelLabel: _t('Назад', '返回'),
            confirmLabel: _t('Начислить доставку', '确认运费'),
            onCancel: saving ? null : () => Navigator.of(sheet).pop(),
            onConfirm: saving
                ? null
                : () async {
                    notify(() => saving = true);
                    try {
                      await _update({
                        'action': 'post',
                        'fingerprint': preview['fingerprint'],
                      });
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
      ),
    );
  }

  Future<void> _correctDelivery() => showSpFinanceModalSheet<void>(
    context: context,
    builder: (sheet) => _sheet(
      _t('Скорректировать доставку', '调整配送费'),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (_data.total('deliveryPaid') > 0)
            _title(_t('Есть записанные оплаты', '已有付款记录')),
          Text(
            _t(
              'Полученные суммы сохранятся. Перед сохранением покажем, как изменится остаток у каждого клиента.',
              '已收金额会保留。保存前可核对每位客户的新余额。',
            ),
          ),
          CargoProfileCard(
            children: [
              SpWorkflowRow(
                title: _t('Расходы до города', '到本市运费'),
                icon: 'sp22Wallet',
                onTap: _editCity,
              ),
              const CargoProfileDivider(),
              SpWorkflowRow(
                title: _t('Цена доставки', '配送价格'),
                icon: 'sp22Exchange',
                onTap: _editRule,
              ),
              const CargoProfileDivider(),
              SpWorkflowRow(
                title: _t('Чистый вес', '净重'),
                icon: 'sp22Scale',
                onTap: () {
                  Navigator.of(sheet).pop();
                  _mutate(() => _weighing = true);
                },
              ),
            ],
          ),
        ],
      ),
      footer: _accept(
        _t('Проверить суммы', '核对费用'),
        _data.preview == null
            ? null
            : () {
                Navigator.of(sheet).pop();
                _reviewCharges(_data.preview!);
              },
      ),
    ),
  );

  Future<void> _numberAction(
    String title,
    String label,
    String caption, {
    required int initial,
    required Map<String, dynamic> Function(int) command,
    String? hint,
  }) async {
    final text = TextEditingController(
      text: initial == 0
          ? ''
          : (initial / 100).toStringAsFixed(initial % 100 == 0 ? 0 : 2),
    );
    var saving = false;
    String? error;
    try {
      await showSpFinanceModalSheet<void>(
        context: context,
        waitForExit: true,
        builder: (sheet) => StatefulBuilder(
          builder: (context, notify) => _sheet(
            title,
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                SpProcurementField(
                  controller: text,
                  title: label,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                if (hint != null)
                  Text(
                    hint,
                    style: _design.text(
                      14,
                      FontWeight.w600,
                      color: _design.secondary,
                    ),
                  ),
                if (error != null) _error(error!),
              ],
            ),
            keyboard: true,
            footer: _accept(
              caption,
              saving
                  ? null
                  : () async {
                      final value = _toFixed(text.text, 2);
                      if (value == null) {
                        notify(
                          () => error = _t(
                            'Введите корректное значение.',
                            '请输入有效数字。',
                          ),
                        );
                        return;
                      }
                      notify(() => saving = true);
                      try {
                        await _update(command(value));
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
        ),
      );
    } finally {
      text.dispose();
    }
  }
}
