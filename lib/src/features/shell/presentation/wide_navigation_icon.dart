import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';

class WideNavigationToggle extends StatelessWidget {
  const WideNavigationToggle({
    super.key,
    required this.expanded,
    required this.ink,
    required this.onTap,
    this.logo,
  });

  final bool expanded;
  final Color ink;
  final VoidCallback onTap;
  final Widget? logo;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final arrow = Icon(
      expanded
          ? Icons.keyboard_double_arrow_left_rounded
          : Icons.keyboard_double_arrow_right_rounded,
      size: logo == null ? 20 : 14,
      color: ink,
    );
    return Semantics(
      label: expanded
          ? tr(context, ru: 'Свернуть меню', zh: '收起菜单')
          : tr(context, ru: 'Развернуть меню', zh: '展开菜单'),
      button: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('side-navigation-toggle'),
          borderRadius: BorderRadius.circular(design.bubble ? 19 : 9),
          onTap: onTap,
          child: SizedBox(
            width: expanded ? 36 : double.infinity,
            height: 42,
            child: logo == null
                ? arrow
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Center(child: logo),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: DecoratedBox(
                          decoration: design.box(
                            color: design.inset,
                            radius: 6,
                          ),
                          child: SizedBox.square(dimension: 18, child: arrow),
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

class WideNavigationLogo extends StatelessWidget {
  const WideNavigationLogo({
    super.key,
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

class WideNavigationIcon extends StatelessWidget {
  const WideNavigationIcon(
    this.name, {
    super.key,
    required this.size,
    required this.color,
  });

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final vector = _pixsoVectors[name];
    if (vector == null) {
      return CargoIcon(name, width: size, height: size, color: color);
    }
    return SvgPicture.string(
      vector,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}

// Exported from Pixso page 23 · Десктоп и планшет.
const _pixsoVectors = <String, String>{
  'wideBell':
      '''<svg viewBox="0 0 19 19" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9.49998 3.61C12.35 3.61 14.25 4.75 14.25 7.6C14.25 10.925 15.2 11.4 16.15 12.825L2.84998 12.825C3.79998 11.4 4.74998 10.925 4.74998 7.6C4.74998 4.75 6.64998 3.61 9.49998 3.61Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.567500" />
<path d="M7.59998 15.2C8.07498 16.53 10.925 16.53 11.4 15.2M9.49998 2.375L9.50948 2.375" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.567500" />
</svg>''',
  'wideBox':
      '''<svg viewBox="0 0 19 19" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9.5 2.375L16.15 5.7L16.15 13.3L9.5 16.625L2.85 13.3L2.85 5.7L9.5 2.375ZM2.85 5.7L9.5 9.025L16.15 5.7M9.5 9.025L9.5 16.625M6.175 4.085L12.825 7.41" fill-rule="nonzero" stroke="rgb(255,255,255)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.567500" />
</svg>''',
  'wideChevron':
      '''<svg viewBox="0 0 15 15" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M3.375 5.625L7.5 9.75L11.625 5.625" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.237500" />
</svg>''',
  'wideClient':
      '''<svg viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M16 5C16.6667 5 17 5.33333 17 6L17 14C17 14.6667 16.6667 15 16 15L4 15C3.33333 15 3 14.6667 3 14L3 6C3 5.33333 3.33333 5 4 5L16 5ZM8 10C7.50294 10 7.07868 9.82426 6.72721 9.47279C6.37574 9.12132 6.2 8.69706 6.2 8.2C6.2 7.70294 6.37574 7.27868 6.72721 6.92721C7.07868 6.57574 7.50294 6.4 8 6.4C8.49706 6.4 8.92132 6.57574 9.27279 6.92721C9.62426 7.27868 9.8 7.70294 9.8 8.2C9.8 8.69706 9.62426 9.12132 9.27279 9.47279C8.92132 9.82426 8.49706 10 8 10M5.6 13C5.6 10.8 10.4 10.8 10.4 13M12 8L15 8M12 11L15 11" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.650000" />
</svg>''',
  'wideProfile':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9 9.45002C7.2 9.45002 5.85 8.10002 5.85 6.30002C5.85 4.50002 7.2 3.15002 9 3.15002C10.8 3.15002 12.15 4.50002 12.15 6.30002C12.15 8.10002 10.8 9.45002 9 9.45002Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
<path d="M3.6 14.85C3.6 12.51 5.85 11.07 9 11.07C12.15 11.07 14.4 12.51 14.4 14.85" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
};
