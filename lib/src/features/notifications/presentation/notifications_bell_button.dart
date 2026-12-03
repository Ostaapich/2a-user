import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';

import '../../../core/services/push_notification_service.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/ui/pixso_top_menu_surface.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../application/notifications_controller.dart';
import 'notifications_sheet.dart';

class NotificationsBellButton extends ConsumerWidget {
  const NotificationsBellButton({super.key, this.cargo = false});
  final bool cargo;

  static const _contentColor = Color(0xFF2F2F2F);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = AppLayout.compactScale(context);
    final radius = 12 * scale;
    final clientCode = ref.watch(activeClientCodeProvider);
    if (cargo) {
      if (clientCode != null) ref.watch(notificationsControllerProvider);
      return CargoTopAction(
        asset: 'bell',
        label: tr(context, ru: 'Уведомления', zh: '通知'),
        hasBadge:
            clientCode != null &&
            ref.watch(unreadNotificationsCountProvider) > 0,
        onTap: clientCode == null
            ? null
            : () => showClientNotifications(context, clientCode: clientCode),
      );
    }
    if (clientCode == null) {
      return Tooltip(
        message: tr(context, ru: 'Уведомления', zh: '通知'),
        child: PixsoTopMenuActionSurface(
          child: Icon(
            CupertinoIcons.bell,
            size: 18.5 * scale,
            color: context.appForeground(_contentColor),
          ),
        ),
      );
    }

    // PU-M13 follow-up: badge берёт count из глобального
    // unreadNotificationsCountProvider, в который контроллер пишет backend
    // unreadCount по ВСЕМ уведомлениям (а не только по первой странице).
    // Контроллер всё ещё watch'им — иначе он autoDispose, и без него никто
    // не пишет в unreadNotificationsCountProvider.
    ref.watch(notificationsControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);

    return Tooltip(
      message: tr(context, ru: 'Уведомления', zh: '通知'),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: () => showClientNotifications(context, clientCode: clientCode),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              PixsoTopMenuActionSurface(
                highlighted: unreadCount > 0,
                child: Icon(
                  CupertinoIcons.bell,
                  size: 18.5 * scale,
                  color: unreadCount > 0
                      ? context.brandInk
                      : context.appForeground(_contentColor),
                ),
              ),
              if (unreadCount > 0)
                Positioned(
                  right: (44 - 30 * scale) / 2 + 2 * scale,
                  top: (44 - 30 * scale) / 2 + 2 * scale,
                  child: Container(
                    width: 8 * scale,
                    height: 8 * scale,
                    decoration: BoxDecoration(
                      color: Colors.redAccent,
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(
                        color: Colors.white,
                        width: 1.5 * scale,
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

void showClientNotifications(
  BuildContext context, {
  required String clientCode,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final router = GoRouter.of(context);
  var isSheetOpen = true;

  void handleNavigate(String route) {
    if (!isSheetOpen || !navigator.mounted) return;
    isSheetOpen = false;
    navigator.pop();
    router.push(route);
  }

  showCargoProfileSheet<void>(
    context,
    (_) =>
        NotificationsSheet(clientCode: clientCode, onNavigate: handleNavigate),
  ).whenComplete(() => isSheetOpen = false);
}

class CargoTopAction extends StatelessWidget {
  const CargoTopAction({
    super.key,
    required this.asset,
    required this.label,
    required this.onTap,
    this.hasBadge = false,
  });
  final String asset;
  final String label;
  final VoidCallback? onTap;
  final bool hasBadge;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    return Tooltip(
      message: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(bubble ? 22 : 12),
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: 42,
                height: 42,
                decoration: bubble
                    ? BoxDecoration(
                        color: design.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: design.border),
                      )
                    : design.box(radius: 12),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(
                      child: CargoIcon(asset, width: 17, color: design.ink),
                    ),
                    if (hasBadge)
                      Positioned(
                        top: 8,
                        right: 7,
                        child: Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color:
                                design.palette?.notification ??
                                (design.dark
                                    ? design.ink
                                    : const Color(0xFF142632)),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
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
