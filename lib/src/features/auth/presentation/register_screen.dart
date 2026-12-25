import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/agent_domain_resolver.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/ui/phone_input_field.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/utils/locale_text.dart';
import '../data/auth_form_exit_guards.dart';
import '../data/auth_input_safety.dart';
import '../data/client_partner_invite_provider.dart';
import '../data/partner_link_provider.dart';
import '../data/registration_draft.dart';
import '../data/registration_provider.dart';
import 'auth_pixso.dart';

enum _RegistrationStep { contacts, password, codes }

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  late final RegistrationDraftStore _draftStore;
  late final AuthFormExitGuards _exitGuards;
  late final String? _webDomain;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _domain = TextEditingController();
  final _referral = TextEditingController();
  late final PhoneController _phone;

  _RegistrationStep _step = _RegistrationStep.contacts;
  String? _verificationProof;
  String? _verifiedPhone;
  String? _nameError;
  String? _emailError;
  String? _phoneError;
  String? _passwordError;
  String? _confirmError;
  String? _domainError;
  String? _referralError;
  String? _notice;
  String? _submittedPayload;
  String _idempotencyKey = const Uuid().v4();
  bool _showPassword = false;
  bool _showConfirmation = false;
  bool _verifying = false;
  bool _leaving = false;
  bool _created = false;

  @override
  void initState() {
    super.initState();
    AnalyticsService.trackFunnel(
      WorkflowAction.registration,
      WorkflowStage.viewed,
    );
    _draftStore = ref.read(registrationDraftStoreProvider);
    _exitGuards = ref.read(authFormExitGuardsProvider)
      ..registration = _confirmExit;
    final draft = _draftStore.value;
    _name.text = draft?.name ?? '';
    _email.text = draft?.email ?? '';
    final currentDomain = ref.read(currentAgentDomainProvider);
    _webDomain = kIsWeb ? currentDomain : null;
    _domain.text = _webDomain ?? draft?.agentCode ?? currentDomain ?? '';
    _referral.text = draft?.referralCode ?? '';
    _phone = PhoneController(
      initialValue:
          PhoneInputField.parse(draft?.phone) ??
          const PhoneNumber(isoCode: IsoCode.RU, nsn: ''),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(registrationProvider.notifier).reset();
    });
  }

  @override
  void dispose() {
    if (_exitGuards.registration == _confirmExit) {
      _exitGuards.registration = null;
    }
    if (_created || _draftStore.authenticated) {
      _draftStore.clear();
    } else {
      _draftStore.value = RegistrationContactDraft(
        name: _name.text,
        phone: _phone.value.international,
        email: _email.text,
        agentCode: _domain.text,
        referralCode: _referral.text,
      );
    }
    for (final controller in [
      _name,
      _email,
      _password,
      _confirm,
      _domain,
      _referral,
    ]) {
      controller.dispose();
    }
    _phone.dispose();
    super.dispose();
  }

  Future<bool> _confirmExit() async {
    if (!mounted || _exitGuards.registration != _confirmExit) return true;
    if (_leaving) return false;
    if (_password.text.isEmpty && _confirm.text.isEmpty) return true;
    _leaving = true;
    try {
      return await confirmDiscardChanges(context);
    } finally {
      _leaving = false;
    }
  }

  void _changePhone(PhoneNumber number) {
    setState(() {
      _phoneError = null;
      if (_verifiedPhone != PhoneInputField.internationalValue(number)) {
        _verifiedPhone = null;
        _verificationProof = null;
      }
    });
  }

  bool _validateContacts() {
    final number = PhoneInputField.internationalValue(_phone.value);
    final nameValid = _name.text.trim().isNotEmpty;
    final emailValid = isValidAuthEmail(_email.text);
    setState(() {
      _nameError = nameValid
          ? null
          : tr(context, ru: 'Введите имя и фамилию.', zh: '请输入姓名。');
      _emailError = emailValid
          ? null
          : tr(
              context,
              ru: 'Проверьте адрес электронной почты.',
              zh: '请检查电子邮箱地址。',
            );
      _phoneError = number != null
          ? null
          : tr(context, ru: 'Проверьте номер и код страны.', zh: '请检查号码和国家区号。');
    });
    return nameValid && emailValid && number != null;
  }

  void _progressTo(_RegistrationStep step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _notice = null;
      _step = step;
    });
  }

  Future<void> _verifyOrContinue() async {
    if (_verifying || !_validateContacts()) return;
    final number = PhoneInputField.internationalValue(_phone.value)!;
    if (_verifiedPhone == number && _verificationProof != null) {
      _progressTo(_RegistrationStep.password);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _verifying = true);
    final proof = await showAuthSheet<String>(
      context,
      (_) => _RegisterCallSheet(phone: number),
    );
    if (!mounted) return;
    setState(() {
      _verifying = false;
      if (proof != null &&
          proof.isNotEmpty &&
          number == PhoneInputField.internationalValue(_phone.value)) {
        _verificationProof = proof;
        _verifiedPhone = number;
      }
    });
    if (proof == '') {
      FocusScope.of(context).nextFocus();
    }
  }

  bool _validatePassword() {
    final password = _password.text;
    final goodLength =
        password.length >= 6 && utf8.encode(password).length <= 72;
    final goodConfirmation = password == _confirm.text;
    setState(() {
      _passwordError = goodLength
          ? null
          : tr(
              context,
              ru: 'Введите пароль от 6 символов и не длиннее 72 байт.',
              zh: '密码至少为 6 个字符，且不超过 72 字节。',
            );
      _confirmError = goodConfirmation
          ? null
          : tr(context, ru: 'Пароли не совпадают.', zh: '两次输入的密码不一致。');
    });
    return goodLength && goodConfirmation;
  }

  void _back() {
    if (_verifying || ref.read(registrationProvider).isLoading) return;
    switch (_step) {
      case _RegistrationStep.contacts:
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/login');
        }
      case _RegistrationStep.password:
        _progressTo(_RegistrationStep.contacts);
      case _RegistrationStep.codes:
        _progressTo(_RegistrationStep.password);
    }
  }

  Future<void> _submit() async {
    final notifier = ref.read(registrationProvider.notifier);
    if (ref.read(registrationProvider).isLoading) return;
    final number = PhoneInputField.internationalValue(_phone.value);
    if (!_validateContacts() ||
        _verifiedPhone != number ||
        _verificationProof == null) {
      _progressTo(_RegistrationStep.contacts);
      return;
    }
    if (!_validatePassword()) {
      _progressTo(_RegistrationStep.password);
      return;
    }
    final invite = ref.read(clientPartnerInviteProvider);
    final partner = ref.read(partnerLinkProvider);
    if (invite.blocksRegistration) {
      setState(
        () => _notice = tr(
          context,
          ru: 'Сначала проверьте приглашение партнёра.',
          zh: '请先验证合作伙伴邀请。',
        ),
      );
      return;
    }
    final hasInvite = invite.hasPendingInvite || partner.hasPendingToken;
    final domain = hasInvite ? '' : _webDomain ?? _domain.text.trim();
    if (domain.isNotEmpty && !isAuthCabinetDomain(domain)) {
      setState(
        () => _domainError = tr(
          context,
          ru: 'Проверьте написание домена.',
          zh: '请检查域名。',
        ),
      );
      return;
    }
    final referral = hasInvite ? '' : _referral.text.trim().toUpperCase();
    final payload = jsonEncode([
      _name.text.trim(),
      number,
      normalizeAuthEmail(_email.text),
      _password.text,
      domain,
      referral,
    ]);
    if (_submittedPayload != null && _submittedPayload != payload) {
      _idempotencyKey = const Uuid().v4();
    }
    _submittedPayload = payload;
    FocusScope.of(context).unfocus();
    setState(() {
      _notice = null;
      _referralError = null;
      _domainError = null;
    });
    final created = await notifier.register(
      fullName: _name.text,
      phone: number!,
      email: _email.text,
      password: _password.text,
      confirmPassword: _confirm.text,
      phoneVerificationToken: _verificationProof!,
      agentCode: domain,
      referralCode: referral,
      partnerLinkToken: !invite.hasPendingInvite && partner.hasPendingToken
          ? partner.token
          : null,
      clientPartnerInviteToken: invite.hasPendingInvite ? invite.token : null,
      registrationIdempotencyKey: invite.hasPendingInvite
          ? invite.registrationIdempotencyKey
          : _idempotencyKey,
      deferLogin: true,
    );
    if (!mounted) return;
    if (created) {
      _created = true;
      _draftStore.authenticated = true;
      _draftStore.clear();
      _password.clear();
      _confirm.clear();
      _submittedPayload = null;
      _verificationProof = null;
      return;
    }
    final status = ref.read(registrationProvider);
    setState(() {
      switch (status.errorCode) {
        case 'INVALID_REFERRAL_CODE':
          _referralError = tr(
            context,
            ru: 'Проверьте реферальный код. Его можно удалить и продолжить.',
            zh: '请检查推荐码，也可以删除后继续。',
          );
        case 'INVALID_REGISTRATION_DOMAIN':
          _domainError = tr(
            context,
            ru: 'Проверьте домен агента.',
            zh: '请检查代理域名。',
          );
        case 'REGISTRATION_PHONE_CONFIRMATION_REQUIRED':
          _step = _RegistrationStep.contacts;
          _verificationProof = null;
          _verifiedPhone = null;
          _phoneError = tr(
            context,
            ru: 'Подтверждение истекло. Подтвердите телефон снова.',
            zh: '验证已过期，请重新验证手机。',
          );
        case 'CLIENT_ALREADY_EXISTS':
          _notice = tr(
            context,
            ru: 'Аккаунт уже существует. Войдите или восстановите пароль.',
            zh: '账户已存在，请登录或找回密码。',
          );
        case 'NO_CONNECTION':
          _notice = tr(
            context,
            ru: 'Проверьте подключение и повторите отправку. Данные сохранены в форме.',
            zh: '请检查网络并重试，表单内容已保留。',
          );
        default:
          _notice = tr(
            context,
            ru: 'Не удалось создать аккаунт. Проверьте данные и попробуйте снова.',
            zh: '无法创建账户，请检查信息后重试。',
          );
      }
    });
  }

  Future<void> _openAccount() async {
    final notifier = ref.read(registrationProvider.notifier);
    var opened = false;
    try {
      opened = await notifier.openRegisteredAccount();
    } catch (_) {
      // The account has already been created. Keep the action available.
    }
    if (!mounted || opened) return;
    setState(
      () => _notice = tr(
        context,
        ru: 'Не удалось открыть кабинет. Попробуйте ещё раз.',
        zh: '无法打开账户，请重试。',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(registrationProvider);
    final partner = ref.watch(partnerLinkProvider);
    final invite = ref.watch(clientPartnerInviteProvider);
    if (status.accountCreated) {
      return AuthPage(
        children: [
          AuthHeading(
            title: tr(context, ru: 'Аккаунт создан', zh: '账户已创建'),
            icon: 'check',
          ),
          const SizedBox(height: 14),
          AuthCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Телефон подтверждён. Можно открыть личный кабинет.',
                    zh: '手机号码已验证，现在可以打开个人中心。',
                  ),
                  style: authText(
                    context,
                    14,
                    19,
                    weight: FontWeight.w600,
                    color: AuthPalette.of(context).muted,
                  ),
                ),
                if (_notice != null) AuthNotice(_notice!, tone: AuthTone.error),
                AuthButton(
                  tr(context, ru: 'Открыть кабинет', zh: '打开个人中心'),
                  onPressed: _openAccount,
                  icon: 'next',
                  busy: status.isLoading,
                ),
              ],
            ),
          ),
        ],
      );
    }
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: AuthPage(
        children: [
          AuthHeading(
            title: tr(context, ru: 'Регистрация', zh: '注册'),
            icon: 'user',
            onBack: _back,
          ),
          const SizedBox(height: 14),
          AuthSteps(
            current: _step.index,
            labels: [
              tr(context, ru: 'Контакты', zh: '联系方式'),
              tr(context, ru: 'Пароль', zh: '密码'),
              tr(context, ru: 'Коды', zh: '代码'),
            ],
          ),
          const SizedBox(height: 14),
          switch (_step) {
            _RegistrationStep.contacts => _contacts(),
            _RegistrationStep.password => _passwordStep(),
            _RegistrationStep.codes => _codes(status, invite, partner),
          },
          if (_step == _RegistrationStep.contacts) ...[
            const SizedBox(height: 14),
            AuthButton(
              tr(context, ru: 'Уже есть аккаунт? Войти', zh: '已有账户？登录'),
              kind: AuthButtonKind.text,
              height: 42,
              fontSize: 13,
              onPressed: () => context.go('/login'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _contacts() {
    final verified = _verificationProof != null;
    final filled =
        _name.text.trim().isNotEmpty &&
        _email.text.trim().isNotEmpty &&
        _phone.value.nsn.isNotEmpty;
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            tr(context, ru: 'Контактные данные', zh: '联系方式'),
            style: authText(context, 17, 22),
          ),
          AuthField(
            controller: _name,
            label: tr(context, ru: 'Имя и фамилия', zh: '姓名'),
            hint: tr(context, ru: 'Введите имя и фамилию', zh: '输入姓名'),
            icon: 'user',
            error: _nameError,
            onChanged: (_) => setState(() => _nameError = null),
          ),
          AuthField(
            controller: _email,
            label: 'Email',
            hint: 'name@example.com',
            icon: 'mail',
            error: _emailError,
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) => setState(() => _emailError = null),
          ),
          AuthPhoneField(
            controller: _phone,
            onChanged: _changePhone,
            error: _phoneError,
            enabled: !_verifying,
          ),
          if (verified)
            AuthNotice(
              tr(context, ru: 'Телефон подтверждён', zh: '手机号码已验证'),
              detail: authMaskedPhone(_verifiedPhone!),
              icon: 'check',
              tone: AuthTone.success,
            ),
          AuthButton(
            verified
                ? tr(context, ru: 'Продолжить', zh: '继续')
                : tr(
                    context,
                    ru: 'Подтвердить телефон звонком',
                    zh: '通过拨打电话验证手机',
                  ),
            onPressed: filled ? _verifyOrContinue : null,
            icon: verified ? 'next' : 'phone',
            busy: _verifying,
          ),
        ],
      ),
    );
  }

  Widget _passwordStep() {
    void goToCodes() {
      if (_validatePassword()) _progressTo(_RegistrationStep.codes);
    }

    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            tr(context, ru: 'Придумайте пароль', zh: '设置密码'),
            style: authText(context, 17, 22),
          ),
          AuthField(
            controller: _password,
            label: tr(context, ru: 'Пароль', zh: '密码'),
            hint: '••••••••',
            icon: 'lock',
            obscure: !_showPassword,
            error: _passwordError,
            autofillHints: const [AutofillHints.newPassword],
            onChanged: (_) => setState(() => _passwordError = null),
            onShow: () => setState(() => _showPassword = !_showPassword),
          ),
          AuthField(
            controller: _confirm,
            label: tr(context, ru: 'Повторите пароль', zh: '重复密码'),
            hint: '••••••••',
            icon: 'lock',
            obscure: !_showConfirmation,
            error: _confirmError,
            onChanged: (_) => setState(() => _confirmError = null),
            onShow: () =>
                setState(() => _showConfirmation = !_showConfirmation),
            action: TextInputAction.done,
            onSubmitted: (_) => goToCodes(),
          ),
          AuthButton(
            tr(context, ru: 'Продолжить', zh: '继续'),
            onPressed: _password.text.isNotEmpty && _confirm.text.isNotEmpty
                ? goToCodes
                : null,
            icon: 'next',
          ),
        ],
      ),
    );
  }

  Widget _codes(
    RegistrationState status,
    ClientPartnerInviteState invite,
    PartnerLinkState partner,
  ) {
    final fromInvitation = invite.hasPendingInvite || partner.hasPendingToken;
    final ready = !invite.blocksRegistration;
    final optional = tr(context, ru: 'Необязательно', zh: '选填');
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 11,
        children: [
          Text(
            tr(context, ru: 'Коды и привязка', zh: '代码和绑定'),
            style: authText(context, 17, 22),
          ),
          if (fromInvitation) ...[
            AuthNotice(
              tr(context, ru: 'Регистрация по приглашению', zh: '通过邀请注册'),
              detail: tr(
                context,
                ru: 'Компания и префикс заполняются автоматически.',
                zh: '公司和客户代码前缀将自动填写。',
              ),
              icon: 'idcard',
            ),
            AuthDatumCard(
              values: [
                (
                  label: tr(context, ru: 'Компания', zh: '公司'),
                  value:
                      invite.agentName ??
                      partner.partnerName ??
                      partnerLinkAgentDomain,
                  icon: 'globe',
                ),
                if (invite.prefix != null)
                  (
                    label: tr(context, ru: 'Префикс клиента', zh: '客户代码前缀'),
                    value: invite.prefix!,
                    icon: 'idcard',
                  ),
              ],
            ),
            if (invite.phase == ClientPartnerInvitePhase.error)
              AuthButton(
                tr(context, ru: 'Повторить проверку приглашения', zh: '重新验证邀请'),
                kind: AuthButtonKind.outline,
                onPressed: () =>
                    ref.read(clientPartnerInviteProvider.notifier).validate(),
              ),
          ] else ...[
            AuthField(
              controller: _domain,
              label: tr(context, ru: 'Домен агента', zh: '代理域名'),
              hint: optional,
              icon: 'globe',
              error: _domainError,
              enabled: !status.isLoading,
              readOnly: _webDomain != null,
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {
                _domainError = null;
                _notice = null;
              }),
            ),
            AuthField(
              controller: _referral,
              label: tr(context, ru: 'Реферальный код', zh: '推荐码'),
              hint: optional,
              icon: 'gift',
              error: _referralError,
              enabled: !status.isLoading,
              onChanged: (_) => setState(() {
                _referralError = null;
                _notice = null;
              }),
            ),
          ],
          if (_notice != null)
            AuthNotice(_notice!, tone: AuthTone.error, icon: 'idcard'),
          AuthButton(
            status.isLoading
                ? tr(context, ru: 'Создаём аккаунт…', zh: '正在创建账户…')
                : tr(context, ru: 'Создать аккаунт', zh: '创建账户'),
            onPressed: ready ? _submit : null,
            busy: status.isLoading,
            icon: 'next',
          ),
        ],
      ),
    );
  }
}

class _RegisterCallSheet extends ConsumerStatefulWidget {
  const _RegisterCallSheet({required this.phone});
  final String phone;

  @override
  ConsumerState<_RegisterCallSheet> createState() => _RegisterCallSheetState();
}

class _RegisterCallSheetState extends ConsumerState<_RegisterCallSheet>
    with WidgetsBindingObserver {
  Timer? _timer;
  Timer? _poll;
  DateTime? _deadline;
  String? _token;
  String? _number;
  String? _pretty;
  String? _notice;
  bool _busy = true;
  bool _checking = false;
  bool _manual = false;
  bool _expired = false;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_request());
    });
  }

  @override
  void dispose() {
    _stopTimers();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tick();
      unawaited(_verify());
    }
  }

  void _stopTimers() {
    _timer?.cancel();
    _poll?.cancel();
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null || _token == null) return;
    final seconds = verificationSecondsLeft(deadline);
    if (seconds == 0 && !_checking) {
      _expire();
    } else if (seconds != _seconds) {
      setState(() => _seconds = seconds);
    }
  }

  void _expire() {
    _stopTimers();
    setState(() {
      _token = null;
      _expired = true;
      _notice = null;
    });
  }

  Future<void> _request() async {
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final response = await ref
          .read(apiClientProvider)
          .post<Map<String, dynamic>>(
            '/register/phone-verification/request',
            data: {'phone': widget.phone},
          );
      if (!mounted) return;
      final data = response.data;
      final token = data?['verificationToken'] as String?;
      final number = data?['callPhone'] as String?;
      if (token == null || number == null) {
        throw const FormatException('Incomplete call response');
      }
      final deadline =
          DateTime.tryParse(data?['expiresAt']?.toString() ?? '') ??
          DateTime.now().add(const Duration(minutes: 5));
      setState(() {
        _token = token;
        _number = number;
        _pretty = data?['callPhonePretty'] as String? ?? number;
        _deadline = deadline;
        _seconds = verificationSecondsLeft(deadline);
        _expired = false;
      });
      _stopTimers();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _poll = Timer.periodic(
        const Duration(seconds: 3),
        (_) => unawaited(_verify()),
      );
    } catch (error) {
      if (!mounted) return;
      setState(
        () =>
            _notice = error is DioException && error.response?.statusCode == 429
            ? tr(
                context,
                ru: 'Слишком много запросов. Попробуйте позже.',
                zh: '请求过多，请稍后重试。',
              )
            : tr(
                context,
                ru: 'Не удалось получить номер для звонка. Попробуйте ещё раз.',
                zh: '无法获取拨打号码，请重试。',
              ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verify({bool manual = false}) async {
    final token = _token;
    if (token == null || _checking) return;
    _checking = true;
    if (manual) {
      setState(() {
        _manual = true;
        _notice = null;
      });
    }
    try {
      final response = await ref
          .read(apiClientProvider)
          .post<Map<String, dynamic>>(
            '/register/phone-verification/verify',
            data: {'verificationToken': token},
          );
      if (!mounted || _token != token) return;
      final data = response.data;
      final proof = data?['phoneVerificationToken'] as String?;
      if (data?['confirmed'] == true && proof != null) {
        _stopTimers();
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, proof);
        }
      } else if (data?['expired'] == true) {
        _expire();
      } else if (manual) {
        setState(
          () => _notice = tr(
            context,
            ru: 'Звонок пока не подтверждён.',
            zh: '通话尚未确认。',
          ),
        );
      }
    } catch (_) {
      if (mounted && manual) {
        setState(
          () => _notice = tr(
            context,
            ru: 'Не удалось проверить звонок. Попробуйте ещё раз.',
            zh: '无法确认通话，请重试。',
          ),
        );
      }
    } finally {
      _checking = false;
      if (mounted && manual) setState(() => _manual = false);
    }
  }

  Future<void> _dial() async {
    final number = _number;
    if (number == null) return;
    try {
      if (await launchUrl(
        Uri(scheme: 'tel', path: '+${number.replaceAll(RegExp(r'\D'), '')}'),
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      setState(
        () => _notice = tr(
          context,
          ru: 'Наберите указанный номер в приложении «Телефон».',
          zh: '请在电话应用中手动拨打该号码。',
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasCall = _token != null;
    return AuthSheet(
      title: _expired
          ? tr(context, ru: 'Нужен новый звонок', zh: '需要重新拨打')
          : tr(context, ru: 'Подтвердить телефон', zh: '验证手机号码'),
      body: hasCall
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                AuthCallCard(
                  callNumber: _pretty!,
                  sourceNumber: authCallSource(widget.phone),
                  seconds: _seconds,
                  onCall: _dial,
                  onVerify: () => _verify(manual: true),
                  checking: _manual,
                  notice: _notice,
                ),
                AuthButton(
                  tr(context, ru: 'Изменить номер телефона', zh: '更改手机号码'),
                  kind: AuthButtonKind.text,
                  icon: 'edit',
                  height: 42,
                  fontSize: 13,
                  onPressed: () => Navigator.pop(context, ''),
                ),
              ],
            )
          : AuthNotice(
              _expired
                  ? tr(context, ru: 'Время для звонка истекло', zh: '通话验证已超时')
                  : tr(context, ru: 'Номер для звонка', zh: '拨打号码'),
              detail:
                  _notice ??
                  (_expired
                      ? tr(
                          context,
                          ru: 'Получите новый номер, чтобы подтвердить ${authCallSource(widget.phone)}.',
                          en: 'Get a new number to confirm ${authCallSource(widget.phone)}.',
                          be: 'Атрымаеце новы нумар, каб пацвердзіць ${authCallSource(widget.phone)}.',
                          zh: '获取新号码以验证 ${authCallSource(widget.phone)}。',
                        )
                      : tr(
                          context,
                          ru: 'Получаем номер для звонка…',
                          zh: '正在获取拨打号码…',
                        )),
              tone: _expired ? AuthTone.warning : AuthTone.info,
            ),
      footer: !hasCall
          ? AuthButton(
              tr(context, ru: 'Получить новый номер', zh: '获取新号码'),
              onPressed: _request,
              busy: _busy,
              icon: 'phone',
            )
          : null,
    );
  }
}
