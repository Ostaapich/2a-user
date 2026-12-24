import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import 'cargo_post_entry.dart';
import 'post_design.dart';
import 'post_mode_labels.dart';
import 'post_mode_transition.dart';

part 'post_more.dart';

String postState(BuildContext context, String? value) => switch (value) {
  'preparing' => tr(context, ru: 'Подготовка на складе', zh: '仓库备货中'),
  'packed' => tr(context, ru: 'Посылка упакована и взвешена', zh: '包裹已打包称重'),
  'photo_ready' => tr(context, ru: 'Фотоотчёт готов', zh: '照片报告已完成'),
  'invoiced' => tr(context, ru: 'Счёт выставлен', zh: '账单已开具'),
  'registered' => tr(context, ru: 'Присвоен трек eTower', zh: '已生成 eTower 运单'),
  'labeled' => tr(context, ru: 'Этикетка готова', zh: '面单已生成'),
  'manifested' => tr(context, ru: 'Передана eTower', zh: '已交给 eTower'),
  'vladivostok' => tr(
    context,
    ru: 'На складе во Владивостоке',
    zh: '已到符拉迪沃斯托克仓',
  ),
  'cdek_registered' => tr(context, ru: 'Доставка СДЭК', zh: 'СДЭК 配送'),
  'DELIVERED' || 'delivered' => tr(context, ru: 'Доставлена', zh: '已送达'),
  'cancelled' => tr(context, ru: 'Отменена', zh: '已取消'),
  'approved' => tr(context, ru: 'Данные проверены', zh: '资料已审核'),
  'rejected' => tr(context, ru: 'Уточните данные', zh: '请核对资料'),
  'pending' => tr(context, ru: 'На проверке', zh: '审核中'),
  'CCD' => tr(context, ru: 'Таможня пройдена', zh: '已完成清关'),
  'SCN' => tr(context, ru: 'Посылка отсканирована', zh: '包裹已扫描'),
  'ACCEPTED' => tr(context, ru: 'Принята СДЭК', zh: 'СДЭК 已收件'),
  'RECEIVED_AT_SHIPMENT_WAREHOUSE' => tr(
    context,
    ru: 'Принята на складе СДЭК',
    zh: 'СДЭК 仓库已收件',
  ),
  'SENT_TO_TRANSIT_CITY' || 'SENT_TO_RECIPIENT_CITY' => tr(
    context,
    ru: 'В пути по России',
    zh: '在俄罗斯境内运输',
  ),
  'ACCEPTED_AT_RECIPIENT_CITY_WAREHOUSE' || 'ARRIVED_AT_RECIPIENT_CITY' => tr(
    context,
    ru: 'Прибыла в город получателя',
    zh: '已到达收件城市',
  ),
  'TAKEN_BY_COURIER' => tr(context, ru: 'Передана курьеру', zh: '已交给派送员'),
  'READY_FOR_PICKUP' || 'ACCEPTED_AT_PICK_UP_POINT' => tr(
    context,
    ru: 'Можно забрать в ПВЗ',
    zh: '已到自提点',
  ),
  'cdek_pickup_booked' => tr(
    context,
    ru: 'Заказан забор СДЭК',
    zh: '已预约 СДЭК 取件',
  ),
  'RETURNED' => tr(context, ru: 'Посылка возвращается', zh: '包裹退回中'),
  'NOT_DELIVERED' => tr(context, ru: 'Нужно уточнить доставку', zh: '请核对配送情况'),
  _ => tr(context, ru: 'Обновление доставки', zh: '配送已更新'),
};

String postErrorText(BuildContext context, Object error) {
  final value = error is DioException ? error.response?.data : null;
  final code = value is Map ? value['code'] : null;
  return switch (code) {
    'post_invalid_input' => tr(
      context,
      ru: 'Проверьте заполненные поля и отправьте снова.',
      zh: '请检查填写内容后重试。',
    ),
    'post_disabled' => tr(
      context,
      ru: '2A POST пока недоступен у вашей компании.',
      zh: '您的公司暂未开通 2A POST。',
    ),
    'post_passport_not_approved' => tr(
      context,
      ru: 'Для расчёта оператор 2A должен проверить паспорт. Статус есть в профиле POST.',
      zh: '请等待 2A 审核护照，可在 POST 个人资料查看。',
    ),
    'post_city_unavailable' => tr(
      context,
      ru: 'Доставка в этот город недоступна. Выберите другой город.',
      zh: '暂不支持配送到该城市，请选择其他城市。',
    ),
    'post_rate_unavailable' || 'post_settings_incomplete' => tr(
      context,
      ru: 'Тариф пока недоступен. Повторите расчёт позже.',
      zh: '暂时无法获取费率，请稍后重试。',
    ),
    'post_carriers_not_configured' ||
    'post_carrier_response_invalid' ||
    'post_carrier_unavailable' => tr(
      context,
      ru: 'Сервис доставки сейчас недоступен. Попробуйте позже.',
      zh: '配送服务暂不可用，请稍后重试。',
    ),
    'post_quote_changed' => tr(
      context,
      ru: 'Расчёт обновился. Проверьте новую сумму перед выставлением счёта.',
      zh: '报价已更新，请核对新金额。',
    ),
    'post_tracks_unavailable' => tr(
      context,
      ru: 'Один из треков уже оформлен или ждёт приёмки. Обновите список.',
      zh: '部分运单已被选用或尚未入库，请刷新。',
    ),
    'post_waiting_for_packing' => tr(
      context,
      ru: 'Расчёт появится после упаковки и взвешивания на складе.',
      zh: '仓库打包称重后即可报价。',
    ),
    'post_waiting_for_photo' => tr(
      context,
      ru: 'Склад готовит фотоотчёт. Вернитесь к расчёту позже.',
      zh: '仓库正在拍照，请稍后报价。',
    ),
    'post_track_in_cargo' => tr(
      context,
      ru: 'Этот трек уже зарегистрирован в Cargo.',
      zh: '该运单已在 Cargo 登记。',
    ),
    'post_track_already_exists' => tr(
      context,
      ru: 'Этот трек уже зарегистрирован. Проверьте номер и код клиента.',
      zh: '该运单已登记，请核对快递单号和客户编号。',
    ),
    'post_client_code_not_found' => tr(
      context,
      ru: 'Код клиента недоступен. Обновите список кодов.',
      zh: '客户编号不可用，请刷新编号列表。',
    ),
    'post_track_already_packed' => tr(
      context,
      ru: 'Состав трека уже зафиксирован в отправке.',
      zh: '该运单已加入包裹。',
    ),
    'post_office_unavailable' => tr(
      context,
      ru: 'Этот ПВЗ сейчас недоступен. Выберите другой пункт.',
      zh: '该自提点不可用，请另选。',
    ),
    'post_carrier_rejected' => tr(
      context,
      ru: 'Перевозчик не подтвердил выбранные условия. Проверьте способ доставки или обратитесь в поддержку.',
      zh: '承运商未确认配送条件，请核对或联系客服。',
    ),
    _ => ErrorUtils.getErrorInfo(error).getMessage(context),
  };
}

class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final decoration = PostDesign(context).card(color: color);
    return Container(
      width: double.infinity,
      decoration: decoration,
      child: Material(
        type: MaterialType.transparency,
        borderRadius: decoration.borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class PostSetupNotice extends StatelessWidget {
  const PostSetupNotice({super.key, required this.onRefresh});
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) => PostCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          tr(context, ru: '2A POST ещё не настроен', zh: '2A POST 尚未配置完成'),
          style: PostDesign(context).text(19, FontWeight.w800),
        ),
        Text(
          tr(
            context,
            ru: 'Добавлять треки и оформлять отправки можно будет после настройки склада и тарифа. Обновите страницу позже или обратитесь в поддержку.',
            zh: '仓库和运费设置完成后，即可添加运单和创建包裹。请稍后刷新或联系客服。',
          ),
        ),
        PostFormButton(
          tr(context, ru: 'Обновить', zh: '刷新'),
          onPressed: onRefresh,
        ),
      ],
    ),
  );
}

class PostPassportEntry extends ConsumerWidget {
  const PostPassportEntry({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(postOverviewProvider).value;
    if (data?['setupRequired'] == true ||
        !(postEnabled(data) || data?['hasHistory'] == true)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: OutlinedButton.icon(
        icon: const Icon(Icons.badge_outlined),
        label: Text(
          tr(context, ru: 'Паспортные данные 2A POST', zh: '2A POST 护照资料'),
        ),
        onPressed: () => context.push('/post/passport'),
      ),
    );
  }
}

class PostSectionTitle extends StatelessWidget {
  const PostSectionTitle(this.title, {super.key, this.onBack, this.subtitle});
  final String title;
  final VoidCallback? onBack;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final compact = MediaQuery.sizeOf(context).width <= 320;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (onBack != null) ...[
              IconButton(
                tooltip: tr(context, ru: 'Назад', zh: '返回'),
                style: IconButton.styleFrom(
                  minimumSize: const Size(35, 40),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: d.surface,
                  padding: EdgeInsets.zero,
                  side: BorderSide(color: d.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(d.bubble ? 18 : 7),
                  ),
                ),
                onPressed: onBack,
                icon: PostIcon('back', color: d.secondary),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(top: onBack == null ? 0 : 3),
                child: Text(
                  title,
                  style: d.text(
                    compact ? 27 : 31,
                    FontWeight.w800,
                    height: compact ? 30 / 27 : 34 / 31,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (subtitle != null) ...[
          SizedBox(height: onBack == null ? 8 : 5),
          Text(
            subtitle!,
            style: d.text(
              14,
              FontWeight.w500,
              height: 18 / 14,
              color: d.secondary,
            ),
          ),
        ],
      ],
    );
  }
}

class PostFormButton extends StatelessWidget {
  const PostFormButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.outlined = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.standard,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
          ),
          side: outlined || onPressed == null
              ? BorderSide(color: d.border)
              : BorderSide.none,
          backgroundColor: outlined ? d.surface : d.mint,
          foregroundColor: outlined ? d.ink : d.deep,
          disabledBackgroundColor: d.inset,
          disabledForegroundColor: d.secondary,
          textStyle: d.text(15, FontWeight.w800, height: 18 / 15),
        ),
        child: Text(label, textAlign: TextAlign.center),
      ),
    );
  }
}

class PostStateBadge extends StatelessWidget {
  const PostStateBadge(
    this.label, {
    super.key,
    this.warning = false,
    this.neutral = false,
    this.minWidth = 0,
    this.backgroundColor,
    this.foregroundColor,
  });
  final String label;
  final bool warning;
  final bool neutral;
  final double minWidth;
  final Color? backgroundColor;
  final Color? foregroundColor;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final dark = !d.bubble;
    final bg = neutral
        ? d.inset
        : warning
        ? (dark ? const Color(0xff483d2e) : const Color(0xfffff1d5))
        : d.success;
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(minWidth: minWidth),
        padding: EdgeInsets.symmetric(
          horizontal: minWidth > 0 ? 5 : 10,
          vertical: 5.5,
        ),
        decoration: BoxDecoration(
          color: backgroundColor ?? bg,
          borderRadius: BorderRadius.circular(d.bubble ? 12.5 : 5),
        ),
        child: Text(
          label,
          textAlign: minWidth > 0 ? TextAlign.center : null,
          style: d.text(
            12,
            FontWeight.w800,
            height: 14 / 12,
            color:
                foregroundColor ??
                (neutral
                    ? d.secondary
                    : warning
                    ? d.warning
                    : d.accent),
          ),
        ),
      ),
    );
  }
}

class PostInfoRow extends StatelessWidget {
  const PostInfoRow({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
  });
  final String icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: 30,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: d.inset,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: PostIcon(icon, size: 18, color: d.accent),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      Text(
                        title,
                        style: d.text(14, FontWeight.w800, height: 17 / 14),
                      ),
                      Text(
                        value,
                        maxLines: onTap == null ? null : 2,
                        overflow: onTap == null ? null : TextOverflow.ellipsis,
                        style: d.text(
                          12,
                          FontWeight.w500,
                          height: 15 / 12,
                          color: d.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onTap != null)
                PostIcon('chevron', size: 17, color: d.secondary),
            ],
          ),
        ),
      ),
    );
  }
}

class PostWideButton extends StatelessWidget {
  const PostWideButton(
    this.label, {
    super.key,
    required this.onPressed,
    this.outlined = false,
    this.width,
    this.icon,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool outlined;
  final double? width;
  final String? icon;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return SizedBox(
      width: width,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          visualDensity: VisualDensity.standard,
          minimumSize: const Size(44, 44),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(d.controlRadius),
          ),
          side: outlined || onPressed == null
              ? BorderSide(color: d.border)
              : BorderSide.none,
          padding: EdgeInsets.symmetric(
            horizontal: width == null ? 16 : 8,
            vertical: 10,
          ),
          backgroundColor: outlined ? d.surface : d.mint,
          foregroundColor: outlined ? d.ink : d.deep,
          disabledBackgroundColor: d.inset,
          disabledForegroundColor: d.secondary,
          textStyle: d.text(14, FontWeight.w800, height: 17 / 14),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              PostIcon(icon!, size: 20, color: outlined ? d.accent : d.deep),
              const SizedBox(width: 5),
            ],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ],
        ),
      ),
    );
  }
}

class PostWideTitle extends StatelessWidget {
  const PostWideTitle(
    this.title, {
    super.key,
    this.subtitle,
    this.action,
    this.onBack,
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final trailing =
        action ??
        (onBack == null
            ? null
            : PostWideButton(
                tr(context, ru: 'Назад', zh: '返回'),
                icon: 'back',
                width: 104,
                outlined: true,
                onPressed: onBack,
              ));
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: d.text(34, FontWeight.w800, height: 40 / 34)),
        if (subtitle == null) const SizedBox(height: 1),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            style: d.text(
              15,
              FontWeight.w500,
              color: d.secondary,
              height: 18 / 15,
            ),
          ),
        ],
      ],
    );
    if (trailing == null) {
      return Align(alignment: Alignment.centerLeft, child: heading);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: heading),
        const SizedBox(width: 14),
        Padding(padding: const EdgeInsets.only(top: 3), child: trailing),
      ],
    );
  }
}
