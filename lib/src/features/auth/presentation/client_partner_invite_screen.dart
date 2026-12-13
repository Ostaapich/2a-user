import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../data/auth_provider.dart';
import '../data/client_partner_invite_provider.dart';
import 'auth_pixso.dart';
import 'login_screen.dart';

class ClientPartnerInviteScreen extends ConsumerStatefulWidget {
  const ClientPartnerInviteScreen({super.key, required this.token});

  final String token;

  @override
  ConsumerState<ClientPartnerInviteScreen> createState() =>
      _ClientPartnerInviteScreenState();
}

class _ClientPartnerInviteScreenState
    extends ConsumerState<ClientPartnerInviteScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _validate(widget.token),
    );
  }

  @override
  void didUpdateWidget(covariant ClientPartnerInviteScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) _validate(widget.token);
  }

  Future<void> _validate(String token) async {
    if (!mounted) return;
    final notifier = ref.read(clientPartnerInviteProvider.notifier);
    final captured = await notifier.captureToken(token);
    if (!mounted ||
        !captured ||
        ref.read(clientPartnerInviteProvider).token != token) {
      return;
    }
    await notifier.validate();
  }

  Future<void> _leave(String route, {AuthLoginPrefill? prefill}) async {
    await ref.read(clientPartnerInviteProvider.notifier).clear();
    if (mounted) context.go(route, extra: prefill);
  }

  @override
  Widget build(BuildContext context) {
    final invite = ref.watch(clientPartnerInviteProvider);
    final loggedIn = ref.watch(
      authProvider.select((state) => state.isLoggedIn),
    );
    return AuthPage(
      children: [
        AuthHeading(
          title: tr(context, ru: 'Приглашение партнёра', zh: '合作伙伴邀请'),
          icon: 'users',
          onBack: () => _leave(loggedIn ? '/' : '/login'),
        ),
        const SizedBox(height: 14),
        ..._content(invite, loggedIn),
      ],
    );
  }

  List<Widget> _content(ClientPartnerInviteState invite, bool loggedIn) {
    if (loggedIn) {
      return [
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              AuthNotice(
                tr(context, ru: 'Вы уже вошли', zh: '您已登录'),
                detail: tr(
                  context,
                  ru: 'Приглашение предназначено для регистрации нового аккаунта.',
                  zh: '此邀请用于注册新账户。',
                ),
                icon: 'user',
              ),
              AuthButton(
                tr(context, ru: 'Вернуться в кабинет', zh: '返回个人中心'),
                icon: 'next',
                onPressed: () => _leave('/'),
              ),
            ],
          ),
        ),
      ];
    }
    if (invite.isValidated) {
      return [
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              AuthNotice(
                tr(context, ru: 'Приглашение подтверждено', zh: '邀请已验证'),
                detail: tr(
                  context,
                  ru: 'Подходит для регистрации нового аккаунта.',
                  zh: '可注册新账户。',
                ),
                icon: 'check',
                tone: AuthTone.success,
              ),
              AuthDatumCard(
                values: [
                  (
                    label: tr(context, ru: 'Партнёр', zh: '合作伙伴'),
                    value: invite.partnerName ?? '—',
                    icon: 'user',
                  ),
                  (
                    label: tr(context, ru: 'Домен', zh: '域名'),
                    value: invite.agentDomain ?? '—',
                    icon: 'globe',
                  ),
                  (
                    label: tr(context, ru: 'Клиентский префикс', zh: '客户代码前缀'),
                    value: invite.prefix ?? '—',
                    icon: 'idcard',
                  ),
                ],
              ),
              AuthButton(
                tr(context, ru: 'Зарегистрироваться', zh: '注册'),
                onPressed: () => context.go('/register'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AuthButton(
          tr(context, ru: 'У меня уже есть аккаунт', zh: '我已有账户'),
          icon: 'user',
          kind: AuthButtonKind.outline,
          onPressed: () => _leave(
            '/login',
            prefill: AuthLoginPrefill(invitationDomain: invite.agentDomain),
          ),
        ),
      ];
    }

    if (invite.phase != ClientPartnerInvitePhase.error) {
      return [
        AuthNotice(
          tr(context, ru: 'Проверяем приглашение', zh: '正在验证邀请'),
          icon: 'idcard',
          tone: AuthTone.neutral,
        ),
        const SizedBox(height: 12),
        const ExcludeSemantics(child: AppSkeleton(kind: SkeletonKind.detail)),
      ];
    }

    final failure = invite.failure;
    final retryable =
        failure == null || failure == ClientPartnerInviteFailure.unavailable;
    return [
      AuthCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            AuthNotice(
              _pixsoInviteErrorTitle(context, failure),
              detail: retryable
                  ? tr(
                      context,
                      ru: 'Проверьте интернет и попробуйте снова.',
                      zh: '请检查网络后重试。',
                    )
                  : tr(
                      context,
                      ru: 'Попросите партнёра отправить новую ссылку.',
                      zh: '请让合作伙伴发送新的邀请链接。',
                    ),
              tone: retryable ? AuthTone.error : AuthTone.warning,
              icon: 'idcard',
            ),
            if (retryable)
              AuthButton(
                tr(context, ru: 'Повторить', zh: '重试'),
                onPressed: () => _validate(widget.token),
              ),
            AuthButton(
              tr(context, ru: 'Перейти ко входу', zh: '前往登录'),
              kind: retryable ? AuthButtonKind.outline : AuthButtonKind.primary,
              onPressed: () => _leave('/login'),
            ),
          ],
        ),
      ),
    ];
  }
}

String _pixsoInviteErrorTitle(
  BuildContext context,
  ClientPartnerInviteFailure? failure,
) => switch (failure) {
  ClientPartnerInviteFailure.expired => tr(
    context,
    ru: 'Срок приглашения истёк',
    zh: '邀请已过期',
  ),
  ClientPartnerInviteFailure.invalid => tr(
    context,
    ru: 'Приглашение недействительно',
    zh: '邀请无效',
  ),
  _ => tr(context, ru: 'Не удалось проверить приглашение', zh: '无法验证合作伙伴邀请链接'),
};

String partnerInviteErrorTitle(
  BuildContext context,
  ClientPartnerInviteFailure? failure,
) => _pixsoInviteErrorTitle(context, failure);
