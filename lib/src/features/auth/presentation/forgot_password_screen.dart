import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_client.dart';
import '../../../core/services/agent_domain_resolver.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/phone_input_field.dart';
import '../../../core/utils/locale_text.dart';
import '../data/auth_input_safety.dart';
import 'auth_pixso.dart';
import 'login_screen.dart';

enum _ResetStep { phone, call, accounts, password, success }

class _RecoveryAccount {
  const _RecoveryAccount({required this.id, this.code, this.domain});
  final int id;
  final String? code;
  final String? domain;
}

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen>
    with WidgetsBindingObserver {
  late final String? _webDomain;
  final _phone = PhoneController(
    initialValue: const PhoneNumber(isoCode: IsoCode.RU, nsn: ''),
  );
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  _ResetStep _step = _ResetStep.phone;
  String? _source;
  String? _requestId;
  String? _callNumber;
  String? _callNumberPretty;
  DateTime? _deadline;
  String? _phoneError;
  String? _passwordError;
  String? _confirmationError;
  String? _notice;
  List<_RecoveryAccount>? _accounts;
  _RecoveryAccount? _selected;
  Timer? _timer;
  Timer? _poll;
  bool _busy = false;
  bool _verifying = false;
  bool _manualVerification = false;
  bool _callExpired = false;
  bool _confirmationExpired = false;
  bool _showPassword = false;
  bool _showConfirmation = false;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    _webDomain = kIsWeb ? ref.read(currentAgentDomainProvider) : null;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimers();
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _step == _ResetStep.call) {
      _tick();
      unawaited(_verify());
    }
  }

  Future<Map<String, dynamic>> _post(
    String action,
    Map<String, dynamic> data,
  ) async {
    final response = await ref
        .read(apiClientProvider)
        .post<Map<String, dynamic>>(
          '/password-reset/phone/$action',
          data: data,
        );
    return response.data ??
        (throw const FormatException('Empty recovery response'));
  }

  Future<void> _request() async {
    if (_busy) return;
    final number = PhoneInputField.internationalValue(_phone.value);
    if (number == null) {
      setState(
        () => _phoneError = tr(
          context,
          ru: 'Проверьте номер и код страны.',
          zh: '请检查号码和国家区号。',
        ),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    _stopTimers();
    setState(() {
      _busy = true;
      _source = number;
      _notice = null;
      _phoneError = null;
    });
    try {
      final data = await _post('request', {'phone': number});
      if (!mounted || _source != number) return;
      final id = data['requestId'] as String?;
      final call = data['callPhone'] as String?;
      final deadline = DateTime.tryParse(data['expiresAt']?.toString() ?? '');
      if (id == null || call == null || deadline == null) {
        throw const FormatException('Incomplete recovery response');
      }
      setState(() {
        _requestId = id;
        _callNumber = call;
        _callNumberPretty = data['callPhonePretty'] as String? ?? call;
        _deadline = deadline;
        _seconds = verificationSecondsLeft(deadline);
        _step = _ResetStep.call;
        _callExpired = false;
        _confirmationExpired = false;
      });
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _poll = Timer.periodic(
        const Duration(seconds: 3),
        (_) => unawaited(_verify()),
      );
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _notice = _errorCode(error) == 'RECOVERY_RATE_LIMIT'
            ? tr(
                context,
                ru: 'Слишком много звонков. Попробуйте позже.',
                zh: '通话请求过多，请稍后重试。',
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

  void _stopTimers() {
    _timer?.cancel();
    _poll?.cancel();
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null || _callExpired) return;
    final seconds = verificationSecondsLeft(deadline);
    if (seconds == 0 && !_verifying) {
      _expireCall();
    } else if (seconds != _seconds) {
      setState(() => _seconds = seconds);
    }
  }

  void _expireCall() {
    _stopTimers();
    setState(() {
      _callExpired = true;
      _requestId = null;
      _notice = null;
    });
  }

  String? _errorCode(Object error) {
    if (error is! DioException) return null;
    final body = error.response?.data;
    return body is Map ? body['code'] as String? : null;
  }

  Future<void> _verify({bool manual = false}) async {
    final id = _requestId;
    if (id == null || _verifying || _step != _ResetStep.call) return;
    _verifying = true;
    if (manual) {
      setState(() {
        _manualVerification = true;
        _notice = null;
      });
    }
    try {
      final data = await _post('verify', {'requestId': id});
      if (!mounted || _requestId != id) return;
      if (data['confirmed'] == true) {
        _stopTimers();
        setState(() {
          _step = _ResetStep.accounts;
          _notice = null;
          _accounts = null;
        });
        await _loadAccounts();
      } else if (manual) {
        setState(
          () => _notice = tr(
            context,
            ru: 'Звонок пока не подтверждён.',
            zh: '通话尚未确认。',
          ),
        );
      }
    } catch (error) {
      if (!mounted || _requestId != id) return;
      if (_errorCode(error) == 'RECOVERY_EXPIRED') {
        _expireCall();
      } else if (manual) {
        setState(
          () => _notice = tr(
            context,
            ru: 'Не удалось проверить звонок. Попробуйте ещё раз.',
            zh: '无法确认通话，请重试。',
          ),
        );
      }
    } finally {
      _verifying = false;
      if (mounted && manual) setState(() => _manualVerification = false);
    }
  }

  Future<void> _loadAccounts() async {
    final id = _requestId;
    if (_busy || id == null) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final data = await _post('accounts', {'requestId': id});
      if (!mounted || _requestId != id) return;
      final rows = (data['accounts'] as List).map((account) {
        final row = account as Map;
        return _RecoveryAccount(
          id: row['id'] as int,
          code: row['code'] as String?,
          domain: row['domain'] as String?,
        );
      }).toList();
      final domainMatches = _webDomain == null
          ? const <_RecoveryAccount>[]
          : rows
                .where((row) => row.domain?.trim().toLowerCase() == _webDomain)
                .toList();
      setState(() {
        _accounts = rows;
        _selected = rows.length == 1
            ? rows.single
            : domainMatches.length == 1
            ? domainMatches.single
            : null;
      });
    } catch (error) {
      if (!mounted || _requestId != id) return;
      if (_errorCode(error) == 'RECOVERY_EXPIRED') {
        setState(() => _confirmationExpired = true);
      } else {
        setState(
          () => _notice = tr(
            context,
            ru: 'Попробуйте ещё раз. Телефон уже подтверждён.',
            zh: '请重试，手机号码已验证。',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dial() async {
    final number = _callNumber;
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

  void _editPhone() {
    _stopTimers();
    FocusScope.of(context).unfocus();
    _password.clear();
    _confirm.clear();
    setState(() {
      _step = _ResetStep.phone;
      _source = null;
      _requestId = null;
      _notice = null;
      _phoneError = null;
      _passwordError = null;
      _confirmationError = null;
      _accounts = null;
      _selected = null;
      _callExpired = false;
      _confirmationExpired = false;
    });
  }

  void _back() {
    if (_busy) return;
    switch (_step) {
      case _ResetStep.phone:
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/login');
        }
      case _ResetStep.password:
        _password.clear();
        _confirm.clear();
        setState(() {
          _step = _ResetStep.accounts;
          _notice = null;
          _passwordError = null;
          _confirmationError = null;
        });
      case _ResetStep.call:
      case _ResetStep.accounts:
        _editPhone();
      case _ResetStep.success:
        _goToLogin();
    }
  }

  void _goToLogin() {
    final account = _selected;
    context.go(
      '/login',
      extra: AuthLoginPrefill(
        scope: account?.code ?? account?.domain,
        phone: _source ?? '',
      ),
    );
  }

  Future<void> _save() async {
    final account = _selected;
    final id = _requestId;
    if (_busy || account == null || id == null) return;
    final password = _password.text;
    final invalidLength =
        password.length < 6 || utf8.encode(password).length > 72;
    final mismatch = password != _confirm.text;
    if (invalidLength || mismatch) {
      setState(() {
        _passwordError = invalidLength
            ? tr(
                context,
                ru: 'Введите пароль от 6 символов и не длиннее 72 байт.',
                zh: '密码至少为 6 个字符，且不超过 72 字节。',
              )
            : null;
        _confirmationError = mismatch
            ? tr(context, ru: 'Пароли не совпадают.', zh: '两次输入的密码不一致。')
            : null;
      });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final data = await _post('complete', {
        'requestId': id,
        'accountId': account.id,
        'newPassword': password,
      });
      if (!mounted || _requestId != id) return;
      if (data['success'] != true) {
        throw const FormatException('Invalid recovery result');
      }
      _password.clear();
      _confirm.clear();
      setState(() => _step = _ResetStep.success);
    } catch (error) {
      if (!mounted || _requestId != id) return;
      final code = _errorCode(error);
      if (code == 'RECOVERY_EXPIRED' || code == 'RECOVERY_USED') {
        setState(() => _confirmationExpired = true);
      } else if (code == 'RECOVERY_ACCOUNT_CHANGED') {
        setState(() {
          _step = _ResetStep.accounts;
          _accounts = null;
          _selected = null;
          _notice = tr(
            context,
            ru: 'Список аккаунтов изменился. Загрузите его снова.',
            zh: '账户列表已改变，请重新加载。',
          );
        });
      } else {
        setState(() => _busy = false);
        await showAuthSheet<void>(
          context,
          (sheetContext) => AuthSheet(
            title: tr(
              sheetContext,
              ru: 'Пароль пока не обновлён',
              zh: '密码尚未更新',
            ),
            body: AuthNotice(
              tr(sheetContext, ru: 'Не удалось сохранить пароль', zh: '无法保存密码'),
              detail: tr(
                sheetContext,
                ru: 'Проверьте сеть и попробуйте ещё раз.',
                zh: '请检查网络后重试。',
              ),
              tone: AuthTone.error,
              icon: 'key',
            ),
            footer: AuthButton(
              tr(sheetContext, ru: 'Вернуться к паролю', zh: '返回密码'),
              onPressed: () => Navigator.pop(sheetContext),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final success = _step == _ResetStep.success;
    return AuthPage(
      children: [
        AuthHeading(
          title: success
              ? tr(context, ru: 'Пароль обновлён', zh: '密码已更新')
              : tr(context, ru: 'Восстановление пароля', zh: '找回密码'),
          icon: success ? 'check' : 'key',
          onBack: success ? null : _back,
        ),
        const SizedBox(height: 14),
        if (!success) ...[
          AuthSteps(
            current: _step.index,
            labels: [
              tr(context, ru: 'Телефон', zh: '手机'),
              tr(context, ru: 'Звонок', zh: '通话'),
              tr(context, ru: 'Аккаунт', zh: '账户'),
              tr(context, ru: 'Пароль', zh: '密码'),
            ],
          ),
          const SizedBox(height: 14),
        ],
        if (_confirmationExpired) ...[
          AuthNotice(
            tr(context, ru: 'Подтверждение истекло', zh: '验证已过期'),
            detail: tr(
              context,
              ru: 'Подтвердите телефон снова, чтобы продолжить.',
              zh: '请重新验证手机才能继续。',
            ),
            tone: AuthTone.warning,
          ),
          const SizedBox(height: 14),
          AuthButton(
            tr(context, ru: 'Подтвердить телефон снова', zh: '重新验证手机'),
            onPressed: _editPhone,
          ),
        ] else
          ...switch (_step) {
            _ResetStep.phone => [_phoneStep()],
            _ResetStep.call => _callStep(),
            _ResetStep.accounts => _accountsStep(),
            _ResetStep.password => _passwordStep(),
            _ResetStep.success => [_success()],
          },
      ],
    );
  }

  Widget _phoneStep() {
    final filled = _phone.value.nsn.trim().isNotEmpty;
    final palette = AuthPalette.of(context);
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            tr(context, ru: 'Введите номер телефона', zh: '请输入手机号码'),
            style: authText(context, 17, 22),
          ),
          Text(
            tr(
              context,
              ru: 'После звонка покажем аккаунты, привязанные к этому номеру.',
              zh: '电话验证后将显示绑定此号码的账户。',
            ),
            style: authText(
              context,
              14,
              19,
              weight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          if (_webDomain case final domain?)
            AuthDatumCard(
              values: [
                (
                  label: tr(context, ru: 'Домен партнёра', zh: '合作伙伴域名'),
                  value: domain,
                  icon: 'globe',
                ),
              ],
            ),
          AuthPhoneField(
            controller: _phone,
            error: _phoneError,
            enabled: !_busy,
            onChanged: (_) => setState(() {
              _phoneError = null;
              _notice = null;
            }),
          ),
          if (_notice != null) AuthNotice(_notice!, tone: AuthTone.error),
          AuthButton(
            tr(context, ru: 'Получить номер для звонка', zh: '获取拨打号码'),
            icon: 'next',
            busy: _busy,
            onPressed: filled ? _request : null,
          ),
        ],
      ),
    );
  }

  List<Widget> _callStep() => [
    if (_callExpired) ...[
      AuthNotice(
        tr(context, ru: 'Время для звонка истекло', zh: '通话验证已超时'),
        detail: tr(
          context,
          ru: 'Получите новый номер для подтверждения.',
          zh: '请获取新的验证号码。',
        ),
        tone: AuthTone.warning,
      ),
      const SizedBox(height: 14),
      if (_notice != null) ...[
        AuthNotice(_notice!, tone: AuthTone.error),
        const SizedBox(height: 12),
      ],
      AuthButton(
        tr(context, ru: 'Получить новый номер', zh: '获取新号码'),
        onPressed: _request,
        busy: _busy,
      ),
    ] else
      AuthCallCard(
        callNumber: _callNumberPretty!,
        sourceNumber: authCallSource(_source!),
        seconds: _seconds,
        onCall: _dial,
        onVerify: () => _verify(manual: true),
        checking: _manualVerification,
        notice: _notice,
      ),
    const SizedBox(height: 14),
    AuthButton(
      tr(context, ru: 'Изменить номер телефона', zh: '更改手机号码'),
      icon: 'edit',
      kind: AuthButtonKind.text,
      height: 42,
      fontSize: 13,
      onPressed: _busy ? null : _editPhone,
    ),
  ];

  Future<void> _openSupport() async {
    try {
      if (await launchUrl(
        Uri.https('t.me', '/twoa_manager'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          tr(
            context,
            ru: 'Не удалось открыть поддержку. Напишите @twoa_manager.',
            zh: '无法打开支持，请联系 @twoa_manager。',
          ),
        ),
      ),
    );
  }

  List<Widget> _accountsStep() {
    final rows = _accounts;
    final palette = AuthPalette.of(context);
    return [
      AuthNotice(
        tr(context, ru: 'Телефон подтверждён', zh: '手机号码已验证'),
        detail: authMaskedPhone(_source!),
        icon: 'check',
        tone: AuthTone.success,
      ),
      const SizedBox(height: 14),
      if (_busy && rows == null)
        AppSkeleton(
          kind: SkeletonKind.row,
          count: 2,
          label: tr(context, ru: 'Загружаем аккаунты', zh: '正在加载账户'),
        )
      else if (_notice != null) ...[
        AuthNotice(
          tr(context, ru: 'Не удалось загрузить аккаунты', zh: '无法加载账户'),
          detail: _notice,
          tone: AuthTone.error,
          icon: 'warn',
        ),
        const SizedBox(height: 14),
        AuthButton(
          tr(context, ru: 'Повторить', zh: '重试'),
          kind: AuthButtonKind.outline,
          icon: 'retry',
          onPressed: _loadAccounts,
        ),
      ] else if (rows == null || rows.isEmpty) ...[
        AuthNotice(
          tr(context, ru: 'Связанных аккаунтов нет', zh: '没有关联账户'),
          detail: tr(
            context,
            ru: 'Проверьте, какой номер привязан к вашему аккаунту.',
            zh: '请检查账户绑定的号码。',
          ),
          icon: 'idcard',
        ),
        const SizedBox(height: 14),
        AuthButton(
          tr(context, ru: 'Ввести другой номер', zh: '输入其他号码'),
          onPressed: _editPhone,
        ),
        const SizedBox(height: 14),
        AuthButton(
          tr(context, ru: 'Связаться с поддержкой', zh: '联系支持'),
          kind: AuthButtonKind.text,
          height: 42,
          fontSize: 13,
          icon: 'help',
          onPressed: _openSupport,
        ),
      ] else ...[
        Text(
          tr(context, ru: 'Выберите аккаунт', zh: '选择账户'),
          style: authText(context, 17, 22),
        ),
        const SizedBox(height: 14),
        Text(
          tr(
            context,
            ru: 'Сверьте код клиента и домен партнёра.',
            zh: '请核对客户代码和合作伙伴域名。',
          ),
          style: authText(
            context,
            14,
            19,
            weight: FontWeight.w600,
            color: palette.muted,
          ),
        ),
        const SizedBox(height: 14),
        _accountChoices(rows, palette),
        const SizedBox(height: 14),
        AuthButton(
          tr(context, ru: 'Продолжить', zh: '继续'),
          icon: 'next',
          onPressed: _selected == null
              ? null
              : () => setState(() => _step = _ResetStep.password),
        ),
      ],
    ];
  }

  Widget _accountChoices(List<_RecoveryAccount> rows, AuthPalette palette) {
    final choices = Column(
      spacing: palette.bubble ? 6 : 0,
      children: [
        for (final (index, account) in rows.indexed) ...[
          if (index > 0 && !palette.bubble)
            Divider(height: 1, thickness: 1, color: palette.border),
          _accountRow(
            account,
            selected: _selected?.id == account.id,
            onTap: () => setState(() => _selected = account),
          ),
        ],
      ],
    );
    return palette.bubble
        ? choices
        : AuthCard(padding: EdgeInsets.zero, child: choices);
  }

  Widget _accountRow(
    _RecoveryAccount account, {
    bool selected = false,
    VoidCallback? onTap,
  }) {
    final palette = AuthPalette.of(context);
    final row = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: 12,
        vertical: onTap == null ? 18.5 : 10,
      ),
      child: Row(
        spacing: 9,
        children: [
          AuthBadge(
            'idcard',
            size: 32,
            iconSize: 20,
            radius: 9,
            fill: selected
                ? palette.surface
                : (palette.bubble ? palette.subdued : palette.inset),
            color: palette.bubble ? palette.accentInk : palette.ink,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  account.code ??
                      tr(
                        context,
                        ru: 'Аккаунт №${account.id}',
                        en: 'Account №${account.id}',
                        be: 'Акаўнт №${account.id}',
                        zh: '账户 ${account.id}',
                      ),
                  style: authText(context, 16, 21),
                ),
                if (account.domain != null)
                  Text(
                    account.domain!,
                    style: authText(
                      context,
                      13,
                      17,
                      weight: FontWeight.w600,
                      color: palette.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (onTap != null)
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? palette.accent : palette.surface,
                border: Border.all(
                  color: selected ? palette.accent : palette.border,
                ),
              ),
              child: selected
                  ? Center(
                      child: AuthGlyph(
                        'check',
                        size: 13,
                        color: palette.onAccent,
                      ),
                    )
                  : null,
            ),
        ],
      ),
    );
    if (onTap == null) return row;
    final choice = Semantics(
      button: true,
      selected: selected,
      child: Ink(
        color: selected ? palette.inset : palette.surface,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: palette.bubble ? 57 : 63),
            child: row,
          ),
        ),
      ),
    );
    if (!palette.bubble) return choice;
    return Material(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: choice,
    );
  }

  List<Widget> _passwordStep() => [
    Text(
      tr(context, ru: 'Пароль для аккаунта', zh: '此账户的新密码'),
      style: authText(context, 17, 22),
    ),
    const SizedBox(height: 6),
    AuthCard(padding: EdgeInsets.zero, child: _accountRow(_selected!)),
    const SizedBox(height: 6),
    AuthButton(
      tr(context, ru: 'Выбрать другой аккаунт', zh: '选择其他账户'),
      kind: AuthButtonKind.text,
      icon: 'edit',
      height: 42,
      fontSize: 13,
      onPressed: _busy ? null : _back,
    ),
    const SizedBox(height: 14),
    AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 11,
        children: [
          AuthField(
            controller: _password,
            label: tr(context, ru: 'Новый пароль', zh: '新密码'),
            hint: '••••••••',
            icon: 'lock',
            obscure: !_showPassword,
            error: _passwordError,
            enabled: !_busy,
            onChanged: (_) => setState(() => _passwordError = null),
            onShow: () => setState(() => _showPassword = !_showPassword),
          ),
          AuthField(
            controller: _confirm,
            label: tr(context, ru: 'Повторите пароль', zh: '重复密码'),
            hint: '••••••••',
            icon: 'lock',
            obscure: !_showConfirmation,
            error: _confirmationError,
            enabled: !_busy,
            onChanged: (_) => setState(() => _confirmationError = null),
            onShow: () =>
                setState(() => _showConfirmation = !_showConfirmation),
            action: TextInputAction.done,
            onSubmitted: (_) => _save(),
          ),
          AuthButton(
            tr(context, ru: 'Обновить пароль', zh: '更新密码'),
            icon: 'check',
            busy: _busy,
            onPressed: _password.text.isEmpty || _confirm.text.isEmpty
                ? null
                : _save,
          ),
        ],
      ),
    ),
  ];

  Widget _success() => AuthCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          tr(
            context,
            ru: 'Войдите в этот аккаунт с новым паролем.',
            zh: '请使用新密码登录此账户。',
          ),
          style: authText(
            context,
            14,
            19,
            weight: FontWeight.w600,
            color: AuthPalette.of(context).muted,
          ),
        ),
        AuthCard(padding: EdgeInsets.zero, child: _accountRow(_selected!)),
        AuthButton(
          tr(context, ru: 'Перейти ко входу', zh: '前往登录'),
          onPressed: _goToLogin,
          icon: 'next',
        ),
      ],
    ),
  );
}
