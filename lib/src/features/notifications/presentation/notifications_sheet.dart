import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/visible_polling.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../training/presentation/training_target.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../application/notifications_controller.dart';
import '../domain/notification_item.dart';

class NotificationsSheet extends ConsumerStatefulWidget {
  const NotificationsSheet({
    super.key,
    required this.clientCode,
    required this.onNavigate,
    this.controller,
  });
  final String clientCode;
  final ValueChanged<String> onNavigate;
  final ScrollController? controller;

  @override
  ConsumerState<NotificationsSheet> createState() => _NotificationsSheetState();
}

class _NotificationsSheetState extends ConsumerState<NotificationsSheet>
    with VisiblePolling<NotificationsSheet> {
  bool _polling = false;
  @override
  Duration get pollInterval => const Duration(seconds: 30);

  @override
  void pollVisible({required bool first}) {
    if (_polling || ref.read(notificationsControllerProvider).isLoading) return;
    _polling = true;
    unawaited(_refresh().whenComplete(() => _polling = false));
  }

  Future<void> _refresh() =>
      ref.read(notificationsControllerProvider.notifier).refresh();

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationsControllerProvider);
    final unreadCount = ref.watch(unreadCountProvider);
    final items = state.value;
    final design = CargoDesign(context);
    final unreadLabel = tr(
      context,
      ru: pluralUnread(unreadCount),
      en: '$unreadCount unread',
      be: 'Непрачытаных: $unreadCount',
      zh: '$unreadCount 条未读',
    );
    final hasItems = items?.isNotEmpty == true;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * (836 / 956),
      ),
      decoration: BoxDecoration(
        color: design.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: TrainingTarget(
              id: 'notification.sheet.dismiss',
              onActivate: () => Navigator.of(context).pop(),
              child: const SizedBox(
                width: 42,
                child: CargoSheetHandle(bottom: 14),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 13),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        tr(context, ru: 'Уведомления', zh: '通知'),
                        style: design.text(25, FontWeight.w800, lineHeight: 31),
                      ),
                      if (hasItems)
                        Text(
                          unreadCount > 0
                              ? unreadLabel
                              : tr(
                                  context,
                                  ru: 'Все уведомления прочитаны',
                                  zh: '所有通知已读',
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
                ),
                if (hasItems && unreadCount > 0) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: design
                        .outline(height: 42, radius: 10)
                        .copyWith(
                          minimumSize: const WidgetStatePropertyAll(
                            Size(112, 42),
                          ),
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          ),
                          textStyle: WidgetStatePropertyAll(
                            design.text(13, FontWeight.w800, lineHeight: 18),
                          ),
                        ),
                    onPressed: () => ref
                        .read(notificationsControllerProvider.notifier)
                        .markAllRead(),
                    child: Text(tr(context, ru: 'Прочитать всё', zh: '全部已读')),
                  ),
                ],
              ],
            ),
          ),
          Flexible(
            child: AppRefreshIndicator(
              onRefresh: _refresh,
              isRefreshSuccessful: () =>
                  !ref.read(notificationsControllerProvider).hasError,
              child: hasItems
                  ? _items(context, items!)
                  : SingleChildScrollView(
                      controller: widget.controller,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        math.max(22, MediaQuery.paddingOf(context).bottom),
                      ),
                      child: state.hasError
                          ? _error(context, state.error!)
                          : state.isLoading
                          ? const _NotificationSkeleton()
                          : CargoProfileCard(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: _NotificationMessage(
                                    icon: 'notifyEmpty',
                                    title: tr(
                                      context,
                                      ru: 'Пока нет уведомлений',
                                      zh: '暂无通知',
                                    ),
                                    message: tr(
                                      context,
                                      ru: 'Потяните вниз, чтобы обновить список.',
                                      zh: '下拉可刷新列表。',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _error(BuildContext context, Object error) {
    final info = ErrorUtils.getErrorInfo(error);
    final (title, message) = switch (info.icon) {
      Icons.wifi_off_rounded => (
        tr(context, ru: 'Нет подключения к интернету', zh: '无网络连接'),
        tr(context, ru: 'Проверьте сеть и попробуйте снова.', zh: '请检查网络并重试。'),
      ),
      Icons.access_time_rounded => (
        tr(context, ru: 'Сервер не ответил вовремя', zh: '服务器响应超时'),
        tr(
          context,
          ru: 'Попробуйте загрузить уведомления ещё раз.',
          zh: '请再次加载通知。',
        ),
      ),
      Icons.lock_outline_rounded => (
        info.getTitle(context),
        info.getMessage(context),
      ),
      _ => (
        tr(context, ru: 'Не удалось загрузить уведомления', zh: '无法加载通知'),
        tr(context, ru: 'Попробуйте ещё раз.', zh: '请重试。'),
      ),
    };
    return _notificationRetry(
      context,
      title: title,
      message: message,
      onRetry: _refresh,
    );
  }

  Widget _notificationRetry(
    BuildContext context, {
    required String title,
    String? message,
    required VoidCallback onRetry,
  }) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: cargoProfileDangerFill(context),
            borderRadius: design.corners(13, 20),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: _NotificationMessage(
              icon: 'notifyError',
              title: title,
              message: message,
              error: true,
            ),
          ),
        ),
        OutlinedButton.icon(
          onPressed: onRetry,
          style: design
              .outline(height: 42, radius: 10)
              .copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(110, 42)),
              ),
          icon: CargoIcon('profileRetry', width: 17, color: design.ink),
          label: Text(tr(context, ru: 'Повторить', zh: '重试')),
        ),
      ],
    );
  }

  Widget _historyFooter(
    BuildContext context,
    NotificationsHistoryInfo history,
    VoidCallback onRetry,
  ) {
    final design = CargoDesign(context);
    if (history.error != null) {
      return _notificationRetry(
        context,
        title: tr(context, ru: 'Не удалось загрузить историю', zh: '无法加载历史通知'),
        onRetry: onRetry,
      );
    }
    if (history.loadingMore) {
      return Container(
        constraints: const BoxConstraints(minHeight: 52),
        decoration: BoxDecoration(
          color: design.inset,
          borderRadius: design.corners(12, 20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 8,
          children: [
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: design.secondary,
              ),
            ),
            Flexible(
              child: Text(
                tr(context, ru: 'Загружаем историю…', zh: '正在加载历史通知…'),
                style: design.text(
                  14,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 20,
                ),
              ),
            ),
          ],
        ),
      );
    }
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onRetry,
        style: design.outline(height: 46, radius: 11),
        child: Text(tr(context, ru: 'Загрузить ещё', zh: '加载更多')),
      ),
    );
  }

  Widget _items(BuildContext context, List<NotificationItem> items) {
    final design = CargoDesign(context);
    final history = ref.watch(notificationsHistoryInfoProvider);
    final controller = ref.read(notificationsControllerProvider.notifier);
    final locale = Localizations.localeOf(context).toLanguageTag();
    final firstDay = items.first.createdAt.toLocal();
    final singleBuyoutDay = items.every(
      (item) =>
          item.type == NotificationType.selfBuyout &&
          DateUtils.isSameDay(firstDay, item.createdAt.toLocal()),
    );
    final hasFooter = history.hasMore || history.error != null;
    return ListView.builder(
      shrinkWrap: true,
      controller: widget.controller,
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        math.max(22, MediaQuery.paddingOf(context).bottom),
      ),
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: items.length + (hasFooter ? 1 : 0),
      itemBuilder: (context, index) {
        if (index == items.length) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _historyFooter(context, history, controller.loadMore),
          );
        }

        final item = items[index];
        final date = item.createdAt.toLocal();
        final first =
            index == 0 ||
            !DateUtils.isSameDay(items[index - 1].createdAt.toLocal(), date);
        final last =
            index == items.length - 1 ||
            !DateUtils.isSameDay(date, items[index + 1].createdAt.toLocal());
        final tile = _NotificationTile(
          item: item,
          first: first,
          last: last,
          onTap: () {
            unawaited(controller.markRead(item.id));
            final route = item.route;
            if (route != null) widget.onNavigate(route);
          },
        );
        return first && !singleBuyoutDay
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.only(
                      top: index == 0 ? 0 : 12,
                      bottom: 6,
                    ),
                    child: Text(
                      DateFormat.MMMMd(locale).format(date),
                      style: design.text(
                        13,
                        FontWeight.w800,
                        color: design.secondary,
                        lineHeight: 18,
                      ),
                    ),
                  ),
                  tile,
                ],
              )
            : tile;
      },
    );
  }

  String pluralUnread(int count) {
    final suffix = (count % 100 < 11 || count % 100 > 14) && count % 10 == 1
        ? 'непрочитанное'
        : 'непрочитанных';
    return '$count $suffix';
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({
    required this.item,
    required this.first,
    required this.last,
    required this.onTap,
  });
  final NotificationItem item;
  final bool first;
  final bool last;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final title = item.title.replaceFirst(
      RegExp(r'^[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\s]+', unicode: true),
      '',
    );
    final unread = !item.isRead;
    final selfBuyout = item.type == NotificationType.selfBuyout;
    final asset = switch (item.type) {
      NotificationType.trackStatus => 'notifyTrack',
      NotificationType.assemblyStatus => 'notifyAssembly',
      NotificationType.photoReportStatus => 'notifyPhoto',
      NotificationType.questionStatus => 'notifyQuestion',
      NotificationType.chatMessage => 'notifySupport',
      NotificationType.paymentChatMessage => 'notifyPaymentChat',
      NotificationType.news => 'notifyNews',
      NotificationType.serviceRules => 'notifyRules',
      NotificationType.invoice => 'notifyInvoice',
      NotificationType.selfBuyout => 'notifySelfBuyout',
      NotificationType.paymentStatus => 'notifyPayment',
      NotificationType.broadcast => 'notifyBroadcast',
      NotificationType.garage || NotificationType.storeOrder => null,
    };
    final radius = design.bubble ? 24.0 : 15.0;
    return CustomPaint(
      foregroundPainter: _NotificationCardEdge(
        design.border,
        first,
        last,
        radius,
      ),
      child: Material(
        color: design.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(first ? radius : 0),
          bottom: Radius.circular(last ? radius : 0),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(
              minHeight: selfBuyout ? 60 : (last ? 64 : 65),
            ),
            padding: EdgeInsets.all(selfBuyout ? 10 : 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: selfBuyout ? 32 : 31,
                      height: selfBuyout ? 32 : 31,
                      decoration: BoxDecoration(
                        color: unread && !selfBuyout
                            ? design.muted
                            : design.inset,
                        borderRadius: design.corners(9, selfBuyout ? 16 : 15.5),
                      ),
                      child: Center(
                        child: asset == null
                            ? Icon(item.type.icon, size: 18, color: design.ink)
                            : CargoIcon(
                                asset,
                                width: selfBuyout ? 19 : null,
                                color: design.ink,
                              ),
                      ),
                    ),
                    if (unread)
                      Positioned(
                        right: -1,
                        top: 0,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: design.accent,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: selfBuyout
                                  ? design.surface
                                  : design.secondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: selfBuyout ? 9 : 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: design.text(
                                selfBuyout ? 14 : 15,
                                selfBuyout
                                    ? FontWeight.w800
                                    : (unread
                                          ? FontWeight.w700
                                          : FontWeight.w600),
                                lineHeight: selfBuyout ? 18 : 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            DateFormat.Hm().format(item.createdAt.toLocal()),
                            style: design.text(
                              selfBuyout ? 11 : 12,
                              FontWeight.w600,
                              color: design.secondary,
                              lineHeight: selfBuyout ? 16 : 20,
                            ),
                          ),
                        ],
                      ),
                      if (item.message.isNotEmpty) ...[
                        SizedBox(height: selfBuyout ? 5 : 3),
                        Text(
                          item.message,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (item.route != null)
                  Padding(
                    padding: EdgeInsets.only(
                      left: selfBuyout ? 9 : 13,
                      top: selfBuyout ? 0 : 5,
                    ),
                    child: CargoIcon(
                      selfBuyout ? 'selfBuyoutNext' : 'chevron',
                      width: selfBuyout ? 15 : 6,
                      color: design.secondary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NotificationCardEdge extends CustomPainter {
  const _NotificationCardEdge(this.color, this.first, this.last, this.radius);
  final Color color;
  final bool first;
  final bool last;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final bounds = Rect.fromLTWH(.5, .5, size.width - 1, size.height - 1);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, first ? 0 : 1, size.width, size.height));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        bounds,
        topLeft: Radius.circular(first ? radius - .5 : 0),
        topRight: Radius.circular(first ? radius - .5 : 0),
        bottomLeft: Radius.circular(last ? radius - .5 : 0),
        bottomRight: Radius.circular(last ? radius - .5 : 0),
      ),
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NotificationCardEdge oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.first != first ||
      oldDelegate.last != last ||
      oldDelegate.radius != radius;
}

class _NotificationMessage extends StatelessWidget {
  const _NotificationMessage({
    required this.icon,
    required this.title,
    this.message,
    this.error = false,
  });
  final String icon;
  final String title;
  final String? message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      spacing: 10,
      children: [
        CargoProfileIcon(
          icon,
          color: error ? cargoProfileDanger(context) : design.ink,
          fill: error ? design.surface : design.inset,
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                title,
                style: design.text(16, FontWeight.w800, lineHeight: 21),
              ),
              if (message != null)
                Text(
                  message!,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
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

class _NotificationSkeleton extends StatelessWidget {
  const _NotificationSkeleton();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    Widget placeholder(
      double width,
      double height, {
      bool inset = false,
      double radius = 5,
    }) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: inset ? design.inset : design.muted,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return Semantics(
      label: tr(context, ru: 'Загружаем уведомления', zh: '正在加载通知'),
      child: CargoProfileCard(
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const CargoProfileDivider(),
            SizedBox(
              height: 60,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  spacing: 11,
                  children: [
                    placeholder(31, 31, inset: true, radius: 9),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 6,
                        children: [
                          placeholder(const [124.0, 113.0, 130.0][i], 10),
                          placeholder(
                            const [164.0, 153.0, 170.0][i],
                            9,
                            inset: true,
                          ),
                        ],
                      ),
                    ),
                    placeholder(38, 8),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
