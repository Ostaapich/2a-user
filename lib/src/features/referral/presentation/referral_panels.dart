import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../training/presentation/training_target.dart';
import '../data/referral_provider.dart';

extension ReferralDesign on CargoDesign {
  Color get referralBackground =>
      palette?.background ?? (dark ? const Color(0xFF1A1917) : background);
  Color get referralInset =>
      palette?.inset ?? (dark ? const Color(0xFF2D2A25) : inset);
  Color get referralMuted => dark ? const Color(0xFF332F29) : muted;
  Color get referralSecondary =>
      palette?.secondary ?? (dark ? const Color(0xFFCFC7BB) : secondary);

  TextStyle referralText(
    double size,
    FontWeight weight, {
    Color? color,
    double? lineHeight,
  }) => text(
    size,
    weight,
    color: color,
    lineHeight: lineHeight,
  ).copyWith(letterSpacing: 0);
}

String referralDisplayName(BuildContext context, ReferralData data) {
  final values = [
    data.referredByName,
    data.referredByCode,
  ].whereType<String>().where((text) => text.trim().isNotEmpty);
  return values.isEmpty
      ? tr(context, ru: 'Код уже привязан', zh: '邀请码已绑定')
      : values.join(' · ');
}

String _quantity(BuildContext context, double value) =>
    NumberFormat('0.##', AppCopy.languageOf(context)).format(value);

String _kg(BuildContext context, double value) => tr(
  context,
  ru: '${_quantity(context, value)} кг',
  be: '${_quantity(context, value)} кг',
  en: '${_quantity(context, value)} kg',
  zh: '${_quantity(context, value)} 公斤',
);

class ReferralTicket extends StatelessWidget {
  const ReferralTicket({super.key, required this.code, required this.onCopy});

  final String code;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: design.surface,
      borderOnForeground: false,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: design.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 2,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 68),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        spacing: 9,
                        children: [
                          ReferralGlyph(
                            'referralCode',
                            size: 31,
                            fill: design.referralMuted,
                          ),
                          Expanded(
                            child: Text(
                              tr(context, ru: 'Пригласить клиента', zh: '邀请客户'),
                              style: design.referralText(
                                14,
                                FontWeight.w800,
                                lineHeight: 19,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: design.accent,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(12),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            tr(context, ru: 'Ваш код', zh: '您的邀请码'),
                            style: design.referralText(
                              12,
                              FontWeight.w700,
                              color: design.onAccent,
                              lineHeight: 17,
                            ),
                          ),
                          Text(
                            code,
                            style: design.referralText(
                              20,
                              FontWeight.w800,
                              color: design.onAccent,
                              lineHeight: 24,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          CargoPerforation(
            background: design.referralBackground,
            height: 10,
            lineInset: 12,
            strokeWidth: 1,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 12),
            child: TrainingTarget(
              id: 'referral.copy',
              child: ReferralAction(
                label: tr(context, ru: 'Скопировать код', zh: '复制邀请码'),
                icon: 'referralCopy',
                height: 48,
                onPressed: onCopy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ReferralBalance extends StatelessWidget {
  const ReferralBalance({super.key, required this.data});

  final ReferralData data;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final entries = [
      (
        tr(context, ru: 'Баланс', zh: '余额'),
        _kg(context, data.referralKgBalance),
      ),
      (
        tr(context, ru: 'Лимит списания', zh: '抵扣上限'),
        '${_quantity(context, data.maxBonusPercent)}%',
      ),
      (tr(context, ru: 'Приглашено', zh: '已邀请'), '${data.referrals.length}'),
    ];
    return DecoratedBox(
      decoration: design.box(color: design.referralMuted, radius: 13),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        child: Row(
          children: [
            for (final (index, datum) in entries.indexed) ...[
              if (index > 0)
                SizedBox(
                  width: 1,
                  height: 30,
                  child: ColoredBox(color: design.border),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 4, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 1,
                    children: [
                      Text(
                        datum.$1,
                        style: design.referralText(
                          12,
                          FontWeight.w700,
                          color: design.referralSecondary,
                          lineHeight: 17,
                        ),
                      ),
                      Text(
                        datum.$2,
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
            ],
          ],
        ),
      ),
    );
  }
}

class ReferralGlyph extends StatelessWidget {
  const ReferralGlyph(
    this.asset, {
    super.key,
    this.size = 34,
    this.color,
    this.fill,
  });

  final String asset;
  final double size;
  final Color? color;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final innerGlyph =
        asset == 'referralInfo' ||
        asset == 'referralSpin' ||
        asset == 'referralWarning' ||
        asset == 'referralRetry' ||
        asset == 'referralCopy' ||
        asset == 'referralNoticeCheck' ||
        asset == 'referralStatusTimer';
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill ?? design.referralInset,
        borderRadius: BorderRadius.circular(
          size == 31 && asset == 'referralCode' ? 8 : 9,
        ),
      ),
      child: CargoIcon(
        asset,
        width: innerGlyph ? 20 : size,
        height: innerGlyph ? 20 : size,
        color: color ?? design.ink,
      ),
    );
  }
}

class ReferralRow extends StatelessWidget {
  const ReferralRow({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.onTap,
  });

  final String icon;
  final String title;
  final String description;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final radius = BorderRadius.circular(15);
    final child = _ListRow(
      leading: ReferralGlyph(icon),
      title: title,
      description: description,
      trailing: onTap == null
          ? null
          : CargoIcon('referralNext', width: 17, height: 17, color: design.ink),
    );
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: design.border),
      ),
      child: onTap == null
          ? child
          : InkWell(onTap: onTap, borderRadius: radius, child: child),
    );
  }
}

class ReferralClients extends StatelessWidget {
  const ReferralClients({super.key, required this.data});
  final ReferralData data;

  @override
  Widget build(BuildContext context) {
    final empty = data.referrals.isEmpty;
    final design = CargoDesign(context);
    return _Group(
      title: tr(context, ru: 'Приглашённые клиенты', zh: '受邀客户'),
      count: data.referrals.length,
      children: [
        if (empty)
          _ListRow(
            leading: const ReferralGlyph('referralUsers'),
            title: tr(context, ru: 'Пока никого нет', zh: '暂无受邀客户'),
            description: tr(
              context,
              ru: 'Отправьте свой код друзьям или коллегам.',
              zh: '将邀请码发送给好友或同事。',
            ),
          )
        else
          for (final person in data.referrals)
            _ListRow(
              leading: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: design.referralMuted,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  person.fullName
                          ?.trim()
                          .characters
                          .firstOrNull
                          ?.toUpperCase() ??
                      '·',
                  style: design.referralText(
                    15,
                    FontWeight.w800,
                    lineHeight: 19,
                  ),
                ),
              ),
              verticalPadding: 9,
              title: person.fullName ?? tr(context, ru: 'Клиент', zh: '客户'),
              description: _paidInvoices(context, person.paidInvoicesCount),
              descriptionColor: person.paidInvoicesCount == 0
                  ? _warning(design)
                  : null,
            ),
      ],
    );
  }

  String _paidInvoices(BuildContext context, int count) {
    if (count == 0) {
      return tr(context, ru: 'Ожидает первой оплаты', zh: '等待首次付款');
    }
    return tr(
      context,
      ru: Intl.plural(
        count,
        locale: 'ru',
        one: '$count оплаченный счёт',
        few: '$count оплаченных счёта',
        other: '$count оплаченных счетов',
      ),
      en: Intl.plural(
        count,
        locale: 'en',
        one: '$count paid invoice',
        other: '$count paid invoices',
      ),
      be: Intl.plural(
        count,
        locale: 'be',
        one: '$count аплачаны рахунак',
        few: '$count аплачаныя рахункі',
        other: '$count аплачаных рахункаў',
      ),
      zh: '已支付 $count 张账单',
    );
  }
}

class ReferralHistory extends StatelessWidget {
  const ReferralHistory({super.key, required this.data});
  final ReferralData data;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final date = DateFormat('dd.MM.yyyy');
    return _Group(
      title: tr(context, ru: 'История бонусов', zh: '奖励记录'),
      count: data.transactions.length,
      children: [
        if (data.transactions.isEmpty)
          _ListRow(
            leading: const ReferralGlyph('referralTimer'),
            title: tr(context, ru: 'Операций пока нет', zh: '暂无交易'),
            description: tr(
              context,
              ru: 'Здесь появятся начисления и списания бонусов.',
              zh: '这里会显示奖励的发放和扣除。',
            ),
          )
        else
          for (final entry in data.transactions)
            _historyRow(context, design, date, entry),
      ],
    );
  }

  Widget _historyRow(
    BuildContext context,
    CargoDesign design,
    DateFormat date,
    ReferralTransaction entry,
  ) {
    final negative =
        entry.kgAmount < 0 ||
        const {
          'used',
          'expired',
          'early_payment_reversal',
        }.contains(entry.type);
    final (icon, title) = switch (entry.type) {
      'earned' => (
        'referralGift',
        tr(context, ru: 'Начислено за приглашение', zh: '邀请奖励'),
      ),
      'used' => (
        'referralReceipt',
        tr(context, ru: 'Списано при оплате', zh: '付款抵扣'),
      ),
      'referee_bonus' => (
        'referralGift',
        tr(context, ru: 'Стартовый бонус', zh: '注册奖励'),
      ),
      'expired' => (
        'referralTimer',
        tr(context, ru: 'Истёк срок действия', zh: '奖励已到期'),
      ),
      'admin_credit' when negative => (
        'referralMinus',
        tr(context, ru: 'Списано администратором', zh: '管理员扣除'),
      ),
      'admin_credit' => (
        'referralCheck',
        tr(context, ru: 'Начислено администратором', zh: '管理员发放'),
      ),
      'early_payment_reversal' => (
        'referralMinus',
        tr(context, ru: 'Отменён бонус за раннюю оплату', zh: '提前付款奖励已撤销'),
      ),
      'early_payment_bonus' => (
        'referralGift',
        tr(context, ru: 'Бонус за раннюю оплату', zh: '提前付款奖励'),
      ),
      'korobysh_exchange' => (
        'referralGift',
        tr(context, ru: 'Обмен монет Коробыша', zh: '小龙金币兑换'),
      ),
      'payment_gift_bonus' => (
        'referralGift',
        tr(context, ru: 'Подарок за оплату', zh: '付款赠礼'),
      ),
      'payment_gift_reversal' => (
        'referralMinus',
        tr(context, ru: 'Отменён подарок за оплату', zh: '付款赠礼已撤销'),
      ),
      'payment_gift_use_cancelled' => (
        'referralCheck',
        tr(context, ru: 'Бонусные кг возвращены', zh: '奖励公斤数已退回'),
      ),
      _ => ('referralInfo', tr(context, ru: 'Операция с бонусами', zh: '奖励交易')),
    };
    final expired = entry.type == 'expired';
    final positiveInk = design.dark
        ? const Color(0xFFA4E5BB)
        : const Color(0xFF206148);
    final ink = expired
        ? _warning(design)
        : (negative ? design.ink : positiveInk);
    final fill = expired
        ? (design.dark ? const Color(0xFF412A14) : const Color(0xFFFFF0D1))
        : (negative
              ? design.inset
              : (design.dark
                    ? const Color(0xFF1A382B)
                    : const Color(0xFFDEF1E5)));
    // Older entries encode the public invoice number in the description.
    final number =
        RegExp(r'#([^\s]+)').firstMatch(entry.description ?? '')?.group(1) ??
        entry.invoiceId?.toString();
    final day = date.format(entry.createdAt.toLocal());
    final expiry = entry.expiresAt;
    return _ListRow(
      leading: ReferralGlyph(icon, size: 33, color: ink, fill: fill),
      title: title,
      verticalPadding: 9,
      descriptionSize: 12,
      description: number == null
          ? day
          : tr(
              context,
              ru: 'Счёт $number · $day',
              en: 'Invoice $number · $day',
              be: 'Рахунак $number · $day',
              zh: '账单 $number · $day',
            ),
      footnote: expiry == null || negative
          ? null
          : tr(
              context,
              ru: 'Действует до ${date.format(expiry.toLocal())}',
              en: 'Up to ${date.format(expiry.toLocal())}',
              be: 'Дзейнічае да ${date.format(expiry.toLocal())}',
              zh: '有效期至 ${date.format(expiry.toLocal())}',
            ),
      trailing: Text(
        '${negative ? '−' : '+'}${_kg(context, entry.kgAmount.abs())}',
        textAlign: TextAlign.end,
        style: design.referralText(
          15,
          FontWeight.w800,
          color: ink,
          lineHeight: 19,
        ),
      ),
    );
  }
}

Color _warning(CargoDesign design) =>
    design.dark ? const Color(0xFFFFD794) : const Color(0xFF815000);

class _Group extends StatelessWidget {
  const _Group({
    required this.title,
    required this.count,
    required this.children,
  });

  final String title;
  final int count;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 25),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: design.referralText(
                    17,
                    FontWeight.w800,
                    lineHeight: 22,
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: design.referralMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    '$count',
                    style: design.referralText(
                      12,
                      FontWeight.w700,
                      color: design.referralSecondary,
                      lineHeight: 15,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        DecoratedBox(
          decoration: design.box(radius: 15),
          child: Column(
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) Divider(height: 1, color: design.border),
                child,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.leading,
    required this.title,
    required this.description,
    this.descriptionColor,
    this.descriptionSize = 13,
    this.verticalPadding = 10,
    this.footnote,
    this.trailing,
  });

  final Widget leading;
  final String title;
  final String description;
  final Color? descriptionColor;
  final double descriptionSize;
  final double verticalPadding;
  final String? footnote;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final subtitle = design.referralText(
      descriptionSize,
      FontWeight.w600,
      color: descriptionColor ?? design.referralSecondary,
      lineHeight: descriptionSize + 4,
    );
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding, horizontal: 12),
      child: Row(
        spacing: 10,
        children: [
          leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  title,
                  style: design.referralText(
                    15,
                    FontWeight.w800,
                    lineHeight: 19,
                  ),
                ),
                Text(description, style: subtitle),
                if (footnote != null) Text(footnote!, style: subtitle),
              ],
            ),
          ),
          if (trailing != null)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 105),
              child: trailing!,
            ),
        ],
      ),
    );
  }
}

class ReferralAction extends StatelessWidget {
  const ReferralAction({
    super.key,
    required this.label,
    this.onPressed,
    this.icon,
    this.busy = false,
    this.primary = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final bool busy;
  final bool primary;
  final double height;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final color = onPressed == null
        ? design.referralSecondary
        : (primary ? design.onAccent : design.ink);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: height == 42 ? 6 : 8,
      children: [
        if (busy)
          SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: color),
          )
        else if (icon != null)
          CargoIcon(
            icon!,
            width: height == 42 ? 17 : 18,
            height: height == 42 ? 17 : 18,
            color: color,
          ),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: design.referralText(
              height == 52 ? 15 : (height == 48 ? 14 : 13),
              FontWeight.w800,
              color: color,
              lineHeight: height == 52 ? 20 : 18,
            ),
          ),
        ),
      ],
    );
    if (primary) {
      return FilledButton(
        onPressed: onPressed,
        style: design
            .filled(height: height)
            .copyWith(
              backgroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? design.inset
                    : design.accent,
              ),
            ),
        child: content,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: design.outline(radius: height == 42 ? 10 : 12, height: height),
      child: content,
    );
  }
}

class ReferralNotice extends StatelessWidget {
  const ReferralNotice({
    super.key,
    required this.title,
    this.description,
    this.warning = false,
    this.success = false,
    this.statusCheck = false,
    this.linked = false,
  });

  final String title;
  final String? description;
  final bool warning;
  final bool success;
  final bool statusCheck;
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final tone = warning
        ? (
            _warning(design),
            design.dark ? const Color(0xFF412A14) : const Color(0xFFFFF0D1),
          )
        : linked
        ? (
            design.dark ? const Color(0xFFA9D7FF) : const Color(0xFF225C98),
            design.dark ? const Color(0xFF1D334D) : const Color(0xFFE1EFFB),
          )
        : success
        ? (
            design.dark ? const Color(0xFFA4E5BB) : const Color(0xFF206148),
            design.dark ? const Color(0xFF1A382B) : const Color(0xFFDEF1E5),
          )
        : (
            design.statusInk('returned'),
            design.dark ? const Color(0xFF432425) : const Color(0xFFFBE6E3),
          );
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tone.$2,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              ReferralGlyph(
                linked
                    ? 'referralLink'
                    : success
                    ? 'referralNoticeCheck'
                    : (statusCheck ? 'referralStatusTimer' : 'referralWarning'),
                size: 31,
                color: tone.$1,
                fill: design.surface,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      style: design.referralText(
                        15,
                        FontWeight.w800,
                        color: tone.$1,
                        lineHeight: 19,
                      ),
                    ),
                    if (description != null)
                      Text(
                        description!,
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
            ],
          ),
        ),
      ),
    );
  }
}
