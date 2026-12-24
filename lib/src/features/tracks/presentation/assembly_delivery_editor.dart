part of 'tracks_screen.dart';

typedef _AssemblyDeliveryDetails = ({
  String? recipientName,
  String? recipientPhone,
  String? recipientCity,
  String? transportCompanyName,
  int? declaredValueKopeks,
});

_AssemblyDeliveryDetails _savedDelivery(TrackAssembly assembly) => (
  declaredValueKopeks: assembly.deliveryDeclaredValueKopeks,
  recipientName: assembly.recipientName,
  recipientPhone: assembly.recipientPhone,
  recipientCity: assembly.recipientCity,
  transportCompanyName: assembly.transportCompanyName,
);

class _AssemblyDeliveryEditor extends StatefulWidget {
  final bool standalone;
  final TrackAssembly assembly;
  final String? deliveryMethod;
  final _AssemblyDeliveryDetails details;
  final Future<AssemblyDeliveryUpdateResult> Function(
    String method,
    _AssemblyDeliveryDetails details,
  )
  onSave;

  const _AssemblyDeliveryEditor({
    this.standalone = false,
    required this.assembly,
    required this.deliveryMethod,
    required this.details,
    required this.onSave,
  });

  @override
  State<_AssemblyDeliveryEditor> createState() =>
      _AssemblyDeliveryEditorState();
}

class _AssemblyDeliveryEditorState extends State<_AssemblyDeliveryEditor> {
  ForwardingPolicy? get _policy => widget.assembly.forwardingPolicy;
  bool get _canEdit => !_saving && !_needsReopen;
  bool get _canChange =>
      widget.assembly.canChooseDeliveryMethod(widget.deliveryMethod) &&
      !_needsReopen;
  bool get _singleMethod => _policy?.fixedMethod != null;
  late String? _selectedMethod;
  late final TextEditingController _nameController;
  late final TextEditingController _cityController;
  late final TextEditingController _transportCompanyController;
  late final TextEditingController _declaredValueController;
  late final PhoneController _phoneController;
  bool _saving = false;
  AssemblyDeliveryUpdateResult? _blockingFailure;
  bool get _needsReopen => _blockingFailure != null;
  String _reopenMessage(BuildContext context) =>
      _blockingFailure == AssemblyDeliveryUpdateResult.forwardingChanged
      ? tr(
          context,
          ru: 'Условия доставки изменились. Откройте сборку заново и проверьте адрес и ТК.',
          zh: '配送条件已更改，请重新打开集运单并核对地址和物流公司。',
        )
      : _assemblyDeliveryMethodRefreshMessage(context);
  String? _declaredValueError;

  @override
  void initState() {
    super.initState();
    _selectedMethod = _policy?.fixedMethod ?? widget.deliveryMethod;
    final hasSavedTransport = widget.deliveryMethod == 'transport_company';
    final details = widget.details;
    _nameController = TextEditingController(
      text: hasSavedTransport ? details.recipientName : null,
    );
    _cityController = TextEditingController(
      text:
          _policy?.warehouseAddress ??
          (hasSavedTransport ? details.recipientCity : null),
    );
    final carrier = hasSavedTransport ? details.transportCompanyName : null;
    _transportCompanyController = TextEditingController(
      text: _policy == null ? carrier : _policy!.companyFor(carrier),
    );
    _declaredValueController = TextEditingController(
      text: hasSavedTransport
          ? _formatDeliveryDeclaredValue(details.declaredValueKopeks)
          : null,
    );
    _phoneController = PhoneController(
      initialValue: _assemblyDeliveryPhone(
        hasSavedTransport ? details.recipientPhone : null,
      ),
    );
  }

  void _applyHistory(AssemblyDeliveryHistoryEntry entry) {
    if (!_canEdit || !_canSaveMethod(entry.method)) {
      return;
    }
    setState(() {
      _selectedMethod = entry.method;
      if (entry.method == 'transport_company') {
        _nameController.text = entry.recipientName;
        // Reuse only recipient details when either leg is a warehouse route.
        if (_policy?.warehouseAddress == null &&
            entry.recipientCity.isNotEmpty) {
          _cityController.text = entry.recipientCity;
          final carrier = _policy == null
              ? entry.transportCompanyName
              : _policy!.companyFor(entry.transportCompanyName);
          if (carrier != null) _transportCompanyController.text = carrier;
        }
        _phoneController.value = _assemblyDeliveryPhone(entry.recipientPhone);
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _transportCompanyController.dispose();
    _declaredValueController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    _showStyledSnackBar(context, message, isError: true);
  }

  bool _canSaveMethod(String method) => widget.assembly.canSaveDeliveryMethod(
    method,
    savedMethod: widget.deliveryMethod,
  );

  Future<void> _save() async {
    final method = _selectedMethod;
    if (method == null || _saving || _needsReopen || !_canSaveMethod(method)) {
      return;
    }
    final isTransport = method == 'transport_company';
    int? declaredValueKopeks;
    if (isTransport) {
      final error = _transportDeliveryError(
        context,
        carrier: _transportCompanyController.text,
        recipientName: _nameController.text,
        phone: _phoneController.value,
        city: _cityController.text,
      );
      if (error != null) {
        _showError(error);
        return;
      }
      final text = _declaredValueController.text.trim();
      declaredValueKopeks = _parseDeliveryDeclaredValue(text);
      if (text.isNotEmpty && declaredValueKopeks == null) {
        setState(
          () => _declaredValueError = _deliveryDeclaredValueError(context),
        );
        return;
      }
    }

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _saving = true);
    final result = await widget.onSave(method, (
      declaredValueKopeks: declaredValueKopeks,
      recipientName: isTransport ? _nameController.text.trim() : null,
      recipientPhone: isTransport ? _phoneController.value.international : null,
      recipientCity: isTransport ? _cityController.text.trim() : null,
      transportCompanyName: isTransport
          ? _transportCompanyController.text.trim()
          : null,
    ));
    if (!mounted) return;
    if (widget.standalone && result == AssemblyDeliveryUpdateResult.saved) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      _blockingFailure = switch (result) {
        AssemblyDeliveryUpdateResult.methodLocked ||
        AssemblyDeliveryUpdateResult.forwardingChanged => result,
        _ => null,
      };
    });
  }

  Widget _history() => _AssemblyDeliveryHistoryButton(
    assemblyId: widget.assembly.id,
    enabled: _canEdit,
    allowedMethod: _canChange ? _policy?.fixedMethod : widget.deliveryMethod,
    policy: _policy,
    onSelected: _applyHistory,
  );

  Widget _company() => _AssemblyTransportField(
    policy: _policy,
    inline: !widget.standalone,
    controller: _transportCompanyController,
    enabled: _canEdit,
  );

  List<Widget> _routeFields() => [
    if (_policy == null) _history(),
    _company(),
    if (_policy?.warehouseAddress case final address?)
      _WarehouseAddress(address),
    if (_policy != null) _history(),
  ];

  Widget _declaredValue() => _AssemblyDeclaredValueField(
    controller: _declaredValueController,
    enabled: _canEdit,
    error: _declaredValueError,
    onChanged: (_) {
      if (_declaredValueError != null) {
        setState(() => _declaredValueError = null);
      }
    },
  );

  void _chooseMethod(String method) {
    if (_canEdit && _canChange && _canSaveMethod(method)) {
      setState(() => _selectedMethod = method);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final assembly = widget.assembly;
    if (_policy?.available == false) {
      final notice = _TrackSheetNoticeCard(
        icon: Icons.info_outline_rounded,
        text: tr(
          context,
          ru: 'Не удалось получить условия доставки. Откройте сборку заново или обратитесь в поддержку.',
          zh: '未能获取配送条件，请重新打开集运单或联系客服。',
        ),
        color: context.brandPrimary,
      );
      if (!widget.standalone) return notice;
      return _TrackSheetSurface(
        icon: Icons.local_shipping_rounded,
        title: tr(context, ru: 'Способ получения', zh: '收货方式'),
        subtitle: assembly.number,
        child: notice,
      );
    }
    if (widget.standalone) return _standaloneSheet(context);
    final canEditDelivery = assembly.canEditDeliveryFor(widget.deliveryMethod);
    final isTransport = _selectedMethod == 'transport_company';
    if (!canEditDelivery) {
      final deliveryLabel = _singleMethod
          ? _methodTitle(context)
          : switch (_selectedMethod) {
              'self_pickup' => tr(context, ru: 'Самовывоз', zh: '自提'),
              'transport_company' => tr(
                context,
                ru: 'Транспортная компания',
                zh: '物流公司',
              ),
              _ => tr(context, ru: 'Способ получения не указан', zh: '未填写收货方式'),
            };
      final delivered = assembly.status == 'delivered';
      final statusInk = design.statusInk(assembly.status);
      return _CargoPanel(
        inset: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: design.dark
                        ? statusInk.withValues(alpha: 0.13)
                        : const Color(0xFFDEF1E5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    child: Text(
                      delivered
                          ? tr(context, ru: 'Доставлена', zh: '已送达')
                          : tr(context, ru: 'На терминале', zh: '已到达站点'),
                      style: design.text(
                        13,
                        FontWeight.w800,
                        lineHeight: 17,
                        color: statusInk,
                      ),
                    ),
                  ),
                ),
                Text(
                  deliveryLabel,
                  style: design.text(16, FontWeight.w800, lineHeight: 21),
                ),
              ],
            ),
          ),
          CargoPerforation(
            background: design.surface,
            height: 10,
            lineInset: 12,
          ),
          if (_selectedMethod == 'self_pickup' && delivered)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 11),
              child: Text(
                tr(
                  context,
                  ru: 'Получена на терминале склада.',
                  zh: '已在仓库站点自提。',
                ),
                style: design.text(
                  13,
                  FontWeight.w600,
                  lineHeight: 17,
                  color: design.secondary,
                ),
              ),
            )
          else if (!delivered)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 11),
              child: Text(
                _assemblyDeliveryMethodLockedMessage(context),
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              ),
            )
          else if (isTransport)
            for (final (label, value) in [
              (
                tr(context, ru: 'Транспортная компания', zh: '物流公司'),
                _transportCompanyController.text,
              ),
              (
                tr(context, ru: 'ФИО получателя', zh: '收货人姓名'),
                _nameController.text,
              ),
              (
                tr(context, ru: 'Телефон', zh: '电话'),
                widget.details.recipientPhone ?? '',
              ),
              if (_policy?.warehouseAddress == null)
                (_assemblyDeliveryAddressLabel(context), _cityController.text),
              if (widget.details.declaredValueKopeks case final value?)
                (
                  _deliveryDeclaredValueLabel(context),
                  _formatDeliveryDeclaredValue(value),
                ),
            ])
              if (value.isNotEmpty) _CargoFactRow(label, value),
          if (isTransport && _policy?.warehouseAddress != null)
            _WarehouseAddress(_policy!.warehouseAddress!),
        ],
      );
    }

    final canChangeMethod = _canChange;
    final canEditForm = _canEdit;

    Widget method(String code, String title, String description, String icon) {
      final selected = _selectedMethod == code;
      return _CargoModalRow(
        key: ValueKey('assembly-delivery-option-$code'),
        title: title,
        description: description,
        height: 51,
        selected: selected,
        leading: CargoIcon(icon, width: 21, height: 21, color: design.ink),
        trailing: Icon(
          selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
          size: 20,
          color: selected ? design.ink : design.border,
        ),
        onTap: canChangeMethod && canEditForm
            ? () => _chooseMethod(code)
            : null,
      );
    }

    Widget field(String label, TextEditingController controller) =>
        _CargoLabeledField(
          label: label,
          hint: label,
          controller: controller,
          onChanged: null,
          singleLine: true,
          enabled: canEditForm,
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        if (_singleMethod)
          Text(_methodTitle(context), style: design.text(16, FontWeight.w800))
        else if (!_needsReopen)
          _CargoPanel(
            children: [
              if (canChangeMethod) ...[
                method(
                  'self_pickup',
                  tr(context, ru: 'Самовывоз', zh: '自提'),
                  tr(context, ru: 'Забрать на терминале', zh: '在站点提货'),
                  'assemblyDetailBox',
                ),
                const _CargoDivider(),
              ],
              method(
                'transport_company',
                tr(context, ru: 'Транспортная компания', zh: '物流公司'),
                tr(context, ru: 'Доставка через выбранную ТК', zh: '由所选物流公司配送'),
                'assemblyDetailTruck',
              ),
            ],
          ),
        if (!canChangeMethod)
          Text(
            _needsReopen
                ? _reopenMessage(context)
                : _assemblyDeliveryMethodLockedMessage(context),
            style: design.text(13, FontWeight.w600, color: design.secondary),
          ),
        if (_selectedMethod == 'self_pickup')
          CargoModalNotice(
            icon: Icons.info_outline_rounded,
            title: tr(context, ru: 'Доступ на терминал платный', zh: '进入站点需付费'),
            message: tr(
              context,
              ru: 'Условия и стоимость уточнит поддержка.',
              zh: '请联系客服确认条件和费用。',
            ),
            warning: true,
          ),
        if (isTransport) ...[
          Text(
            _requiredTransportDeliveryFields(context, _policy),
            style: design.text(13, FontWeight.w600, color: design.secondary),
          ),
          ..._routeFields(),
          field(
            tr(context, ru: 'ФИО получателя', zh: '收货人姓名'),
            _nameController,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 5,
            children: [
              Text(
                tr(context, ru: 'Телефон', zh: '电话'),
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 16,
                ),
              ),
              PhoneInputField(
                controller: _phoneController,
                enabled: canEditForm,
                isRequired: true,
                hintText: tr(context, ru: 'Телефон получателя', zh: '收货人电话'),
                decoration:
                    cargoModalInputDecoration(
                      design,
                      tr(context, ru: 'Телефон получателя', zh: '收货人电话'),
                    ).copyWith(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                    ),
                textInputAction: TextInputAction.next,
              ),
            ],
          ),
          if (_policy?.warehouseAddress == null)
            field(_assemblyDeliveryAddressLabel(context), _cityController),
          _declaredValue(),
        ],
        FilledButton(
          onPressed: _selectedMethod == null || !canEditForm ? null : _save,
          style: cargoAssemblyPrimary(design),
          child: Text(
            _saving
                ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                : tr(context, ru: 'Сохранить доставку', zh: '保存收货方式'),
          ),
        ),
      ],
    );
  }
}

String _assemblyDeliveryMethodLockedMessage(BuildContext context) => tr(
  context,
  ru: 'После прибытия на терминал способ получения менять нельзя.',
  zh: '货物到达站点后无法更改收货方式。',
);

String _assemblyDeliveryMethodRefreshMessage(BuildContext context) => tr(
  context,
  ru: 'Сборка уже на терминале или доставлена. Откройте сборку заново, чтобы увидеть актуальный способ получения.',
  zh: '集运单已到达站点或已送达。请重新打开集运单，查看当前收货方式。',
);

PhoneNumber _assemblyDeliveryPhone(String? value) =>
    PhoneInputField.parse(value) ??
    const PhoneNumber(isoCode: IsoCode.RU, nsn: '');

String _assemblyDeliveryAddressLabel(BuildContext context) =>
    tr(context, ru: 'Адрес', zh: '地址');

String _requiredTransportDeliveryFields(
  BuildContext context,
  ForwardingPolicy? policy,
) {
  if (policy?.warehouseAddress != null) {
    return policy?.fixedCompany == null
        ? tr(
            context,
            ru: 'Укажите ТК, ФИО и телефон получателя.',
            zh: '请填写物流公司、收货人姓名和电话。',
          )
        : tr(
            context,
            ru: 'Укажите ФИО и телефон получателя.',
            zh: '请填写收货人姓名和电话。',
          );
  }
  if (policy?.fixedCompany != null) {
    return tr(
      context,
      ru: 'Укажите ФИО, телефон и адрес получателя.',
      zh: '请填写收货人姓名、电话和地址。',
    );
  }
  return tr(
    context,
    ru: 'Название ТК, ФИО, телефон и адрес получателя обязательны.',
    zh: '物流公司名称、收货人姓名、电话和地址为必填项。',
  );
}

String? _transportDeliveryError(
  BuildContext context, {
  required String carrier,
  required String recipientName,
  required PhoneNumber phone,
  required String city,
}) {
  if (carrier.trim().isEmpty) {
    return tr(context, ru: 'Укажите транспортную компанию', zh: '请输入物流公司名称');
  }
  if (recipientName.trim().isEmpty) {
    return tr(context, ru: 'Укажите ФИО получателя', zh: '请输入收货人姓名');
  }
  if (phone.nsn.trim().isEmpty) {
    return tr(context, ru: 'Укажите телефон получателя', zh: '请输入收货人电话');
  }
  if (!phone.isValid()) {
    return tr(
      context,
      ru: 'Введите корректный номер телефона',
      zh: '请输入有效的电话号码',
    );
  }
  if (city.trim().isEmpty) {
    return tr(context, ru: 'Укажите адрес получателя', zh: '请输入收货地址');
  }
  return null;
}

const _maxDeliveryDeclaredValueKopeks = 2147483647;
final _deliveryDeclaredValuePattern = RegExp(
  r'^([0-9]+|[0-9]{1,3}(?:[ \u00a0\u202f][0-9]{3})+)(?:[.,]([0-9]{1,2}))?$',
);
final _deliveryDeclaredValueSpaces = RegExp(r'[ \u00a0\u202f]');

int? _parseDeliveryDeclaredValue(String value) {
  final parts = _deliveryDeclaredValuePattern.firstMatch(value);
  if (parts == null) return null;
  final whole = int.tryParse(
    parts.group(1)!.replaceAll(_deliveryDeclaredValueSpaces, ''),
  );
  if (whole == null || whole > _maxDeliveryDeclaredValueKopeks ~/ 100) {
    return null;
  }
  final fraction = int.parse((parts.group(2) ?? '').padRight(2, '0'));
  final kopeks = whole * 100 + fraction;
  return kopeks <= _maxDeliveryDeclaredValueKopeks ? kopeks : null;
}

String _formatDeliveryDeclaredValue(int? kopeks) => kopeks == null
    ? ''
    : NumberFormat.decimalPatternDigits(
        locale: 'ru',
        decimalDigits: 2,
      ).format(kopeks / 100);

String _deliveryDeclaredValueLabel(BuildContext context) =>
    tr(context, ru: 'Оценочная стоимость товара в рублях', zh: '商品申报价值（卢布）');

String _deliveryDeclaredValueError(BuildContext context) => tr(
  context,
  ru: 'Введите сумму от 0 до 21 474 836,47 ₽, не больше двух знаков после запятой.',
  zh: '请输入 0 到 21 474 836,47 ₽ 之间的金额，最多保留两位小数。',
);

class _AssemblyDeclaredValueField extends StatelessWidget {
  const _AssemblyDeclaredValueField({
    required this.controller,
    required this.enabled,
    required this.error,
    required this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final String? error;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return CargoDeclaredValueField(
      fieldKey: const ValueKey('assembly-delivery-declared-value'),
      label: _deliveryDeclaredValueLabel(context),
      hint: '0,00',
      helper: tr(
        context,
        ru: 'Мы передадим эту сумму выбранной транспортной компании.',
        zh: '我们会将此金额转交给您选择的物流公司。',
      ),
      controller: controller,
      enabled: enabled,
      error: error,
      onChanged: onChanged,
    );
  }
}
