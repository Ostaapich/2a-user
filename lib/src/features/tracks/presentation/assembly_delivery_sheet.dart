part of 'tracks_screen.dart';

// The quick action and the details tab share controllers, validation and save.
extension on _AssemblyDeliveryEditorState {
  String _methodTitle(BuildContext context) => switch (_selectedMethod) {
    'self_pickup' => tr(context, ru: 'Самовывоз', zh: '自提'),
    'transport_company' when _policy?.warehouseAddress != null => tr(
      context,
      ru: 'Доставка до склада',
      zh: '配送到仓库',
    ),
    'transport_company' when _policy != null => tr(
      context,
      ru: 'Доставка до адреса',
      zh: '配送到门',
    ),
    'transport_company' => tr(context, ru: 'Транспортная компания', zh: '物流公司'),
    _ => tr(context, ru: 'Не выбран', zh: '未选择'),
  };

  Widget _standaloneSheet(BuildContext context) {
    final assembly = widget.assembly;
    return _TrackSheetSurface(
      icon: Icons.local_shipping_rounded,
      title: _singleMethod
          ? _methodTitle(context)
          : tr(context, ru: 'Способ получения', zh: '收货方式'),
      subtitle: tr(
        context,
        ru: 'Настройте выдачу сборки ${assembly.number}',
        en: 'Set the shipment to ${assembly.number}',
        be: 'Наладзіць выдачу зборкі ${assembly.number}',
        zh: '设置集运单 ${assembly.number} 的收货方式',
      ),
      keyboardAware: true,
      pinnedChild: _needsReopen || _singleMethod
          ? null
          : _TrackSheetMetaCard(
              icon: Icons.inventory_2_rounded,
              title: tr(context, ru: 'Текущий выбор', zh: '当前选择'),
              value: _methodTitle(context),
              valueMaxLines: 2,
            ),
      footer: Row(
        children: [
          Expanded(
            child: _TrackSheetSecondaryButton(
              label: tr(context, ru: 'Отмена', zh: '取消'),
              onTap: () {
                if (!_saving) Navigator.of(context).pop();
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _TrackSheetPrimaryButton(
              label: _saving
                  ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                  : tr(context, ru: 'Сохранить', zh: '保存'),
              icon: Icons.check_rounded,
              onTap: _selectedMethod == null || _saving || _needsReopen
                  ? null
                  : _save,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_canChange)
            _TrackSheetNoticeCard(
              icon: Icons.lock_outline_rounded,
              text: _needsReopen
                  ? _reopenMessage(context)
                  : _assemblyDeliveryMethodLockedMessage(context),
              color: context.brandPrimary,
            )
          else if (!_singleMethod)
            _TrackFilterSectionCard(
              icon: Icons.delivery_dining_rounded,
              title: tr(context, ru: 'Вариант получения', zh: '收货方式'),
              child: Column(
                children: [
                  _DeliveryOptionCard(
                    title: tr(context, ru: 'Самовывоз', zh: '自提'),
                    subtitle: tr(
                      context,
                      ru: 'Забрать груз на терминале склада',
                      zh: '前往仓库站点提货',
                    ),
                    icon: Icons.storefront_rounded,
                    isSelected: _selectedMethod == 'self_pickup',
                    onTap: () => _chooseMethod('self_pickup'),
                  ),
                  const SizedBox(height: 10),
                  _DeliveryOptionCard(
                    title: tr(context, ru: 'Транспортная компания', zh: '物流公司'),
                    subtitle: tr(
                      context,
                      ru: 'Передадим груз выбранной ТК',
                      zh: '将货物交给您选择的物流公司',
                    ),
                    icon: Icons.local_shipping_rounded,
                    isSelected: _selectedMethod == 'transport_company',
                    onTap: () => _chooseMethod('transport_company'),
                  ),
                ],
              ),
            ),
          if (_selectedMethod == 'self_pickup') ...[
            const SizedBox(height: 12),
            _TrackSheetNoticeCard(
              icon: Icons.warning_amber_rounded,
              text: tr(
                context,
                ru: 'Доступ на терминал платный. Для уточнения условий свяжитесь с поддержкой.',
                zh: '进入站点需付费，详情请联系客服。',
              ),
              color: Colors.amber.shade800,
            ),
            const SizedBox(height: 12),
            _TrackSheetMetaCard(
              icon: Icons.support_agent_rounded,
              title: tr(context, ru: 'После сохранения', zh: '保存之后'),
              value: tr(
                context,
                ru: 'Поддержка увидит выбранный способ и поможет согласовать получение на терминале.',
                zh: '客服会看到您选择的方式，并协助安排站点提货。',
              ),
              valueMaxLines: 3,
            ),
          ],
          if (_selectedMethod == 'transport_company') ...[
            const SizedBox(height: 12),
            _TrackSheetNoticeCard(
              icon: Icons.info_outline_rounded,
              text: _requiredTransportDeliveryFields(context, _policy),
              color: context.brandPrimary,
            ),
            const SizedBox(height: 12),
            if (_policy == null)
              _TrackFilterSectionCard(
                icon: Icons.apartment_rounded,
                title: tr(context, ru: 'Транспортная компания', zh: '物流公司'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: _routeFields(),
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: _routeFields(),
              ),
            const SizedBox(height: 12),
            _TrackFilterSectionCard(
              icon: Icons.person_rounded,
              title: tr(context, ru: 'Данные получателя', zh: '收货人信息'),
              child: Column(
                children: [
                  _outlinedInput(
                    context,
                    _nameController,
                    enabled: _canEdit,
                    hint: tr(context, ru: 'ФИО получателя', zh: '收货人姓名'),
                  ),
                  const SizedBox(height: 10),
                  PhoneInputField(
                    controller: _phoneController,
                    enabled: _canEdit,
                    gradientFrame: true,
                    isRequired: true,
                    hintText: tr(
                      context,
                      ru: 'Телефон получателя',
                      zh: '收货人电话',
                    ),
                    textInputAction: TextInputAction.next,
                  ),
                  if (_policy?.warehouseAddress == null) ...[
                    const SizedBox(height: 10),
                    _outlinedInput(
                      context,
                      _cityController,
                      enabled: _canEdit,
                      hint: _assemblyDeliveryAddressLabel(context),
                    ),
                  ],
                  const SizedBox(height: 10),
                  _declaredValue(),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
