import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'wide_navigation_icon.dart';

class SideNavigationMode extends Notifier<bool?> {
  @override
  bool? build() => null;

  void setExpanded(bool expanded) => state = expanded;
}

final sideNavigationExpandedProvider =
    NotifierProvider<SideNavigationMode, bool?>(SideNavigationMode.new);

/// Keep the mode switch and the menu toggle independently tappable at 68 dp.
class SideNavigationHeader extends ConsumerWidget {
  const SideNavigationHeader({
    super.key,
    required this.expanded,
    required this.ink,
    required this.child,
    this.logoTogglesMenu = false,
  });

  final bool expanded;
  final Color ink;
  final Widget child;
  final bool logoTogglesMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final toggle = WideNavigationToggle(
      expanded: expanded,
      ink: ink,
      logo: logoTogglesMenu ? child : null,
      onTap: () {
        HapticFeedback.selectionClick();
        ref
            .read(sideNavigationExpandedProvider.notifier)
            .setExpanded(!expanded);
      },
    );
    if (logoTogglesMenu) return toggle;
    final brand = SizedBox(height: 42, child: child);
    return expanded
        ? Row(
            spacing: 8,
            children: [
              Expanded(child: brand),
              toggle,
            ],
          )
        : Column(mainAxisSize: MainAxisSize.min, children: [brand, toggle]);
  }
}
