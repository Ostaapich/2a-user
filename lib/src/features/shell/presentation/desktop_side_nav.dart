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
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/presentation/notifications_bell_button.dart';
import '../../partner_program/data/client_partner_program_provider.dart';
import '../../screen_translation/presentation/screen_translation_section.dart';
import '../../self_buyout/data/self_buyout_service.dart';
import '../../shop/data/shop_availability_provider.dart';
import '../../training/presentation/training_target.dart';
import '../application/shell_branch_provider.dart';
import 'wide_navigation_icon.dart';

class SideNavigationMode extends Notifier<bool?> {
  @override
  bool? build() => null;

  void setExpanded(bool expanded) => state = expanded;
}

final sideNavigationExpandedProvider =
    NotifierProvider<SideNavigationMode, bool?>(SideNavigationMode.new);

final _sideNavigationScrollStorage = Provider((_) => PageStorageBucket());

class _SideNavEntry {
  const _SideNavEntry(
    this._ru,
    this._zh,
    this.icon,
    this._route, {
    this.shellIndex,
    this.trainingTarget,
  }) : menu = null;

  const _SideNavEntry.menu(
    this.menu,
    this.icon, {
    this.shellIndex,
    this.trainingTarget,
  }) : _ru = null,
       _zh = null,
       _route = null;

  final MenuSearchEntry? menu;
  final String? _ru, _zh, _route;
  final String icon;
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
    'wideBox',
    '/',
    shellIndex: ShellBranchIndex.home,
    trainingTarget: 'nav.home',
  ),
  _SideNavEntry(
    'Треки и сборки',
    '运单与集运单',
    'wideTracks',
    '/tracks',
    shellIndex: ShellBranchIndex.tracks,
  ),
  _SideNavEntry(
    'Фотоотчёты',
    '照片报告',
    'widePhoto',
    '/photos',
    shellIndex: ShellBranchIndex.photos,
  ),
  _SideNavEntry(
    'Счета',
    '账单',
    'wideInvoice',
    '/invoices',
    shellIndex: ShellBranchIndex.invoices,
  ),
  _SideNavEntry.menu(
    MenuSearchEntry.support,
    'wideSupport',
    shellIndex: ShellBranchIndex.support,
  ),
  _SideNavEntry.menu(MenuSearchEntry.paymentChat, 'menuPayment'),
];

const _purchases = [
  _SideNavEntry.menu(MenuSearchEntry.jointPurchases, 'wideJoint'),
  _SideNavEntry.menu(MenuSearchEntry.marketplace, 'wideStore'),
  _SideNavEntry.menu(MenuSearchEntry.purchaseBlanks, 'widePurchase'),
  _SideNavEntry.menu(
    MenuSearchEntry.selfBuyout,
    'wideSelfBuyout',
    trainingTarget: 'menu.self-buyout',
  ),
];

const _services = [
  _SideNavEntry.menu(
    MenuSearchEntry.tariffs,
    'menuTariffs',
    trainingTarget: 'menu.tariffs',
  ),
  _SideNavEntry.menu(MenuSearchEntry.calculator, 'wideCalculator'),
  _SideNavEntry.menu(MenuSearchEntry.unlinkedTrack, 'menuNocode'),
  if (!kIsWeb) _SideNavEntry.menu(MenuSearchEntry.translator, 'menuTranslator'),
];

const _account = [
  _SideNavEntry.menu(MenuSearchEntry.profile, 'wideProfile'),
  _SideNavEntry.menu(MenuSearchEntry.referral, 'menuReferral'),
  _SideNavEntry.menu(MenuSearchEntry.partner, 'menuPartner'),
];

const _instructions = [
  _SideNavEntry.menu(
    MenuSearchEntry.training,
    'menuTraining',
    trainingTarget: 'menu.training',
  ),
  _SideNavEntry.menu(MenuSearchEntry.warehouseLesson, 'helpMarker'),
  _SideNavEntry.menu(MenuSearchEntry.tracksLesson, 'helpBox'),
  _SideNavEntry.menu(MenuSearchEntry.assemblyLesson, 'helpLayers'),
];

const _information = [
  _SideNavEntry.menu(MenuSearchEntry.rules, 'menuRules'),
  _SideNavEntry.menu(MenuSearchEntry.news, 'menuNews'),
];

class DesktopSideNav extends ConsumerStatefulWidget {
  const DesktopSideNav({super.key, this.currentShellIndex, this.onShellTap});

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
      MenuSearchEntry.selfBuyout ||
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
      try {
        available = switch (service) {
          MenuSearchEntry.marketplace => (await ref.read(
            shopAvailabilityProvider.future,
          )).otcommerceAvailable,
          MenuSearchEntry.selfBuyout => (await ref.read(
            selfBuyoutAvailabilityProvider.future,
          )).canOpenSection,
          MenuSearchEntry.partner =>
            session != null &&
                (await ref.read(clientPartnerProgramProvider.future))?.active ==
                    true,
          MenuSearchEntry.referral => session != null,
          MenuSearchEntry.translator =>
            translate != null &&
                session != null &&
                await menuTranslationAllowed(ref.read(apiClientProvider)),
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
        showMenuServiceUnavailable(context, service);
        return;
      }
    }
    if (entry.menu == MenuSearchEntry.translator) {
      translate?.call();
    } else if (entry.shellIndex case final index?
        when widget.onShellTap != null) {
      widget.onShellTap!(index);
    } else if (entry.route case final route?) {
      context.go(route);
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
    final appEntries = [
      if (!kIsWeb && !UpdateService.isRustoreDistribution)
        const _SideNavEntry.menu(MenuSearchEntry.updates, 'appUpdate'),
      if (SentryConfig.verifyButtonEnabled)
        const _SideNavEntry.menu(MenuSearchEntry.sentry, 'helpInfo'),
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
        for (final entry in entries)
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
                    child: _SideNavigationBrand(
                      expanded: expanded,
                      onToggle: () {
                        HapticFeedback.selectionClick();
                        ref
                            .read(sideNavigationExpandedProvider.notifier)
                            .setExpanded(!expanded);
                      },
                    ),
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

class _SideNavigationBrand extends StatelessWidget {
  const _SideNavigationBrand({required this.expanded, required this.onToggle});

  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final logo = _NavBox(
      size: 38,
      fill: design.accent,
      color: design.onAccent,
      round: bubble,
    );
    final label = expanded
        ? tr(context, ru: 'Свернуть меню', zh: '收起菜单')
        : tr(context, ru: 'Развернуть меню', zh: '展开菜单');
    final toggle = Semantics(
      label: label,
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('side-navigation-toggle'),
          borderRadius: BorderRadius.circular(bubble ? 19 : 9),
          onTap: onToggle,
          child: expanded
              ? SizedBox(
                  width: 36,
                  height: 42,
                  child: Icon(
                    Icons.keyboard_double_arrow_left_rounded,
                    size: 20,
                    color: design.ink,
                  ),
                )
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Align(alignment: Alignment.centerLeft, child: logo),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: design.box(color: design.inset, radius: 6),
                        child: SizedBox.square(
                          dimension: 18,
                          child: Icon(
                            Icons.keyboard_double_arrow_right_rounded,
                            size: 14,
                            color: design.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
    return SizedBox(
      height: 42,
      child: expanded
          ? Row(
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
                toggle,
              ],
            )
          : toggle,
    );
  }
}

class _NavBox extends StatelessWidget {
  const _NavBox({
    required this.size,
    required this.fill,
    required this.color,
    this.round = false,
  });

  final double size;
  final Color fill;
  final Color color;
  final bool round;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(round ? size / 2 : 9),
        boxShadow: round
            ? [
                BoxShadow(
                  color: CargoDesign(context).bubbleShadowColor,
                  blurRadius: 13,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: Center(
        child: WideNavigationIcon('wideBox', size: 19, color: color),
      ),
    ),
  );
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
    final icon = selected && entry.route == '/'
        ? _NavBox(size: 24, fill: design.accent, color: design.onAccent)
        : WideNavigationIcon(entry.icon, size: 18, color: design.ink);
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
  const _WideClientSwitcher();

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
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: Row(
                spacing: 8,
                children: [
                  SizedBox.square(dimension: 29, child: Center(child: icon)),
                  Expanded(
                    child: Text(
                      code ?? '—',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: design.text(14, FontWeight.w800, lineHeight: 20),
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
  const WideNavigationHeader({super.key, required this.title, this.actions});

  final String title;
  final Widget? actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final code = ref.watch(activeClientCodeProvider);
    if (code != null) ref.watch(notificationsControllerProvider);
    final unread =
        code != null && ref.watch(unreadNotificationsCountProvider) > 0;
    final expanded = AppLayout.useExpandedSideNavigation(context);
    final inset = expanded ? 28.0 : 22.0;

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
              child: Row(
                spacing: 8,
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: design.text(
                          expanded ? 27 : 23,
                          FontWeight.w800,
                          lineHeight: expanded ? 35 : 31,
                        ),
                      ),
                    ),
                  ),
                  if (actions != null) actions!,
                  const SizedBox(
                    width: 194,
                    child: TrainingTarget(
                      id: 'nav.code',
                      child: _WideClientSwitcher(),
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
