part of 'tracks_screen.dart';

/// A restricted tariff must not fall back to free text if the directory is offline.
class _AssemblyTransportField extends ConsumerStatefulWidget {
  const _AssemblyTransportField({
    required this.controller,
    required this.policy,
    required this.enabled,
    this.inline = false,
  });

  final TextEditingController controller;
  final ForwardingPolicy? policy;
  final bool enabled;
  final bool inline;

  @override
  ConsumerState<_AssemblyTransportField> createState() =>
      _AssemblyTransportFieldState();
}

class _AssemblyTransportFieldState
    extends ConsumerState<_AssemblyTransportField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Future<void> _choose(List<String> companies) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final current = widget.controller.text.trim();
    final custom = widget.policy?.allowCustom ?? true;
    final choice = await showCargoTrackSheet<String>(
      context: context,
      builder: (sheet) {
        final design = CargoDesign(sheet);
        return _TrackSheetSurface(
          icon: Icons.local_shipping_outlined,
          title: tr(sheet, ru: 'Транспортная компания', zh: '物流公司'),
          subtitle: !custom
              ? tr(
                  sheet,
                  ru: 'Выберите компанию из списка.',
                  zh: '请选择列表中的物流公司。',
                )
              : tr(
                  sheet,
                  ru: 'Выберите компанию или укажите свою.',
                  zh: '选择物流公司或自行填写。',
                ),
          child: _CargoPanel(
            children: [
              if (custom)
                _CargoModalRow(
                  key: const ValueKey('delivery-custom-company'),
                  title: tr(sheet, ru: 'Указать свою ТК', zh: '填写其他物流公司'),
                  leading: Icon(
                    Icons.edit_outlined,
                    color: design.accent,
                    size: 20,
                  ),
                  onTap: () => Navigator.of(sheet).pop(''),
                ),
              for (final company in companies) ...[
                if (custom || company != companies.first) const _CargoDivider(),
                _CargoModalRow(
                  title: company,
                  selected: current == company,
                  trailing: current == company
                      ? Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: design.accent,
                        )
                      : null,
                  onTap: () => Navigator.of(sheet).pop(company),
                ),
              ],
            ],
          ),
        );
      },
    );
    if (!mounted || !widget.enabled || choice == null) return;
    if (choice.isEmpty) {
      _focus.requestFocus();
      widget.controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: widget.controller.text.length,
      );
    } else {
      widget.controller.text = choice;
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final policy = widget.policy;
    final companies =
        policy?.companies ??
        ref.watch(transportCompaniesProvider).value ??
        const <String>[];
    final label = tr(context, ru: 'Транспортная компания', zh: '物流公司');
    if (policy?.fixedCompany case final fixed?) {
      return _CargoPanel(
        children: [
          _CargoModalRow(
            leading: Icon(Icons.local_shipping_outlined, color: design.accent),
            title: fixed,
            description: label,
          ),
        ],
      );
    }
    if (policy != null && !policy.allowCustom) {
      return ValueListenableBuilder<TextEditingValue>(
        valueListenable: widget.controller,
        builder: (context, value, _) => _CargoPanel(
          children: [
            _CargoModalRow(
              key: const ValueKey('delivery-choose-company'),
              title: value.text.isEmpty
                  ? tr(context, ru: 'Выберите ТК', zh: '选择物流公司')
                  : value.text,
              description: label,
              trailing: Icon(Icons.expand_more_rounded, color: design.accent),
              onTap: widget.enabled ? () => _choose(companies) : null,
            ),
          ],
        ),
      );
    }
    final hint = companies.isNotEmpty
        ? tr(context, ru: 'Выбрать или ввести', zh: '选择或输入名称')
        : widget.inline
        ? label
        : tr(context, ru: 'Название ТК', zh: '物流公司名称');
    final action = companies.isEmpty
        ? null
        : IconButton(
            key: const ValueKey('delivery-choose-company'),
            tooltip: tr(context, ru: 'Выбрать ТК из списка', zh: '从列表选择物流公司'),
            color: design.accent,
            icon: const Icon(Icons.expand_more_rounded),
            onPressed: widget.enabled ? () => _choose(companies) : null,
          );
    if (!widget.inline) {
      return _outlinedInput(
        context,
        widget.controller,
        focusNode: _focus,
        enabled: widget.enabled,
        hint: hint,
        suffixIcon: action,
      );
    }
    return _CargoLabeledField(
      label: label,
      hint: hint,
      focusNode: _focus,
      controller: widget.controller,
      enabled: widget.enabled,
      singleLine: true,
      suffixIcon: action,
      onChanged: null,
    );
  }
}

class _WarehouseAddress extends StatelessWidget {
  const _WarehouseAddress(this.address);

  final String address;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return _CargoPanel(
      children: [
        _CargoModalRow(
          title: address,
          description: tr(context, ru: 'Адрес склада', zh: '仓库地址'),
          trailing: IconButton(
            tooltip: tr(context, ru: 'Скопировать адрес склада', zh: '复制仓库地址'),
            icon: Icon(Icons.copy_outlined, color: design.accent, size: 20),
            onPressed: () async {
              final copied = await AppClipboard.copyText(address);
              if (!context.mounted) return;
              _showStyledSnackBar(
                context,
                copied
                    ? tr(context, ru: 'Адрес скопирован', zh: '地址已复制')
                    : tr(
                        context,
                        ru: 'Не удалось скопировать адрес',
                        zh: '地址复制失败',
                      ),
                isError: !copied,
              );
            },
          ),
        ),
      ],
    );
  }
}
