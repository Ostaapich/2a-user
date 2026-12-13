part of 'post_design.dart';

enum PostTab {
  home('home'),
  tracks('box'),
  shipments('truck'),
  shop('shop'),
  support('chat'),
  more('menu'),
  profile('user'),
  events('clock');

  const PostTab(this.icon);
  static const mobileTabs = [home, tracks, shipments, shop, support, more];
  static const railTabs = [
    home,
    tracks,
    shipments,
    shop,
    profile,
    events,
    support,
  ];

  final String icon;
  String label(BuildContext context) => switch (this) {
    home => tr(context, ru: 'Главная', zh: '首页'),
    tracks => tr(context, ru: 'Треки', zh: '运单'),
    shipments => tr(context, ru: 'Отправки', zh: '包裹'),
    shop => tr(context, ru: 'Магазин', zh: '商城'),
    support => tr(
      context,
      ru: PostDesign(context).wide ? 'Поддержка' : 'Помощь',
      zh: '客服',
    ),
    more => tr(context, ru: 'Ещё', zh: '更多'),
    profile => tr(context, ru: 'Профиль', zh: '个人资料'),
    events => tr(context, ru: 'Последние действия', zh: '最新动态'),
  };
}

class _PostRail extends ConsumerWidget {
  const _PostRail({
    required this.tab,
    required this.onSelect,
    required this.onCargo,
  });
  final PostTab tab;
  final ValueChanged<PostTab>? onSelect;
  final VoidCallback onCargo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = PostDesign(context);
    // Collapsing the rail must not change the page's desktop layout.
    final expanded = ref.watch(sideNavigationExpandedProvider) ?? d.desktop;
    final pad = expanded ? 12.0 : 10.0;
    return Container(
      key: const ValueKey('post.rail'),
      width: AppLayout.sideNavWidth(context, expanded: expanded),
      decoration: BoxDecoration(
        color: d.surface,
        border: Border(right: BorderSide(color: d.border)),
      ),
      child: Column(
        children: [
          _PostRailBrand(onCargo: onCargo, expanded: expanded),
          Expanded(
            child: ListView(
              primary: false,
              padding: EdgeInsets.fromLTRB(
                pad,
                expanded ? 19 : 4,
                expanded ? pad - 1 : pad,
                20,
              ),
              children: [
                for (final item in PostTab.railTabs) ...[
                  if (onSelect == null)
                    Container(
                      height: expanded ? 48 : 41,
                      decoration: BoxDecoration(
                        color: d.inset,
                        borderRadius: BorderRadius.circular(d.radius),
                      ),
                    )
                  else
                    _RailButton(
                      tab: item,
                      expanded: expanded,
                      active: item == tab,
                      onTap: () => onSelect!(item),
                    ),
                  SizedBox(height: expanded ? 10 : 3),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PostRailBrand extends StatelessWidget {
  const _PostRailBrand({required this.onCargo, required this.expanded});

  final VoidCallback onCargo;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final logo = WideNavigationLogo(
      size: 38,
      fill: d.mint,
      color: d.deep,
      round: d.bubble,
    );
    final Widget brand;
    if (d.desktop) {
      brand = PostModeSwitch(post: true, sideMenuLogo: logo, onTap: onCargo);
    } else if (expanded) {
      brand = Row(
        spacing: 8,
        children: [
          logo,
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                postModeName.toUpperCase(),
                style: d.text(21, FontWeight.w800, height: 27 / 21),
              ),
            ),
          ),
        ],
      );
    } else {
      brand = logo;
    }
    return Padding(
      padding: expanded
          ? const EdgeInsets.fromLTRB(13, 20, 13, 17)
          : const EdgeInsets.fromLTRB(10, 20, 10, 13),
      child: SideNavigationHeader(
        expanded: expanded,
        ink: d.ink,
        logoTogglesMenu: !d.desktop && !expanded,
        child: brand,
      ),
    );
  }
}

class _SideMenuModeLabel extends StatelessWidget {
  const _SideMenuModeLabel({
    required this.logo,
    required this.title,
    required this.post,
  });

  final Widget logo;
  final String title;
  final bool post;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final cargo = CargoDesign(context);
    final accent = post ? d.accent : cargo.accent;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= AppLayout.sideNavCollapsedWidth) {
          return Stack(
            fit: StackFit.expand,
            children: [
              Center(child: logo),
              Positioned(
                bottom: 0,
                right: 0,
                child: CircleAvatar(
                  radius: 10,
                  backgroundColor: post ? d.surface : cargo.surface,
                  child: PostIcon('swap', size: 16, color: accent),
                ),
              ),
            ],
          );
        }
        return Row(
          spacing: 8,
          children: [
            logo,
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  maxLines: 1,
                  style: post
                      ? d.text(21, FontWeight.w800, height: 27 / 21)
                      : cargo.text(21, FontWeight.w800, lineHeight: 27),
                ),
              ),
            ),
            PostIcon('swap', size: 18, color: accent),
          ],
        );
      },
    );
  }
}

class _RailButton extends StatelessWidget {
  const _RailButton({
    required this.tab,
    required this.expanded,
    required this.active,
    required this.onTap,
  });
  final PostTab tab;
  final bool expanded;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final label = tab.label(context);
    final icon = PostIcon(
      tab.icon,
      size: expanded ? 20 : 18,
      color: active ? d.accent : d.secondary,
    );
    return Semantics(
      button: true,
      selected: active,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        excludeFromSemantics: true,
        child: Material(
          color: active
              ? (d.bubble ? const Color(0xffddf6ef) : d.success)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(d.bubble && expanded ? 18 : 8),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('post.nav.${tab.name}'),
            onTap: onTap,
            child: SizedBox(
              height: expanded ? 48 : 41,
              child: expanded
                  ? Padding(
                      padding: const EdgeInsets.only(left: 13, right: 12),
                      child: Row(
                        spacing: 11,
                        children: [
                          icon,
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                style: d.text(
                                  15,
                                  active ? FontWeight.w800 : FontWeight.w700,
                                  color: active ? d.ink : d.secondary,
                                  height: 18 / 15,
                                ),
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
  }
}
