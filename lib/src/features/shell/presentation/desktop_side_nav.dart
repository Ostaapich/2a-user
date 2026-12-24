import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/config/sentry_config.dart';
import '../../../core/logging/client_log_service.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../core/services/update_service.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../clients/presentation/client_switcher_sheet.dart';
import '../../more/domain/menu_search.dart';
import '../../more/presentation/more_sheet.dart';
import '../../post/presentation/cargo_post_entry.dart';
import '../../post/presentation/post_mode_transition.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/presentation/notifications_bell_button.dart';
import '../../partner_program/data/client_partner_program_provider.dart';
import '../../screen_translation/presentation/screen_translation_section.dart';
import '../../shop/data/shop_availability_provider.dart';
import '../../training/presentation/training_target.dart';
import '../application/shell_branch_provider.dart';
import 'cargo_navigation_icons.dart';
import 'side_navigation_header.dart';
import 'wide_navigation_icon.dart';

export 'side_navigation_header.dart'
    show SideNavigationMode, sideNavigationExpandedProvider;

final _sideNavigationScrollStorage = Provider((_) => PageStorageBucket());

class _SideNavEntry {
  const _SideNavEntry(
    this._ru,
    this._zh,
    String icon,
    this._route, {
    this.shellIndex,
    this.trainingTarget,
  }) : _icon = icon,
       menu = null;

  const _SideNavEntry.menu(
    MenuSearchEntry entry, {
    this.shellIndex,
    this.trainingTarget,
  }) : menu = entry,
       _icon = null,
       _ru = null,
       _zh = null,
       _route = null;

  final MenuSearchEntry? menu;
  final String? _ru, _zh, _route;
  final String? _icon;
  String get icon => _icon ?? CargoNavigationIcons.menu(menu!);
  final int? shellIndex;
  final String? trainingTarget;

  String get ru => menu?.ru ?? _ru!;
  String get zh => menu?.zh ?? _zh!;
  String? get route => menu?.route ?? _route;
}

const _cabinet = [
  _SideNavEntry(
    'Главная',
    '首页',
    CargoNavigationIcons.home,
    '/',
    shellIndex: ShellBranchIndex.home,
    trainingTarget: 'nav.home',
  ),
  _SideNavEntry(
    'Треки и сборки',
    '运单与集运单',
    CargoNavigationIcons.tracks,
    '/tracks',
    shellIndex: ShellBranchIndex.tracks,
  ),
  _SideNavEntry(
    'Фотоотчёты',
    '照片报告',
    CargoNavigationIcons.photos,
    '/photos',
    shellIndex: ShellBranchIndex.photos,
  ),
  _SideNavEntry(
    'Счета',
    '账单',
    CargoNavigationIcons.invoices,
    '/invoices',
    shellIndex: ShellBranchIndex.invoices,
  ),
  _SideNavEntry.menu(
    MenuSearchEntry.support,
    shellIndex: ShellBranchIndex.support,
  ),
  _SideNavEntry.menu(MenuSearchEntry.paymentChat),
];

const _purchases = [
  _SideNavEntry.menu(MenuSearchEntry.jointPurchases),
  _SideNavEntry.menu(MenuSearchEntry.marketplace),
  _SideNavEntry.menu(MenuSearchEntry.purchaseBlanks),
  _SideNavEntry.menu(
    MenuSearchEntry.selfBuyout,
    trainingTarget: 'menu.self-buyout',
  ),
];

const _services = [
  _SideNavEntry.menu(MenuSearchEntry.tariffs, trainingTarget: 'menu.tariffs'),
  _SideNavEntry.menu(MenuSearchEntry.calculator),
  _SideNavEntry.menu(MenuSearchEntry.unlinkedTrack),
  if (!kIsWeb) _SideNavEntry.menu(MenuSearchEntry.translator),
];

const _account = [
  _SideNavEntry.menu(MenuSearchEntry.profile),
  _SideNavEntry.menu(MenuSearchEntry.referral),
  _SideNavEntry.menu(MenuSearchEntry.partner),
];

const _instructions = [
  _SideNavEntry.menu(MenuSearchEntry.training, trainingTarget: 'menu.training'),
  _SideNavEntry.menu(MenuSearchEntry.warehouseLesson),
  _SideNavEntry.menu(MenuSearchEntry.tracksLesson),
  _SideNavEntry.menu(MenuSearchEntry.assemblyLesson),
];

const _information = [
  _SideNavEntry.menu(MenuSearchEntry.rules),
  _SideNavEntry.menu(MenuSearchEntry.news),
];

class DesktopSideNav extends ConsumerStatefulWidget {
  const DesktopSideNav({
    super.key,
    this.currentShellIndex,
    this.onShellTap,
    this.postStore = false,
  });

  final bool postStore;

  final int? currentShellIndex;
  final ValueChanged<int>? onShellTap;

  @override
  ConsumerState<DesktopSideNav> createState() => _DesktopSideNavState();
}

class _DesktopSideNavState extends ConsumerState<DesktopSideNav> {
  final _scroll = ScrollController();
  bool _checkingService = false;
  bool _checkingUpdate = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  bool _selected(_SideNavEntry entry, Uri location) {
    if (entry.shellIndex case final index?
        when widget.currentShellIndex != null) {
      return index == widget.currentShellIndex;
    }
    final route = entry.route;
    if (route == null) return false;
    if (entry.menu == MenuSearchEntry.training &&
        location.queryParameters.containsKey('lesson')) {
      return false;
    }
    if (route.contains('?')) return location.toString() == route;
    return location.path == route ||
        (route != '/' && location.path.startsWith('$route/'));
  }

  Future<void> _open(_SideNavEntry entry, {VoidCallback? translate}) async {
    HapticFeedback.selectionClick();
    ClientLogService.instance.action(
      'Нажата боковая навигация',
      data: {
        'tab': entry.ru,
        'route': entry.route,
        'shellIndex': entry.shellIndex,
      },
    );
    if (entry.menu == MenuSearchEntry.updates) {
      if (_checkingUpdate) return;
      _checkingUpdate = true;
      try {
        await UpdateService.manualCheckAndPrompt(context);
      } finally {
        _checkingUpdate = false;
      }
      return;
    }
    if (entry.menu == MenuSearchEntry.sentry) {
      throw StateError('Sentry verify test exception');
    }
    final service = switch (entry.menu) {
      MenuSearchEntry.marketplace ||
      MenuSearchEntry.partner ||
      MenuSearchEntry.referral ||
      MenuSearchEntry.translator => entry.menu,
      _ => null,
    };
    if (service != null) {
      if (_checkingService) return;
      final router = GoRouter.of(context);
      final location = router.routeInformationProvider.value.uri;
      final route = ModalRoute.of(context);
      final code = ref.read(activeClientCodeProvider);
      final session = menuClientSession(ref.read(authProvider));
      var sessionChanged = false;
      final sessionListener = ref.listenManual(
        authProvider.select(menuClientSession),
        (_, _) => sessionChanged = true,
      );
      _checkingService = true;
      var available = false;
      MenuTranslationAccess? translationAccess;
      try {
        if (service == MenuSearchEntry.translator &&
            translate != null &&
            session != null) {
          translationAccess = await menuTranslationAccess(
            ref.read(apiClientProvider),
          );
        }
        available = switch (service) {
          MenuSearchEntry.marketplace => (await ref.read(
            shopAvailabilityProvider.future,
          )).otcommerceAvailable,
          MenuSearchEntry.partner =>
            session != null &&
                (await ref.read(clientPartnerProgramProvider.future))?.active ==
                    true,
          MenuSearchEntry.referral => session != null,
          MenuSearchEntry.translator =>
            translationAccess == MenuTranslationAccess.allowed,
          _ => false,
        };
      } catch (_) {
        // Access requires a positive availability result.
      } finally {
        sessionListener.close();
        _checkingService = false;
      }
      if (!mounted ||
          sessionChanged ||
          route?.isCurrent == false ||
          location != router.routeInformationProvider.value.uri ||
          code != ref.read(activeClientCodeProvider)) {
        return;
      }
      if (!available) {
        showMenuServiceUnavailable(
          context,
          service,
          translationAccess: translationAccess,
        );
        return;
      }
    }
    if (entry.menu == MenuSearchEntry.translator) {
      translate?.call();
    } else if (entry.shellIndex case final index?
        when widget.onShellTap != null) {
      widget.onShellTap!(index);
    } else if (entry.route case final route?) {
      if (entry.menu == MenuSearchEntry.marketplace) {
        PostModeTransition.toShop(
          context,
          () => context.go(widget.postStore ? '/shop?delivery=post' : route),
        );
      } else if (entry.shellIndex == ShellBranchIndex.home &&
          PostModeTransition.inShop(context)) {
        PostModeTransition.fromShop(context, post: widget.postStore);
      } else {
        context.go(route);
      }
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _buildNavigation(
      context,
      constraints.maxWidth >= AppLayout.sideNavExpandedWidth,
    ),
  );

  Widget _buildNavigation(BuildContext context, bool expanded) {
    final design = CargoDesign(context);
    final router = GoRouter.of(context);
    final location = router.routerDelegate.currentConfiguration.uri;
    final inset = expanded ? 13.0 : 10.0;
    final safeArea = MediaQuery.paddingOf(context);
    final showShop = ref.watch(showCargoShopProvider);
    final appEntries = [
      if (!kIsWeb && !UpdateService.isRustoreDistribution)
        const _SideNavEntry.menu(MenuSearchEntry.updates),
      if (SentryConfig.verifyButtonEnabled)
        const _SideNavEntry.menu(MenuSearchEntry.sentry),
    ];
    final scrollStorage = ref.watch(_sideNavigationScrollStorage);
    Widget group(String title, List<_SideNavEntry> entries) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 3,
      children: [
        if (expanded)
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: design.text(
              11,
              FontWeight.w700,
              color: design.secondary,
              lineHeight: 16,
            ),
          )
        else
          SizedBox(height: 1, child: ColoredBox(color: design.border)),
        for (final entry in entries.where(
          (e) => showShop || e.menu != MenuSearchEntry.marketplace,
        ))
          if (entry.menu == MenuSearchEntry.translator)
            ScreenTranslationSection(
              actionBuilder: (owner, launch, supported) => _SideNavButton(
                entry: entry,
                expanded: expanded,
                selected: false,
                onTap: !supported
                    ? () => showMenuServiceUnavailable(
                        context,
                        MenuSearchEntry.translator,
                      )
                    : launch == null
                    ? null
                    : () => _open(
                        entry,
                        translate: () {
                          if (owner.mounted) launch();
                        },
                      ),
              ),
            )
          else
            _SideNavButton(
              entry: entry,
              expanded: expanded,
              selected: _selected(entry, location),
              onTap: () => _open(entry),
            ),
      ],
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ColoredBox(
            color: design.surface,
            child: Padding(
              padding: EdgeInsets.only(bottom: safeArea.bottom + 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      safeArea.top + 20,
                      inset,
                      13,
                    ),
                    child: _SideNavigationBrand(expanded: expanded),
                  ),
                  Expanded(
                    child: PageStorage(
                      bucket: scrollStorage,
                      child: SingleChildScrollView(
                        key: const PageStorageKey<String>(
                          'desktop-side-nav-scroll',
                        ),
                        controller: _scroll,
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 13,
                          children: [
                            group(
                              tr(context, ru: 'Кабинет', zh: '工作台'),
                              _cabinet,
                            ),
                            group(
                              tr(context, ru: 'Покупки', zh: '购物'),
                              _purchases,
                            ),
                            group(
                              tr(context, ru: 'Сервисы', zh: '服务'),
                              _services,
                            ),
                            group(
                              tr(context, ru: 'Аккаунт', zh: '账户'),
                              _account,
                            ),
                            group(
                              tr(context, ru: 'Инструкции', zh: '教程'),
                              _instructions,
                            ),
                            group(
                              tr(context, ru: 'Правила и новости', zh: '规则与新闻'),
                              _information,
                            ),
                            if (appEntries.isNotEmpty)
                              group(
                                tr(context, ru: 'Приложение', zh: '应用'),
                                appEntries,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(width: 1, child: ColoredBox(color: design.border)),
      ],
    );
  }
}

class _SideNavigationBrand extends ConsumerWidget {
  const _SideNavigationBrand({required this.expanded});

  final bool expanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final showModeSwitch =
        AppLayout.useExpandedSideNavigation(context) &&
        ref.watch(cargoPostVisibleProvider);
    final logo = WideNavigationLogo(
      size: 38,
      fill: design.accent,
      color: design.onAccent,
      round: bubble,
    );
    final Widget brand;
    if (showModeSwitch) {
      brand = CargoPostSwitch(sideMenuLogo: logo);
    } else if (expanded) {
      brand = Row(
        spacing: 8,
        children: [
          logo,
          Expanded(
            child: Text(
              tr(context, ru: 'Карго', zh: '货运'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: design.text(21, FontWeight.w800, lineHeight: 27),
            ),
          ),
        ],
      );
    } else {
      brand = logo;
    }
    return SideNavigationHeader(
      expanded: expanded,
      ink: design.ink,
      logoTogglesMenu: !expanded && !showModeSwitch,
      child: brand,
    );
  }
}

class _SideNavButton extends StatelessWidget {
  const _SideNavButton({
    required this.entry,
    required this.expanded,
    required this.selected,
    required this.onTap,
  });

  final _SideNavEntry entry;
  final bool expanded;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final label = tr(context, ru: entry.ru, zh: entry.zh);
    final radius = BorderRadius.circular(
      bubble && selected && expanded ? 17.5 : 8,
    );
    final icon = CargoIcon(
      entry.icon,
      width: 18,
      height: 18,
      color: design.ink,
    );
    final button = Semantics(
      selected: selected,
      label: label,
      button: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: selected
              ? (bubble && !expanded ? design.muted : design.inset)
              : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: selected ? BorderSide(color: design.border) : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: expanded ? 35 : 41),
              child: expanded
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      child: Row(
                        spacing: 9,
                        children: [
                          icon,
                          Expanded(
                            child: Text(
                              label,
                              semanticsLabel: '',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: design.text(
                                13,
                                selected ? FontWeight.w800 : FontWeight.w700,
                                lineHeight: 18,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Center(child: icon),
            ),
          ),
        ),
      ),
    );
    if (entry.trainingTarget case final target?) {
      return TrainingTarget(id: target, child: button);
    }
    return button;
  }
}

const _wideHeaderActionSize = 37.0;

class _WideClientSwitcher extends ConsumerWidget {
  const _WideClientSwitcher({this.iconOnly = false});

  final bool iconOnly;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final label = tr(context, ru: 'Код клиента', zh: '客户代码');
    final code = ref.watch(activeClientCodeProvider);
    final title = code == null ? label : '$label · $code';
    final icon = WideNavigationIcon('wideClient', size: 20, color: design.ink);
    final radius = BorderRadius.circular(
      bubble ? _wideHeaderActionSize / 2 : 10,
    );
    return Tooltip(
      message: title,
      child: Material(
        color: design.inset,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: design.border),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: () => showClientSwitcherSheet(context),
          child: SizedBox(
            height: _wideHeaderActionSize,
            child: iconOnly
                ? Center(child: icon)
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Row(
                      spacing: 8,
                      children: [
                        SizedBox.square(
                          dimension: 29,
                          child: Center(child: icon),
                        ),
                        Expanded(
                          child: Text(
                            code ?? '—',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: design.text(
                              14,
                              FontWeight.w800,
                              lineHeight: 20,
                            ),
                          ),
                        ),
                        WideNavigationIcon(
                          'wideChevron',
                          size: 15,
                          color: design.ink,
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class WideNavigationHeader extends ConsumerWidget {
  const WideNavigationHeader({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.postAvailable = false,
  });

  final bool postAvailable;

  final String title;
  final Widget? leading;
  final Widget? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final code = ref.watch(activeClientCodeProvider);
    if (code != null) ref.watch(notificationsControllerProvider);
    final unread =
        code != null && ref.watch(unreadNotificationsCountProvider) > 0;
    final desktop = AppLayout.useExpandedSideNavigation(context);
    final inset = desktop ? 28.0 : 22.0;

    Widget action(
      String label,
      String icon,
      VoidCallback? onTap, {
      bool badge = false,
    }) {
      final radius = BorderRadius.circular(
        bubble ? _wideHeaderActionSize / 2 : 9,
      );
      return Tooltip(
        message: label,
        child: Material(
          color: bubble ? design.muted : design.inset,
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: SizedBox.square(
              dimension: _wideHeaderActionSize,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  WideNavigationIcon(icon, size: 19, color: design.ink),
                  if (badge)
                    Positioned(
                      top: 6,
                      right: 6,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: design.notification,
                        ),
                        child: const SizedBox.square(dimension: 6),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return ColoredBox(
      color: design.background,
      child: Padding(
        padding: EdgeInsets.fromLTRB(inset, 3, inset, 1),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // The tablet rail can expand independently of the window size.
                  final narrow = actions != null && constraints.maxWidth < 740;
                  final iconOnly = narrow && constraints.maxWidth < 660;
                  final titleStyle = narrow
                      ? design.text(18, FontWeight.w800, lineHeight: 23)
                      : design.text(
                          desktop ? 27 : 23,
                          FontWeight.w800,
                          lineHeight: desktop ? 35 : 31,
                        );
                  return Row(
                    spacing: narrow ? 4 : 8,
                    children: [
                      if (postAvailable && !desktop) const CargoPostSwitch(),
                      if (leading != null) leading!,
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            maxLines:
                                actions != null && constraints.maxWidth < 940
                                ? 2
                                : 1,
                            overflow: TextOverflow.ellipsis,
                            style: titleStyle,
                          ),
                        ),
                      ),
                      if (actions != null) actions!,
                      SizedBox(
                        width: iconOnly
                            ? _wideHeaderActionSize
                            : narrow
                            ? 156
                            : 194,
                        child: TrainingTarget(
                          id: 'nav.code',
                          child: _WideClientSwitcher(iconOnly: iconOnly),
                        ),
                      ),
                      TrainingTarget(
                        id: 'nav.notifications',
                        child: action(
                          tr(context, ru: 'Уведомления', zh: '通知'),
                          'wideBell',
                          code == null
                              ? null
                              : () => showClientNotifications(
                                  context,
                                  clientCode: code,
                                ),
                          badge: unread,
                        ),
                      ),
                      action(
                        tr(context, ru: 'Профиль', zh: '个人资料'),
                        'wideProfile',
                        () => context.go('/profile'),
                      ),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 2),
            SizedBox(
              height: 1,
              width: double.infinity,
              child: ColoredBox(color: design.border),
            ),
          ],
        ),
      ),
    );
  }
}
