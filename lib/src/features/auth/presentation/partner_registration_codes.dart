import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../partner_program/presentation/partner_program_ui.dart';
import '../../referral/presentation/referral_panels.dart';
import '../data/client_partner_invite_provider.dart';
import 'client_partner_invite_screen.dart';

class PartnerRegistrationCodes extends StatelessWidget {
  const PartnerRegistrationCodes({
    super.key,
    required this.invite,
    required this.submitting,
    required this.onBack,
    required this.onSubmit,
    required this.onRetry,
  });

  final ClientPartnerInviteState invite;
  final bool submitting;
  final VoidCallback onBack;
  final VoidCallback onSubmit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => RegistrationCodesFrame(
    submitting: submitting,
    blocked: invite.blocksRegistration,
    onBack: onBack,
    onSubmit: onSubmit,
    partner: true,
    card: _codesCard(context, CargoDesign(context)),
  );

  Widget _codesCard(BuildContext context, CargoDesign design) {
    final failed = invite.phase == ClientPartnerInvitePhase.error;
    return DecoratedBox(
      decoration: design.box(radius: 15),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 26),
              child: Row(
                spacing: 8,
                children: [
                  CargoIcon('partnerProgramLink', width: 19, color: design.ink),
                  Expanded(
                    child: Text(
                      tr(context, ru: 'Коды и привязка', zh: '代码与绑定'),
                      style: design.partnerText(
                        16,
                        FontWeight.w800,
                        lineHeight: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            PartnerNotice(
              icon: failed ? 'partnerProgramWarn' : 'partnerProgramShield',
              title: failed
                  ? partnerInviteErrorTitle(context, invite.failure)
                  : tr(
                      context,
                      ru: 'Регистрация по партнёрской ссылке',
                      zh: '通过合作伙伴邀请链接注册',
                    ),
              description: failed
                  ? null
                  : tr(
                      context,
                      ru: 'Компания и префикс назначаются автоматически.',
                      zh: '系统自动分配公司和客户前缀。',
                    ),
              tone: failed ? PartnerTone.danger : PartnerTone.info,
            ),
            if (failed &&
                invite.failure == ClientPartnerInviteFailure.unavailable)
              PartnerAction(
                label: tr(context, ru: 'Повторить проверку', zh: '重新验证'),
                icon: 'partnerProgramRetry',
                onPressed: onRetry,
              ),
            PartnerDatum(
              tr(context, ru: 'Компания', zh: '公司'),
              invite.agentName ?? '—',
            ),
            Divider(height: 1, color: design.border),
            PartnerDatum(
              tr(context, ru: 'Префикс клиента', zh: '客户前缀'),
              invite.prefix ?? '—',
            ),
          ],
        ),
      ),
    );
  }
}

class RegistrationCodesFrame extends StatelessWidget {
  const RegistrationCodesFrame({
    super.key,
    required this.submitting,
    required this.onBack,
    required this.onSubmit,
    required this.card,
    this.blocked = false,
    this.partner = false,
  });

  final bool submitting;
  final bool blocked;
  final bool partner;
  final VoidCallback onBack;
  final VoidCallback onSubmit;
  final Widget card;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final padding = MediaQuery.viewPaddingOf(context);
    return Scaffold(
      backgroundColor: design.background,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              math.max(82, padding.top + 14),
              16,
              math.max(22, padding.bottom),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 14,
              children: [
                DecoratedBox(
                  decoration: design.box(radius: 15),
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        Text(
                          tr(context, ru: 'Личный кабинет', zh: '个人账户'),
                          style: design.referralText(
                            13,
                            FontWeight.w700,
                            color: design.referralSecondary,
                            lineHeight: 17,
                          ),
                        ),
                        Text(
                          tr(context, ru: 'Станьте клиентом', zh: '注册客户账户'),
                          style: design.referralText(
                            17,
                            FontWeight.w800,
                            lineHeight: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                _stepIndicator(context, design),
                card,
                Row(
                  spacing: 8,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(minWidth: 87),
                      child: _action(
                        context,
                        label: tr(context, ru: 'Назад', zh: '返回'),
                        onPressed: submitting ? null : onBack,
                      ),
                    ),
                    Expanded(
                      child: _action(
                        context,
                        primary: true,
                        label: submitting
                            ? tr(context, ru: 'Регистрируем…', zh: '正在注册…')
                            : tr(context, ru: 'Зарегистрироваться', zh: '注册'),
                        onPressed: submitting || blocked ? null : onSubmit,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _action(
    BuildContext context, {
    required String label,
    required VoidCallback? onPressed,
    bool primary = false,
  }) => partner
      ? PartnerAction(label: label, onPressed: onPressed, primary: primary)
      : ReferralAction(
          label: label,
          onPressed: onPressed,
          primary: primary,
          busy: primary && submitting,
        );

  Widget _stepIndicator(BuildContext context, CargoDesign design) {
    final labels = [
      tr(context, ru: 'Контакты', zh: '联系方式'),
      tr(context, ru: 'Пароль', zh: '密码'),
      tr(context, ru: 'Коды', zh: '代码'),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: partner ? design.partnerInset : design.inset,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          spacing: 4,
          children: [
            for (final (index, label) in labels.indexed)
              Expanded(
                child: Semantics(
                  selected: index == 2,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 36),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(4),
                    decoration: index == 2 ? design.box(radius: 8) : null,
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: design.referralText(
                        13,
                        FontWeight.w800,
                        color: index == 2
                            ? design.ink
                            : design.referralSecondary,
                        lineHeight: 17,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ReferralRegistrationCodes extends StatelessWidget {
  const ReferralRegistrationCodes({
    super.key,
    required this.agentCode,
    required this.referralCode,
    required this.partnerLocked,
    required this.submitting,
    required this.onBack,
    required this.onSubmit,
  });

  final TextEditingController agentCode;
  final TextEditingController referralCode;
  final bool partnerLocked;
  final bool submitting;
  final VoidCallback onBack;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return RegistrationCodesFrame(
      submitting: submitting,
      onBack: onBack,
      onSubmit: onSubmit,
      card: DecoratedBox(
        decoration: design.box(radius: 15),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 26),
                child: Row(
                  spacing: 8,
                  children: [
                    CargoIcon(
                      'referralAmountGift',
                      width: 19,
                      color: design.ink,
                    ),
                    Expanded(
                      child: Text(
                        tr(context, ru: 'Коды и привязка', zh: '代码与绑定'),
                        style: design.referralText(
                          16,
                          FontWeight.w800,
                          lineHeight: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (partnerLocked)
                PartnerNotice(
                  icon: 'partnerProgramShield',
                  title: tr(
                    context,
                    ru: 'Регистрация по защищённой ссылке партнёра',
                    zh: '通过合作伙伴保护链接注册',
                  ),
                  description: tr(
                    context,
                    ru: 'Агент и префикс назначаются автоматически.',
                    zh: '系统自动分配代理和客户前缀。',
                  ),
                  tone: PartnerTone.info,
                )
              else
                _field(
                  context,
                  design,
                  agentCode,
                  tr(context, ru: 'Код агента', zh: '代理代码'),
                  tr(context, ru: 'Например, 2A', zh: '例如 2A'),
                  TextInputAction.next,
                ),
              _field(
                context,
                design,
                referralCode,
                tr(
                  context,
                  ru: 'Реферальный код (необязательно)',
                  zh: '邀请码（选填）',
                ),
                '',
                TextInputAction.done,
              ),
              Text(
                tr(
                  context,
                  ru: 'Если кодов нет, оставьте поля пустыми.',
                  zh: '如果没有代码，可留空。',
                ),
                style: design.referralText(
                  13,
                  FontWeight.w600,
                  color: design.referralSecondary,
                  lineHeight: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    BuildContext context,
    CargoDesign design,
    TextEditingController controller,
    String label,
    String hint,
    TextInputAction action,
  ) {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(11),
      borderSide: BorderSide(color: color),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
      children: [
        Text(
          label,
          style: design.referralText(13, FontWeight.w700, lineHeight: 17),
        ),
        Semantics(
          label: label,
          child: TextField(
            controller: controller,
            readOnly: submitting,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: action,
            style: design.referralText(15, FontWeight.w700, lineHeight: 20),
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: design.referralText(
                15,
                FontWeight.w600,
                color: design.referralSecondary,
                lineHeight: 20,
              ),
              filled: true,
              fillColor: design.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 11,
                vertical: 14,
              ),
              border: border(design.border),
              enabledBorder: border(design.border),
              focusedBorder: border(design.accent),
            ),
          ),
        ),
      ],
    );
  }
}
