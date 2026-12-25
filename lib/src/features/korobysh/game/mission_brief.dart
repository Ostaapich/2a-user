import 'package:flutter/widgets.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'warehouse_art.dart';

/// A tip from the dragon currently working at the station.
class MissionBrief extends StatelessWidget {
  const MissionBrief({
    super.key,
    required this.title,
    required this.message,
    required this.roleIndex,
    required this.problem,
    this.step,
  });

  final Widget title;
  final String message;
  final int roleIndex;
  final bool problem;
  final int? step;

  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).height < 700;
    final size = small ? 44.0 : 60.0;
    final accent = problem ? const Color(0xffa03f20) : warehouseJade;
    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: warehouseMotion(context, 160),
        padding: EdgeInsets.fromLTRB(
          small ? 6 : 9,
          small ? 6 : 9,
          12,
          small ? 6 : 9,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: problem
                ? const [Color(0xffffdfab), Color(0xfffff6de)]
                : const [
                    Color(0xffddf6ed),
                    Color(0xffffffff),
                    Color(0xffffffff),
                  ],
          ),
          border: Border.all(
            color: problem ? warehouseGold : const Color(0xffffffff),
            width: 1.5,
          ),
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [
            BoxShadow(color: Color(0x24134138), offset: Offset(0, 3)),
            BoxShadow(
              color: Color(0x10134138),
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(message),
                  tween: Tween(begin: problem ? -.21 : .12, end: 0),
                  curve: Curves.easeOutBack,
                  duration: warehouseMotion(context, 350),
                  builder: (_, angle, child) =>
                      Transform.rotate(angle: angle, child: child),
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xffffedac), Color(0xffffba4a)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Color(0x40956511),
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Transform.scale(
                        alignment: const Alignment(0, -.7),
                        scale: 1.32,
                        child: DragonRoleArt(roleIndex, size),
                      ),
                    ),
                  ),
                ),
                if (step case final n?) ...[
                  const SizedBox(height: 6),
                  Semantics(
                    label: tr(
                      context,
                      ru: 'Шаг $n из 5',
                      en: 'Step $n out of 5',
                      be: 'Крок $n з 5',
                      zh: '第$n步，共5步',
                    ),
                    child: Row(
                      spacing: 3,
                      children: [
                        for (int i = 1; i <= 5; i++)
                          AnimatedContainer(
                            duration: warehouseMotion(context),
                            width: i == n ? 14 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(4),
                              color: i == n
                                  ? warehouseGold
                                  : i < n
                                  ? accent
                                  : const Color(0xff92b8ae),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            SizedBox(width: small ? 8 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  const SizedBox(height: 3),
                  Text(
                    message,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.19,
                      fontWeight: FontWeight.w600,
                      color: problem ? accent : const Color(0xff345650),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
