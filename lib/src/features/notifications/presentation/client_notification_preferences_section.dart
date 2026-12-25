import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/services/push_notification_service.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../application/client_notification_preferences_controller.dart';
import '../domain/client_notification_preference.dart';

class ClientNotificationPreferencesSection extends ConsumerWidget {
  const ClientNotificationPreferencesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(
      clientNotificationPreferencesControllerProvider,
    );
    final design = CargoDesign(context);
    return ListView(
      padding: cargoProfilePagePadding(context),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 17,
          children: [
            CargoProfileHeader(
              title: tr(context, ru: 'Настройки уведомлений', zh: '通知设置'),
            ),
            preferences.when(
              loading: () => const _NotificationPreferencesSkeleton(),
              error: (_, _) => CargoProfileRetryCard(
                title: tr(
                  context,
                  ru: 'Не удалось загрузить настройки',
                  zh: '无法加载设置',
                ),
                message: tr(
                  context,
                  ru: 'Проверьте подключение и попробуйте ещё раз.',
                  zh: '请检查网络连接，然后重试。',
                ),
                onRetry: () => unawaited(
                  ref
                      .read(
                        clientNotificationPreferencesControllerProvider
                            .notifier,
                      )
                      .refresh(),
                ),
              ),
              data: (state) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 17,
                children: [
                  const _PushPermissionCard(),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 3,
                    children: [
                      Text(
                        tr(context, ru: 'События', zh: '事件'),
                        style: design.text(19, FontWeight.w800, lineHeight: 24),
                      ),
                      Text(
                        tr(
                          context,
                          ru: 'Выберите, о каких событиях вам сообщать.',
                          zh: '请选择要接收通知的事件。',
                        ),
                        style: design.text(
                          13,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 17,
                        ),
                      ),
                    ],
                  ),
                  ClientNotificationPreferencesCard(
                    state: state,
                    onChanged: (key, enabled) async {
                      try {
                        await ref
                            .read(
                              clientNotificationPreferencesControllerProvider
                                  .notifier,
                            )
                            .setEnabled(key, enabled);
                      } catch (_) {
                        if (!context.mounted) return;
                        AppToast.showCargo(
                          context,
                          tr(
                            context,
                            ru: 'Не удалось сохранить настройку',
                            zh: '无法保存设置',
                          ),
                          message: tr(
                            context,
                            ru: 'Попробуйте переключить её ещё раз.',
                            zh: '请再次切换。',
                          ),
                          isError: true,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

enum _PushPermission { allowed, blocked, needsRequest }

class _PushPermissionCard extends ConsumerStatefulWidget {
  const _PushPermissionCard();
  @override
  ConsumerState<_PushPermissionCard> createState() =>
      _PushPermissionCardState();
}

class _PushPermissionCardState extends ConsumerState<_PushPermissionCard>
    with WidgetsBindingObserver {
  static const _askedPermissionKey = 'profile_push_permission_requested';
  static bool get _usesAndroidPermission =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  _PushPermission? _permission;
  bool _askedPermission = false;
  bool _busy = false;
  bool _requestFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) unawaited(_refresh());
  }

  Future<void> _refresh() async {
    Map<String, dynamic>? snapshot;
    try {
      snapshot = await PushNotificationService.diagnosticSnapshot();
      if (_usesAndroidPermission && !_askedPermission) {
        final preferences = await SharedPreferences.getInstance();
        _askedPermission = preferences.getBool(_askedPermissionKey) ?? false;
      }
    } catch (_) {
      // Permission requests remain available when diagnostics are unavailable.
    }
    if (!mounted) return;
    final permission = snapshot?['notificationPermissionStatus'];
    final enabled = snapshot?['systemNotificationsEnabled'];
    final allowed =
        enabled ?? (permission == 'authorized' || permission == 'provisional');
    final denied = enabled == false || permission == 'denied';
    setState(() {
      _permission = allowed
          ? _PushPermission.allowed
          : denied && (!_usesAndroidPermission || _askedPermission)
          ? _PushPermission.blocked
          : _PushPermission.needsRequest;
    });
  }

  Future<void> _enable() async {
    final permission =
        PushNotificationService.requestPermissionFromUserGesture();
    setState(() {
      _busy = true;
      _requestFailed = false;
    });
    try {
      final allowed = await permission;
      if (!mounted) return;
      if (_usesAndroidPermission) {
        _askedPermission = true;
        unawaited(_rememberPermissionRequest());
      }
      if (allowed) {
        setState(() => _permission = _PushPermission.allowed);
        await ref.read(authProvider.notifier).refreshPushRegistration();
      } else {
        await _refresh();
        if (mounted) {
          setState(
            () => _requestFailed = _permission == _PushPermission.needsRequest,
          );
        }
      }
    } catch (_) {
      if (mounted) setState(() => _requestFailed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rememberPermissionRequest() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool(_askedPermissionKey, true);
    } catch (_) {
      // The current session still remembers the system prompt.
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final permission = _permission;
    final status = switch (permission) {
      _PushPermission.allowed => tr(context, ru: 'Разрешены', zh: '已允许'),
      _PushPermission.blocked => tr(context, ru: 'Заблокированы', zh: '已阻止'),
      _PushPermission.needsRequest => tr(
        context,
        ru: 'Требуется разрешение',
        zh: '需要授权',
      ),
      null => tr(context, ru: 'Проверяем разрешение…', zh: '正在检查权限…'),
    };
    final description = switch (permission) {
      _PushPermission.blocked => tr(
        context,
        ru: 'Разрешите уведомления в настройках устройства или браузера.',
        zh: '请在设备或浏览器设置中允许通知。',
      ),
      _PushPermission.needsRequest => tr(
        context,
        ru: 'Разрешите уведомления, чтобы получать их, когда приложение закрыто.',
        zh: '允许通知后，即使应用关闭也可以接收通知。',
      ),
      _ => null,
    };
    final statusColor = switch (permission) {
      _PushPermission.allowed => design.statusInk('in_warehouse'),
      _PushPermission.blocked => cargoProfileDanger(context),
      _ => design.secondary,
    };
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Row(
                spacing: 9,
                children: [
                  CargoProfileIcon('profileBell', color: statusColor),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          tr(context, ru: 'Push-уведомления', zh: '推送通知'),
                          style: design.text(
                            15,
                            FontWeight.w800,
                            lineHeight: 21,
                          ),
                        ),
                        Text(
                          status,
                          style: design.text(
                            13,
                            FontWeight.w700,
                            color: statusColor,
                            lineHeight: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (description != null)
                Text(
                  description,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 17,
                  ),
                ),
              if (permission == _PushPermission.needsRequest)
                FilledButton(
                  style: design.filled(height: 46),
                  onPressed: _busy ? null : _enable,
                  child: Text(
                    tr(context, ru: 'Разрешить уведомления', zh: '允许通知'),
                  ),
                ),
              if (_requestFailed)
                Text(
                  tr(
                    context,
                    ru: 'Не удалось запросить разрешение. Проверьте настройки устройства или браузера.',
                    zh: '无法请求权限。请检查设备或浏览器设置。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: cargoProfileDanger(context),
                    lineHeight: 17,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class ClientNotificationPreferencesCard extends StatefulWidget {
  const ClientNotificationPreferencesCard({
    super.key,
    required this.state,
    required this.onChanged,
  });
  final ClientNotificationPreferencesState state;
  final Future<void> Function(String key, bool enabled) onChanged;

  @override
  State<ClientNotificationPreferencesCard> createState() =>
      _ClientNotificationPreferencesCardState();
}

class _ClientNotificationPreferencesCardState
    extends State<ClientNotificationPreferencesCard> {
  String? _expanded = 'tracks';

  static const _icons = {
    'tracks': 'profileBox',
    'assemblies': 'profileDelivery',
    'photo_questions': 'profilePhoto',
    'invoices_payments': 'profileFile',
    'self_buyout': 'profileBox',
    'chats': 'profileChat',
  };

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final grouped = <String, List<ClientNotificationPreferenceItem>>{};
    for (final item in widget.state.items) {
      if (item.group == 'garage' || item.key.endsWith(':garage_invoice')) {
        continue;
      }
      grouped.putIfAbsent(item.group, () => []).add(item);
    }
    if (grouped.isEmpty) {
      return CargoProfileNotice(
        title: tr(context, ru: 'Нет событий для настройки', zh: '暂无可设置的事件'),
        icon: 'profileBell',
        error: false,
      );
    }
    return CargoProfileCard(
      children: [
        for (final group in grouped.entries) ...[
          if (group.key != grouped.keys.first) const CargoProfileDivider(),
          Semantics(
            expanded: _expanded == group.key,
            child: InkWell(
              onTap: () => setState(
                () => _expanded = _expanded == group.key ? null : group.key,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 53),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  child: Row(
                    spacing: 9,
                    children: [
                      CargoProfileIcon(_icons[group.key] ?? 'profileBell'),
                      Expanded(
                        child: Text(
                          _groupTitle(context, group.key),
                          style: design.text(
                            15,
                            FontWeight.w800,
                            lineHeight: 19,
                          ),
                        ),
                      ),
                      Text(
                        tr(
                          context,
                          ru: '${group.value.where((e) => e.enabled || !e.isConfigurable).length} из ${group.value.length}',
                          en: '${group.value.where((e) => e.enabled || !e.isConfigurable).length} of ${group.value.length}',
                          be: '${group.value.where((e) => e.enabled || !e.isConfigurable).length} з ${group.value.length}',
                          zh: '${group.value.where((e) => e.enabled || !e.isConfigurable).length} / ${group.value.length}',
                        ),
                        style: design.text(
                          12,
                          FontWeight.w600,
                          color: design.secondary,
                          lineHeight: 17,
                        ),
                      ),
                      RotatedBox(
                        quarterTurns: _expanded == group.key ? 2 : 0,
                        child: CargoIcon(
                          'profileDown',
                          width: 17,
                          height: 17,
                          color: design.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            alignment: Alignment.topCenter,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: _expanded != group.key
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(12, 1, 12, 12),
                    child: DecoratedBox(
                      decoration: design.box(color: design.inset, radius: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final item in group.value) ...[
                            if (item != group.value.first)
                              const CargoProfileDivider(),
                            _NotificationPreferenceRow(
                              item: item,
                              isSaving: widget.state.savingKeys.contains(
                                item.key,
                              ),
                              onChanged: widget.onChanged,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ],
    );
  }
}

class _NotificationPreferenceRow extends StatelessWidget {
  const _NotificationPreferenceRow({
    required this.item,
    required this.isSaving,
    required this.onChanged,
  });
  final ClientNotificationPreferenceItem item;
  final bool isSaving;
  final Future<void> Function(String key, bool enabled) onChanged;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final enabled = item.enabled || !item.isConfigurable;
    final label = _eventTitle(context, item.key);
    final interactive = !isSaving && item.isConfigurable;
    return Semantics(
      key: Key('client-push-preference-${item.key}'),
      toggled: enabled,
      enabled: interactive,
      child: InkWell(
        onTap: interactive
            ? () => unawaited(onChanged(item.key, !enabled))
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
          child: Row(
            spacing: 9,
            children: [
              Expanded(
                child: Text(
                  label,
                  style: design.text(14, FontWeight.w600, lineHeight: 19),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 42,
                height: 25,
                padding: const EdgeInsets.all(2),
                alignment: enabled
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: enabled
                      ? design.accent.withValues(alpha: interactive ? 1 : .6)
                      : design.muted,
                  border: Border.all(
                    color: enabled ? Colors.transparent : design.border,
                  ),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: SizedBox.square(
                  dimension: 19,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: design.surface,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationPreferencesSkeleton extends StatelessWidget {
  const _NotificationPreferencesSkeleton();
  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            spacing: 12,
            children: [
              for (final ratio in [.35, .57, .52, .44, .61, .49])
                SizedBox(
                  height: 25,
                  child: Row(
                    children: [
                      Expanded(
                        child: FractionallySizedBox(
                          widthFactor: ratio,
                          alignment: Alignment.centerLeft,
                          child: Container(
                            height: 12,
                            decoration: BoxDecoration(
                              color: design.muted,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ),
                      Container(
                        width: 42,
                        height: 22,
                        decoration: BoxDecoration(
                          color: design.inset,
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String _groupTitle(BuildContext context, String group) {
  return switch (group) {
    'tracks' => tr(context, ru: 'Треки', zh: '运单'),
    'assemblies' => tr(context, ru: 'Сборки', zh: '集运包裹'),
    'photo_questions' => tr(context, ru: 'Фотоотчёты и вопросы', zh: '照片报告和问题'),
    'invoices_payments' => tr(context, ru: 'Счета и оплата', zh: '账单与付款'),
    'self_buyout' => tr(context, ru: 'Самовыкуп', zh: '代购'),
    'garage' => tr(context, ru: 'Гараж', zh: '汽配车库'),
    'chats' => tr(context, ru: 'Чаты', zh: '聊天'),
    _ => tr(context, ru: 'Другие', zh: '其他'),
  };
}

String _eventTitle(BuildContext context, String key) {
  return switch (key) {
    'track_created' => tr(context, ru: 'Добавлен новый трек', zh: '已添加新运单'),
    'track_status_changed' => tr(
      context,
      ru: 'Изменён статус трека',
      zh: '运单状态已更改',
    ),
    'track_client_code_changed' => tr(
      context,
      ru: 'Трек перенесён на другой код клиента',
      zh: '运单已转移至其他客户代码',
    ),
    'track_added_to_assembly' => tr(
      context,
      ru: 'Трек добавлен в сборку',
      zh: '运单已加入集运包裹',
    ),
    'assembly_status_changed' => tr(
      context,
      ru: 'Изменён статус сборки',
      zh: '集运包裹状态已更改',
    ),
    'assembly_delivery_method_reminder' => tr(
      context,
      ru: 'Напоминание выбрать способ получения',
      zh: '提醒选择收货方式',
    ),
    'photo_request_completed' => tr(
      context,
      ru: 'Фотоотчёт готов',
      zh: '照片报告已完成',
    ),
    'question_answered' => tr(
      context,
      ru: 'Получен ответ на вопрос',
      zh: '问题已回复',
    ),
    'invoice_created' => tr(context, ru: 'Создан новый счёт', zh: '已创建新账单'),
    'invoice_status_changed' => tr(
      context,
      ru: 'Изменён статус счёта',
      zh: '账单状态已更改',
    ),
    'invoice_paid' => tr(
      context,
      ru: 'Оплата счёта подтверждена',
      zh: '账单付款已确认',
    ),
    'invoice_payment_rejected' => tr(
      context,
      ru: 'Чек оплаты счёта отклонён',
      zh: '账单付款凭证被拒绝',
    ),
    'invoice_payment_reminder' => tr(
      context,
      ru: 'Напоминание о неоплаченном счёте',
      zh: '未付款账单提醒',
    ),
    'invoice_arrival' => tr(
      context,
      ru: 'Накладная прибыла на терминал',
      zh: '货物已到达提货点',
    ),
    'payment_partially_covered' => tr(
      context,
      ru: 'Требуется доплата по счёту',
      zh: '账单需要补款',
    ),
    'payment_fully_covered' => tr(
      context,
      ru: 'Счёт полностью оплачен',
      zh: '账单已全额支付',
    ),
    'payment_operator_status_changed' => tr(
      context,
      ru: 'Статус работы операторов оплаты',
      zh: '付款客服工作状态',
    ),
    'self_buyout_verification_approved' => tr(
      context,
      ru: 'Доступ к самовыкупу подтверждён',
      zh: '代购权限已通过',
    ),
    'self_buyout_verification_rejected' => tr(
      context,
      ru: 'Проверка доступа к самовыкупу отклонена',
      zh: '代购权限审核未通过',
    ),
    'self_buyout_payment_approved' => tr(
      context,
      ru: 'Оплата самовыкупа подтверждена',
      zh: '代购付款已确认',
    ),
    'self_buyout_payment_rejected' => tr(
      context,
      ru: 'Чек оплаты самовыкупа отклонён',
      zh: '代购付款凭证被拒绝',
    ),
    'self_buyout_transfer_proof_uploaded' => tr(
      context,
      ru: 'Загружено подтверждение перевода',
      zh: '转账凭证已上传',
    ),
    'self_buyout_completed' => tr(context, ru: 'Юани отправлены', zh: '人民币已转出'),
    'self_buyout_cancelled' => tr(
      context,
      ru: 'Заявка самовыкупа отменена',
      zh: '代购申请已取消',
    ),
    'garage_offer_ready' => tr(
      context,
      ru: 'Предложение по запчастям готово',
      zh: '配件报价已准备好',
    ),
    'garage_clarification_required' => tr(
      context,
      ru: 'Требуются уточнения по заявке',
      zh: '申请需要补充信息',
    ),
    'garage_employee_reply' => tr(
      context,
      ru: 'Новый ответ сотрудника',
      zh: '员工有新回复',
    ),
    'garage_request_status_changed' => tr(
      context,
      ru: 'Изменён статус заявки',
      zh: '申请状态已更改',
    ),
    'garage_part_purchased' => tr(context, ru: 'Запчасть куплена', zh: '配件已购买'),
    'garage_purchase_started' => tr(
      context,
      ru: 'Покупка началась или ожидается',
      zh: '采购已开始或等待中',
    ),
    'garage_order_status' => tr(
      context,
      ru: 'Изменён статус заказа',
      zh: '订单状态已更改',
    ),
    'garage_order_completed' => tr(context, ru: 'Заказ завершён', zh: '订单已完成'),
    'garage_payment_rejected' => tr(
      context,
      ru: 'Чек оплаты заказа отклонён',
      zh: '订单付款凭证被拒绝',
    ),
    'garage_refund_request_approved' => tr(
      context,
      ru: 'Возврат одобрен',
      zh: '退款申请已批准',
    ),
    'garage_refund_request_rejected' => tr(
      context,
      ru: 'Возврат отклонён',
      zh: '退款申请被拒绝',
    ),
    'garage_refund_completed' => tr(
      context,
      ru: 'Возврат выполнен',
      zh: '退款已完成',
    ),
    'garage_payment_approved' => tr(
      context,
      ru: 'Оплата заказа подтверждена',
      zh: '订单付款已确认',
    ),
    'payment_partially_covered:garage_invoice' => tr(
      context,
      ru: 'Требуется доплата по заказу',
      zh: '订单需要补款',
    ),
    'payment_fully_covered:garage_invoice' => tr(
      context,
      ru: 'Заказ полностью оплачен',
      zh: '订单已全额支付',
    ),
    'support_message' => tr(context, ru: 'Сообщение от поддержки', zh: '客服消息'),
    'payment_chat_message' => tr(
      context,
      ru: 'Сообщение в чате по оплате',
      zh: '付款聊天消息',
    ),
    _ => key,
  };
}
