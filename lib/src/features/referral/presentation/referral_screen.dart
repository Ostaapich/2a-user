import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/utils/error_utils.dart';
import '../../training/presentation/training_target.dart';
import '../data/referral_provider.dart';
import 'referral_panels.dart';
import 'referral_sheets.dart';

class ReferralScreen extends ConsumerStatefulWidget {
  const ReferralScreen({super.key});

  @override
  ConsumerState<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends ConsumerState<ReferralScreen> {
  final _scroll = ScrollController();
  final _intro = GlobalKey();
  final _code = GlobalKey();
  final _balance = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      ref.invalidate(referralProvider);
      await ref.read(referralProvider.future);
    } catch (_) {
      // The page renders the provider error and keeps the refresh available.
    }
  }

  Future<void> _copy(String code) async {
    final copied = await AppClipboard.copyText(code);
    if (!mounted) return;
    AppToast.showCargo(
      context,
      copied
          ? tr(context, ru: 'Код скопирован', zh: '邀请码已复制')
          : tr(context, ru: 'Не удалось скопировать код', zh: '无法复制邀请码'),
      message: copied
          ? tr(
              context,
              ru: 'Теперь его можно отправить другу.',
              zh: '现在可以将邀请码发给朋友。',
            )
          : tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
      isError: !copied,
      bottomInset: 22,
    );
  }

  Future<void> _bind(ReferralData data) async {
    final linked = await showReferralSheet<bool>(
      context,
      (context) => ReferralBindSheet(ownCode: data.referralCode),
    );
    if (!mounted || linked != true) return;
    AppToast.showCargo(
      context,
      tr(context, ru: 'Реферальный код привязан', zh: '邀请码已绑定'),
      bottomInset: 22,
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final program = ref.watch(referralProvider);
    final title = tr(context, ru: 'Реферальная программа', zh: '推荐计划');
    return TutorialScreenWrapper(
      screenKey: 'referral',
      cardBuilder: (context, step, index, total, next) => ReferralTutorialCard(
        step: step,
        index: index,
        total: total,
        onNext: next,
      ),
      steps: program.hasValue
          ? [
              TutorialStep(
                icon: Icons.group_add_outlined,
                title: title,
                description: tr(
                  context,
                  ru: 'Приглашайте друзей и получайте бонусные килограммы за оплаченные ими счета.',
                  zh: '邀请好友，好友支付账单后即可获得奖励公斤数。',
                ),
                targetKey: _intro,
              ),
              TutorialStep(
                icon: Icons.link_rounded,
                title: tr(context, ru: 'Ваш реферальный код', zh: '您的邀请码'),
                description: tr(
                  context,
                  ru: 'Скопируйте код и отправьте другу. Он укажет его при регистрации.',
                  zh: '复制邀请码并发送给朋友，朋友可在注册时填写。',
                ),
                targetKey: _code,
              ),
              TutorialStep(
                icon: Icons.scale_outlined,
                title: tr(context, ru: 'Бонусный баланс', zh: '奖励余额'),
                description: tr(
                  context,
                  ru: 'Килограммы можно списать при оплате доставки. Лимит указан рядом с балансом.',
                  zh: '支付运费时可抵扣奖励公斤数，余额旁显示抵扣上限。',
                ),
                targetKey: _balance,
              ),
            ]
          : const [],
      child: ColoredBox(
        color: design.referralBackground,
        child: Stack(
          children: [
            AppRefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  AppLayout.horizontalMargin(context),
                  AppLayout.useSideNavigation(context)
                      ? 16
                      : AppLayout.topBarTotalHeight(context) - 3,
                  AppLayout.horizontalMargin(context),
                  MediaQuery.viewPaddingOf(context).bottom + 19,
                ),
                children: [
                  Row(
                    key: _intro,
                    spacing: 8,
                    children: [
                      SizedBox(
                        width: 44,
                        child: OutlinedButton(
                          style: design
                              .outline(radius: 12)
                              .copyWith(
                                padding: const WidgetStatePropertyAll(
                                  EdgeInsets.zero,
                                ),
                              ),
                          onPressed: () => context.canPop()
                              ? context.pop()
                              : context.go('/'),
                          child: Tooltip(
                            message: MaterialLocalizations.of(
                              context,
                            ).backButtonTooltip,
                            child: CargoIcon(
                              'referralBack',
                              width: 21,
                              height: 21,
                              color: design.ink,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          title,
                          style: design.referralText(
                            22,
                            FontWeight.w800,
                            lineHeight: 27,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  ...program.when(
                    data: (data) {
                      final code = data.referralCode?.trim() ?? '';
                      final bound =
                          data.hasReferrer ||
                          data.referredByName != null ||
                          data.referredByCode != null;
                      return [
                        if (code.isEmpty)
                          ReferralRow(
                            key: _code,
                            icon: 'referralLink',
                            title: tr(
                              context,
                              ru: 'Код пока недоступен',
                              zh: '邀请码暂不可用',
                            ),
                            description: tr(
                              context,
                              ru: 'Обновите страницу, чтобы проверить код ещё раз.',
                              zh: '请刷新页面，重新查看邀请码。',
                            ),
                          )
                        else
                          ReferralTicket(
                            key: _code,
                            code: code,
                            onCopy: () => _copy(code),
                          ),
                        const SizedBox(height: 13),
                        Column(
                          key: _balance,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 13,
                          children: [
                            Text(
                              tr(
                                context,
                                ru: 'Бонусные килограммы',
                                zh: '奖励公斤数',
                              ),
                              style: design.referralText(
                                17,
                                FontWeight.w800,
                                lineHeight: 22,
                              ),
                            ),
                            TrainingTarget(
                              id: 'referral.balance',
                              child: ReferralBalance(data: data),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        ReferralRow(
                          icon: 'referralInfo',
                          title: tr(
                            context,
                            ru: 'Как это работает',
                            zh: '推荐规则',
                          ),
                          description: tr(
                            context,
                            ru: 'Начисление и списание бонусных кг',
                            zh: '奖励公斤数的发放与抵扣',
                          ),
                          onTap: () => showReferralSheet<void>(
                            context,
                            (_) => const ReferralRulesSheet(),
                          ),
                        ),
                        const SizedBox(height: 13),
                        ReferralRow(
                          icon: bound ? 'referralUser' : 'referralLink',
                          title: bound
                              ? tr(context, ru: 'Вас пригласил', zh: '邀请人')
                              : tr(
                                  context,
                                  ru: 'Вас пригласили?',
                                  zh: '您受邀注册了吗？',
                                ),
                          description: bound
                              ? referralDisplayName(context, data)
                              : tr(
                                  context,
                                  ru: 'Привязать код другого клиента',
                                  zh: '绑定其他客户的邀请码',
                                ),
                          onTap: bound ? null : () => _bind(data),
                        ),
                        const SizedBox(height: 13),
                        ReferralClients(data: data),
                        const SizedBox(height: 13),
                        ReferralHistory(data: data),
                      ];
                    },
                    loading: () => [const ReferralLoading()],
                    error: (error, _) => [
                      ReferralLoadError(error: error, onRetry: _refresh),
                    ],
                  ),
                ],
              ),
            ),
            ScrollToTopButton(controller: _scroll),
          ],
        ),
      ),
    );
  }
}

class ReferralLoading extends StatelessWidget {
  const ReferralLoading({super.key});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: design.box(radius: 15),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 38),
                child: Row(
                  spacing: 8,
                  children: [
                    const ReferralGlyph('referralSpin'),
                    Expanded(
                      child: Text(
                        tr(context, ru: 'Загружаем данные…', zh: '正在加载…'),
                        style: design.referralText(
                          15,
                          FontWeight.w800,
                          lineHeight: 19,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              for (final width in [210.0, 285.0])
                Container(
                  width: width,
                  height: 10,
                  decoration: BoxDecoration(
                    color: design.referralInset,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class ReferralLoadError extends StatelessWidget {
  const ReferralLoadError({
    super.key,
    required this.error,
    required this.onRetry,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final error = this.error;
    final description = switch (error) {
      DioException(type: DioExceptionType.connectionError) => tr(
        context,
        ru: 'Проверьте подключение к интернету и попробуйте снова.',
        zh: '请检查网络连接后重试。',
      ),
      DioException(
        type: DioExceptionType.receiveTimeout ||
            DioExceptionType.connectionTimeout ||
            DioExceptionType.sendTimeout,
      ) =>
        tr(
          context,
          ru: 'Сервер не ответил вовремя. Попробуйте ещё раз.',
          zh: '服务器响应超时，请重试。',
        ),
      _ => tr(context, ru: 'Попробуйте ещё раз чуть позже.', zh: '请稍后重试。'),
    };
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: design.box(radius: 15),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            ReferralNotice(
              title: tr(
                context,
                ru: 'Не удалось загрузить программу',
                zh: '无法加载推荐计划',
              ),
              description:
                  error is DioException &&
                      (error.response?.statusCode == 401 ||
                          error.response?.statusCode == 403)
                  ? ErrorUtils.getErrorInfo(error).getMessage(context)
                  : description,
            ),
            SizedBox(
              width: 110,
              child: ReferralAction(
                label: tr(context, ru: 'Повторить', zh: '重试'),
                icon: 'referralRetry',
                height: 42,
                onPressed: onRetry,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
