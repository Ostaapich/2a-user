import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/agent_domain_resolver.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/auth_input_safety.dart';
import '../data/auth_provider.dart';
import '../data/client_partner_invite_provider.dart';
import '../data/partner_link_provider.dart';
import '../data/passkey_auth_service.dart';
import 'auth_pixso.dart';
import 'auth_public_tariffs.dart';

class AuthLoginPrefill {
  const AuthLoginPrefill({this.scope, this.phone, this.invitationDomain});
  final String? scope;
  final String? phone;
  final String? invitationDomain;
}

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({
    super.key,
    this.recoveredScope,
    this.recoveredPhone,
    this.invitationDomain,
  });

  final String? recoveredScope;
  final String? recoveredPhone;
  final String? invitationDomain;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final String? _webDomain;
  final _domainCtrl = TextEditingController();
  final _loginCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _busy = false;
  bool _passkeyAvailable = false;
  bool _passkeyAvailabilityChecked = false;
  String? _failure;
  bool _scopeInvalid = false;

  bool get _supportsQuickLoginSurface =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  void initState() {
    super.initState();
    AnalyticsService.trackFunnel(WorkflowAction.login, WorkflowStage.viewed);
    _webDomain = kIsWeb ? ref.read(currentAgentDomainProvider) : null;
    _domainCtrl.text = widget.recoveredScope ?? _webDomain ?? '';
    _loginCtrl.text = widget.recoveredPhone ?? '';
    if (_domainCtrl.text.isEmpty) unawaited(_restoreLastCompany());
    if (_supportsQuickLoginSurface) unawaited(_loadPasskeyAvailability());
  }

  @override
  void didUpdateWidget(covariant LoginScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recoveredScope != oldWidget.recoveredScope &&
        widget.recoveredScope != null) {
      _domainCtrl.text = widget.recoveredScope!;
    }
    if (widget.recoveredPhone != oldWidget.recoveredPhone &&
        widget.recoveredPhone != null) {
      _loginCtrl.text = widget.recoveredPhone!;
    }
  }

  Future<void> _restoreLastCompany() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted || _domainCtrl.text.isNotEmpty) return;
    setState(
      () => _domainCtrl.text = prefs.getString('last_company_domain') ?? '',
    );
  }

  Future<void> _loadPasskeyAvailability() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    final available = await ref.read(passkeyAuthServiceProvider).isAvailable();
    if (!mounted) return;
    setState(() {
      _passkeyAvailable = available;
      _passkeyAvailabilityChecked = true;
    });
  }

  @override
  void dispose() {
    _domainCtrl.dispose();
    _loginCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  String? _invitedDomain(
    PartnerLinkState link,
    ClientPartnerInviteState invite,
  ) {
    if (widget.recoveredPhone != null) return null;
    if (widget.invitationDomain != null) return widget.invitationDomain;
    if (link.hasPendingToken) return partnerLinkAgentDomain;
    return invite.isValidated ? invite.agentDomain : null;
  }

  Future<void> _loginWithPassword(String scope) async {
    if (_busy ||
        scope.isEmpty ||
        _loginCtrl.text.trim().isEmpty ||
        _passwordCtrl.text.isEmpty) {
      return;
    }
    if (!isAuthClientCode(scope) && !isAuthCabinetDomain(scope)) {
      setState(() => _scopeInvalid = true);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _failure = null;
      _scopeInvalid = false;
    });

    try {
      final success = await ref
          .read(authProvider.notifier)
          .login(
            email: _loginCtrl.text.trim(),
            domain: scope,
            password: _passwordCtrl.text,
            beforeComplete: _maybeOfferPasskeyEnrollment,
          );
      if (!mounted) return;
      final state = ref.read(authProvider);
      setState(() => _busy = false);
      if (success) {
        TextInput.finishAutofillContext();
        return;
      }
      final challenge = state.loginVerificationChallenge;
      if (challenge != null) {
        await showAuthSheet<bool>(
          context,
          (_) => _LoginVerificationSheet(challenge),
        );
        return;
      }
      setState(() {
        _scopeInvalid =
            state.loginFailureCode == 'INVALID_CABINET_DOMAIN' ||
            state.loginFailureCode == 'INVALID_CLIENT_CODE';
        if (!_scopeInvalid) _failure = state.loginFailureCode ?? 'LOGIN_FAILED';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = 'LOGIN_FAILED';
      });
    }
  }

  Future<void> _loginWithPasskey() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    var success = false;
    try {
      final service = ref.read(passkeyAuthServiceProvider);
      final available = await service.isAvailable();
      if (!mounted) return;
      if (!available) {
        setState(() => _busy = false);
        await _showBiometricsUnavailable();
        return;
      }
      final result = await service.authenticate();
      if (!mounted) return;
      success = await ref
          .read(authProvider.notifier)
          .loginWithData(token: result.token, userData: result.userData);
    } catch (_) {
      // Fall back to the explicit password form on the same page.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted || success) return;
    final retry = await showAuthSheet<bool>(
      context,
      (sheetContext) => AuthSheet(
        title: tr(sheetContext, ru: 'Быстрый вход не прошёл', zh: '快速登录失败'),
        body: Text(
          tr(
            sheetContext,
            ru: 'Попробуйте ещё раз или войдите с паролем.',
            zh: '请重试或使用密码登录。',
          ),
          style: authText(
            sheetContext,
            14,
            20,
            weight: FontWeight.w600,
            color: AuthPalette.of(sheetContext).muted,
          ),
        ),
        footer: Row(
          spacing: 8,
          children: [
            SizedBox(
              width: 100,
              child: AuthButton(
                tr(sheetContext, ru: 'Пароль', zh: '密码'),
                kind: AuthButtonKind.outline,
                onPressed: () => Navigator.pop(sheetContext, false),
              ),
            ),
            Expanded(
              child: AuthButton(
                tr(sheetContext, ru: 'Повторить', zh: '重试'),
                onPressed: () => Navigator.pop(sheetContext, true),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (retry == true) {
      unawaited(_loginWithPasskey());
    } else if (retry == false) {
      _passwordFocus.requestFocus();
    }
  }

  Future<void> _showBiometricsUnavailable() async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final usePassword = await showAuthSheet<bool>(
      context,
      (sheetContext) => AuthSheet(
        title: tr(sheetContext, ru: 'Быстрый вход недоступен', zh: '快速登录不可用'),
        body: AuthNotice(
          ios
              ? tr(
                  sheetContext,
                  ru: 'Настройте Face ID или Touch ID на устройстве.',
                  zh: '请在设备上设置面容 ID 或触控 ID。',
                )
              : tr(
                  sheetContext,
                  ru: 'Настройте отпечаток пальца на устройстве.',
                  zh: '请在设备上设置指纹。',
                ),
          detail: tr(
            sheetContext,
            ru: 'После входа с паролем быстрый вход можно включить в профиле, в разделе «Безопасность».',
            zh: '使用密码登录后，可以在个人资料的「安全」中启用快速登录。',
          ),
          icon: 'fingerprint',
        ),
        footer: AuthButton(
          tr(sheetContext, ru: 'Войти с паролем', zh: '使用密码登录'),
          onPressed: () => Navigator.pop(sheetContext, true),
        ),
      ),
    );
    if (mounted && usePassword == true) _passwordFocus.requestFocus();
  }

  Future<void> _maybeOfferPasskeyEnrollment(Map<String, dynamic> user) async {
    if (!mounted || kIsWeb) return;
    final service = ref.read(passkeyAuthServiceProvider);
    final available =
        _passkeyAvailabilityChecked && _passkeyAvailable ||
        (!_passkeyAvailabilityChecked && await service.isAvailable());
    if (!mounted || !available) return;
    final id = user['id'] ?? user['clientId'];
    if (id is! int) return;
    final prefs = await SharedPreferences.getInstance();
    final key = 'passkey_prompt_dismissed_v1_${user['agentId'] ?? 'agent'}_$id';
    if (!mounted || prefs.getBool(key) == true) return;
    final status = await service.getCurrentUserPasskeyStatus();
    if (!mounted || status.enabled) return;
    final offer = await showAuthSheet<bool>(
      context,
      (sheetContext) => AuthSheet(
        title: tr(sheetContext, ru: 'Включить быстрый вход?', zh: '启用快速登录？'),
        body: AuthNotice(
          tr(sheetContext, ru: 'Быстрый вход доступен', zh: '可以快速登录'),
          detail: tr(
            sheetContext,
            ru: 'Используйте разблокировку устройства при следующем входе.',
            zh: '下次可通过设备解锁登录。',
          ),
          icon: 'fingerprint',
        ),
        footer: Row(
          spacing: 8,
          children: [
            SizedBox(
              width: 100,
              child: AuthButton(
                tr(sheetContext, ru: 'Не сейчас', zh: '暂不'),
                kind: AuthButtonKind.outline,
                onPressed: () => Navigator.pop(sheetContext, false),
              ),
            ),
            Expanded(
              child: AuthButton(
                tr(sheetContext, ru: 'Включить', zh: '启用'),
                onPressed: () => Navigator.pop(sheetContext, true),
              ),
            ),
          ],
        ),
      ),
    );
    if (offer == true) {
      try {
        await service.registerCurrentUserPasskey();
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                tr(
                  context,
                  ru: 'Не удалось включить быстрый вход. Попробуйте в настройках безопасности.',
                  zh: '无法启用快速登录，请在安全设置中重试。',
                ),
              ),
            ),
          );
        }
      }
    } else if (offer == false) {
      await prefs.setBool(key, true);
    }
  }

  void _changed(String _) => setState(() {
    _scopeInvalid = false;
    _failure = null;
  });

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final link = ref.watch(partnerLinkProvider);
    final invite = ref.watch(clientPartnerInviteProvider);
    final invitedDomain = _invitedDomain(link, invite);
    final fixedScope =
        invitedDomain ??
        (_webDomain == null ? null : widget.recoveredScope ?? _webDomain);
    final scope = fixedScope ?? _domainCtrl.text.trim();
    if (fixedScope != null && _domainCtrl.text != fixedScope) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _domainCtrl.text != fixedScope) {
          _domainCtrl.text = fixedScope;
        }
      });
    }
    final ready =
        !_busy &&
        scope.isNotEmpty &&
        _loginCtrl.text.trim().isNotEmpty &&
        _passwordCtrl.text.isNotEmpty;
    final noConnection = _failure == 'NO_CONNECTION';
    final unavailable = _failure == 'LOGIN_UNAVAILABLE';
    final scopeError = _scopeInvalid
        ? (scope.contains('.') || scope.contains('://')
              ? tr(
                  context,
                  ru: 'Проверьте написание домена. Пример: cargo.example.',
                  zh: '请检查域名，例如 cargo.example。',
                )
              : tr(
                  context,
                  ru: 'Проверьте код клиента, например DEMO-01.',
                  zh: '请检查客户代码，例如 DEMO-01。',
                ))
        : null;
    return AutofillGroup(
      onDisposeAction: AutofillContextAction.cancel,
      child: AuthPage(
        top: 24,
        children: [
          const _LoginHeading(),
          const SizedBox(height: 12),
          const AuthPublicTariffs(),
          const SizedBox(height: 10),
          const AuthCapabilities(),
          const SizedBox(height: 10),
          AuthCard(
            padding: EdgeInsets.symmetric(
              horizontal: palette.bubble ? 16 : 12,
              vertical: 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(context, ru: 'Вход в личный кабинет', zh: '登录个人中心'),
                  style: authText(context, 18, 23),
                ),
                const SizedBox(height: 8),
                if (invitedDomain != null) ...[
                  AuthNotice(
                    tr(
                      context,
                      ru: 'Вход по приглашению партнёра',
                      zh: '通过合作伙伴邀请登录',
                    ),
                    icon: 'globe',
                  ),
                  const SizedBox(height: 8),
                ],
                AuthField(
                  controller: _domainCtrl,
                  label: tr(
                    context,
                    ru: 'Домен партнёра или код клиента',
                    zh: '合作伙伴域名或客户代码',
                  ),
                  hint: tr(
                    context,
                    ru: 'cargo.example или DEMO-01',
                    zh: 'cargo.example 或 DEMO-01',
                  ),
                  icon: 'idcard',
                  readOnly: fixedScope != null,
                  error: scopeError,
                  onChanged: _changed,
                ),
                const SizedBox(height: 8),
                AuthField(
                  key: const ValueKey('password-login-identifier'),
                  controller: _loginCtrl,
                  label: tr(context, ru: 'Email или телефон', zh: '邮箱或手机号'),
                  hint: tr(
                    context,
                    ru: 'Email или номер телефона',
                    zh: '邮箱或手机号码',
                  ),
                  icon: 'user',
                  autofillHints: const [AutofillHints.username],
                  keyboardType: TextInputType.emailAddress,
                  onChanged: _changed,
                ),
                const SizedBox(height: 8),
                AuthField(
                  controller: _passwordCtrl,
                  focusNode: _passwordFocus,
                  label: tr(context, ru: 'Пароль', zh: '密码'),
                  hint: tr(context, ru: 'Введите пароль', zh: '输入密码'),
                  icon: 'lock',
                  obscure: _obscure,
                  onShow: () => setState(() => _obscure = !_obscure),
                  autofillHints: const [AutofillHints.password],
                  onChanged: _changed,
                  onSubmitted: ready ? (_) => _loginWithPassword(scope) : null,
                  action: TextInputAction.go,
                ),
                if (_failure != null) ...[
                  const SizedBox(height: 8),
                  AuthNotice(
                    noConnection
                        ? tr(context, ru: 'Нет подключения', zh: '网络未连接')
                        : tr(context, ru: 'Войти не удалось', zh: '登录失败'),
                    detail: noConnection
                        ? tr(
                            context,
                            ru: 'Проверьте интернет и попробуйте ещё раз.',
                            zh: '请检查网络后重试。',
                          )
                        : unavailable
                        ? tr(
                            context,
                            ru: 'Вход временно недоступен. Попробуйте позже.',
                            zh: '暂时无法登录，请稍后重试。',
                          )
                        : tr(
                            context,
                            ru: 'Проверьте данные аккаунта и пароль.',
                            zh: '请检查账户信息和密码。',
                          ),
                    tone: AuthTone.error,
                    icon: 'lock',
                  ),
                ],
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: AuthButton(
                    tr(context, ru: 'Забыли пароль?', zh: '忘记密码？'),
                    kind: AuthButtonKind.text,
                    height: 34,
                    fontSize: 14,
                    onPressed: _busy
                        ? null
                        : () => context.push('/forgot-password'),
                  ),
                ),
                const SizedBox(height: 8),
                if (_supportsQuickLoginSurface && invitedDomain == null) ...[
                  AuthButton(
                    defaultTargetPlatform == TargetPlatform.iOS
                        ? tr(
                            context,
                            ru: 'Быстрый вход · Face ID / Touch ID',
                            zh: '快速登录 · 面容 ID / 触控 ID',
                          )
                        : tr(
                            context,
                            ru: 'Быстрый вход · Отпечаток',
                            zh: '快速登录 · 指纹',
                          ),
                    kind: AuthButtonKind.outline,
                    icon: 'fingerprint',
                    onPressed: _busy ? null : _loginWithPasskey,
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: AuthButton(
                        tr(context, ru: 'Создать аккаунт', zh: '创建账户'),
                        kind: AuthButtonKind.outline,
                        outlineFill: palette.bubble ? palette.subdued : null,
                        height: 48,
                        fontSize: 14,
                        onPressed: _busy
                            ? null
                            : () => context.push('/register'),
                      ),
                    ),
                    Expanded(
                      child: AuthButton(
                        tr(context, ru: 'Войти', zh: '登录'),
                        height: 48,
                        fontSize: 14,
                        busy: _busy,
                        onPressed: ready
                            ? () => _loginWithPassword(scope)
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginHeading extends StatelessWidget {
  const _LoginHeading();

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final heading = Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            tr(context, ru: 'Доставка товаров\nиз Китая', zh: '中国商品\n跨境运输'),
            style: authText(
              context,
              palette.bubble ? 24 : 26,
              palette.bubble ? 25 : 32,
              color: palette.bubble ? Colors.white : null,
            ),
          ),
        ),
        const AuthBadge('delivery', size: 44, iconSize: 28),
      ],
    );
    if (!palette.bubble) return heading;

    final design = CargoDesign(context);
    final radius = BorderRadius.circular(24);
    return design.withCardShadow(
      ClipRRect(
        borderRadius: radius,
        child: ColoredBox(
          color: const Color(0xff12213a),
          child: Stack(
            children: [
              for (final (end, top, size, color) in [
                (84.0, 41.0, 32.0, palette.accent.withValues(alpha: 0.28)),
                (-8.0, 21.0, 99.0, Colors.white.withValues(alpha: 0.14)),
                (12.0, -47.0, 123.0, palette.accent.withValues(alpha: 0.24)),
              ])
                PositionedDirectional(
                  end: end,
                  top: top,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(dimension: size),
                  ),
                ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 2, 13, 2),
                  child: heading,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginVerificationSheet extends ConsumerStatefulWidget {
  const _LoginVerificationSheet(this.challenge);
  final LoginVerificationChallenge challenge;

  @override
  ConsumerState<_LoginVerificationSheet> createState() =>
      _LoginVerificationSheetState();
}

class _LoginVerificationSheetState
    extends ConsumerState<_LoginVerificationSheet>
    with WidgetsBindingObserver {
  LoginVerificationRequestInfo? _call;
  DateTime? _deadline;
  Timer? _ticker;
  Timer? _poll;
  bool _requesting = false;
  bool _checking = false;
  bool _expired = false;
  String? _notice;
  int _seconds = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimers();
    super.dispose();
  }

  void _stopTimers() {
    _ticker?.cancel();
    _poll?.cancel();
  }

  void _tick() {
    final deadline = _deadline;
    if (deadline == null || _call == null) return;
    final seconds = verificationSecondsLeft(deadline);
    if (seconds == 0 && !_checking) {
      _stopTimers();
      setState(() {
        _call = null;
        _expired = true;
        _notice = null;
      });
    } else if (seconds != _seconds) {
      setState(() => _seconds = seconds);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _tick();
      unawaited(_verify());
    }
  }

  Future<void> _request() async {
    if (_requesting) return;
    setState(() {
      _requesting = true;
      _notice = null;
    });
    try {
      final result = await ref
          .read(authProvider.notifier)
          .requestLoginVerification(
            login: widget.challenge.login,
            domain: widget.challenge.domain,
          );
      if (!mounted) return;
      _deadline =
          result.expiresAt ?? DateTime.now().add(const Duration(minutes: 5));
      setState(() {
        _call = result;
        _expired = false;
        _seconds = verificationSecondsLeft(_deadline!);
      });
      _stopTimers();
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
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
      if (mounted) setState(() => _requesting = false);
    }
  }

  Future<void> _verify({bool manual = false}) async {
    final call = _call;
    if (_checking || call == null) return;
    _checking = true;
    if (manual) setState(() => _notice = null);
    try {
      final result = await ref
          .read(authProvider.notifier)
          .verifyLoginVerification(checkId: call.checkId);
      if (!mounted || _call != call) return;
      if (result.loggedIn) {
        _stopTimers();
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.pop(context, true);
        }
        return;
      }
      if (result.expired) {
        _stopTimers();
        setState(() {
          _call = null;
          _expired = true;
          _notice = null;
        });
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
      if (manual && mounted) {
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
      if (mounted && manual) setState(() {});
    }
  }

  Future<void> _dial(String phone) async {
    try {
      if (await launchUrl(
        Uri(
          scheme: 'tel',
          path: authCallSource(phone).replaceAll(RegExp(r'[^+0-9]'), ''),
        ),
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
    final call = _call;
    final masked = call?.maskedPhone ?? widget.challenge.maskedPhone;
    return AuthSheet(
      title: _expired
          ? tr(context, ru: 'Вход не подтверждён', zh: '登录尚未确认')
          : tr(context, ru: 'Подтвердите вход', zh: '确认登录'),
      body: call != null
          ? AuthCallCard(
              callNumber: call.callPhonePretty,
              sourceNumber:
                  masked ?? tr(context, ru: 'аккаунта', zh: '账户绑定的号码'),
              seconds: _seconds,
              onCall: () => _dial(call.callPhone),
              onVerify: () => _verify(manual: true),
              checking: _checking,
              notice: _notice,
            )
          : AuthNotice(
              _expired
                  ? tr(context, ru: 'Время для звонка истекло', zh: '通话验证已超时')
                  : tr(context, ru: 'Нужен звонок', zh: '需要电话验证'),
              detail:
                  _notice ??
                  (_expired
                      ? tr(
                          context,
                          ru: 'Получите новый номер для подтверждения.',
                          zh: '请获取新的验证号码。',
                        )
                      : tr(
                          context,
                          ru: 'Позвоните с номера ${masked ?? 'телефона'}, привязанного к аккаунту.',
                          en: 'Call from ${masked ?? 'телефона'}, the number linked to your account.',
                          be: 'Патэлефануйце з нумара ${masked ?? 'телефона'}, прывязанага да акаўнта.',
                          zh: '请使用账户绑定的号码${masked ?? ''}拨打。',
                        )),
              tone: _expired ? AuthTone.warning : AuthTone.info,
            ),
      footer: call == null
          ? AuthButton(
              _expired
                  ? tr(context, ru: 'Получить новый номер', zh: '获取新号码')
                  : tr(context, ru: 'Получить номер для звонка', zh: '获取拨打号码'),
              onPressed: _request,
              busy: _requesting,
              icon: 'phone',
            )
          : null,
    );
  }
}
