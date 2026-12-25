import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../data/auth_provider.dart';
import '../data/partner_link_provider.dart';
import 'auth_pixso.dart';

class PartnerLinkScreen extends ConsumerStatefulWidget {
  const PartnerLinkScreen({required this.token, super.key});

  final String token;

  @override
  ConsumerState<PartnerLinkScreen> createState() => _PartnerLinkScreenState();
}

class _PartnerLinkScreenState extends ConsumerState<PartnerLinkScreen> {
  bool _started = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    if (_started || !mounted) return;
    _started = true;
    final notifier = ref.read(partnerLinkProvider.notifier);
    final captured = await notifier.captureToken(widget.token);
    if (!mounted || !captured) return;
    final valid = await notifier.validate();
    if (!mounted || !valid) return;
    if (!ref.read(authProvider).isLoggedIn) {
      context.go('/login');
      return;
    }
    final completed = await notifier.complete();
    if (!mounted || !completed) return;
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (mounted) context.go('/');
  }

  Future<void> _retry() async {
    setState(() => _started = false);
    await _run();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partnerLinkProvider);
    final loggedIn = ref.watch(
      authProvider.select((state) => state.isLoggedIn),
    );
    final complete = state.phase == PartnerLinkPhase.completed;
    final failed = state.phase == PartnerLinkPhase.error;
    final error = switch (state.error) {
      'Ссылка партнёра недействительна' => tr(
        context,
        ru: 'Ссылка партнёра недействительна.',
        zh: '合作伙伴链接无效。',
      ),
      'Срок действия ссылки истёк. Запросите новую ссылку у партнёра.' => tr(
        context,
        ru: 'Срок действия ссылки истёк. Запросите новую ссылку у партнёра.',
        zh: '链接已过期，请向合作伙伴索取新链接。',
      ),
      _ => tr(
        context,
        ru: 'Проверьте ссылку и повторите попытку.',
        zh: '请检查链接后重试。',
      ),
    };
    return AuthPage(
      children: [
        AuthHeading(
          title: tr(context, ru: 'Подключение партнёра', zh: '连接合作伙伴'),
          icon: 'link',
        ),
        const SizedBox(height: 14),
        if (!failed && !complete && state.phase != PartnerLinkPhase.completing)
          AppSkeleton(
            kind: SkeletonKind.row,
            count: 1,
            label: tr(
              context,
              ru: 'Проверяем ссылку партнёра',
              zh: '正在验证合作伙伴链接',
            ),
          )
        else
          AuthNotice(
            failed
                ? tr(
                    context,
                    ru: 'Не удалось подключить партнёра',
                    zh: '无法连接合作伙伴',
                  )
                : complete
                ? tr(context, ru: 'Аккаунт привязан', zh: '账户已绑定')
                : tr(context, ru: 'Привязываем аккаунт', zh: '正在绑定账户'),
            detail: failed
                ? error
                : complete
                ? tr(
                    context,
                    ru: 'Код ${state.clientCode ?? 'клиента'} успешно передан сервису партнёра.',
                    en: 'The ${state.clientCode ?? 'клиента'} code was successfully handed over to the partner service.',
                    be: 'Код ${state.clientCode ?? 'клиента'} паспяхова перададзены сэрвісу партнёра.',
                    zh: '客户代码 ${state.clientCode ?? ''} 已发送给合作伙伴。',
                  )
                : null,
            icon: failed
                ? 'warn'
                : complete
                ? 'check'
                : 'spin',
            tone: failed
                ? AuthTone.error
                : complete
                ? AuthTone.success
                : AuthTone.neutral,
          ),
        if (failed) ...[
          const SizedBox(height: 14),
          AuthButton(
            tr(context, ru: 'Повторить', zh: '重试'),
            icon: 'retry',
            onPressed: _retry,
          ),
          const SizedBox(height: 8),
          AuthButton(
            tr(context, ru: 'Продолжить без привязки', zh: '跳过绑定并继续'),
            kind: AuthButtonKind.outline,
            onPressed: () => _continueAfterFailure(loggedIn),
          ),
        ],
      ],
    );
  }

  Future<void> _continueAfterFailure(bool loggedIn) async {
    await ref.read(partnerLinkProvider.notifier).clear();
    if (mounted) context.go(loggedIn ? '/' : '/login');
  }
}
