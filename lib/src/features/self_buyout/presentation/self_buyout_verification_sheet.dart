import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:phone_form_field/phone_form_field.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/phone_input_field.dart';
import '../../../core/utils/locale_text.dart';
import '../data/self_buyout_models.dart';
import '../data/self_buyout_service.dart';
import 'self_buyout_ui.dart';

class SelfBuyoutVerificationSheet extends ConsumerStatefulWidget {
  final SelfBuyoutVerification verification;

  const SelfBuyoutVerificationSheet({super.key, required this.verification});

  @override
  ConsumerState<SelfBuyoutVerificationSheet> createState() =>
      _SelfBuyoutVerificationSheetState();
}

class _SelfBuyoutVerificationSheetState
    extends ConsumerState<SelfBuyoutVerificationSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _fullNameController;
  late final TextEditingController _telegramController;
  late final PhoneController _phoneController;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final contact = widget.verification.contact;
    _fullNameController = TextEditingController(text: contact.fullName);
    _telegramController = TextEditingController(text: contact.telegram);
    _phoneController = PhoneController(
      initialValue:
          PhoneInputField.parse(contact.phone) ??
          const PhoneNumber(isoCode: IsoCode.RU, nsn: ''),
    );
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _telegramController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final text = value?.trim() ?? '';
    if (text.length < 2) {
      return tr(context, ru: 'Укажите ФИО', zh: '请输入姓名');
    }
    return null;
  }

  String? _validateTelegram(String? value) {
    var text = value?.trim() ?? '';
    text = text
        .replaceFirst(RegExp(r'^https?://(www\.)?t\.me/'), '')
        .replaceFirst(RegExp(r'^@'), '')
        .split(RegExp(r'[/?#]'))
        .first;
    if (!RegExp(r'^[A-Za-z0-9_]{5,32}$').hasMatch(text)) {
      return tr(
        context,
        ru: 'Укажите Telegram username, например @username',
        zh: '请输入 Telegram 用户名，例如 @username',
      );
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final phone = _phoneController.value;
    if (phone.nsn.trim().isEmpty || !phone.isValid()) {
      AppToast.showCargo(
        context,
        tr(context, ru: 'Введите корректный номер телефона', zh: '请输入正确的电话号码'),
        isError: true,
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final verification = await ref
          .read(selfBuyoutServiceProvider)
          .submitVerification(
            fullName: _fullNameController.text,
            phone: phone.international,
            telegram: _telegramController.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(verification);
    } catch (_) {
      if (!mounted) return;
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось отправить данные', zh: '提交失败'),
        message: tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final name = tr(context, ru: 'ФИО', zh: '姓名');
    final phone = tr(context, ru: 'Номер телефона', zh: '电话号码');
    final telegram = tr(context, ru: 'Telegram', zh: 'Telegram');
    final reason = widget.verification.rejectionReason?.trim();
    return SelfBuyoutSheet(
      title: tr(context, ru: 'Проверка для самовыкупа', zh: '自助代购审核'),
      subtitle: tr(
        context,
        ru: 'Платёжный партнёр проверит данные',
        zh: '支付合作方将核对资料',
      ),
      keyboardAware: true,
      busy: _submitting,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          SelfBuyoutNotice(
            title: tr(context, ru: 'Нужна проверка', zh: '需要验证'),
            description: tr(
              context,
              ru: 'Проверьте ФИО, номер телефона и Telegram перед первой заявкой.',
              zh: '首次申请前请确认姓名、电话号码和 Telegram。',
            ),
            asset: 'Shield',
            tone: SelfBuyoutTone.info,
          ),
          if (reason != null && reason.isNotEmpty)
            SelfBuyoutNotice(
              title: tr(context, ru: 'Проверка отклонена', zh: '审核未通过'),
              description: reason,
              tone: SelfBuyoutTone.danger,
            ),
          Form(
            key: _formKey,
            child: SelfBuyoutPanel(
              child: Column(
                spacing: 12,
                children: [
                  _field(
                    name,
                    TextFormField(
                      controller: _fullNameController,
                      enabled: !_submitting,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      validator: _validateName,
                      style: design.text(15, FontWeight.w700),
                      decoration: selfBuyoutInput(
                        context,
                        hint: tr(
                          context,
                          ru: 'Иванов Иван Иванович',
                          zh: '请输入姓名',
                        ),
                      ),
                    ),
                  ),
                  _field(
                    phone,
                    PhoneInputField(
                      controller: _phoneController,
                      isRequired: true,
                      textInputAction: TextInputAction.next,
                      hintText: '+7 900 000-00-00',
                      decoration: selfBuyoutInput(
                        context,
                        hint: '+7 900 000-00-00',
                      ),
                    ),
                  ),
                  _field(
                    telegram,
                    TextFormField(
                      controller: _telegramController,
                      enabled: !_submitting,
                      textInputAction: TextInputAction.done,
                      autocorrect: false,
                      validator: _validateTelegram,
                      onFieldSubmitted: (_) => _submit(),
                      style: design.text(15, FontWeight.w700),
                      decoration: selfBuyoutInput(context, hint: '@username'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            tr(
              context,
              ru: 'Статус обновится автоматически. Если партнёр откажет, доступ также может открыться после оплаты счёта за доставку.',
              zh: '状态将自动更新。如果合作方拒绝，也可以在支付运费账单后开通。',
            ),
            style: design.text(
              13,
              FontWeight.w600,
              color: design.secondary,
              lineHeight: 18,
            ),
          ),
        ],
      ),
      footer: SelfBuyoutPrimaryButton(
        label: tr(context, ru: 'Отправить на проверку', zh: '提交审核'),
        onTap: _submitting ? null : _submit,
        isLoading: _submitting,
      ),
    );
  }

  Widget _field(String label, Widget input) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(label, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        Semantics(label: label, child: input),
      ],
    );
  }
}
