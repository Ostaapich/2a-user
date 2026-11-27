import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/client_partner_program_provider.dart';
import 'partner_program_sections.dart';
import 'partner_program_ui.dart';

class PartnerProgramScreen extends ConsumerStatefulWidget {
  const PartnerProgramScreen({super.key});

  @override
  ConsumerState<PartnerProgramScreen> createState() =>
      _PartnerProgramScreenState();
}

class _PartnerProgramScreenState extends ConsumerState<PartnerProgramScreen> {
  final _scrollController = ScrollController();
  final _summaryKey = GlobalKey();
  final _inviteKey = GlobalKey();
  final _payoutsKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(clientPartnerProgramProvider);
    try {
      await ref.read(clientPartnerProgramProvider.future);
    } catch (_) {
      // The provider renders the error and retains the retry action.
    }
  }

  Future<void> _copyInvite(String inviteUrl) async {
    final copied = await AppClipboard.copyText(inviteUrl);
    if (!mounted) return;
    AppToast.showCargo(
      context,
      copied
          ? tr(context, ru: 'Ссылка скопирована', zh: '邀请链接已复制')
          : tr(context, ru: 'Не удалось скопировать ссылку', zh: '无法复制邀请链接'),
      message: copied
          ? null
          : tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
      isError: !copied,
      bottomInset: 22,
    );
  }

  Future<void> _shareInvite(String inviteUrl, Rect? origin) async {
    try {
      final result = await Share.share(
        tr(
          context,
          ru: 'Зарегистрируйтесь по моей партнёрской ссылке.\n$inviteUrl',
          zh: '请通过我的合作伙伴邀请链接注册。\n$inviteUrl',
        ),
        subject: tr(context, ru: 'Приглашение в приложение', zh: '应用邀请'),
        sharePositionOrigin: origin,
      );
      if (!mounted || result.status != ShareResultStatus.unavailable) return;
    } catch (_) {
      if (!mounted) return;
    }
    await _copyInvite(inviteUrl);
  }

  @override
  Widget build(BuildContext context) {
    final program = ref.watch(clientPartnerProgramProvider);
    final inviteUrl = program.value?.inviteUrl?.trim();
    final hasInvite = inviteUrl != null && inviteUrl.isNotEmpty;
    final top = AppLayout.useSideNavigation(context)
        ? 16.0
        : AppLayout.topBarTotalHeight(context) - 3;
    final bottom = MediaQuery.viewPaddingOf(context).bottom + 19;
    final horizontal = AppLayout.horizontalMargin(context);
    final design = CargoDesign(context);

    return TutorialScreenWrapper(
      screenKey: 'partner_program',
      cardBuilder: (context, step, index, total, next) => _PartnerTutorialCard(
        step: step,
        index: index,
        total: total,
        onNext: next,
      ),
      steps: program.hasValue
          ? [
              TutorialStep(
                icon: Icons.handshake_rounded,
                title: tr(context, ru: 'Партнёрская программа', zh: '合作伙伴计划'),
                description: tr(
                  context,
                  ru: 'Здесь видна сумма, доступная к выплате.',
                  zh: '这里显示可提现金额。',
                ),
                targetKey: _summaryKey,
              ),
              TutorialStep(
                icon: Icons.link_rounded,
                title: tr(context, ru: 'Ссылка приглашения', zh: '邀请链接'),
                description: hasInvite
                    ? tr(
                        context,
                        ru: 'Скопируйте ссылку или отправьте её будущему клиенту.',
                        zh: '复制链接或将其发送给新客户。',
                      )
                    : tr(
                        context,
                        ru: 'Если ссылки ещё нет, напишите менеджеру.',
                        zh: '如果尚无邀请链接，请联系经理。',
                      ),
                targetKey: _inviteKey,
              ),
              TutorialStep(
                icon: Icons.payments_rounded,
                title: tr(context, ru: 'Начисления и выплаты', zh: '佣金与付款'),
                description: tr(
                  context,
                  ru: 'В истории указаны расчётные периоды, суммы и статус каждой выплаты.',
                  zh: '查看结算周期、金额和付款状态。',
                ),
                targetKey: _payoutsKey,
              ),
            ]
          : const [],
      child: ColoredBox(
        color: design.partnerBackground,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Padding(
              padding: EdgeInsets.only(top: top),
              child: Stack(
                children: [
                  AppRefreshIndicator(
                    top: 0,
                    onRefresh: _refresh,
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(letterSpacing: 0),
                      child: ListView(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          horizontal,
                          0,
                          horizontal,
                          bottom,
                        ),
                        children: [
                          const _PartnerProgramPageHeader(),
                          const SizedBox(height: 13),
                          program.when(
                            loading: () => const _PartnerProgramLoading(),
                            error: (error, _) => _PartnerProgramError(
                              error: error,
                              onRetry: () =>
                                  ref.invalidate(clientPartnerProgramProvider),
                            ),
                            data: (data) => Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 13,
                              children: [
                                PartnerProgramSummary(
                                  balanceKey: _summaryKey,
                                  payableUsd: data?.payableUsd ?? 0,
                                  inviteUrl: hasInvite ? inviteUrl : null,
                                  inviteKey: _inviteKey,
                                  showUnavailableInvite:
                                      data?.payouts.isNotEmpty ?? false,
                                  onCopy: _copyInvite,
                                  onShare: _shareInvite,
                                  onContact: () =>
                                      GoRouter.maybeOf(context)?.go('/support'),
                                ),
                                PartnerProgramResults(data: data),
                                PartnerProgramHistory(
                                  key: _payoutsKey,
                                  payouts: data?.payouts ?? const [],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ScrollToTopButton(controller: _scrollController),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PartnerProgramPageHeader extends StatelessWidget {
  const _PartnerProgramPageHeader();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final backLabel = tr(context, ru: 'Назад', zh: '返回');
    return Row(
      spacing: 8,
      children: [
        SizedBox.square(
          dimension: 44,
          child: OutlinedButton(
            style: design
                .outline(radius: 12)
                .copyWith(
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
            onPressed: () {
              final router = GoRouter.maybeOf(context);
              if (router == null) {
                Navigator.maybePop(context);
              } else if (router.canPop()) {
                router.pop();
              } else {
                router.go('/');
              }
            },
            child: Tooltip(
              message: backLabel,
              child: CargoIcon(
                'partnerProgramBack',
                width: 21,
                height: 21,
                color: design.ink,
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            tr(context, ru: 'Партнёрская программа', zh: '合作伙伴计划'),
            style: design.partnerText(22, FontWeight.w800, lineHeight: 27),
          ),
        ),
      ],
    );
  }
}

class _PartnerProgramLoading extends StatelessWidget {
  const _PartnerProgramLoading();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: design.box(radius: 15),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 38),
                child: Row(
                  spacing: 8,
                  children: [
                    PartnerGlyphBox(
                      icon: 'partnerProgramSpin',
                      color: design.ink,
                      fill: design.partnerInset,
                      dimension: 34,
                    ),
                    Expanded(
                      child: Text(
                        tr(context, ru: 'Загружаем данные…', zh: '正在加载数据…'),
                        style: design.partnerText(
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
                  height: 10,
                  width: width.clamp(0, constraints.maxWidth).toDouble(),
                  decoration: BoxDecoration(
                    color: design.partnerInset,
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

class _PartnerProgramError extends StatelessWidget {
  const _PartnerProgramError({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final dio = error is DioException ? error as DioException : null;
    final description = switch (dio?.type) {
      DioExceptionType.connectionError => tr(
        context,
        ru: 'Проверьте подключение к интернету и попробуйте снова.',
        zh: '请检查网络连接后重试。',
      ),
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => tr(
        context,
        ru: 'Сервер не ответил вовремя. Попробуйте ещё раз.',
        zh: '服务器响应超时，请重试。',
      ),
      _ when error is TimeoutException => tr(
        context,
        ru: 'Сервер не ответил вовремя. Попробуйте ещё раз.',
        zh: '服务器响应超时，请重试。',
      ),
      _ when (dio?.response?.statusCode ?? 0) >= 500 => tr(
        context,
        ru: 'Попробуйте ещё раз чуть позже.',
        zh: '请稍后重试。',
      ),
      _ => ErrorUtils.getErrorInfo(error).getMessage(context),
    };
    return DecoratedBox(
      decoration: design.box(radius: 15),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            PartnerNotice(
              icon: 'partnerProgramWarn',
              title: tr(
                context,
                ru: 'Не удалось загрузить программу',
                zh: '无法加载合作伙伴计划',
              ),
              description: description,
              tone: PartnerTone.danger,
            ),
            OutlinedButton.icon(
              style: design
                  .outline(height: 42, radius: 10)
                  .copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size(110, 42)),
                  ),
              onPressed: onRetry,
              icon: CargoIcon(
                'partnerProgramRetry',
                width: 17,
                color: design.ink,
              ),
              label: Text(tr(context, ru: 'Повторить', zh: '重试')),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerTutorialCard extends StatelessWidget {
  const _PartnerTutorialCard({
    required this.step,
    required this.index,
    required this.total,
    required this.onNext,
  });

  final TutorialStep step;
  final int index;
  final int total;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final last = index + 1 == total;
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: design.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 11,
          children: [
            Row(
              spacing: 8,
              children: [
                PartnerGlyphBox(
                  icon: switch (index) {
                    1 => 'partnerProgramLink',
                    2 => 'partnerProgramTimer',
                    _ => 'partnerProgramWallet',
                  },
                  color: design.ink,
                  fill: design.partnerInset,
                  dimension: 34,
                ),
                Expanded(
                  child: Text(
                    step.title,
                    style: design.partnerText(
                      17,
                      FontWeight.w800,
                      lineHeight: 21,
                    ),
                  ),
                ),
                Text(
                  tr(
                    context,
                    ru: '${index + 1} из $total',
                    zh: '${index + 1}/$total',
                  ),
                  style: design.partnerText(
                    12,
                    FontWeight.w700,
                    color: design.partnerSecondary,
                    lineHeight: 16,
                  ),
                ),
              ],
            ),
            Text(
              step.description,
              style: design.partnerText(
                14,
                FontWeight.w600,
                color: design.partnerSecondary,
                lineHeight: 19,
              ),
            ),
            PartnerAction(
              primary: true,
              icon: last ? 'partnerProgramConfirm' : 'partnerProgramNext',
              label: last
                  ? tr(context, ru: 'Понятно', zh: '我明白了')
                  : tr(context, ru: 'Далее', zh: '下一步'),
              onPressed: onNext,
            ),
          ],
        ),
      ),
    );
  }
}
