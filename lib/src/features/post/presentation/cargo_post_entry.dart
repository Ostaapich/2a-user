import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/presentation/client_switcher_button.dart';
import '../../notifications/presentation/notifications_bell_button.dart';
import '../../training/presentation/training_target.dart';
import '../data/post_api.dart';
import 'post_design.dart';
import 'post_mode_labels.dart';
import 'post_mode_transition.dart';

/// The overview also authorizes setup and read-only history, independently
/// of whether the current code can create a new postal shipment.
final cargoPostVisibleProvider = Provider.autoDispose<bool>((ref) {
  final overview = ref.watch(postOverviewProvider).value;
  return overview?['visible'] != false &&
      (postShopAvailable(overview) || overview?['hasHistory'] == true);
});

class CargoPostSwitch extends StatelessWidget {
  const CargoPostSwitch({super.key, this.sideMenuLogo});

  final Widget? sideMenuLogo;

  @override
  Widget build(BuildContext context) => PostModeSwitch(
    post: false,
    sideMenuLogo: sideMenuLogo,
    onTap: () => PostModeTransition.toPost(context),
  );
}

class CargoPostTopBar extends StatelessWidget {
  const CargoPostTopBar({super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = 8.0;
      const bellWidth = 44.0;
      const minCodeWidth = 92.0;
      final modeWidth =
          (constraints.maxWidth - minCodeWidth - bellWidth - 2 * gap).clamp(
            0.0,
            148.0,
          );
      return Row(
        spacing: gap,
        children: [
          SizedBox(width: modeWidth, child: const CargoPostSwitch()),
          const Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: TrainingTarget(
                id: 'nav.code',
                child: ClientSwitcherButton(cargo: true, cargoHeight: 42),
              ),
            ),
          ),
          const TrainingTarget(
            id: 'nav.notifications',
            child: NotificationsBellButton(cargo: true),
          ),
        ],
      );
    },
  );
}

class CargoPostEntry extends StatelessWidget {
  const CargoPostEntry({super.key, this.inMenu = false});

  final bool inMenu;

  @override
  Widget build(BuildContext context) {
    if (!inMenu) {
      return PostModeBanner(
        toPost: true,
        onTap: () => PostModeTransition.toPost(context),
      );
    }
    final design = CargoDesign(context);
    const green = Color(0xFF173833);
    const mint = Color(0xFFA0F3C8);
    final corners = design.corners(10, 20);
    return Material(
      color: design.dark ? green : const Color(0xFFE2EEE4),
      shape: RoundedRectangleBorder(
        borderRadius: corners,
        side: BorderSide(
          color: design.dark
              ? const Color(0xFF47796A)
              : const Color(0xFFB5CDBE),
        ),
      ),
      child: InkWell(
        borderRadius: corners,
        onTap: () => PostModeTransition.toPost(context),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
          child: Row(
            spacing: 12,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: design.dark ? mint : green,
                  borderRadius: design.corners(8, 20),
                ),
                child: PostIcon('box', color: design.dark ? green : mint),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      postModeName,
                      style: design.text(
                        18,
                        FontWeight.w800,
                        lineHeight: 21,
                        color: design.dark ? Colors.white : green,
                      ),
                    ),
                    Text(
                      tr(context, ru: 'Переключить режим', zh: '切换模式'),
                      style: design.text(
                        13,
                        FontWeight.w700,
                        lineHeight: 15,
                        color: design.dark ? mint : const Color(0xFF3E675C),
                      ),
                    ),
                  ],
                ),
              ),
              PostIcon(
                'chevron',
                size: 19,
                color: design.dark ? mint : const Color(0xFF315F52),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
