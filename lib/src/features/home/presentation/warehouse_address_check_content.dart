part of 'warehouse_address_checker.dart';

TextStyle _warehouseText(
  CargoDesign design,
  double size,
  FontWeight weight,
  double lineHeight, {
  Color? color,
}) =>
    design.text(size, weight, color: color).copyWith(height: lineHeight / size);

String _warehouseFieldLabel(BuildContext context, String label) =>
    switch (label) {
      'Код клиента' => tr(context, ru: 'Код клиента', zh: '客户代码'),
      'Телефон склада' => tr(context, ru: 'Телефон склада', zh: '仓库电话'),
      'Адрес склада' => tr(context, ru: 'Адрес склада', zh: '仓库地址'),
      _ => label,
    };

bool _missingField(WarehouseAddressCheckField field) =>
    field.recognizedValue?.trim().isNotEmpty != true;

class _WarehouseStatusCard extends StatelessWidget {
  const _WarehouseStatusCard({
    required this.tone,
    required this.title,
    required this.message,
  });

  final WarehouseAddressTone tone;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tone.fill(design),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: design.surface,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Center(
                child: CargoIcon(tone.icon, width: 20, color: tone.ink(design)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: _warehouseText(design, 16, FontWeight.w800, 20),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: _warehouseText(
                      design,
                      13,
                      FontWeight.w600,
                      18,
                      color: warehouseAddressSecondary(design),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarehouseResultStatus extends StatelessWidget {
  const _WarehouseResultStatus({required this.result});

  final WarehouseAddressCheckResult result;

  @override
  Widget build(BuildContext context) {
    if (result.isValid) {
      return _WarehouseStatusCard(
        tone: WarehouseAddressTone.success,
        title: tr(context, ru: 'Данные совпали', zh: '信息一致'),
        message: tr(
          context,
          ru: result.fields.length == 3
              ? 'Адрес, код и телефон указаны верно.'
              : 'Данные склада указаны верно.',
          zh: result.fields.length == 3 ? '地址、客户代码和电话均填写正确。' : '仓库信息填写正确。',
        ),
      );
    }
    if (result.fields.any((field) => !field.matched && !_missingField(field))) {
      return _WarehouseStatusCard(
        tone: WarehouseAddressTone.warning,
        title: tr(context, ru: 'Есть отличия', zh: '信息存在差异'),
        message: tr(
          context,
          ru: 'Исправьте отмеченные поля перед оформлением заказа.',
          zh: '请在下单前更正标记的字段。',
        ),
      );
    }

    final missing = result.fields.where(_missingField).toList(growable: false);
    final message = switch (missing.singleOrNull?.label) {
      'Телефон склада' => tr(
        context,
        ru: 'Телефон склада не распознан. Убедитесь, что номер виден на скриншоте.',
        zh: '未识别到仓库电话。请确认截图中显示了电话号码。',
      ),
      'Код клиента' => tr(
        context,
        ru: 'Код клиента не распознан. Убедитесь, что он виден на скриншоте.',
        zh: '未识别到客户代码。请确认截图中显示了客户代码。',
      ),
      'Адрес склада' => tr(
        context,
        ru: 'Адрес склада не распознан. Убедитесь, что он виден на скриншоте.',
        zh: '未识别到仓库地址。请确认截图中显示了仓库地址。',
      ),
      _ => tr(
        context,
        ru: 'Некоторые поля не распознаны. Убедитесь, что они видны на скриншоте.',
        zh: '部分字段未识别。请确认截图中显示了这些信息。',
      ),
    };
    return _WarehouseStatusCard(
      tone: WarehouseAddressTone.warning,
      title: tr(context, ru: 'Проверка не завершена', zh: '核对未完成'),
      message: message,
    );
  }
}

class _WarehouseDataCard extends StatelessWidget {
  const _WarehouseDataCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final radius = BorderRadius.circular(14);
    return Material(
      color: design.surface,
      borderOnForeground: false,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
            color: WarehouseAddressTone.neutral.fill(design),
            child: Row(
              children: [
                CargoIcon('warehouseScan', width: 18, color: design.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    tr(context, ru: 'Данные склада', zh: '仓库信息'),
                    style: _warehouseText(design, 15, FontWeight.w800, 20),
                  ),
                ),
              ],
            ),
          ),
          CargoPerforation(
            background: design.surface,
            height: 12,
            lineInset: 16,
          ),
          child,
        ],
      ),
    );
  }
}

class _WarehouseManualData extends StatelessWidget {
  const _WarehouseManualData({required this.expected});

  final WarehouseAddressCheckData expected;

  @override
  Widget build(BuildContext context) {
    final fields = [
      ('Код клиента', expected.clientCode),
      if (expected.phone.trim().isNotEmpty) ('Телефон склада', expected.phone),
      if (expected.address.trim().isNotEmpty)
        ('Адрес склада', expected.address),
    ];
    final design = CargoDesign(context);
    return _WarehouseDataCard(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 4, 13, 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, field) in fields.indexed) ...[
              if (index > 0)
                Divider(height: 19, thickness: 1, color: design.border),
              _WarehouseFieldValue(
                label: _warehouseFieldLabel(context, field.$1),
                value: field.$2,
                lineHeight: 20,
                isAddress: field.$1 == 'Адрес склада',
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WarehouseComparedData extends StatelessWidget {
  const _WarehouseComparedData({required this.result});

  final WarehouseAddressCheckResult result;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final fields = result.fields;
    final initial =
        fields.where((field) => !field.matched).firstOrNull ??
        fields.lastOrNull;
    return _WarehouseDataCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, field) in fields.indexed) ...[
            if (index > 0)
              Divider(height: 1, thickness: 1, color: design.border),
            _WarehouseComparisonRow(
              key: ObjectKey(field),
              field: field,
              initiallyExpanded: identical(initial, field),
            ),
          ],
          const SizedBox(height: 1),
        ],
      ),
    );
  }
}

class _WarehouseComparisonRow extends StatefulWidget {
  const _WarehouseComparisonRow({
    super.key,
    required this.field,
    required this.initiallyExpanded,
  });

  final WarehouseAddressCheckField field;
  final bool initiallyExpanded;

  @override
  State<_WarehouseComparisonRow> createState() =>
      _WarehouseComparisonRowState();
}

class _WarehouseComparisonRowState extends State<_WarehouseComparisonRow> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final field = widget.field;
    final missing = _missingField(field);
    final tone = field.matched
        ? WarehouseAddressTone.success
        : missing
        ? WarehouseAddressTone.warning
        : WarehouseAddressTone.error;
    final status = switch (tone) {
      WarehouseAddressTone.success => tr(context, ru: 'Совпадает', zh: '一致'),
      WarehouseAddressTone.warning => tr(context, ru: 'Не найдено', zh: '未找到'),
      _ => tr(context, ru: 'Есть отличие', zh: '有差异'),
    };
    final isAddress = field.label == 'Адрес склада';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          expanded: _expanded,
          child: InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 49),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    children: [
                      Expanded(
                        child: Text(
                          _warehouseFieldLabel(context, field.label),
                          style: _warehouseText(
                            design,
                            15,
                            FontWeight.w800,
                            19,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * .43,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: tone.fill(design),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            child: Text(
                              status,
                              textAlign: TextAlign.center,
                              style: _warehouseText(
                                design,
                                12,
                                FontWeight.w700,
                                17,
                                color: tone.ink(design),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RotatedBox(
                        quarterTurns: _expanded ? 2 : 0,
                        child: CargoIcon(
                          'warehouseFieldArrow',
                          width: 17,
                          color: design.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (_expanded)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Container(
              decoration: BoxDecoration(
                color: WarehouseAddressTone.neutral.fill(design),
                borderRadius: BorderRadius.circular(9),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _WarehouseFieldValue(
                    label: tr(context, ru: 'В кабинете', zh: '账户信息'),
                    value: field.expectedValue,
                    isAddress: isAddress,
                  ),
                  Divider(height: 15, thickness: 1, color: design.border),
                  _WarehouseFieldValue(
                    label: tr(context, ru: 'На скриншоте', zh: '截图信息'),
                    value: missing
                        ? field.label == 'Телефон склада'
                              ? tr(
                                  context,
                                  ru: 'Номер не распознан',
                                  zh: '未识别到电话号码',
                                )
                              : tr(
                                  context,
                                  ru: 'Значение не распознано',
                                  zh: '未识别到该信息',
                                )
                        : field.recognizedValue!,
                    isAddress: isAddress,
                    color: field.matched ? null : tone.ink(design),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _WarehouseFieldValue extends StatelessWidget {
  const _WarehouseFieldValue({
    required this.label,
    required this.value,
    this.lineHeight = 19,
    this.isAddress = false,
    this.color,
  });

  final String label;
  final String value;
  final double lineHeight;
  final bool isAddress;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: _warehouseText(
            design,
            12,
            FontWeight.w700,
            16,
            color: warehouseAddressSecondary(design),
          ),
        ),
        const SizedBox(height: 2),
        SelectableText(
          value,
          style: _warehouseText(
            design,
            14,
            isAddress ? FontWeight.w400 : FontWeight.w700,
            lineHeight,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _WarehouseScreenshotLink extends StatelessWidget {
  const _WarehouseScreenshotLink({required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final label = tr(context, ru: 'Скриншот проверки', zh: '核对截图');
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: design.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () =>
            PhotoViewerScreen.openImage(context, bytes: bytes, title: label),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 57),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
            child: Row(
              children: [
                const CargoIcon(
                  'warehouseScreenshotPreview',
                  width: 35,
                  height: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    label,
                    style: _warehouseText(design, 14, FontWeight.w700, 18),
                  ),
                ),
                const SizedBox(width: 10),
                CargoIcon(
                  'warehouseScreenshotArrow',
                  width: 18,
                  color: design.ink,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
