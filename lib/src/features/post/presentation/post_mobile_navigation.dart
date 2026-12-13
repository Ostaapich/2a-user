part of 'post_design.dart';

class PostNavigationBar extends StatelessWidget {
  const PostNavigationBar({super.key, required this.tab, required this.select});
  final PostTab tab;
  final ValueChanged<PostTab> select;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: d.background,
        border: d.bubble ? null : Border(top: BorderSide(color: d.border)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.only(bottom: 5),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  for (final entry in PostTab.mobileTabs)
                    Expanded(
                      child: _PostNavItem(
                        icon: entry.icon,
                        label: entry.label(context),
                        active: tab == entry,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          select(entry);
                        },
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

class _PostNavItem extends StatelessWidget {
  const _PostNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String icon, label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    return Semantics(
      button: true,
      selected: active,
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 5,
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  width: 35,
                  height: 2,
                  color: active && !d.bubble ? d.mint : null,
                ),
              ),
            ),
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: d.bubble
                  ? BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? d.mint : d.surface,
                      boxShadow: const [
                        BoxShadow(
                          offset: Offset(0, 3),
                          blurRadius: 5,
                          color: Color(0x21245866),
                        ),
                      ],
                    )
                  : null,
              child: PostIcon(
                icon,
                size: d.bubble ? 21 : 22,
                color: active ? (d.bubble ? d.deep : d.accent) : d.secondary,
              ),
            ),
            SizedBox(height: d.bubble ? 4 : 0),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: d.text(
                  11,
                  active ? FontWeight.w800 : FontWeight.w700,
                  color: active ? d.ink : d.secondary,
                  height: 13 / 11,
                ),
              ),
            ),
            SizedBox(height: d.bubble ? 7 : 11),
          ],
        ),
      ),
    );
  }
}
