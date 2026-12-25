import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/cargo_design.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import 'package:intl/intl.dart';
import '../../../core/utils/locale_text.dart';
import '../data/client_loyalty_provider.dart';
import '../domain/client_loyalty.dart';

String loyaltyTierLabel(BuildContext context, String tier) => switch (tier) {
  'silver' => tr(context, ru: 'Серебро', zh: '白银'),
  'gold' => tr(context, ru: 'Золото', zh: '黄金'),
  'platinum' => tr(context, ru: 'Платина', zh: '铂金'),
  _ => tr(context, ru: 'Базовый', zh: '基础'),
};

bool isLoyaltyErrorCode(String? code) =>
    code?.startsWith('loyalty_') == true ||
    const {
      'insufficient_loyalty_points',
      'reward_disabled',
      'invalid_track',
      'invalid_reward',
      'invalid_wish',
      'invalid_request_id',
      'PHOTO_REPORT_NOT_ALLOWED_FOR_STATUS',
      'duplicate_photo_request',
      'reward_refunded',
      'request_id_conflict',
    }.contains(code);

String loyaltyErrorText(BuildContext context, String? code) => switch (code) {
  'loyalty_insufficient_balance' || 'insufficient_loyalty_points' => tr(
    context,
    ru: 'Недостаточно бонусов. Баланс мог измениться — откройте выбор заново.',
    zh: '积分不足，余额可能已变更，请重新打开选择。',
  ),
  'loyalty_pending_request_changed' => tr(
    context,
    ru: 'Предыдущий запрос ещё не подтверждён. Повторите его с исходными пожеланиями.',
    zh: '上一项申请尚未确认，请使用原来的要求重试。',
  ),
  'loyalty_identity_changed' => tr(
    context,
    ru: 'Аккаунт изменился. Откройте запрос заново.',
    zh: '账户已变更，请重新打开申请。',
  ),
  'loyalty_disabled' || 'reward_disabled' => tr(
    context,
    ru: 'Программа бонусов сейчас недоступна. Бонусы не будут заменены платной услугой.',
    zh: '积分计划目前不可用，不会自动改为收费服务。',
  ),
  'reward_refunded' => tr(
    context,
    ru: 'Предыдущий запрос отменён, бонусы возвращены. Можно оформить новый запрос вручную.',
    zh: '上一项申请已取消，积分已退回。您可以手动提交新申请。',
  ),
  'request_id_conflict' => tr(
    context,
    ru: 'Параметры ранее отправленного запроса отличаются. Обновите список и обратитесь к менеджеру, если запрос не отображается.',
    zh: '先前提交的申请参数不一致，请刷新列表；如未显示申请，请联系经理。',
  ),
  'invalid_track' || 'PHOTO_REPORT_NOT_ALLOWED_FOR_STATUS' => tr(
    context,
    ru: 'Для запроса нужен ваш трек в ожидании. Обновите список и выберите доступный трек.',
    zh: '请选择属于您且待入库的运单，请刷新列表后重试。',
  ),
  'duplicate_photo_request' => tr(
    context,
    ru: 'Для этого трека уже есть активный запрос. Обновите список.',
    zh: '该运单已有处理中的申请，请刷新列表。',
  ),
  'invalid_wish' => tr(
    context,
    ru: 'Заполните пожелания к фотоотчёту или видео и повторите запрос.',
    zh: '请填写照片报告或视频的具体要求后重试。',
  ),
  _ => tr(
    context,
    ru: 'Не удалось подтвердить бонусный запрос. Повторите с теми же пожеланиями: повторное списание защищено.',
    zh: '无法确认积分申请。请使用相同要求重试，重复提交不会重复扣分。',
  ),
};

class ProfileLoyaltyPage extends ConsumerWidget {
  const ProfileLoyaltyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AppRefreshIndicator(
    onRefresh: () async {
      try {
        ref.invalidate(clientLoyaltyProvider);
        await ref.read(clientLoyaltyProvider.future);
      } catch (_) {
        // The page shows the current error and retry action.
      }
    },
    isRefreshSuccessful: () => !ref.read(clientLoyaltyProvider).hasError,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: cargoProfilePagePadding(context),
      children: [
        CargoProfileHeader(
          title: tr(context, ru: 'Бонусы и уровень', zh: '积分与会员等级'),
        ),
        const SizedBox(height: 17),
        const ClientLoyaltySection(showStates: true),
      ],
    ),
  );
}

/// A server without the optional loyalty capability keeps the profile usable.
class ClientLoyaltySection extends ConsumerWidget {
  const ClientLoyaltySection({super.key, this.showStates = false});
  final bool showStates;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(clientLoyaltyProvider);
    void refresh() => ref.invalidate(clientLoyaltyProvider);
    return summary.when(
      loading: () => showStates
          ? const CargoProfileSkeleton([137, 190, 144])
          : const SizedBox.shrink(),
      error: (_, _) => showStates
          ? CargoProfileRetryCard(
              title: tr(
                context,
                ru: 'Не удалось загрузить бонусы',
                zh: '无法加载积分',
              ),
              message: tr(
                context,
                ru: 'Проверьте подключение и попробуйте ещё раз.',
                zh: '请检查网络连接，然后重试。',
              ),
              onRetry: refresh,
            )
          : const SizedBox.shrink(),
      data: (value) => value == null
          ? showStates
                ? CargoProfileNotice(
                    title: tr(
                      context,
                      ru: 'Программа бонусов недоступна',
                      zh: '积分计划不可用',
                    ),
                    icon: 'profileGift',
                    error: false,
                  )
                : const SizedBox.shrink()
          : ClientLoyaltyCard(
              value: value,
              onRefresh: refresh,
              onClaimGift: (tier) async {
                await ref.read(clientLoyaltyApiProvider).claimGift(tier);
                if (context.mounted) refresh();
              },
            ),
    );
  }
}

class ClientLoyaltyCard extends StatefulWidget {
  const ClientLoyaltyCard({
    super.key,
    required this.value,
    required this.onRefresh,
    required this.onClaimGift,
  });

  final ClientLoyalty value;
  final VoidCallback onRefresh;
  final Future<void> Function(String tier) onClaimGift;

  @override
  State<ClientLoyaltyCard> createState() => _ClientLoyaltyCardState();
}

class _ClientLoyaltyCardState extends State<ClientLoyaltyCard> {
  String? _claiming;
  String? _claimError;

  Future<void> _claim(String tier) async {
    if (_claiming != null) return;
    setState(() {
      _claiming = tier;
      _claimError = null;
    });
    try {
      await widget.onClaimGift(tier);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _claimError = tr(
          context,
          ru: 'Не удалось подтвердить заявку. Обновите данные и повторите: подарок за уровень выдаётся один раз.',
          zh: '无法确认申请。请刷新后重试，每个等级的礼品只能领取一次。',
        ),
      );
    } finally {
      if (mounted) setState(() => _claiming = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.value;
    final design = CargoDesign(context);
    final weight = NumberFormat.decimalPatternDigits(
      locale: AppCopy.languageOf(context),
      decimalDigits: 1,
    ).format(value.shippedKg);
    final claimable = value.thresholds
        .where((threshold) => value.canClaim(threshold.tier))
        .toList();
    final hasTasks =
        value.pendingTracksMissingProductInfo > 0 ||
        value.assembliesMissingDelivery > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        CargoProfileCard(
          hasEdgeCutouts: true,
          children: [
            ColoredBox(
              color: design.inset,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 76),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                  child: Row(
                    spacing: 12,
                    children: [
                      const CargoProfileIcon('profileGift', size: 38),
                      Expanded(
                        child: _LoyaltyMetric(
                          label: tr(context, ru: 'Текущий уровень', zh: '当前等级'),
                          value: loyaltyTierLabel(context, value.tier),
                        ),
                      ),
                      SizedBox(
                        height: 40,
                        child: VerticalDivider(width: 1, color: design.border),
                      ),
                      Expanded(
                        child: _LoyaltyMetric(
                          label: tr(context, ru: 'Баланс', zh: '余额'),
                          value: tr(
                            context,
                            ru: '${value.balance} бонусов',
                            en: '${value.balance} bonus',
                            be: '${value.balance} бонусы',
                            zh: '${value.balance} 积分',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            CargoPerforation(background: design.background, height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 47),
              child: CargoProfileDatum(
                tr(
                  context,
                  ru: 'За ${value.windowDays} дней',
                  en: '${value.windowDays} days',
                  be: 'За ${value.windowDays} дзён',
                  zh: '近 ${value.windowDays} 天',
                ),
                tr(
                  context,
                  ru: '$weight кг · ${value.shipments} сборки',
                  en: '$weight kg · ${value.shipments} shipments',
                  be: '$weight кг · ${value.shipments} зборкі',
                  zh: '$weight 公斤 · ${value.shipments} 个集运包裹',
                ),
              ),
            ),
          ],
        ),
        if (claimable.isNotEmpty ||
            value.gifts.isNotEmpty ||
            _claimError != null)
          CargoProfileSection(
            title: tr(context, ru: 'Подарок за уровень', zh: '等级礼品'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                for (final threshold in claimable)
                  CargoProfileCard(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 11,
                          children: [
                            Text(
                              tr(
                                context,
                                ru: 'Подарок за уровень «${loyaltyTierLabel(context, threshold.tier)}»',
                                en: 'Present for level ${loyaltyTierLabel(context, threshold.tier)}',
                                be: 'Падарунак за ўзровень «${loyaltyTierLabel(context, threshold.tier)}»',
                                zh: '${loyaltyTierLabel(context, threshold.tier)}等级礼品',
                              ),
                              style: design.text(
                                15,
                                FontWeight.w700,
                                lineHeight: 20,
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: _claiming != null
                                  ? null
                                  : () => _claim(threshold.tier),
                              style: design.filled(height: 52),
                              icon: CargoIcon(
                                'profileGift',
                                width: 19,
                                color: design.onAccent,
                              ),
                              label: Text(
                                _claiming == threshold.tier
                                    ? tr(
                                        context,
                                        ru: 'Отправляем…',
                                        zh: '正在提交…',
                                      )
                                    : tr(
                                        context,
                                        ru: 'Запросить подарок',
                                        zh: '申请礼品',
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                for (final gift in value.gifts)
                  CargoProfileCard(
                    children: [
                      CargoProfileRow(
                        icon: 'profileCheck',
                        title: gift.status == 'fulfilled'
                            ? tr(context, ru: 'Подарок выдан', zh: '礼品已发放')
                            : tr(context, ru: 'Заявка принята', zh: '礼品申请已受理'),
                        subtitle: gift.status == 'fulfilled'
                            ? loyaltyTierLabel(context, gift.tier)
                            : tr(
                                context,
                                ru: 'Менеджер согласует получение подарка.',
                                zh: '经理将与您确认领取方式。',
                              ),
                      ),
                    ],
                  ),
                if (_claimError case final error?)
                  CargoProfileRetryCard(
                    title: tr(
                      context,
                      ru: 'Не удалось запросить подарок',
                      zh: '未能申请礼品',
                    ),
                    message: error,
                    onRetry: widget.onRefresh,
                  ),
              ],
            ),
          ),
        if (hasTasks)
          CargoProfileSection(
            title: tr(context, ru: 'Что нужно заполнить', zh: '待完善资料'),
            child: CargoProfileCard(
              children: [
                if (value.pendingTracksMissingProductInfo > 0)
                  CargoProfileRow(
                    key: const Key('loyalty-complete-product-info'),
                    icon: 'profileBox',
                    title: tr(context, ru: 'Данные о товарах', zh: '商品资料'),
                    subtitle: tr(
                      context,
                      ru: 'У ${value.pendingTracksMissingProductInfo} треков в ожидании',
                      en: '${value.pendingTracksMissingProductInfo} parcels waiting',
                      be: 'У ${value.pendingTracksMissingProductInfo} трэкаў у чаканні',
                      zh: '${value.pendingTracksMissingProductInfo} 个待入库运单',
                    ),
                    onTap: () => context.push('/tracks'),
                  ),
                if (value.pendingTracksMissingProductInfo > 0 &&
                    value.assembliesMissingDelivery > 0)
                  const CargoProfileDivider(),
                if (value.assembliesMissingDelivery > 0)
                  CargoProfileRow(
                    key: const Key('loyalty-complete-delivery'),
                    icon: 'profileDelivery',
                    title: tr(context, ru: 'Доставка по России', zh: '俄罗斯境内配送'),
                    subtitle: tr(
                      context,
                      ru: 'У ${value.assembliesMissingDelivery} ${value.assembliesMissingDelivery == 1 ? 'сборки' : 'сборок'}',
                      en: 'U ${value.assembliesMissingDelivery} ${value.assembliesMissingDelivery == 1 ? 'сборки' : 'сборок'}',
                      be: 'Зборак без дастаўкі: ${value.assembliesMissingDelivery}',
                      zh: '${value.assembliesMissingDelivery} 个集运包裹',
                    ),
                    onTap: () => context.push('/tracks?view=groups'),
                  ),
              ],
            ),
          ),
        CargoProfileSection(
          title: tr(context, ru: 'Как работают бонусы', zh: '积分使用说明'),
          child: CargoProfileCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text(
                      tr(
                        context,
                        ru: 'Добавьте трек заранее и укажите товар. После приёмки на склад начислим 1 бонус.',
                        zh: '提前添加运单并填写商品资料，货物入库后获得 1 积分。',
                      ),
                      style: design.text(14, FontWeight.w600, lineHeight: 20),
                    ),
                    Text(
                      tr(
                        context,
                        ru: 'Расширенный фотоотчёт стоит ${value.photo.cost} бонусов, короткое видео стоит ${value.video.cost}. Услуги доступны в карточке трека в ожидании.',
                        en: 'The extended photo count is ${value.photo.cost} bonus, short video is ${value.video.cost}. Services are available on the track card while waiting.',
                        be: 'Пашыраная фотасправаздача каштуе ${value.photo.cost} бонусаў, кароткае відэа каштуе ${value.video.cost}. Паслугі даступныя ў картцы трэка ў чаканні.',
                        zh: '详细照片报告需 ${value.photo.cost} 积分，短视频需 ${value.video.cost} 积分。服务可在待入库运单卡片中使用。',
                      ),
                      style: design.text(14, FontWeight.w600, lineHeight: 20),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        CargoProfileSection(
          title: tr(context, ru: 'Условия уровней', zh: '等级条件'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              CargoProfileCard(
                children: [
                  for (final threshold in value.thresholds) ...[
                    if (threshold != value.thresholds.first)
                      const CargoProfileDivider(),
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: CargoProfileDatum(
                        loyaltyTierLabel(context, threshold.tier),
                        tr(
                          context,
                          ru: '${threshold.kg.toStringAsFixed(0)} кг или ${threshold.shipments} отправок',
                          en: '${threshold.kg.toStringAsFixed(0)} kg or ${threshold.shipments} shipments',
                          be: '${threshold.kg.toStringAsFixed(0)} кг або ${threshold.shipments} адпраўак',
                          zh: '${threshold.kg.toStringAsFixed(0)} 公斤或 ${threshold.shipments} 次发货',
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                tr(
                  context,
                  ru: 'Для уровня нужны отправки в две разные даты. Даты считаются по времени Китая.',
                  zh: '提升等级需要在两个不同日期发货，日期按中国时间计算。',
                ),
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
      ],
    );
  }
}

class _LoyaltyMetric extends StatelessWidget {
  const _LoyaltyMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 2,
      children: [
        Text(
          label,
          style: design.text(
            13,
            FontWeight.w600,
            color: design.secondary,
            lineHeight: 17,
          ),
        ),
        Text(value, style: design.text(21, FontWeight.w800, lineHeight: 26)),
      ],
    );
  }
}
