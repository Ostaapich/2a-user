import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../training/presentation/training_target.dart';
import '../data/self_buyout_models.dart';

const _sheetRadius = BorderRadius.vertical(top: Radius.circular(29));

String? selfBuyoutExchangeAccessMessage(
  BuildContext context,
  String? reason,
) => switch (reason) {
  'exchange_approval_required' => tr(
    context,
    ru: 'Обмен открывается, когда на складе есть хотя бы 5 ваших треков. Доступ также действует 60 дней после отправки сборки или отдельной посылки. Для индивидуального доступа напишите в поддержку.',
    zh: '仓库内有至少 5 个运单，或最近 60 天内已发出集运或单件包裹，即可使用兑换功能。如需申请开通，请联系在线客服。',
  ),
  'exchange_inactivity_blocked' => tr(
    context,
    ru: 'За 14 дней после завершения обмена на склад не поступил ни один новый трек. Доступ может восстановить менеджер.',
    zh: '兑换完成后的 14 个自然日内没有新包裹入库。请联系经理恢复兑换权限。',
  ),
  'client_disabled' => tr(
    context,
    ru: 'Обратитесь к менеджеру, чтобы уточнить условия доступа к обмену.',
    zh: '请联系经理了解兑换权限的开通条件。',
  ),
  _ => null,
};

String selfBuyoutUnavailableMessage(
  BuildContext context,
  SelfBuyoutAvailability availability,
) {
  final reason = availability.reason;
  if (reason != 'client_disabled') {
    final message = selfBuyoutExchangeAccessMessage(context, reason);
    if (message != null) return message;
  }
  return switch (reason) {
    'client_disabled' when availability.exchangeAccessManaged => tr(
      context,
      ru: 'Менеджер ограничил доступ к обмену. В поддержке можно уточнить причину и условия восстановления.',
      zh: '经理已限制您的兑换权限。请联系客服了解原因和恢复条件。',
    ),
    'client_disabled' => switch (availability.disabledReason?.trim()) {
      final String message when message.isNotEmpty => message,
      _ => tr(
        context,
        ru: 'Доступ к самовыкупу ограничен для вашего аккаунта.',
        zh: '您的账户已被限制使用自助代购。',
      ),
    },
    'client_inactive' => tr(
      context,
      ru: 'Ваш аккаунт деактивирован.',
      zh: '您的账户已停用。',
    ),
    'feature_disabled' => tr(
      context,
      ru: 'Сервис самовыкупа сейчас отключён.',
      zh: '自助代购服务目前已停用。',
    ),
    'agent_disabled' => tr(
      context,
      ru: 'Самовыкуп отключён для вашего агента.',
      zh: '您的代理当前未开通自助代购。',
    ),
    final String code
        when code == 'missing_2a_requisites' ||
            code.startsWith('missing_requisite:') =>
      tr(context, ru: 'Реквизиты для оплаты пока недоступны.', zh: '收款信息暂不可用。'),
    _ => tr(context, ru: 'Новые заявки сейчас недоступны.', zh: '目前无法创建新申请。'),
  };
}

Future<T?> showSelfBuyoutSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool dismissible = true,
}) => showBlurredModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: dismissible,
  enableDrag: dismissible,
  backgroundColor: CargoDesign(context).surface,
  barrierColor: const Color(0x5914110F),
  backdropBlurSigma: 6,
  mobileBorderRadius: _sheetRadius,
  mobileTopClearance: 34,
  builder: builder,
);

class SelfBuyoutSheet extends StatelessWidget {
  const SelfBuyoutSheet({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.footer,
    this.keyboardAware = false,
    this.maxHeightFactor = .974,
    this.trainingDismiss = false,
    this.busy = false,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? footer;
  final bool keyboardAware;
  final double maxHeightFactor;
  final bool trainingDismiss;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final keyboard = keyboardAware
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    const handle = SizedBox(
      height: 9,
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.only(top: 1),
          child: _SelfBuyoutHandle(),
        ),
      ),
    );
    return PopScope(
      canPop: !busy,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: keyboard),
        child: Material(
          color: design.surface,
          borderRadius: _sheetRadius,
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * maxHeightFactor,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                10,
                16,
                safeBottom.clamp(22, double.infinity).toDouble(),
              ),
              child: DefaultTextStyle.merge(
                style: const TextStyle(letterSpacing: 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 13,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        if (trainingDismiss)
                          TrainingTarget(
                            id: 'selfbuyout.sheet.dismiss',
                            onActivate: busy
                                ? null
                                : () => Navigator.of(context).pop(),
                            child: handle,
                          )
                        else
                          handle,
                        Text(
                          title,
                          style: design.text(
                            24,
                            FontWeight.w800,
                            lineHeight: 29,
                          ),
                        ),
                        if (subtitle case final subtitle?)
                          Text(
                            subtitle,
                            style: design.text(
                              13,
                              FontWeight.w600,
                              color: design.secondary,
                              lineHeight: 18,
                            ),
                          ),
                      ],
                    ),
                    Flexible(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        child: body,
                      ),
                    ),
                    if (footer case final footer?) footer,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelfBuyoutHandle extends StatelessWidget {
  const _SelfBuyoutHandle();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: CargoDesign(context).border,
      borderRadius: BorderRadius.circular(2.5),
    ),
    child: const SizedBox(width: 42, height: 5),
  );
}

class SelfBuyoutPrimaryButton extends StatelessWidget {
  const SelfBuyoutPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.asset,
    this.isLoading = false,
    this.height = 52,
  });

  final String label;
  final String? asset;
  final VoidCallback? onTap;
  final bool isLoading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final enabled = onTap != null && !isLoading;
    return FilledButton(
      onPressed: enabled ? onTap : null,
      style: design
          .filled(height: height)
          .copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? design.inset
                  : design.accent,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? design.secondary
                  : design.onAccent,
            ),
            textStyle: WidgetStatePropertyAll(
              design
                  .text(
                    height == 48 ? 14 : 15,
                    FontWeight.w800,
                    lineHeight: height == 48 ? 18 : 20,
                  )
                  .copyWith(letterSpacing: 0),
            ),
          ),
      child: _ButtonBody(
        label: label,
        asset: asset,
        isLoading: isLoading,
        color: enabled ? design.onAccent : design.secondary,
      ),
    );
  }
}

class SelfBuyoutSecondaryButton extends StatelessWidget {
  const SelfBuyoutSecondaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.asset,
    this.danger = false,
    this.height = 52,
  });

  final String label;
  final String? asset;
  final VoidCallback? onTap;
  final bool danger;
  final double height;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = onTap == null
        ? design.secondary
        : danger
        ? SelfBuyoutTone.danger.ink(design)
        : design.ink;
    return OutlinedButton(
      onPressed: onTap,
      style: design
          .outline(radius: 12, height: height)
          .copyWith(
            foregroundColor: WidgetStatePropertyAll(ink),
            textStyle: WidgetStatePropertyAll(
              design
                  .text(
                    height == 42 ? 14 : 15,
                    FontWeight.w800,
                    lineHeight: height == 42 ? 18 : 20,
                  )
                  .copyWith(letterSpacing: 0),
            ),
          ),
      child: _ButtonBody(label: label, asset: asset, color: ink),
    );
  }
}

class _ButtonBody extends StatelessWidget {
  const _ButtonBody({
    required this.label,
    required this.asset,
    required this.color,
    this.isLoading = false,
  });

  final String label;
  final String? asset;
  final Color color;
  final bool isLoading;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: 8,
    children: [
      if (isLoading)
        SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: color),
        )
      else if (asset case final asset?)
        SelfBuyoutIcon(asset, size: 18, color: color),
      Flexible(child: Text(label, textAlign: TextAlign.center)),
    ],
  );
}

class SelfBuyoutIcon extends StatelessWidget {
  const SelfBuyoutIcon(this.name, {super.key, this.size = 20, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CargoIcon(
    'selfBuyout$name',
    width: size,
    height: size,
    color: color ?? CargoDesign(context).ink,
  );
}

enum SelfBuyoutTone {
  neutral,
  info,
  warning,
  review,
  success,
  danger;

  Color ink(CargoDesign design) => switch (this) {
    neutral => design.ink,
    info => design.statusInk('new'),
    warning => design.statusInk('return_requested'),
    review => design.statusInk('shipped'),
    success => design.statusInk('delivered'),
    danger => design.statusInk('returned'),
  };

  Color fill(CargoDesign design) => switch (this) {
    neutral => design.inset,
    info => design.dark ? const Color(0xFF26384A) : const Color(0xFFE1EFFB),
    warning => design.dark ? const Color(0xFF453720) : const Color(0xFFFFF0D1),
    review => design.dark ? const Color(0xFF3D304B) : const Color(0xFFEFE5FA),
    success => design.dark ? const Color(0xFF243D30) : const Color(0xFFDEF1E5),
    danger => design.dark ? const Color(0xFF482C2B) : const Color(0xFFFBE6E3),
  };
}

class SelfBuyoutNotice extends StatelessWidget {
  const SelfBuyoutNotice({
    super.key,
    required this.title,
    this.description,
    this.asset = 'Info',
    this.tone = SelfBuyoutTone.neutral,
    this.loading = false,
    this.action,
    this.onTap,
    this.surface = false,
  });

  final String title;
  final String? description;
  final String asset;
  final SelfBuyoutTone tone;
  final bool loading;
  final Widget? action;
  final VoidCallback? onTap;
  final bool surface;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = tone.ink(design);
    return Material(
      color: surface ? design.surface : tone.fill(design),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(surface ? 15 : 12),
        side: surface ? BorderSide(color: design.border) : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(surface ? 15 : 12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: description == null && action == null
                ? CrossAxisAlignment.center
                : CrossAxisAlignment.start,
            spacing: surface ? 9 : 10,
            children: [
              Container(
                width: surface ? 34 : 31,
                height: surface ? 34 : 31,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: surface ? tone.fill(design) : design.surface,
                  borderRadius: BorderRadius.circular(surface ? 8 : 9),
                ),
                child: loading
                    ? CargoIcon('trackReviewRefresh', width: 20, color: ink)
                    : SelfBuyoutIcon(asset, color: ink),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: surface ? 3 : 2,
                  children: [
                    Text(
                      title,
                      style: design.text(
                        15,
                        FontWeight.w800,
                        color: ink,
                        lineHeight: surface ? 20 : 19,
                      ),
                    ),
                    if (description case final description?)
                      Text(
                        description,
                        style: design.text(
                          13,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 18,
                        ),
                      ),
                    if (action case final action?) action,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SelfBuyoutPanel extends StatelessWidget {
  const SelfBuyoutPanel({
    super.key,
    required this.child,
    this.title,
    this.asset,
    this.spacing = 8,
    this.padding = const EdgeInsets.all(12),
    this.fill,
    this.hasEdgeCutouts = false,
  });
  final Widget child;
  final String? title;
  final String? asset;
  final double spacing;
  final EdgeInsetsGeometry padding;
  final Color? fill;
  final bool hasEdgeCutouts;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final radius = BorderRadius.circular(15);
    final panel = DecoratedBox(
      decoration: design.box(color: fill, radius: 15),
      child: Padding(
        padding: padding,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: spacing,
          children: [
            if (title case final title?)
              SizedBox(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: asset == null ? 20 : 26,
                  ),
                  child: Row(
                    spacing: 8,
                    children: [
                      if (asset case final asset?)
                        SelfBuyoutIcon(asset, size: 19),
                      Expanded(
                        child: Text(
                          title,
                          style: design.text(
                            16,
                            FontWeight.w800,
                            lineHeight: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            child,
          ],
        ),
      ),
    );
    return hasEdgeCutouts
        ? ClipRRect(borderRadius: radius, child: panel)
        : panel;
  }
}

class SelfBuyoutRows extends StatelessWidget {
  const SelfBuyoutRows(this.rows, {super.key, this.horizontal = 0});

  final List<(String, String)> rows;
  final double horizontal;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index != 0)
            Divider(height: 1, thickness: 1, color: design.border),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: horizontal, vertical: 8),
            child: LayoutBuilder(
              builder: (context, constraints) => Row(
                spacing: 9,
                children: [
                  Expanded(
                    child: Text(
                      row.$1,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 17,
                      ),
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .6,
                    ),
                    child: Text(
                      row.$2,
                      textAlign: TextAlign.end,
                      style: design.text(14, FontWeight.w800, lineHeight: 18),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class SelfBuyoutSourceRow extends StatelessWidget {
  const SelfBuyoutSourceRow({
    super.key,
    required this.asset,
    required this.title,
    required this.onTap,
    this.description,
  });
  final String asset;
  final String title;
  final String? description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: description == null ? 53 : 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              spacing: 10,
              children: [
                SelfBuyoutIcon(asset),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: design.text(15, FontWeight.w800, lineHeight: 20),
                      ),
                      if (description case final description?)
                        Text(
                          description,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 18,
                          ),
                        ),
                    ],
                  ),
                ),
                SelfBuyoutIcon('Next', size: 17, color: design.secondary),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

InputDecoration selfBuyoutInput(
  BuildContext context, {
  String? hint,
  String? suffix,
}) {
  final design = CargoDesign(context);
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(11),
    borderSide: BorderSide(color: design.border),
  );
  return InputDecoration(
    isDense: true,
    constraints: const BoxConstraints(minHeight: 48),
    filled: true,
    fillColor: design.surface,
    hintText: hint,
    hintStyle: design.text(
      15,
      FontWeight.w700,
      color: design.secondary,
      lineHeight: 20,
    ),
    suffixText: suffix,
    suffixStyle: design.text(15, FontWeight.w700, lineHeight: 20),
    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13),
    border: border,
    enabledBorder: border,
    focusedBorder: border.copyWith(
      borderSide: BorderSide(color: design.accent),
    ),
  );
}

SelfBuyoutTone selfBuyoutStatusTone(String status) => switch (status) {
  'new' || 'in_progress' => SelfBuyoutTone.info,
  'awaiting_payment' => SelfBuyoutTone.warning,
  'payment_review' => SelfBuyoutTone.review,
  'completed' => SelfBuyoutTone.success,
  'cancelled' ||
  'receipt_rejected' ||
  'requisites_rejected' => SelfBuyoutTone.danger,
  _ => SelfBuyoutTone.neutral,
};

String selfBuyoutStatusLabel(BuildContext context, String status) =>
    switch (status) {
      'new' => tr(context, ru: 'Новая', zh: '新建'),
      'awaiting_payment' => tr(context, ru: 'Ожидает оплаты', zh: '待付款'),
      'payment_review' => tr(context, ru: 'На проверке', zh: '待审核'),
      'in_progress' => tr(context, ru: 'В работе', zh: '处理中'),
      'completed' => tr(context, ru: 'Выполнена', zh: '已完成'),
      'cancelled' => tr(context, ru: 'Отменена', zh: '已取消'),
      'receipt_rejected' => tr(context, ru: 'Чек отклонён', zh: '凭证已拒绝'),
      'requisites_rejected' => tr(
        context,
        ru: 'Реквизиты отклонены',
        zh: '收款信息已拒绝',
      ),
      _ => tr(context, ru: 'Статус уточняется', zh: '状态待确认'),
    };

String formatSelfBuyoutMoney(BuildContext context, num amount) =>
    NumberFormat.decimalPatternDigits(
      locale: isZh(context) ? 'zh_CN' : 'ru_RU',
      decimalDigits: 2,
    ).format(amount);

String selfBuyoutDate(
  BuildContext context,
  DateTime? date, {
  String fallback = '—',
  bool includeYear = true,
}) {
  if (date == null) return fallback;
  final local = date.toLocal();
  final zh = isZh(context);
  final locale = zh ? 'zh_CN' : 'ru';
  if (!DateFormat.localeExists(locale)) {
    return DateFormat(includeYear ? 'dd.MM.yyyy' : 'dd.MM').format(local);
  }
  final pattern = zh
      ? (includeYear ? 'y年M月d日' : 'M月d日')
      : (includeYear ? 'd MMMM y' : 'd MMMM');
  return DateFormat(pattern, locale).format(local);
}
