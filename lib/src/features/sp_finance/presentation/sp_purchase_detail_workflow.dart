part of 'sp_v2_purchase_detail_screen.dart';

extension _SpPurchaseWorkflowDialogs on _SpV2PurchaseDetailScreenState {
  Widget _buildGroupWorkflow(SpV2Purchase purchase, {required bool canExport}) {
    final workflow = ref.watch(spWorkflowProvider(purchase.id));
    final error = workflow.error;
    final snapshot = error is DioException && error.response?.statusCode == 404;
    final data =
        workflow.value ??
        (snapshot ? SpWorkflow.purchaseSnapshot(purchase) : null);
    if (data == null) {
      return HelpPageList(
        controller: _scrollController,
        children: [
          SpPageHeader(
            title: tr(
              context,
              ru: 'СП №${purchase.id}',
              en: 'Group buy №${purchase.id}',
              be: 'СП No${purchase.id}',
              zh: '组购买 No ${purchase.id}',
            ),
            fallbackRoute: '/sp-finance',
          ),
          const SizedBox(height: 13),
          if (workflow.isLoading)
            AppSkeleton(
              kind: SkeletonKind.detail,
              label: tr(context, ru: 'Загружаем закупку', zh: '正在加载采购'),
            )
          else
            HelpStateCard(
              title: tr(
                context,
                ru: 'Не удалось загрузить закупку',
                zh: '无法加载采购',
              ),
              icon: 'menuJoint',
              message: error == null
                  ? null
                  : ErrorUtils.getErrorInfo(error).getMessage(context),
              onRetry: () => ref.invalidate(spWorkflowProvider(purchase.id)),
            ),
        ],
      );
    }
    return SpPurchaseWorkflowView(
      purchase: purchase,
      data: data,
      initialTab: widget.workflowTab,
      initialCustomer: widget.workflowCustomer,
      addOnOpen: widget.addOrderOnOpen,
      weighOnOpen: widget.weighOnOpen,
      snapshot: snapshot,
      onRetry: () => ref.invalidate(spWorkflowProvider(purchase.id)),
      onReload: () => _refreshGroupWorkflow(purchase.id),
      onOrderSelected: (customerId, delivery) =>
          _openWorkflowOrder(purchase.id, customerId, delivery),
      onAddOrder: ({customer}) =>
          _showWorkflowAddOrder(purchase, data, customer),
      onEditItem: (item) => _showWorkflowProductEditor(purchase.id, item),
      onSettings: snapshot || purchase.isArchived
          ? null
          : () => _showWorkflowSettings(purchase, data),
      onExport: !snapshot && canExport && !_isExporting
          ? () => _showWorkflowExport(purchase)
          : null,
    );
  }

  void _refreshGroupWorkflow(int purchaseId) {
    ref.invalidate(spWorkflowProvider(purchaseId));
    _refreshDetail();
  }

  Future<void> _showWorkflowProductEditor(int purchaseId, SpV2Item item) async {
    final saved = await showSpFinanceModalSheet<bool>(
      context: context,
      builder: (_) =>
          _SpWorkflowProductEditor(purchaseId: purchaseId, item: item),
    );
    if (mounted && saved == true) _refreshGroupWorkflow(purchaseId);
  }

  Future<void> _openWorkflowOrder(
    int purchaseId,
    int customerId,
    bool delivery,
  ) async {
    await context.push<void>(
      '/sp-finance/purchases/$purchaseId?tab=${delivery ? 'payments' : 'orders'}&customer=$customerId',
    );
    if (mounted) ref.invalidate(spWorkflowProvider(purchaseId));
  }

  Future<void> _showWorkflowSettings(
    SpV2Purchase purchase,
    SpWorkflow workflow,
  ) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final start = purchase.startedAt ?? purchase.createdAt;
    final plan = purchase.plannedCompletionAt;
    final summary = [
      if (start != null)
        tr(
          context,
          ru: 'Начало ${procurementDate(context, start)}',
          en: 'Start ${procurementDate(context, start)}',
          be: 'Пачатак ${procurementDate(context, start)}',
          zh: '开始 ${procurementDate(context, start)}',
        ),
      if (plan != null)
        tr(
          context,
          ru: 'план до ${procurementDate(context, plan)}',
          en: 'plan up to ${procurementDate(context, plan)}',
          be: 'план да ${procurementDate(context, plan)}',
          zh: '计划 ${procurementDate(context, plan)}',
        ),
    ].join(' · ');
    return showSpFinanceModalSheet<void>(
      context: context,
      builder: (sheet) => CargoProfileSheet(
        title: t('Настройки этой СП', '采购设置'),
        child: CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: t('Название', '名称'),
              subtitle: purchase.title,
              icon: 'profileEdit',
              onTap: () {
                Navigator.of(sheet).pop();
                _showWorkflowPurchaseField(
                  purchase,
                  _WorkflowPurchaseField.name,
                );
              },
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Даты СП', '采购日期'),
              subtitle: summary.isEmpty ? null : summary,
              icon: 'sp22Calendar',
              onTap: () {
                Navigator.of(sheet).pop();
                _showWorkflowDates(purchase);
              },
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Валюта товаров', '商品货币'),
              icon: 'sp22Exchange',
              subtitle: purchase.currency == 'CNY'
                  ? t('Юани ¥', '人民币 ¥')
                  : t('Рубли ₽', '卢布 ₽'),
              onTap: () {
                Navigator.of(sheet).pop();
                _showWorkflowPurchaseField(
                  purchase,
                  _WorkflowPurchaseField.currency,
                );
              },
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Правила заработка', '盈利规则'),
              subtitle: t('Наценка, доставка и работа', '加价、运费与服务费'),
              icon: 'sp22Wallet',
              onTap: () async {
                Navigator.of(sheet).pop();
                await showSpWorkflowSettings(
                  context,
                  ref.read(spWorkflowRepositoryProvider),
                  purchase: workflow,
                  purchaseId: purchase.id,
                );
                if (mounted) ref.invalidate(spWorkflowProvider(purchase.id));
              },
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Дополнительные параметры', '其他设置'),
              subtitle: t(
                'Заметка и видимость данных для клиентов',
                '备注及客户数据可见性',
              ),
              icon: 'sp22More',
              onTap: () {
                Navigator.of(sheet).pop();
                _showWorkflowPurchaseField(
                  purchase,
                  _WorkflowPurchaseField.extra,
                  onShowStages: () =>
                      _showWorkflowDeliveryStages(purchase, workflow),
                );
              },
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Удалить покупку', '删除采购'),
              onTap: () {
                Navigator.of(sheet).pop();
                _archivePurchase(purchase);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showWorkflowPurchaseField(
    SpV2Purchase purchase,
    _WorkflowPurchaseField field, {
    VoidCallback? onShowStages,
  }) async {
    final result = await showSpFinanceModalSheet<String>(
      context: context,
      builder: (_) => _WorkflowPurchaseFieldSheet(
        purchase,
        field,
        showsStages: onShowStages != null,
      ),
    );
    if (!mounted || result == null) return;
    if (result != 'deliveryStages') _refreshGroupWorkflow(purchase.id);
    if (result != 'saved') onShowStages?.call();
  }

  Future<void> _showWorkflowDeliveryStages(
    SpV2Purchase purchase,
    SpWorkflow workflow,
  ) async {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final purchased = purchase.purchasedAt;
    final dispatched = purchase.dispatchedFromChinaAt;
    final assembly = workflow.assembly;
    final received = assembly?['received'] == true;
    final destination = await showSpFinanceModalSheet<String>(
      context: context,
      builder: (sheet) => CargoProfileSheet(
        title: t('Этапы доставки', '配送阶段'),
        child: CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: t('Выкуп', '采购'),
              subtitle: purchased != null
                  ? procurementDate(sheet, purchased)
                  : const {
                      'draft',
                      'open',
                      'closed_for_items',
                      'purchasing',
                    }.contains(purchase.status)
                  ? t('Ожидается выкуп', '等待采购')
                  : t('Товары выкуплены', '商品已采购'),
              icon: 'helpBox',
              onTap: () => Navigator.of(sheet).pop('orders'),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Отправка из Китая', '从中国发货'),
              subtitle: dispatched == null
                  ? t('Дата отправки не указана', '暂无发货日期')
                  : procurementDate(sheet, dispatched),
              icon: 'procurementDelivery',
              onTap: () => Navigator.of(sheet).pop('delivery'),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: t('Получение сборки', '收货'),
              subtitle: received
                  ? t('Сборка получена', '已收货')
                  : assembly == null
                  ? t('Сборка ещё не привязана', '尚未关联包裹')
                  : t('Ожидается получение', '等待收货'),
              icon: 'procurementCheck',
              onTap: () => Navigator.of(sheet).pop('delivery'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || destination == null) return;
    context.pushReplacement(
      '/sp-finance/purchases/${purchase.id}?tab=$destination',
    );
  }

  Future<void> _showWorkflowDates(SpV2Purchase purchase) async {
    final saved = await showSpWorkflowDates(
      context,
      ref.read(spV2RepositoryProvider),
      purchase,
    );
    if (mounted && saved == true) _refreshDetail();
  }

  Future<void> _showWorkflowAddOrder(
    SpV2Purchase purchase,
    SpWorkflow data,
    SpV2Customer? customer,
  ) async {
    final capabilities = ref
        .read(spOrganizerCapabilitiesProvider)
        .asData
        ?.value;
    final catalog = capabilities?.products == true;
    final trackImport =
        capabilities?.trackImport == true &&
        (purchase.isAcceptingItems || purchase.status == 'draft');
    final selected =
        customer ??
        (trackImport
            ? null
            : await showSpOrderCustomer(
                context,
                ref.read(spV2RepositoryProvider),
              ));
    if (!mounted || (!trackImport && selected == null)) return;

    final choice = await showSpFinanceModalSheet<String>(
      context: context,
      waitForExit: true,
      builder: (sheet) => CargoProfileSheet(
        title: tr(sheet, ru: 'Добавить товар', zh: '添加商品'),
        child: CargoProfileCard(
          children: [
            if (selected != null) ...[
              SpWorkflowRow(
                title: tr(
                  sheet,
                  ru: 'Заказ · ${selected.isOrganizerSelf ? 'Я' : selected.fullName}',
                  be: 'Заказ · ${selected.isOrganizerSelf ? 'Я' : selected.fullName}',
                  en: 'Order · ${selected.isOrganizerSelf ? 'Я' : selected.fullName}',
                  zh: '订单 · ${selected.isOrganizerSelf ? '我' : selected.fullName}',
                ),
                icon: 'menuProfile',
              ),
              const CargoProfileDivider(),
            ],
            if (trackImport) ...[
              SpWorkflowRow(
                title: tr(sheet, ru: 'Добавить из трека', zh: '从运单添加'),
                subtitle: tr(
                  sheet,
                  ru: 'Выберите треки для себя или участника',
                  zh: '为自己或参与者选择运单',
                ),
                icon: 'sp22Scanner',
                onTap: () => Navigator.of(sheet).pop('track'),
              ),
              const CargoProfileDivider(),
            ],
            if (catalog) ...[
              SpWorkflowRow(
                title: tr(sheet, ru: 'Выбрать из каталога', zh: '从目录选择'),
                subtitle: tr(
                  sheet,
                  ru: 'Найдите товар по названию или категории',
                  zh: '按名称或类别查找商品',
                ),
                icon: 'helpBox',
                onTap: () => Navigator.of(sheet).pop('catalog'),
              ),
              const CargoProfileDivider(),
            ],
            SpWorkflowRow(
              title: tr(sheet, ru: 'Создать новый товар', zh: '创建新商品'),
              subtitle: tr(
                sheet,
                ru: 'Укажите название, цену и прикрепите фото',
                zh: '填写名称、价格并附上照片',
              ),
              icon: 'sp22Plus',
              onTap: () => Navigator.of(sheet).pop('manual'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    if (choice == 'track') {
      final forOrganizer = selected?.isOrganizerSelf ?? false;
      final imported = await showSpOrganizerTrackImportSheet(
        context: context,
        purchaseId: purchase.id,
        initialCustomer: forOrganizer ? null : selected,
        initiallyForOrganizer: forOrganizer,
      );
      if (mounted && imported == true) _refreshGroupWorkflow(purchase.id);
      return;
    }

    final buyer =
        selected ??
        await showSpOrderCustomer(context, ref.read(spV2RepositoryProvider));
    if (!mounted || buyer == null) return;
    if (choice == 'catalog') {
      final created = await showSpOrganizerCatalogItemSheet(
        context: context,
        purchaseId: purchase.id,
        customer: buyer,
      );
      if (mounted && created == true) _refreshGroupWorkflow(purchase.id);
    } else {
      final saved = await showSpFinanceModalSheet<bool>(
        context: context,
        builder: (_) => _WorkflowNewItemSheet(purchase, buyer, data, catalog),
      );
      if (mounted && saved == true) _refreshGroupWorkflow(purchase.id);
    }
  }

  Future<void> _showWorkflowExport(SpV2Purchase purchase) async {
    var exporting = false;
    var failed = false;
    String? fileName;
    final repository = ref.read(spOrganizerRepositoryProvider);
    final workflow = ref.read(spWorkflowRepositoryProvider);
    await showSpFinanceModalSheet<void>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) {
          String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
          Future<void> save() async {
            if (exporting) return;
            update(() {
              exporting = true;
              failed = false;
            });
            try {
              final results = await Future.wait<Object>([
                repository.getPurchaseExport(purchase.id),
                workflow.load(purchase.id),
              ]);
              if (!sheet.mounted) return;
              final export = results[0] as SpOrganizerPurchaseExport;
              final bytes = buildSpOrganizerPurchaseXlsx(
                export,
                languageCode: Localizations.localeOf(context).languageCode,
                workflow: results[1] as SpWorkflow,
              );
              if (!await downloadFile(
                bytes: bytes,
                fileName: export.fileName,
              )) {
                throw StateError('Workbook not saved');
              }
              if (sheet.mounted) update(() => fileName = export.fileName);
            } catch (_) {
              if (sheet.mounted) update(() => failed = true);
            } finally {
              if (sheet.mounted) update(() => exporting = false);
            }
          }

          return PopScope(
            canPop: !exporting,
            child: SpFinanceModalSurface(
              title: fileName == null
                  ? t('Экспорт в Excel', '导出到 Excel')
                  : t('Файл готов', '文件已就绪'),
              icon: Icons.table_chart_outlined,
              showCloseButton: false,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              body: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    CargoProfileCard(
                      children: [
                        SpWorkflowRow(
                          icon: 'procurementBlank',
                          title: fileName ?? purchase.title,
                          subtitle: tr(
                            context,
                            ru: 'СП №${purchase.id} · ${purchase.stats.customersCount} клиентов · ${purchase.stats.itemsCount} позиций',
                            en: 'Group buy №${purchase.id} · ${purchase.stats.customersCount} clients · ${purchase.stats.itemsCount} positions',
                            be: 'СП №${purchase.id} · ${purchase.stats.customersCount} кліентаў · ${purchase.stats.itemsCount} пазіцый',
                            zh: '采购 №${purchase.id} · ${purchase.stats.customersCount} 位客户 · ${purchase.stats.itemsCount} 项',
                          ),
                        ),
                        if (fileName == null) ...[
                          const CargoProfileDivider(),
                          SpWorkflowRow(
                            icon: 'menuProfile',
                            title: t('Клиенты', '客户'),
                            subtitle: t(
                              'Начислено, получено и остаток по доставке',
                              '配送费、实收及余额',
                            ),
                          ),
                          const CargoProfileDivider(),
                          SpWorkflowRow(
                            icon: 'helpBox',
                            title: t('Товары', '商品'),
                            subtitle: t(
                              'Клиент, товар, количество, цена и трек',
                              '客户、商品、数量、价格及运单',
                            ),
                          ),
                          const CargoProfileDivider(),
                          SpWorkflowRow(
                            icon: 'sp22Wallet',
                            title: t('Оплаты', '付款'),
                            subtitle: t(
                              'Даты и фактически полученные суммы',
                              '日期及实收金额',
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (exporting)
                      const Center(child: CircularProgressIndicator()),
                    if (failed)
                      Text(
                        t(
                          'Не удалось выгрузить файл. Повторите попытку.',
                          '导出文件失败，请重试。',
                        ),
                      ),
                  ],
                ),
              ),
              footer: SpWorkflowButton(
                fileName != null
                    ? t('Готово', '完成')
                    : failed
                    ? t('Повторить выгрузку', '重试导出')
                    : t('Скачать .xlsx', '下载 .xlsx'),
                onPressed: exporting
                    ? null
                    : fileName != null
                    ? () => Navigator.of(sheet).pop()
                    : save,
              ),
            ),
          );
        },
      ),
    );
  }
}

enum _WorkflowPurchaseField { name, currency, extra }

class _WorkflowPurchaseFieldSheet extends ConsumerStatefulWidget {
  const _WorkflowPurchaseFieldSheet(
    this.purchase,
    this.field, {
    this.showsStages = false,
  });
  final bool showsStages;
  final SpV2Purchase purchase;
  final _WorkflowPurchaseField field;

  @override
  ConsumerState<_WorkflowPurchaseFieldSheet> createState() =>
      _WorkflowPurchaseFieldSheetState();
}

class _WorkflowPurchaseFieldSheetState
    extends ConsumerState<_WorkflowPurchaseFieldSheet> {
  late String _currency = widget.purchase.currency;
  late SpV2ClientCardSections _visibility = widget.purchase.clientCardSections;
  late final _text = TextEditingController(
    text: switch (widget.field) {
      _WorkflowPurchaseField.name => widget.purchase.title,
      _WorkflowPurchaseField.extra => widget.purchase.description,
      _WorkflowPurchaseField.currency =>
        widget.purchase.purchaseRate > 0
            ? widget.purchase.purchaseRate
                  .toStringAsFixed(2)
                  .replaceAll('.', ',')
            : null,
    },
  );
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  bool get _currencyField => widget.field == _WorkflowPurchaseField.currency;

  Future<void> _editVisibility() async {
    var value = _visibility;
    final result = await showSpFinanceModalSheet<SpV2ClientCardSections>(
      context: context,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) => SpFinanceModalSurface(
          title: _t('Видимость данных для клиентов', '客户数据可见性'),
          icon: Icons.visibility_outlined,
          showCloseButton: false,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          body: SingleChildScrollView(
            child: SpPurchaseClientSectionsEditor(
              value: value,
              onChanged: (changed) => update(() => value = changed),
            ),
          ),
          footer: SpWorkflowButton(
            _t('Готово', '完成'),
            outline: true,
            onPressed: () => Navigator.of(sheet).pop(value),
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _visibility = result);
  }

  void _openStages() {
    if (_text.text.trim() == (widget.purchase.description ?? '').trim() &&
        _visibility == widget.purchase.clientCardSections) {
      Navigator.of(context).pop('deliveryStages');
    } else {
      _save(deliveryStages: true);
    }
  }

  Future<void> _save({bool deliveryStages = false}) async {
    if (_saving) return;
    final text = _text.text.trim();
    final rate = double.tryParse(text.replaceAll(',', '.'));
    if ((widget.field == _WorkflowPurchaseField.name && text.isEmpty) ||
        (_currencyField &&
            _currency == 'CNY' &&
            (rate == null || !rate.isFinite || rate <= 0))) {
      setState(() => _error = _t('Проверьте значение', '请检查填写内容'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(spV2RepositoryProvider)
          .updatePurchase(
            widget.purchase.id,
            title: widget.field == _WorkflowPurchaseField.name ? text : null,
            description: widget.field == _WorkflowPurchaseField.extra
                ? text
                : null,
            currency: _currencyField ? _currency : null,
            purchaseRate: _currencyField && _currency == 'CNY' ? rate : null,
            clientCardSections: widget.field == _WorkflowPurchaseField.extra
                ? _visibility
                : null,
          );
      if (mounted) {
        Navigator.of(context).pop(deliveryStages ? 'savedAndStages' : 'saved');
      }
    } catch (error) {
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
    final extra = widget.field == _WorkflowPurchaseField.extra;
    final canChooseCurrency = widget.purchase.items.isEmpty;
    return UnsavedFormGuard(
      controllers: [_text],
      isBusy: _saving,
      extraState: '$_currency/${_visibility.toJson()}',
      child: SpFinanceModalSurface(
        title: switch (widget.field) {
          _WorkflowPurchaseField.name => _t('Название', '名称'),
          _WorkflowPurchaseField.extra => _t(
            'Дополнительные параметры',
            '其他设置',
          ),
          _WorkflowPurchaseField.currency => _t('Валюта товаров', '商品货币'),
        },
        icon: Icons.tune,
        showCloseButton: false,
        keyboardAware: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (_currencyField && canChooseCurrency)
                SpWorkflowSegments(
                  options: [
                    ('RUB', _t('Рубли ₽', '卢布 ₽')),
                    ('CNY', _t('Юани ¥', '人民币 ¥')),
                  ],
                  selected: _currency,
                  onSelected: (value) {
                    if (!_saving) setState(() => _currency = value);
                  },
                ),
              if (!_currencyField || _currency == 'CNY')
                SpProcurementField(
                  controller: _text,
                  enabled: !_saving,
                  title: extra
                      ? _t('Заметка', '备注')
                      : _currencyField
                      ? _t('1 юань в рублях', '1 元兑卢布')
                      : _t('Название закупки', '采购名称'),
                  hint: extra ? _t('Необязательно', '选填') : null,
                  keyboardType: _currencyField
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : null,
                  onChanged: (_) => setState(() => _error = null),
                ),
              if (_currencyField && _currency == 'CNY')
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: design.inset,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SpWorkflowRow(
                    title: _t('Пример пересчёта', '换算示例'),
                    subtitle:
                        '144 ¥ × ${_text.text} = ${procurementAmount(context, 144 * (double.tryParse(_text.text.replaceAll(',', '.')) ?? 0), symbol: '₽')}',
                    icon: 'sp22Exchange',
                  ),
                ),
              if (_currencyField && !canChooseCurrency)
                Text(
                  _t(
                    'Валюта задана для добавленных товаров. Записанные оплаты сохраняют исходные суммы.',
                    '已添加商品使用当前币种。已记录的付款保留原金额。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    lineHeight: 18,
                    color: design.secondary,
                  ),
                ),
              if (extra)
                CargoProfileCard(
                  children: [
                    SpWorkflowRow(
                      title: _t('Видимость данных для клиентов', '客户数据可见性'),
                      subtitle: _t(
                        'Тариф, цены, финансы и доставка',
                        '费率、价格、财务和配送',
                      ),
                      icon: 'menuProfile',
                      onTap: _saving ? null : _editVisibility,
                    ),
                    const CargoProfileDivider(),
                    SpWorkflowRow(
                      title: _t('Этапы доставки', '配送阶段'),
                      subtitle: _t(
                        'Выкуп, отправка и получение сборки',
                        '采购、发货和收货',
                      ),
                      icon: 'procurementDelivery',
                      onTap: _saving || !widget.showsStages
                          ? null
                          : _openStages,
                    ),
                  ],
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
          extra
              ? _t('Готово', '完成')
              : _currencyField && _currency == 'CNY'
              ? _t('Сохранить курс', '保存汇率')
              : _t('Сохранить', '保存'),
          outline: extra,
          icon: extra ? null : 'procurementCheck',
          onPressed: _saving ? null : _save,
        ),
      ),
    );
  }
}
