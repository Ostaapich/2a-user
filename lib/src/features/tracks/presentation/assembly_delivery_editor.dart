part of 'tracks_screen.dart';

typedef _AssemblyDeliveryDetails = ({
  String? recipientName,
  String? recipientPhone,
  String? recipientCity,
  String? transportCompanyName,
  int? declaredValueKopeks,
});

class _AssemblyDeliveryEditor extends StatefulWidget {
  final TrackAssembly assembly;
  final String? deliveryMethod;
  final _AssemblyDeliveryDetails details;
  final Future<AssemblyDeliveryUpdateResult> Function(
    String method,
    _AssemblyDeliveryDetails details,
  )
  onSave;

  const _AssemblyDeliveryEditor({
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
  late String? _selectedMethod;
  late final TextEditingController _nameController;
  late final TextEditingController _cityController;
  late final TextEditingController _transportCompanyController;
  late final TextEditingController _declaredValueController;
  late final PhoneController _phoneController;
  bool _saving = false;
  bool _needsReopen = false;
  String? _declaredValueError;

  @override
  void initState() {
    super.initState();
    _selectedMethod = widget.deliveryMethod;
    final hasSavedTransport = _selectedMethod == 'transport_company';
    final details = widget.details;
    _nameController = TextEditingController(
      text: hasSavedTransport ? details.recipientName : null,
    );
    _cityController = TextEditingController(
      text: hasSavedTransport ? details.recipientCity : null,
    );
    _transportCompanyController = TextEditingController(
      text: hasSavedTransport ? details.transportCompanyName : null,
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
    if (_needsReopen || !_canSaveMethod(entry.method)) {
      return;
    }
    setState(() {
      _selectedMethod = entry.method;
      if (entry.method == 'transport_company') {
        _nameController.text = entry.recipientName;
        _cityController.text = entry.recipientCity;
        _transportCompanyController.text = entry.transportCompanyName;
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
    setState(() {
      _saving = false;
      _needsReopen = result == AssemblyDeliveryUpdateResult.methodLocked;
    });
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final assembly = widget.assembly;
    final canEditDelivery = assembly.canEditDeliveryFor(widget.deliveryMethod);
    final isTransport = _selectedMethod == 'transport_company';
    if (!canEditDelivery) {
      final deliveryLabel = switch (_selectedMethod) {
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
              (_assemblyDeliveryAddressLabel(context), _cityController.text),
              if (widget.details.declaredValueKopeks case final value?)
                (
                  _deliveryDeclaredValueLabel(context),
                  _formatDeliveryDeclaredValue(value),
                ),
            ])
              if (value.isNotEmpty) _CargoFactRow(label, value),
        ],
      );
    }

    final canChangeMethod =
        assembly.canChooseDeliveryMethod(widget.deliveryMethod) &&
        !_needsReopen;
    final canEditForm = !_saving && !_needsReopen;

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
            ? () => setState(() => _selectedMethod = code)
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
        if (!_needsReopen)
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
                ? _assemblyDeliveryMethodRefreshMessage(context)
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
            _requiredTransportDeliveryFields(context),
            style: design.text(13, FontWeight.w600, color: design.secondary),
          ),
          _AssemblyDeliveryHistoryButton(
            assemblyId: widget.assembly.id,
            enabled: canEditForm,
            allowedMethod: canChangeMethod ? null : assembly.deliveryMethod,
            onSelected: _applyHistory,
          ),
          field(
            tr(context, ru: 'Транспортная компания', zh: '物流公司'),
            _transportCompanyController,
          ),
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
                    _cargoModalInputDecoration(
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
          field(_assemblyDeliveryAddressLabel(context), _cityController),
          _AssemblyDeclaredValueField(
            controller: _declaredValueController,
            enabled: canEditForm,
            error: _declaredValueError,
            onChanged: (_) {
              if (_declaredValueError != null) {
                setState(() => _declaredValueError = null);
              }
            },
          ),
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

String _requiredTransportDeliveryFields(BuildContext context) => tr(
  context,
  ru: 'Название ТК, ФИО, телефон и адрес получателя обязательны.',
  zh: '物流公司名称、收货人姓名、电话和地址为必填项。',
);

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
    final design = CargoDesign(context);
    final label = _deliveryDeclaredValueLabel(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(
          label,
          style: design.text(
            13,
            FontWeight.w700,
            color: design.secondary,
            lineHeight: 17,
          ),
        ),
        Semantics(
          label: label,
          child: TextField(
            key: const ValueKey('assembly-delivery-declared-value'),
            controller: controller,
            enabled: enabled,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onChanged: onChanged,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            style: design.text(14, FontWeight.w700, lineHeight: 18),
            decoration: _cargoModalInputDecoration(design, '0,00').copyWith(
              errorText: error,
              errorMaxLines: 3,
              errorStyle: TextStyle(color: design.dangerInk),
            ),
          ),
        ),
        Text(
          tr(
            context,
            ru: 'Мы передадим эту сумму выбранной транспортной компании.',
            zh: '我们会将此金额转交给您选择的物流公司。',
          ),
          style: design.text(
            12,
            FontWeight.w600,
            color: design.secondary,
            lineHeight: 16,
          ),
        ),
      ],
    );
  }
}
