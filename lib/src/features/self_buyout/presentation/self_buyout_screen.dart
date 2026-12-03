import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../payments/data/payment_operator_status.dart';
import '../../training/presentation/training_target.dart';
import '../data/self_buyout_models.dart';
import '../data/self_buyout_service.dart';
import 'self_buyout_alipay_qr_instruction_sheet.dart';
import 'self_buyout_create_sheet.dart';
import 'self_buyout_detail_sheet.dart';
import 'self_buyout_qr_sheet.dart';
import 'self_buyout_ui.dart';
import 'self_buyout_verification_sheet.dart';

class SelfBuyoutScreen extends ConsumerStatefulWidget {
  const SelfBuyoutScreen({super.key});

  @override
  ConsumerState<SelfBuyoutScreen> createState() => _SelfBuyoutScreenState();
}

class _SelfBuyoutScreenState extends ConsumerState<SelfBuyoutScreen> {
  Timer? _verificationStatusTimer;
  bool _actionsOnly = false;

  @override
  void initState() {
    super.initState();
    _startVerificationStatusPolling();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final access = ref.read(selfBuyoutAvailabilityProvider);
      if (!access.isLoading && access.value?.exchangeAccessManaged == true) {
        ref.invalidate(selfBuyoutAvailabilityProvider);
      }
    });
  }

  @override
  void activate() {
    super.activate();
    _startVerificationStatusPolling();
  }

  @override
  void deactivate() {
    _verificationStatusTimer?.cancel();
    super.deactivate();
  }

  void _startVerificationStatusPolling() {
    _verificationStatusTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted) return;
      final verification = ref
          .read(selfBuyoutAvailabilityProvider)
          .value
          ?.verification;
      if (verification?.isPending == true || verification?.isRejected == true) {
        ref.invalidate(selfBuyoutAvailabilityProvider);
      }
    });
  }

  @override
  void dispose() {
    _verificationStatusTimer?.cancel();
    super.dispose();
  }

  bool _needsAction(SelfBuyoutRequest request) =>
      request.status == 'new' ||
      request.status == 'awaiting_payment' ||
      request.status == 'receipt_rejected' ||
      request.status == 'requisites_rejected';

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final requests = ref.watch(selfBuyoutRequestsProvider);
    final access = ref.watch(selfBuyoutAvailabilityProvider);
    final availability = access.value;
    final exchangeAccessMessage =
        availability?.exchangeAccessNeedsManager == true
        ? selfBuyoutExchangeAccessMessage(context, availability?.reason)
        : null;
    final sleeping = paymentOperatorStatusOrWorking(
      ref.watch(paymentOperatorStatusProvider),
    ).sleeping;
    final top = AppLayout.useSideNavigation(context)
        ? 16.0
        : AppLayout.topBarTotalHeight(context) - 3;
    final verification = availability?.verification;
    final showVerification =
        verification != null &&
        !verification.isApproved &&
        const {
          'verification_required',
          'verification_pending',
          'verification_rejected',
        }.contains(availability?.reason);
    final canCreate =
        !sleeping &&
        !access.hasError &&
        !(availability?.exchangeAccessManaged == true && access.isLoading) &&
        (availability?.available ?? false);
    final VoidCallback? onCreate = canCreate
        ? () => _openCreate(context, ref, availability!)
        : null;
    final VoidCallback? open = showVerification
        ? () => _openAccess(context, verification)
        : access.hasError
        ? () => _openAccess(context, null)
        : onCreate;
    final createLabel = tr(context, ru: 'Создать заявку', zh: '创建申请');
    final rateMissing = const {
      'rate_stale',
      'no_rate',
      'rate_invalid',
    }.contains(availability?.reason);
    final sorted = [...?requests.value]
      ..sort((a, b) {
        final priority = (_needsAction(b) ? 1 : 0) - (_needsAction(a) ? 1 : 0);
        return priority != 0
            ? priority
            : (b.createdAt?.millisecondsSinceEpoch ?? 0).compareTo(
                a.createdAt?.millisecondsSinceEpoch ?? 0,
              );
      });
    final visible = _actionsOnly ? sorted.where(_needsAction).toList() : sorted;

    final wideHeader = WidePageHeaderScope.isVisible(context);
    final router = GoRouter.maybeOf(context);
    final subtitle = Text(
      tr(context, ru: 'Помощь с Alipay и WeChat Pay', zh: '支付宝和微信支付协助'),
      style: design.text(
        14,
        FontWeight.w600,
        color: design.secondary,
        lineHeight: 19,
      ),
    );
    final backButton = SizedBox.square(
      dimension: 44,
      child: OutlinedButton(
        style: design
            .outline(radius: 12)
            .copyWith(padding: const WidgetStatePropertyAll(EdgeInsets.zero)),
        onPressed: () {
          if (router == null) {
            Navigator.maybePop(context);
          } else if (router.canPop()) {
            router.pop();
          } else {
            router.go('/');
          }
        },
        child: Tooltip(
          message: tr(context, ru: 'Назад', zh: '返回'),
          child: const SelfBuyoutIcon('Back', size: 21),
        ),
      ),
    );
    final createButton =
        exchangeAccessMessage == null && (!sleeping || showVerification)
        ? TrainingTarget(
            id: canCreate
                ? 'selfbuyout.create'
                : 'selfbuyout.create.unavailable',
            onActivate: onCreate,
            child: SelfBuyoutPrimaryButton(
              label: createLabel,
              asset: 'Plus',
              height: 48,
              onTap: open,
            ),
          )
        : null;
    final filter = _RequestFilter(
      actionsOnly: _actionsOnly,
      onChanged: (value) => setState(() => _actionsOnly = value),
    );
    final notices = <Widget>[
      if (exchangeAccessMessage != null) ...[
        SelfBuyoutNotice(
          title: tr(context, ru: 'Доступ к обмену закрыт', zh: '兑换权限已关闭'),
          description: exchangeAccessMessage,
          surface: true,
          tone: SelfBuyoutTone.warning,
          action: router == null
              ? null
              : SelfBuyoutSecondaryButton(
                  label: tr(context, ru: 'Написать в поддержку', zh: '联系在线客服'),
                  height: 42,
                  onTap: () => router.go('/support'),
                ),
        ),
        const SizedBox(height: 8),
      ] else if (rateMissing) ...[
        SelfBuyoutNotice(
          title: tr(context, ru: 'Ожидаем обновления курса', zh: '等待汇率更新'),
          description: tr(
            context,
            ru: 'Новая заявка станет доступна после обновления.',
            zh: '汇率更新后可创建新申请。',
          ),
          surface: true,
        ),
        const SizedBox(height: 8),
      ] else if (sleeping && !showVerification) ...[
        TrainingTarget(
          id: 'selfbuyout.operators.unavailable',
          child: SelfBuyoutNotice(
            title: tr(
              context,
              ru: 'Операторы оплаты сейчас отдыхают',
              zh: '支付人员休息中',
            ),
            description: tr(
              context,
              ru: 'Новая заявка станет доступна после возобновления работы.',
              zh: '恢复工作后可创建新申请。',
            ),
            surface: true,
            tone: SelfBuyoutTone.warning,
          ),
        ),
        const SizedBox(height: 8),
      ] else if (availability?.reason == 'client_disabled' ||
          availability?.reason == 'feature_disabled') ...[
        SelfBuyoutNotice(
          title: tr(context, ru: 'Самовыкуп недоступен', zh: '自助代购不可用'),
          description: availability?.disabledReason,
          surface: true,
          tone: SelfBuyoutTone.warning,
        ),
        const SizedBox(height: 8),
      ],
    ];
    final requestListState = <Widget>[
      if (requests.isLoading && !requests.hasValue)
        SelfBuyoutNotice(
          title: tr(context, ru: 'Загружаем заявки', zh: '正在加载申请'),
          loading: true,
          surface: true,
        )
      else if (requests.hasError && !requests.hasValue)
        SelfBuyoutNotice(
          title: tr(context, ru: 'Не удалось загрузить заявки', zh: '无法加载申请'),
          description: ErrorUtils.getErrorInfo(
            requests.error,
          ).getMessage(context),
          tone: SelfBuyoutTone.danger,
          asset: 'Warn',
          surface: true,
          action: SelfBuyoutSecondaryButton(
            label: tr(context, ru: 'Повторить', zh: '重试'),
            height: 42,
            onTap: () => ref.invalidate(selfBuyoutRequestsProvider),
          ),
        )
      else if (visible.isEmpty)
        SelfBuyoutNotice(
          title: sorted.isEmpty
              ? tr(context, ru: 'Заявок пока нет', zh: '暂无申请')
              : tr(context, ru: 'В этом разделе заявок нет', zh: '此分类暂无申请'),
          description: sorted.isEmpty && exchangeAccessMessage == null
              ? tr(
                  context,
                  ru: 'Создайте заявку, когда понадобятся юани.',
                  zh: '需要人民币时可创建申请。',
                )
              : null,
          asset: 'Wallet',
          surface: true,
          action: sorted.isEmpty && open != null
              ? SelfBuyoutSecondaryButton(
                  label: createLabel,
                  height: 42,
                  onTap: open,
                )
              : null,
        ),
    ];

    return ColoredBox(
      color: design.background,
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: DefaultTextStyle.merge(
          style: const TextStyle(letterSpacing: 0),
          child: AppRefreshIndicator(
            top: 0,
            onRefresh: () async {
              await Future.wait([
                ref.refresh(selfBuyoutRequestsProvider.future),
                ref.refresh(selfBuyoutAvailabilityProvider.future),
                ref.refresh(paymentOperatorStatusProvider.future),
              ]);
            },
            child: LayoutBuilder(
              builder: (context, constraints) {
                final gutter = !wideHeader
                    ? 16.0
                    : AppLayout.useExpandedSideNavigation(context)
                    ? 28.0
                    : 22.0;
                final twoColumns =
                    wideHeader && constraints.maxWidth - gutter * 2 >= 700;
                final columns = twoColumns ? 2 : 1;
                final maxContentWidth = twoColumns ? 1164.0 : 728.0;
                final inset = math.max(
                  gutter,
                  (constraints.maxWidth - maxContentWidth) / 2,
                );
                final rows = requestListState.isEmpty
                    ? (visible.length + columns - 1) ~/ columns
                    : 0;
                return ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    inset,
                    0,
                    inset,
                    MediaQuery.viewPaddingOf(context).bottom + 19,
                  ),
                  itemCount: rows + 1,
                  itemBuilder: (_, row) {
                    if (row == 0) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (wideHeader)
                            Row(
                              spacing: 12,
                              children: [
                                if (router?.canPop() == true) backButton,
                                Expanded(child: subtitle),
                                if (twoColumns && createButton != null)
                                  SizedBox(width: 236, child: createButton),
                              ],
                            )
                          else ...[
                            Row(
                              spacing: 8,
                              children: [
                                backButton,
                                Expanded(
                                  child: Text(
                                    tr(context, ru: 'Самовыкуп', zh: '自助代购'),
                                    style: design.text(
                                      27,
                                      FontWeight.w800,
                                      lineHeight: 32,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 13),
                            subtitle,
                          ],
                          const SizedBox(height: 13),
                          if (!twoColumns && createButton != null) ...[
                            createButton,
                            const SizedBox(height: 13),
                          ],
                          if (twoColumns)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 440,
                                ),
                                child: filter,
                              ),
                            )
                          else
                            filter,
                          const SizedBox(height: 13),
                          ...notices,
                          ...requestListState,
                        ],
                      );
                    }
                    final first = (row - 1) * columns;
                    return Padding(
                      padding: EdgeInsets.only(top: row > 1 ? 8 : 0),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 12,
                        children: [
                          for (
                            var index = first;
                            index < first + columns;
                            index++
                          )
                            Expanded(
                              child: index < visible.length
                                  ? _RequestCard(
                                      request: visible[index],
                                      training: index == 0,
                                      onTap: () => _onCardTap(
                                        context,
                                        ref,
                                        visible[index],
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openAccess(
    BuildContext context,
    SelfBuyoutVerification? verification,
  ) async {
    final pending = verification?.isPending ?? false;
    final rejected = verification?.isRejected ?? false;
    final failed = verification == null;
    final proceed = await showSelfBuyoutSheet<bool>(
      context,
      (sheet) => SelfBuyoutSheet(
        title: failed
            ? tr(sheet, ru: 'Не удалось проверить доступность', zh: '无法确认服务状态')
            : pending
            ? tr(sheet, ru: 'Данные на проверке', zh: '资料审核中')
            : rejected
            ? tr(sheet, ru: 'Проверка не пройдена', zh: '验证未通过')
            : tr(sheet, ru: 'Нужна проверка', zh: '需要验证'),
        subtitle: tr(sheet, ru: 'Самовыкуп', zh: '自助代购'),
        body: SelfBuyoutNotice(
          title: failed
              ? tr(sheet, ru: 'Проверка не завершилась', zh: '验证未完成')
              : pending
              ? tr(sheet, ru: 'Ожидаем решение партнёра', zh: '等待合作方审核')
              : rejected
              ? tr(sheet, ru: 'Доступ к самовыкупу закрыт', zh: '自助代购暂不可用')
              : tr(sheet, ru: 'Подтвердите контактные данные', zh: '请确认联系方式'),
          description: failed
              ? tr(
                  sheet,
                  ru: 'Повторите проверку через несколько секунд.',
                  zh: '请稍后重新检查。',
                )
              : pending
              ? tr(
                  sheet,
                  ru: 'Статус обновится автоматически. Когда проверка завершится, мы пришлём уведомление.',
                  zh: '状态会自动更新。审核完成后将通知您。',
                )
              : rejected
              ? verification.rejectionReason?.trim().isNotEmpty == true
                    ? verification.rejectionReason!
                    : tr(
                        sheet,
                        ru: 'Платёжный партнёр отклонил проверку. Проверьте контактные данные и отправьте их повторно.',
                        zh: '支付合作方拒绝了验证。请核对联系方式后重新提交。',
                      )
              : tr(
                  sheet,
                  ru: 'Перед первой заявкой подтвердите ФИО, телефон и Telegram. Платёжный партнёр проверит данные.',
                  zh: '首次申请前请确认姓名、电话和 Telegram，支付合作方将审核资料。',
                ),
          tone: failed || rejected
              ? SelfBuyoutTone.danger
              : pending
              ? SelfBuyoutTone.warning
              : SelfBuyoutTone.info,
          asset: failed || rejected ? 'Warn' : 'Shield',
        ),
        footer: failed || pending || verification.canSubmit == false
            ? SelfBuyoutSecondaryButton(
                label: failed
                    ? tr(sheet, ru: 'Повторить проверку', zh: '重新检查')
                    : tr(sheet, ru: 'Понятно', zh: '我明白了'),
                onTap: () => Navigator.of(sheet).pop(failed),
              )
            : SelfBuyoutPrimaryButton(
                label: rejected
                    ? tr(sheet, ru: 'Отправить повторно', zh: '重新提交')
                    : tr(sheet, ru: 'Пройти проверку', zh: '开始验证'),
                onTap: () => Navigator.of(sheet).pop(true),
              ),
      ),
    );
    if (proceed != true || !context.mounted) return;
    if (verification == null) {
      ref.invalidate(selfBuyoutAvailabilityProvider);
      return;
    }
    final result = await showSelfBuyoutSheet<SelfBuyoutVerification>(
      context,
      (_) => SelfBuyoutVerificationSheet(verification: verification),
    );
    if (result == null || !context.mounted) return;
    ref.invalidate(selfBuyoutAvailabilityProvider);
    AppToast.showCargo(
      context,
      tr(context, ru: 'Данные отправлены на проверку', zh: '资料已提交审核'),
    );
  }

  Future<void> _openCreate(
    BuildContext context,
    WidgetRef ref,
    SelfBuyoutAvailability availability,
  ) async {
    if (!await _ensurePaymentOperatorsWorking(context, ref)) return;
    if (!context.mounted) return;

    var alipayTopUpExperienced = availability.alipayTopUpExperienced;
    if (availability.showFirstExchangeOnboarding) {
      final answer = await showSelfBuyoutSheet<bool>(
        context,
        (_) => SelfBuyoutAlipayQrInstructionSheet(
          initialAlipayTopUpExperienced: alipayTopUpExperienced,
        ),
      );
      if (answer == null || !context.mounted) return;
      alipayTopUpExperienced = answer;
    }
    if (availability.firstExchangeActive && alipayTopUpExperienced == null) {
      AppToast.showCargo(
        context,
        tr(
          context,
          ru: 'Ответьте на вопрос об опыте пополнения Alipay',
          zh: '请回答支付宝充值经验问题',
        ),
        isError: true,
      );
      return;
    }

    final created = await showSelfBuyoutSheet<SelfBuyoutRequest>(
      context,
      (_) => SelfBuyoutCreateSheet(
        availability: availability,
        alipayTopUpExperienced: alipayTopUpExperienced,
      ),
    );
    if (created != null && context.mounted) {
      ref.invalidate(selfBuyoutRequestsProvider);
      await _openQr(context, ref, created);
    }
  }

  Future<void> _onCardTap(
    BuildContext context,
    WidgetRef ref,
    SelfBuyoutRequest r,
  ) async {
    final action = await showSelfBuyoutSheet<SelfBuyoutDetailAction>(
      context,
      (_) => SelfBuyoutDetailSheet(request: r),
    );
    if (!context.mounted) return;
    switch (action) {
      case SelfBuyoutDetailAction.continuePayment:
        await _openQr(context, ref, r);
      case SelfBuyoutDetailAction.correctRequisites:
        await _correctRequisites(context, ref, r);
      case SelfBuyoutDetailAction.cancel:
        await _cancelRequest(context, ref, r);
      case null:
        break;
    }
  }

  Future<void> _cancelRequest(
    BuildContext context,
    WidgetRef ref,
    SelfBuyoutRequest request,
  ) async {
    final confirmed = await showSelfBuyoutSheet<bool>(
      context,
      (sheetContext) => SelfBuyoutSheet(
        title: tr(context, ru: 'Отменить заявку?', zh: '取消申请？'),
        subtitle: request.requestNumber,
        body: Text(
          tr(
            context,
            ru: 'Заявка останется в истории. Восстановить отменённую заявку нельзя.',
            zh: '申请将保留在历史记录中，取消后无法恢复。',
          ),
          style: CargoDesign(context).text(
            15,
            FontWeight.w600,
            color: CargoDesign(context).secondary,
            lineHeight: 21,
          ),
        ),
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            SelfBuyoutSecondaryButton(
              label: tr(context, ru: 'Отменить заявку', zh: '取消申请'),
              danger: true,
              onTap: () => Navigator.of(sheetContext).pop(true),
            ),
            SelfBuyoutSecondaryButton(
              label: tr(context, ru: 'Оставить заявку', zh: '保留申请'),
              onTap: () => Navigator.of(sheetContext).pop(false),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final cancelled = await ref
          .read(selfBuyoutServiceProvider)
          .cancel(request.id);
      if (!context.mounted) return;
      if (!cancelled) throw StateError('Cancellation failed');
      ref.invalidate(selfBuyoutRequestsProvider);
      AppToast.showCargo(
        context,
        tr(context, ru: 'Заявка отменена', zh: '申请已取消'),
      );
    } catch (_) {
      if (!context.mounted) return;
      AppToast.showCargo(
        context,
        tr(context, ru: 'Не удалось отменить заявку', zh: '无法取消申请'),
        isError: true,
      );
    }
  }

  Future<void> _correctRequisites(
    BuildContext context,
    WidgetRef ref,
    SelfBuyoutRequest request,
  ) async {
    final corrected = await showSelfBuyoutSheet<SelfBuyoutRequest>(
      context,
      (_) =>
          SelfBuyoutCreateSheet.correctRequisites(correctionRequest: request),
    );
    if (!context.mounted) return;
    if (corrected != null) {
      ref.invalidate(selfBuyoutRequestsProvider);
    }
  }

  Future<void> _openQr(
    BuildContext context,
    WidgetRef ref,
    SelfBuyoutRequest r,
  ) async {
    if (!context.mounted) return;
    final changed = await showSelfBuyoutSheet<bool>(
      context,
      (_) => SelfBuyoutQrSheet(
        requestId: r.id,
        requestNumber: r.requestNumber,
        hasExistingPayment: r.activePaymentId != null,
      ),
    );
    if (!context.mounted) return;
    if (changed == true) {
      ref.invalidate(selfBuyoutRequestsProvider);
      await _onCardTap(context, ref, r);
    }
  }

  Future<bool> _ensurePaymentOperatorsWorking(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final current = ref.read(paymentOperatorStatusProvider).asData?.value;
    final status =
        current ??
        await ref.read(paymentOperatorStatusProvider.future) ??
        PaymentOperatorStatus.workingFallback;
    if (status.working) return true;
    if (context.mounted) {
      AppToast.showCargo(
        context,
        tr(
          context,
          ru: 'Операторы оплаты сейчас отдыхают. QR временно недоступен.',
          zh: '支付客服当前休息，二维码暂不可用。',
        ),
        isError: true,
      );
    }
    return false;
  }
}

class _RequestFilter extends StatelessWidget {
  const _RequestFilter({required this.actionsOnly, required this.onChanged});

  final bool actionsOnly;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: design.muted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          spacing: 2,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            for (final (value, label) in [
              (true, tr(context, ru: 'Требуют действия', zh: '待处理')),
              (false, tr(context, ru: 'Все', zh: '全部')),
            ])
              Expanded(
                child: Semantics(
                  button: true,
                  selected: value == actionsOnly,
                  child: Material(
                    color: value == actionsOnly
                        ? design.surface
                        : Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                      side: value == actionsOnly
                          ? BorderSide(color: design.border)
                          : BorderSide.none,
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: () => onChanged(value),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 38),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 6,
                          ),
                          child: Center(
                            child: Text(
                              label,
                              textAlign: TextAlign.center,
                              style: design.text(
                                13,
                                value == actionsOnly
                                    ? FontWeight.w800
                                    : FontWeight.w700,
                                lineHeight: 18,
                                color: value == actionsOnly
                                    ? design.ink
                                    : design.secondary,
                              ),
                            ),
                          ),
                        ),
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

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.training,
    required this.onTap,
  });
  final SelfBuyoutRequest request;
  final bool training;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final tone = selfBuyoutStatusTone(request.status);
    final card = Material(
      color: design.surface,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: design.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(17),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
              child: Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: Text(
                      request.requestNumber,
                      style: design.text(17, FontWeight.w800, lineHeight: 22),
                    ),
                  ),
                  Flexible(
                    flex: 0,
                    child: Container(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .46,
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 3.5),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 5,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: tone.ink(design),
                              shape: BoxShape.circle,
                            ),
                            child: const SizedBox.square(dimension: 6),
                          ),
                          Flexible(
                            child: Text(
                              selfBuyoutStatusLabel(context, request.status),
                              textAlign: TextAlign.end,
                              style: design.text(
                                12,
                                FontWeight.w800,
                                color: tone.ink(design),
                                lineHeight: 17,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            CargoPerforation(
              background: design.background,
              height: 10,
              lineInset: 12,
              strokeWidth: 1,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 11),
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Text(
                      '${formatSelfBuyoutMoney(context, request.requestedCnyAmount)} ¥',
                      style: design.text(
                        16,
                        FontWeight.w700,
                        color: design.secondary,
                        lineHeight: 21,
                      ),
                    ),
                  ),
                  Flexible(
                    flex: 2,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(
                        '${formatSelfBuyoutMoney(context, request.paymentRubAmount)} ₽',
                        textAlign: TextAlign.end,
                        style: design.text(23, FontWeight.w800, lineHeight: 28),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return training
        ? TrainingTarget(
            id: 'selfbuyout.request.open',
            onActivate: onTap,
            child: card,
          )
        : card;
  }
}
