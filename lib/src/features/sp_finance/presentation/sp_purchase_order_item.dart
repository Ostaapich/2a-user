part of 'sp_v2_purchase_detail_screen.dart';

class _WorkflowNewItemSheet extends ConsumerStatefulWidget {
  const _WorkflowNewItemSheet(
    this.purchase,
    this.customer,
    this.workflow,
    this.catalog,
  );
  final SpV2Purchase purchase;
  final SpV2Customer customer;
  final SpWorkflow workflow;
  final bool catalog;

  @override
  ConsumerState<_WorkflowNewItemSheet> createState() =>
      _WorkflowNewItemSheetState();
}

class _WorkflowNewItemSheetState extends ConsumerState<_WorkflowNewItemSheet> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _cost = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  final _requestKey = const Uuid().v4();
  late bool _catalog = widget.catalog;
  bool _saving = false;
  bool _unknown = false;
  bool _showCost = false;
  bool _editedPrice = false;
  SpCatalogCategory? _category;
  _PickedSpImage? _photo;
  List<String>? _media;
  String? _error;

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  bool get _yuan => widget.purchase.currency == 'CNY';
  String get _symbol => _yuan ? '¥' : '₽';

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _cost.dispose();
    _quantity.dispose();
    super.dispose();
  }

  double? _money(String value) {
    final number = double.tryParse(value.trim().replaceAll(',', '.'));
    if (number == null ||
        !number.isFinite ||
        number < 0 ||
        number > 1000000000) {
      return null;
    }
    return number;
  }

  void _suggestPrice(String text) {
    final cost = _money(text);
    if (cost != null && !_editedPrice) {
      final rule =
          spWorkflowMap(widget.workflow.json, 'goodsMarkup') ?? const {};
      final value = spWorkflowInt(rule, 'value');
      final rate = widget.purchase.purchaseRate;
      final addition = _yuan && rate > 0 ? value / 100 / rate : value / 100;
      final price = switch (rule['mode']) {
        'percent' => cost * (10000 + value) / 10000,
        'fixed' => cost + addition,
        _ => cost,
      };
      _price.text = price.toStringAsFixed(2);
    }
    setState(() {});
  }

  Future<void> _pickPhoto() async {
    final action = await showSpFinanceModalSheet<String>(
      context: context,
      builder: (sheet) => CargoProfileSheet(
        title: _t('Фото товара', '商品图片'),
        child: CargoProfileCard(
          children: [
            SpWorkflowRow(
              title: _t('Выбрать из галереи', '从相册选择'),
              icon: 'procurementPhoto',
              onTap: () => Navigator.of(sheet).pop('gallery'),
            ),
            const CargoProfileDivider(),
            SpWorkflowRow(
              title: _t('Сделать фото', '拍照'),
              icon: 'sp22Scanner',
              onTap: () => Navigator.of(sheet).pop('camera'),
            ),
            if (_photo != null) ...[
              const CargoProfileDivider(),
              SpWorkflowRow(
                title: _t('Удалить фото', '删除图片'),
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
        _photo = null;
        _media = null;
      });
      return;
    }
    try {
      final file = await ImagePicker().pickImage(
        source: action == 'camera' ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 92,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted || bytes.isEmpty) return;
      setState(() {
        _photo = _PickedSpImage(
          bytes: bytes,
          fileName: file.name,
          mimeType: _mimeTypeForName(file.name),
        );
        _media = null;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
        );
      }
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repository = ref.read(spV2RepositoryProvider);
    var sent = false;
    try {
      _media ??= await _uploadSpItemImages(context, repository, [
        if (_photo != null) _photo!,
      ]);
      if (!mounted || _media == null) return;
      sent = true;
      await repository.createItem(
        widget.purchase.id,
        CreateSpV2ItemInput(
          requestKey: _requestKey,
          saveToCatalog: _catalog,
          categoryId: int.tryParse(_category?.value ?? ''),
          spCustomerId: widget.customer.id,
          title: _title.text.trim(),
          quantity: int.parse(_quantity.text.trim()),
          currency: widget.purchase.currency,
          purchasePrice: _showCost ? _money(_cost.text) : null,
          clientPriceRub: _yuan ? null : _money(_price.text),
          clientPriceYuan: _yuan ? _money(_price.text) : null,
          mediaUrls: _media!,
        ),
      );
      if (!mounted) return;
      if (_catalog) {
        unawaited(
          ref
              .read(spOrganizerProductsControllerProvider.notifier)
              .load(silent: true),
        );
      }
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      final status = error is DioException ? error.response?.statusCode : null;
      setState(() {
        _unknown = sent && (status == null || status >= 500);
        _error = _unknown
            ? _t(
                'Ответ не получен. Повторная проверка использует ту же запись.',
                '未收到响应，重试会检查同一记录。',
              )
            : ErrorUtils.getErrorInfo(error).getMessage(context);
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final locked = _saving || _unknown;
    final price = _money(_price.text);
    final qty = int.tryParse(_quantity.text.trim());
    final customer = widget.customer.fullName.split(' ').first;
    return UnsavedFormGuard(
      controllers: [_title, _price, _cost, _quantity],
      extraState:
          '${_category?.value}/${_photo?.hashCode}/$_catalog/$_showCost',
      isBusy: _saving,
      child: SpFinanceModalSurface(
        title: _t('Новый товар', '新商品'),
        icon: Icons.add_box_outlined,
        keyboardAware: true,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                AbsorbPointer(
                  absorbing: locked,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      ProcurementField(
                        controller: _title,
                        label: _t('Название', '名称'),
                        validator: (text) => text?.trim().isNotEmpty == true
                            ? null
                            : _t('Введите название', '请输入名称'),
                      ),
                      CargoProfileCard(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                            child: Text(
                              _t('Фото товара', '商品图片'),
                              style: design.text(
                                16,
                                FontWeight.w800,
                                lineHeight: 21,
                              ),
                            ),
                          ),
                          SpWorkflowRow(
                            title: _photo == null
                                ? _t('Добавить фото', '添加照片')
                                : _t('Фото прикреплено', '已附加图片'),
                            subtitle: _photo == null
                                ? _t('Камера или галерея', '相机或相册')
                                : _t(
                                    'Нажмите, чтобы заменить снимок',
                                    '点击更换图片',
                                  ),
                            icon: 'procurementPhoto',
                            leading: _photo == null
                                ? null
                                : ClipRRect(
                                    borderRadius: BorderRadius.circular(9),
                                    child: Image.memory(
                                      _photo!.bytes,
                                      width: 55,
                                      height: 55,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                            onTap: _pickPhoto,
                          ),
                        ],
                      ),
                      if (widget.catalog)
                        CargoProfileCard(
                          children: [
                            SpWorkflowRow(
                              title: _t('Категория', '类别'),
                              icon: 'procurementFilter',
                              subtitle:
                                  _category?.name ?? _t('Без категории', '未分类'),
                              onTap: () async {
                                final category = await showSpCatalogCategories(
                                  context,
                                  ref.read(spOrganizerRepositoryProvider),
                                  selected: _category?.value,
                                  filter: false,
                                );
                                if (mounted && category != null) {
                                  setState(() => _category = category);
                                }
                              },
                            ),
                          ],
                        ),
                      ProcurementField(
                        controller: _price,
                        label: _t('Цена для клиента за шт.', '客户单价'),
                        suffix: Text(_symbol),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() => _editedPrice = true),
                        validator: (text) => _money(text ?? '') == null
                            ? _t('Введите цену за штуку', '请输入单价')
                            : null,
                      ),
                      if (!_showCost)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () => setState(() => _showCost = true),
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: Text(_t('Указать себестоимость', '填写成本')),
                          ),
                        )
                      else
                        ProcurementField(
                          controller: _cost,
                          label: _t('Себестоимость за шт.', '单件成本'),
                          suffix: Text(_symbol),
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          onChanged: _suggestPrice,
                          validator: (text) =>
                              text?.trim().isEmpty == true ||
                                  _money(text ?? '') != null
                              ? null
                              : _t('Проверьте себестоимость', '请检查成本'),
                        ),
                      ProcurementField(
                        controller: _quantity,
                        label: _t('Количество', '数量'),
                        suffix: Text(_t('шт.', '件')),
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        validator: (text) {
                          final count = int.tryParse(text?.trim() ?? '');
                          return count == null || count <= 0 || count > 1000000
                              ? _t('Укажите количество', '请输入数量')
                              : null;
                        },
                      ),
                      if (_yuan &&
                          price != null &&
                          qty != null &&
                          widget.purchase.purchaseRate > 0)
                        CargoProfileCard(
                          children: [
                            SpWorkflowRow(
                              title: tr(
                                context,
                                ru: 'Сумма за $qty шт.',
                                en: 'Amount for $qty units',
                                be: 'Сума за $qty шт.',
                                zh: '$qty 件总额',
                              ),
                              icon: 'sp22Exchange',
                              subtitle:
                                  '${procurementAmount(context, price * qty, symbol: '¥')} × ${widget.purchase.purchaseRate}',
                              trailing: Text(
                                procurementAmount(
                                  context,
                                  price * qty * widget.purchase.purchaseRate,
                                  symbol: '₽',
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (widget.catalog)
                        CargoProfileCard(
                          children: [
                            SpWorkflowRow(
                              title: _t('Сохранить в каталоге', '保存到目录'),
                              icon: 'helpBox',
                              subtitle: _t(
                                'Можно использовать в следующих СП',
                                '可在以后的采购中使用',
                              ),
                              trailing: Switch.adaptive(
                                value: _catalog,
                                onChanged: (value) =>
                                    setState(() => _catalog = value),
                              ),
                            ),
                          ],
                        ),
                    ],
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
        ),
        footer: SpWorkflowButton(
          _unknown
              ? _t('Проверить сохранение', '检查保存结果')
              : tr(
                  context,
                  ru: 'Добавить в заказ · $customer',
                  en: 'Add to order · $customer',
                  be: 'Дадаць у заказ · $customer',
                  zh: '添加到 $customer 的订单',
                ),
          icon: 'sp22Plus',
          onPressed: _saving ? null : _save,
        ),
      ),
    );
  }
}
