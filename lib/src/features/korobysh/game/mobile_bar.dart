import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'game_panel.dart';
import 'warehouse_art.dart';

class MobileBar extends StatelessWidget {
  const MobileBar({
    super.key,
    required this.mode,
    required this.openPage,
    required this.visit,
    required this.pageTitle,
  });
  final PageMode mode;
  final ValueChanged<PageMode> openPage;
  final VoidCallback? visit;
  final String Function(PageMode) pageTitle;

  @override
  Widget build(BuildContext context) {
    final duration = warehouseMotion(context, 260);
    return Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
        child: Container(
          key: const ValueKey('warehouse-dock'),
          height: 54,
          constraints: const BoxConstraints(maxWidth: 394),
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: const Color(0xff123e39),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(color: Color(0xff0b2f29), offset: Offset(0, 3)),
              BoxShadow(
                color: Color(0x33103832),
                blurRadius: 12,
                offset: Offset(0, 5),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: LayoutBuilder(
              builder: (context, box) {
                final inactive = (box.maxWidth * .185).clamp(48.0, 72.0);
                final destinations =
                    PageMode.values.length + (visit == null ? 0 : 1);
                final selected = box.maxWidth - (destinations - 1) * inactive;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AnimatedPositioned(
                      left: inactive * mode.index,
                      top: 0,
                      bottom: 0,
                      width: selected,
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xffffe49b), warehouseGold],
                          ),
                          borderRadius: BorderRadius.circular(17),
                        ),
                      ),
                    ),
                    for (var i = 0; i < destinations; i++)
                      AnimatedPositioned(
                        duration: duration,
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        left:
                            i * inactive +
                            (i > mode.index ? selected - inactive : 0),
                        width: i == mode.index ? selected : inactive,
                        child: _Destination(
                          id: i == PageMode.values.length
                              ? 'travel'
                              : 'page-${PageMode.values[i].name}',
                          title: i == PageMode.values.length
                              ? tr(context, ru: 'В гости', zh: '去做客')
                              : pageTitle(PageMode.values[i]),
                          icon: i,
                          active: i == mode.index,
                          tap: i == PageMode.values.length
                              ? visit!
                              : () => openPage(PageMode.values[i]),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _Destination extends StatelessWidget {
  const _Destination({
    required this.id,
    required this.title,
    required this.icon,
    required this.active,
    required this.tap,
  });
  final String id, title;
  final int icon;
  final bool active;
  final VoidCallback tap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: ValueKey(id),
      button: true,
      selected: active,
      onTap: tap,
      label: title,
      excludeSemantics: true,
      child: Tooltip(
        message: title,
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScale(
                      scale: active ? 1.06 : .94,
                      duration: warehouseMotion(context),
                      curve: Curves.easeOutBack,
                      child: WarehouseArt.hud(icon, width: 36),
                    ),
                    if (active) ...[
                      const SizedBox(width: 7),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: Color(0xff21372f),
                        ),
                      ),
                    ],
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
