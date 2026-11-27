import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/app_background.dart';
import '../../core/ui/app_layout.dart';
import '../../core/ui/app_refresh_indicator.dart';
import '../../core/utils/locale_text.dart';
import '../../core/ui/pixso_top_menu_surface.dart';
import '../../features/clients/presentation/client_switcher_button.dart';
import '../../features/notifications/application/notifications_controller.dart';
import '../../features/notifications/domain/notification_item.dart';
import '../../features/notifications/presentation/notifications_bell_button.dart';
import '../../core/ui/cargo_design.dart';
import '../../features/shell/presentation/desktop_side_nav.dart';
import '../../features/otcommerce/presentation/otcommerce_bottom_navigation.dart';
import '../../features/otcommerce/presentation/otcommerce_pricing_scope.dart';

class AppScaffold extends ConsumerWidget {
  final String title;
  final Widget child;
  final bool showBack;

  const AppScaffold({
    super.key,
    required this.title,
    required this.child,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusTop = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    final useSideNavigation = AppLayout.useSideNavigation(context);
    final path = GoRouter.maybeOf(context) == null
        ? null
        : GoRouterState.of(context).uri.path;
    final help =
        const {
          '/training',
          '/rules',
          '/news',
          '/tariffs',
          '/calculator',
        }.contains(path) ||
        (path?.startsWith('/rules/') ?? false) ||
        (path?.startsWith('/news/') ?? false);
    final design = CargoDesign(context);
    final purchaseBlanks =
        path == '/purchase-blanks' ||
        (path?.startsWith('/purchase-blanks/') ?? false);
    final storePurchase =
        path == '/shop/cart' ||
        path == '/shop/purchases' ||
        (path?.startsWith('/shop/purchases/') ?? false);
    final storeSupport = path == '/shop/support';
    final partnerProgram = path == '/partner-program';
    final referral = path == '/referral';
    final selfBuyout = path == '/self-buyout';
    final organizer =
        path == '/sp-finance' || (path?.startsWith('/sp-finance/') ?? false);
    final cargo =
        path == '/search-nocode' ||
        path == '/payment-chat' ||
        partnerProgram ||
        selfBuyout ||
        referral ||
        storeSupport ||
        help ||
        purchaseBlanks ||
        storePurchase ||
        organizer ||
        path == '/profile' ||
        (path?.startsWith('/profile/') ?? false);
    final background =
        design.palette?.background ??
        ((help ||
                    partnerProgram ||
                    storePurchase ||
                    purchaseBlanks ||
                    organizer ||
                    referral) &&
                design.dark
            ? const Color(0xFF1A1917)
            : design.background);
    final overlayStyle =
        (cargo && CargoDesign(context).dark) ||
            theme.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    final inStore = path == '/shop' || (path?.startsWith('/shop/') ?? false);
    final sideNavWidth = AppLayout.sideNavWidth(
      context,
      expanded: ref.watch(sideNavigationExpandedProvider),
    );
    final topBar = AppFloatingTopBar(
      title: title,
      showBack: showBack,
      cargo: cargo,
      clientCodePadding: partnerProgram || referral ? 14 : null,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: Stack(
            fit: useSideNavigation ? StackFit.expand : StackFit.loose,
            children: [
              Positioned.fill(
                child: cargo
                    ? ColoredBox(color: background)
                    : inStore
                    ? ColoredBox(
                        color:
                            design.palette?.background ??
                            const Color(0xFFF5F5F7),
                      )
                    : const AppBackground(),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: useSideNavigation ? sideNavWidth : 0,
                  top:
                      statusTop +
                      (useSideNavigation ? AppLayout.wideTopBarHeight : 0),
                ),
                // The outer padding already owns the status-bar inset.
                // Page content must not count it again in header spacing.
                child: Builder(
                  builder: (bodyContext) => MediaQuery.removePadding(
                    // Preserve the keyboard inset already consumed by Scaffold.
                    context: bodyContext,
                    removeTop: true,
                    child: AppRefreshViewport(
                      top:
                          (inStore && !storePurchase && !storeSupport) ||
                              useSideNavigation
                          ? 6
                          : AppLayout.topBarTotalHeight(bodyContext) -
                                statusTop +
                                1,
                      child: WidePageHeaderScope(
                        visible: useSideNavigation,
                        child: AppLayout.constrainContent(
                          bodyContext,
                          inStore
                              ? OtcommercePricingScope(child: child)
                              : child,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (useSideNavigation)
                Positioned(
                  top: 0,
                  left: 0,
                  bottom: 0,
                  width: sideNavWidth,
                  child: const DesktopSideNav(),
                ),
              if (useSideNavigation)
                Positioned(
                  top: statusTop,
                  left: sideNavWidth,
                  right: 0,
                  height: AppLayout.wideTopBarHeight,
                  child: WideNavigationHeader(title: title),
                ),
              if ((!inStore || storePurchase || storeSupport) &&
                  !useSideNavigation)
                Positioned(
                  top: partnerProgram || selfBuyout || referral ? 1 : 0,
                  left: useSideNavigation ? sideNavWidth : 0,
                  right: 0,
                  child: help || purchaseBlanks || storePurchase || organizer
                      ? ColoredBox(color: background, child: topBar)
                      : topBar,
                ),
              if (inStore && MediaQuery.viewInsetsOf(context).bottom == 0)
                Positioned(
                  left: useSideNavigation ? sideNavWidth : 0,
                  right: 0,
                  bottom: 0,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        storePurchase
                            ? 16
                            : 14 * AppLayout.compactScale(context),
                        0,
                        storePurchase
                            ? 16
                            : 14 * AppLayout.compactScale(context),
                        AppLayout.bottomBarBottomMarginFor(context),
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: OtcommerceBottomNavigation(
                            cargo: storePurchase,
                          ),
                        ),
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

class AppFloatingTopBar extends StatelessWidget {
  final String title;
  final bool showBack;
  final bool cargo;
  final double? clientCodePadding;

  const AppFloatingTopBar({
    super.key,
    required this.title,
    required this.showBack,
    this.cargo = false,
    this.clientCodePadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overlayStyle =
        (cargo && CargoDesign(context).dark) ||
            theme.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    final top = MediaQuery.paddingOf(context).top;
    final useSideNavigation = AppLayout.useSideNavigation(context);
    final topBar = Padding(
      padding: EdgeInsets.fromLTRB(
        cargo ? 16 : AppLayout.horizontalMargin(context),
        top + AppLayout.topBarTopMarginFor(context) - (cargo ? 1 : 0),
        cargo ? 16 : AppLayout.horizontalMargin(context),
        AppLayout.topBarBottomGapFor(context),
      ),
      child: _buildTopBarSurface(
        context: context,
        content: _TopBarContent(
          cargo: cargo,
          clientCodePadding: clientCodePadding,
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: useSideNavigation
          ? topBar
          : Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: AppLayout.navigationContentMaxWidth(context),
                ),
                child: topBar,
              ),
            ),
    );
  }
}

Widget _buildTopBarSurface({
  required BuildContext context,
  required Widget content,
}) {
  // Transparent container - glass effect only on individual buttons
  return SizedBox(
    width: double.infinity,
    height: AppLayout.topBarHeightFor(context),
    child: content,
  );
}

class _TopBarContent extends StatelessWidget {
  const _TopBarContent({required this.cargo, this.clientCodePadding});
  final bool cargo;
  final double? clientCodePadding;

  @override
  Widget build(BuildContext context) {
    final useSideNavigation = AppLayout.useSideNavigation(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (useSideNavigation)
          const Spacer()
        else
          Flexible(
            fit: FlexFit.loose,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TrainingTarget(
                id: 'nav.code',
                child: Center(
                  widthFactor: 1,
                  child: ClientSwitcherButton(
                    cargo: cargo,
                    cargoHorizontalPadding: clientCodePadding,
                  ),
                ),
              ),
            ),
          ),
        _ActionsPill(cargo: cargo),
      ],
    );
  }
}

class _ActionsPill extends ConsumerWidget {
  const _ActionsPill({required this.cargo});
  final bool cargo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationsControllerProvider);
    final hasUnreadSupportChat =
        notifications.value?.any(
          (item) => !item.isRead && item.type == NotificationType.chatMessage,
        ) ??
        false;

    if (cargo) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const TrainingTarget(
            id: 'nav.notifications',
            child: NotificationsBellButton(cargo: true),
          ),
          const SizedBox(width: 2),
          CargoTopAction(
            asset: 'support',
            label: tr(context, ru: 'Чат поддержки', zh: '客服聊天'),
            hasBadge: hasUnreadSupportChat,
            onTap: () => _openSupport(context),
          ),
        ],
      );
    }

    final scale = AppLayout.compactScale(context);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: PixsoTopMenuSurface(
        padding: EdgeInsets.zero,
        child: Material(
          type: MaterialType.transparency,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const TrainingTarget(
                id: 'nav.notifications',
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: NotificationsBellButton(),
                ),
              ),
              SizedBox(width: 6 * scale),
              _TopBarActionButton(
                tooltip: tr(context, ru: 'Чат поддержки', zh: '客服聊天'),
                icon: CupertinoIcons.chat_bubble_2,
                hasBadge: hasUnreadSupportChat,
                onTap: () => _openSupport(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSupport(BuildContext context) {
    final path = GoRouterState.of(context).uri.path;
    if (path == '/shop' || path.startsWith('/shop/')) {
      if (path != '/shop/support') context.push('/shop/support');
    } else if (path != '/support') {
      context.go('/support');
    }
  }
}

class _TopBarActionButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final bool hasBadge;
  final VoidCallback onTap;

  const _TopBarActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
    this.hasBadge = false,
  });

  static const _contentColor = Color(0xFF2F2F2F);

  @override
  Widget build(BuildContext context) {
    final scale = AppLayout.compactScale(context);
    final radius = 12 * scale;

    return SizedBox(
      width: 44,
      height: 44,
      child: Tooltip(
        message: tooltip,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(radius),
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                PixsoTopMenuActionSurface(
                  child: Icon(icon, size: 18.5 * scale, color: _contentColor),
                ),
                if (hasBadge)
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
      ),
    );
  }
}
