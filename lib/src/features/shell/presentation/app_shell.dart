import '../../../core/ui/scroll_to_top_button.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';

import '../../../app/widgets/app_scaffold.dart';
import '../../../core/logging/client_log_service.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/app_bottom_navigation.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/utils/locale_text.dart';
import '../application/shell_branch_provider.dart';
import '../../more/presentation/more_sheet.dart';
import '../../post/presentation/cargo_post_entry.dart';
import 'cargo_navigation_icons.dart';
import 'desktop_side_nav.dart';

/// Notifier to hide/show bottom navigation bar (e.g. when a modal is open)
class BottomNavVisibleNotifier extends Notifier<bool> {
  @override
  bool build() => true;

  void hide() => state = false;
  void show() => state = true;
}

final bottomNavVisibleProvider =
    NotifierProvider<BottomNavVisibleNotifier, bool>(
      BottomNavVisibleNotifier.new,
    );

const _bottomNavigationHeight = 62.0;

class AppShell extends ConsumerStatefulWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  bool _moreOpen = false;

  static const _titles = <String>[
    'Дашборд',
    'Фото',
    'Треки',
    'Счета',
    'Поддержка',
    'Ещё',
  ];

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    final currentIndex = navigationShell.currentIndex;
    final isHome = currentIndex == ShellBranchIndex.home;
    final isPhotos = currentIndex == ShellBranchIndex.photos;
    final isTracks = currentIndex == ShellBranchIndex.tracks;
    final isInvoices = currentIndex == ShellBranchIndex.invoices;
    final isSupport = currentIndex == ShellBranchIndex.support;
    final cargo = isHome || isPhotos || isTracks || isInvoices || isSupport;
    _syncActiveShellBranch(context, ref, currentIndex);
    final title = _titles[currentIndex.clamp(0, _titles.length - 1)];
    final statusTop = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    final overlayStyle =
        (cargo && CargoDesign(context).dark) ||
            theme.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark;
    final bottomNavVisible = ref.watch(bottomNavVisibleProvider);
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    final useSideNavigation = AppLayout.useSideNavigation(context);
    final postAvailable = cargo && ref.watch(cargoPostVisibleProvider);
    final showMore = _moreOpen && postAvailable && !useSideNavigation;
    void closeMore() => setState(() => _moreOpen = false);
    final sideNavWidth = AppLayout.sideNavWidth(
      context,
      expanded: ref.watch(sideNavigationExpandedProvider),
    );
    final wideTitle = switch (currentIndex) {
      ShellBranchIndex.home => tr(context, ru: 'Главная', zh: '首页'),
      ShellBranchIndex.photos => tr(context, ru: 'Фотоотчёты', zh: '照片报告'),
      ShellBranchIndex.tracks => tr(context, ru: 'Треки и сборки', zh: '运单与集运'),
      ShellBranchIndex.invoices => tr(context, ru: 'Счета', zh: '账单'),
      _ => tr(context, ru: 'Поддержка', zh: '客服'),
    };
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final navigationBottomMargin = AppLayout.bottomBarBottomMarginFor(context);
    final scrollButtonObstruction =
        safeBottom +
        (!useSideNavigation &&
                !isSupport &&
                !keyboardVisible &&
                bottomNavVisible
            ? _bottomNavigationHeight + navigationBottomMargin
            : 0);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        extendBody: true,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          onHorizontalDragEnd: (details) {
            if (useSideNavigation || showMore) return;

            // Проверяем, что shell - активный маршрут (нет внутренних страниц поверх)
            // Используем rootNavigator чтобы проверить есть ли страницы поверх shell
            final rootNavigator = Navigator.of(context, rootNavigator: true);
            if (rootNavigator.canPop()) {
              return; // Есть внутренняя страница - не обрабатываем свайп
            }

            // Дополнительная проверка для shell navigator
            if (Navigator.of(context).canPop()) return;

            final v = details.primaryVelocity ?? 0;
            // Swipe right: previous tab
            if (v > 250) {
              if (currentIndex > 0) {
                HapticFeedback.lightImpact();
                ClientLogService.instance.action(
                  'Навигация свайпом по вкладкам',
                  data: {
                    'fromTab': title,
                    'toTab': _titles[currentIndex - 1],
                    'direction': 'previous',
                  },
                );
                navigationShell.goBranch(
                  currentIndex - 1,
                  initialLocation: false,
                );
              }
            }
            // Swipe left: next tab
            else if (v < -250) {
              // Не позволяем свайпать на последнюю вкладку "Ещё" (она открывается только по тапу)
              if (currentIndex < _titles.length - 2) {
                HapticFeedback.lightImpact();
                ClientLogService.instance.action(
                  'Навигация свайпом по вкладкам',
                  data: {
                    'fromTab': title,
                    'toTab': _titles[currentIndex + 1],
                    'direction': 'next',
                  },
                );
                navigationShell.goBranch(
                  currentIndex + 1,
                  initialLocation: false,
                );
              }
            }
          },
          child: Stack(
            fit: showMore ? StackFit.expand : StackFit.loose,
            children: [
              Positioned.fill(
                child: cargo
                    ? ColoredBox(color: CargoDesign(context).background)
                    : const AppBackground(),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: useSideNavigation ? sideNavWidth : 0,
                  top:
                      statusTop +
                      (useSideNavigation ? AppLayout.wideTopBarHeight : 0),
                ),
                // Keep raw safe-area data for the floating bar siblings,
                // but remove the status inset already consumed by the body.
                child: Builder(
                  builder: (bodyContext) => MediaQuery.removePadding(
                    // Preserve the keyboard inset already consumed by Scaffold.
                    context: bodyContext,
                    removeTop: true,
                    child: ScrollToTopViewport(
                      bottomObstruction: scrollButtonObstruction,
                      safeAreaBottom: safeBottom,
                      child: AppRefreshViewport(
                        top: useSideNavigation
                            ? 6
                            : AppLayout.topBarTotalHeight(bodyContext) -
                                  statusTop +
                                  (isPhotos ? 2 : 1),
                        contentGap: isHome ? 61 : 57,
                        child: AppLayout.constrainNavigationContent(
                          bodyContext,
                          WidePageHeaderScope(
                            visible: useSideNavigation,
                            child: Offstage(
                              offstage: showMore,
                              child: navigationShell,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (showMore)
                Positioned.fill(
                  top: statusTop + 75,
                  bottom: keyboardVisible
                      ? 0
                      : safeBottom +
                            _bottomNavigationHeight +
                            navigationBottomMargin,
                  child: PopScope(
                    canPop: false,
                    onPopInvokedWithResult: (popped, _) {
                      if (!popped) closeMore();
                    },
                    child: MoreSheet(onClosePage: closeMore),
                  ),
                ),
              if (useSideNavigation)
                Positioned(
                  top: 0,
                  left: 0,
                  bottom: 0,
                  width: sideNavWidth,
                  child: DesktopSideNav(
                    currentShellIndex: currentIndex,
                    onShellTap: (index) {
                      navigationShell.goBranch(
                        index,
                        initialLocation: index == currentIndex,
                      );
                    },
                  ),
                ),
              if (useSideNavigation)
                Positioned(
                  top: statusTop,
                  left: sideNavWidth,
                  right: 0,
                  height: AppLayout.wideTopBarHeight,
                  child: WideNavigationHeader(
                    title: wideTitle,
                    postAvailable: postAvailable,
                  ),
                ),
              if (!useSideNavigation)
                Positioned(
                  top: isPhotos || isTracks || isInvoices ? 1 : 0,
                  left: 0,
                  right: 0,
                  child: AppFloatingTopBar(
                    title: title,
                    showBack: false,
                    cargo: cargo,
                    postAvailable: postAvailable,
                  ),
                ),
              if (!useSideNavigation && !isSupport && !keyboardVisible)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedSlide(
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeInOut,
                    offset: bottomNavVisible
                        ? Offset.zero
                        : const Offset(0, 1.5),
                    child: BubbleBottomNavBackdrop(
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            0,
                            16,
                            navigationBottomMargin,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: _PixsoBottomNav(
                                currentIndex: showMore ? 5 : currentIndex,
                                onMore: postAvailable
                                    ? () =>
                                          setState(() => _moreOpen = !showMore)
                                    : null,
                                onTap: (index) {
                                  if (showMore) closeMore();
                                  navigationShell.goBranch(
                                    index,
                                    initialLocation:
                                        !showMore && index == currentIndex,
                                  );
                                },
                              ),
                            ),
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

  void _syncActiveShellBranch(
    BuildContext context,
    WidgetRef ref,
    int currentIndex,
  ) {
    if (ref.read(activeShellBranchIndexProvider) == currentIndex) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      if (ref.read(activeShellBranchIndexProvider) == currentIndex) return;
      ref.read(activeShellBranchIndexProvider.notifier).setIndex(currentIndex);
    });
  }
}

class _PixsoBottomNav extends StatefulWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  final VoidCallback? onMore;
  const _PixsoBottomNav({
    required this.currentIndex,
    required this.onTap,
    this.onMore,
  });

  @override
  State<_PixsoBottomNav> createState() => _PixsoBottomNavState();
}

class _PixsoBottomNavState extends State<_PixsoBottomNav> {
  double _dragStart = 0;

  static const _items = [
    (label: 'Главная', icon: CargoNavigationIcons.home),
    (label: 'Фото', icon: CargoNavigationIcons.photos),
    (label: 'Треки', icon: CargoNavigationIcons.tracks),
    (label: 'Счета', icon: CargoNavigationIcons.invoices),
    (label: 'Чат', icon: CargoNavigationIcons.support),
    (label: 'Ещё', icon: CargoNavigationIcons.more),
  ];

  void _handleSwipe(double delta) {
    final nextIndex = widget.currentIndex;

    // Swipe right - go to previous item
    if (delta > 20) {
      if (nextIndex > 0) {
        HapticFeedback.lightImpact();
        ClientLogService.instance.action(
          'Навигация свайпом по нижнему меню',
          data: {
            'fromTab': _items[nextIndex].label,
            'toTab': _items[nextIndex - 1].label,
            'direction': 'previous',
          },
        );
        widget.onTap(nextIndex - 1);
      }
    }
    // Swipe left - go to next item
    else if (delta < -20) {
      // Не позволяем свайпать на последнюю вкладку "Ещё" (она открывается только по тапу)
      if (nextIndex < _items.length - 2) {
        HapticFeedback.lightImpact();
        ClientLogService.instance.action(
          'Навигация свайпом по нижнему меню',
          data: {
            'fromTab': _items[nextIndex].label,
            'toTab': _items[nextIndex + 1].label,
            'direction': 'next',
          },
        );
        widget.onTap(nextIndex + 1);
      }
    }
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    _dragStart = details.globalPosition.dx;
  }

  void _onHorizontalDragEnd(DragEndDetails details) {
    final delta = _dragStart - details.globalPosition.dx;
    _handleSwipe(delta);
  }

  @override
  Widget build(BuildContext context) {
    final bubble = AppInterfaceStyle.isBubble(context);
    final design = CargoDesign(context);
    return GestureDetector(
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          key: const ValueKey('cargo-bottom-nav-surface'),
          constraints: const BoxConstraints(minHeight: _bottomNavigationHeight),
          decoration: bubble ? null : design.box(radius: 17),
          padding: bubble
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final buttonSize = bubble
                  ? constraints.maxWidth / _items.length
                  : ((constraints.maxWidth - (_items.length - 1) * 4) /
                            _items.length)
                        .clamp(0.0, 64.0);
              final selectedIndex = widget.currentIndex;
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var index = 0; index < _items.length; index++)
                    Builder(
                      builder: (context) {
                        final item = _items[index];
                        final isSelected = index == selectedIndex;

                        final button = _BottomNavButton(
                          label: tr(
                            context,
                            ru: item.label == 'Чат'
                                ? 'Чат поддержки'
                                : item.label,
                            zh: ['首页', '照片', '包裹', '账单', '客服聊天', '更多'][index],
                          ),
                          visibleLabel: tr(
                            context,
                            ru: item.label == 'Чат' ? 'Помощь' : item.label,
                            zh: ['首页', '照片', '包裹', '账单', '客服', '更多'][index],
                          ),
                          isSelected: isSelected,
                          asset: item.icon,
                          size: buttonSize,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            ClientLogService.instance.action(
                              'Нажата нижняя навигация',
                              data: {
                                'tab': item.label,
                                'index': index,
                                'selected': isSelected,
                              },
                            );
                            if (index == _items.length - 1) {
                              ClientLogService.instance.action(
                                'Открыто меню Ещё',
                                data: {'source': 'bottom_navigation'},
                              );
                              if (widget.onMore != null) {
                                widget.onMore!();
                                return;
                              }
                              showBlurredModalBottomSheet<void>(
                                context: context,
                                backgroundColor: CargoDesign(
                                  context,
                                ).background,
                                barrierColor: Colors.black.withValues(
                                  alpha: 0.22,
                                ),
                                backdropBlurSigma: 8,
                                mobileTopClearance:
                                    bubble &&
                                        MediaQuery.sizeOf(context).height >= 700
                                    ? MediaQuery.viewPaddingOf(context).top +
                                          115
                                    : null,
                                mobileBorderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                                useSafeArea: true,
                                isScrollControlled: true,
                                builder: (_) => const MoreSheet(),
                              );
                            } else {
                              widget.onTap(index);
                            }
                          },
                        );
                        final targetId = index == 0
                            ? 'nav.home'
                            : index == _items.length - 1
                            ? 'nav.more'
                            : null;
                        return targetId == null
                            ? button
                            : TrainingTarget(
                                id: targetId,
                                onActivate: targetId == 'nav.more'
                                    ? button.onTap
                                    : null,
                                child: button,
                              );
                      },
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _BottomNavButton extends StatelessWidget {
  final String asset;
  final String label;
  final String visibleLabel;
  final bool isSelected;
  final double size;
  final VoidCallback onTap;
  const _BottomNavButton({
    required this.asset,
    required this.label,
    required this.visibleLabel,
    required this.isSelected,
    required this.size,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubble = AppInterfaceStyle.isBubble(context);
    final icon = CargoIcon(
      asset,
      width: 22,
      height: 22,
      color: isSelected ? design.onAccent : design.secondary,
    );
    return SizedBox(
      width: size,
      height: bubble ? BubbleBottomNavItem.height : 52,
      child: Semantics(
        label: label,
        selected: isSelected,
        button: true,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(bubble ? 22 : 9),
              child: bubble
                  ? BubbleBottomNavItem(
                      selected: isSelected,
                      label: visibleLabel,
                      icon: icon,
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          height: 28,
                          width: 38,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? design.accent
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(9),
                          ),
                          child: Center(child: icon),
                        ),
                        const SizedBox(height: 3),
                        Flexible(
                          child: ExcludeSemantics(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                visibleLabel,
                                maxLines: 1,
                                style: design.text(
                                  10.5,
                                  isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  color: isSelected
                                      ? design.ink
                                      : design.secondary,
                                  lineHeight: 13,
                                ),
                              ),
                            ),
                          ),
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
