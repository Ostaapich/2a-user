import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/ui/app_background.dart';
import '../../core/ui/app_bottom_navigation.dart';
import '../../core/ui/app_interface_style.dart';
import '../../core/ui/app_layout.dart';
import '../../core/ui/app_refresh_indicator.dart';
import '../../core/utils/locale_text.dart';
import '../../core/ui/pixso_top_menu_surface.dart';
import '../../features/clients/presentation/client_switcher_button.dart';
import '../../features/post/presentation/cargo_post_entry.dart';
import '../../features/notifications/application/notifications_controller.dart';
import '../../features/notifications/domain/notification_item.dart';
import '../../features/notifications/presentation/notifications_bell_button.dart';
import '../../core/ui/cargo_design.dart';
import '../../features/shell/presentation/desktop_side_nav.dart';
import '../../features/otcommerce/presentation/otcommerce_bottom_navigation.dart';
import '../../features/otcommerce/presentation/otcommerce_pricing_scope.dart';
import '../../features/otcommerce/presentation/otcommerce_store_design.dart';

// An overlay or a route leaving the navigator can still have a GoRouter
// ancestor after its page was detached from the route-state registry.
String? _currentPath(BuildContext context) {
  final arguments = ModalRoute.settingsOf(context)?.arguments;
  if (arguments case (path: final String path)) return path;

  final router = GoRouter.maybeOf(context);
  if (router == null || router.routerDelegate.currentConfiguration.isEmpty) {
    return null;
  }
  return router.state.uri.path;
}

class AppScaffold extends ConsumerWidget {
  final String title;
  final Widget child;
  final bool postStore;
  final bool showBack;

  const AppScaffold({
    super.key,
    required this.title,
    required this.child,
    this.postStore = false,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusTop = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    final useSideNavigation = AppLayout.useSideNavigation(context);
    final path = _currentPath(context);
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
    final partnerProgram = path == '/partner-program';
    final referral = path == '/referral';
    final selfBuyout = path == '/self-buyout';
    final organizer =
        path == '/sp-finance' || (path?.startsWith('/sp-finance/') ?? false);
    final inStore = path == '/shop' || (path?.startsWith('/shop/') ?? false);
    final wideStore = inStore && useSideNavigation;
    // Product pages already own Back, marketplace, favourite and share.
    final productToolbar =
        !useSideNavigation && (path?.startsWith('/shop/products/') ?? false);
    final storeSection =
        const {
          '/shop/favorites',
          '/shop/basket',
          '/shop/support',
          '/shop/orders',
        }.contains(path) ||
        (path?.startsWith('/shop/orders/') ?? false);
    final storeOwnsMobileInset =
        inStore && path != '/shop/support' && !storePurchase;
    final storeCatalogTopGap = design.bubble && path == '/shop' ? 8.0 : 0.0;
    final storeMargin = AppLayout.useExpandedSideNavigation(context)
        ? 24.0
        : 20.0;
    final cargo =
        inStore ||
        path == '/search-nocode' ||
        path == '/payment-chat' ||
        partnerProgram ||
        selfBuyout ||
        referral ||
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
    final sideNavWidth = AppLayout.sideNavWidth(
      context,
      expanded: ref.watch(sideNavigationExpandedProvider),
    );
    final compactStore =
        wideStore && MediaQuery.sizeOf(context).width - sideNavWidth < 840;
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
                      top: useSideNavigation || storeOwnsMobileInset
                          ? 6
                          : AppLayout.topBarTotalHeight(bodyContext) -
                                statusTop +
                                1,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          wideStore ? storeMargin - 16 : 0,
                          wideStore
                              ? 13
                              : productToolbar
                              ? 8
                              : storeOwnsMobileInset
                              ? AppLayout.topBarTotalHeight(bodyContext) -
                                    statusTop -
                                    3 +
                                    storeCatalogTopGap
                              : 0,
                          wideStore ? storeMargin - 16 : 0,
                          0,
                        ),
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
              ),
              if (useSideNavigation)
                Positioned(
                  top: 0,
                  left: 0,
                  bottom: 0,
                  width: sideNavWidth,
                  child: DesktopSideNav(postStore: postStore),
                ),
              if (useSideNavigation)
                Positioned(
                  top: statusTop,
                  left: sideNavWidth,
                  right: 0,
                  height: AppLayout.wideTopBarHeight,
                  child: WideNavigationHeader(
                    title: title,
                    leading: storeSection
                        ? StoreBackButton(
                            key: const ValueKey('store-section-back'),
                            onPressed: () => context.canPop()
                                ? context.pop()
                                : context.go(
                                    postStore ? '/shop?delivery=post' : '/shop',
                                  ),
                          )
                        : null,
                    actions: wideStore
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: compactStore ? 0 : 12,
                            children: [
                              if (path == '/shop/basket')
                                StoreOrdersButton(
                                  key: const ValueKey('store-orders'),
                                  compact: compactStore,
                                  postDelivery: postStore,
                                ),
                              const OtcommerceBottomNavigation(
                                cargo: true,
                                inHeader: true,
                              ),
                            ],
                          )
                        : null,
                  ),
                ),
              if (!useSideNavigation && !productToolbar)
                Positioned(
                  top: partnerProgram || selfBuyout || referral ? 1 : 0,
                  left: useSideNavigation ? sideNavWidth : 0,
                  right: 0,
                  child: help || purchaseBlanks || storePurchase || organizer
                      ? ColoredBox(color: background, child: topBar)
                      : topBar,
                ),
              if (inStore &&
                  !wideStore &&
                  MediaQuery.viewInsetsOf(context).bottom == 0) ...[
                // The strict Cargo home reserves solid space below its list.
                // Paint that space behind the menu without shrinking the
                // store viewport a second time during keyboard transitions.
                if (!design.bubble)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: AppLayout.bottomBarObstruction(context) + 8,
                    child: IgnorePointer(child: ColoredBox(color: background)),
                  ),
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: CargoBottomNavFrame(
                    child: OtcommerceBottomNavigation(cargo: true),
                  ),
                ),
              ],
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
  final bool postAvailable;

  const AppFloatingTopBar({
    super.key,
    required this.title,
    required this.showBack,
    this.cargo = false,
    this.clientCodePadding,
    this.postAvailable = false,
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
        top +
            (postAvailable
                ? 12
                : AppLayout.topBarTopMarginFor(context) - (cargo ? 1 : 0)),
        cargo ? 16 : AppLayout.horizontalMargin(context),
        AppLayout.topBarBottomGapFor(context),
      ),
      child: _buildTopBarSurface(
        context: context,
        content: postAvailable
            ? const CargoPostTopBar()
            : _TopBarContent(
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

    if (cargo || AppInterfaceStyle.isBubble(context)) {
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
    final path = _currentPath(context);
    if (path == null) return;
    if (path == '/shop' || path.startsWith('/shop/')) {
      if (path != '/shop/support') {
        final post =
            GoRouterState.of(context).uri.queryParameters['delivery'] == 'post';
        context.push(post ? '/shop/support?delivery=post' : '/shop/support');
      }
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
