import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';

import 'warehouse_art.dart';

/// The same header before and after the web game module is available.
/// Receives values only, so this library never loads game state or actions.
class WarehouseHud extends StatelessWidget {
  const WarehouseHud({
    super.key,
    required this.title,
    required this.onExit,
    this.onNightSky = false,
    this.level,
    this.progress,
    this.xp,
    this.coins,
    this.onLevel,
    this.onStore,
  });

  final String title;
  final bool onNightSky;
  final int? level, xp, coins;
  final double? progress;
  final VoidCallback? onExit, onLevel, onStore;

  String _levelLabel(BuildContext context) {
    if (level == null) {
      return tr(context, ru: 'Уровень пока недоступен', zh: '等级暂不可用');
    }
    final label = tr(
      context,
      ru: 'Уровень $level',
      en: 'Level $level',
      be: 'Узровень $level',
      zh: '第 $level 级',
    );
    if (onLevel == null) return label;
    return tr(
      context,
      ru: '$label, $xp XP. Достижения',
      en: '$label, $xp XP. Achievements',
      be: '$label, $xp XP. Дасягненні',
      zh: '$label，$xp 经验。成就',
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final small = bounds.maxWidth < 368;
        final pad = bounds.maxWidth >= 880
            ? 22.0
            : small
            ? 6.0
            : 12.0;
        return Padding(
          padding: EdgeInsets.fromLTRB(pad, 4, pad, 4),
          child: Row(
            children: [
              if (onExit != null)
                BackButton(
                  onPressed: onExit,
                  color: warehouseInk,
                  style: IconButton.styleFrom(
                    minimumSize: const Size.square(44),
                    padding: EdgeInsets.zero,
                    backgroundColor: Colors.white.withValues(alpha: .86),
                    iconSize: 21,
                  ),
                ),
              if (onExit != null) SizedBox(width: small ? 6 : 11),
              Expanded(
                child: Semantics(
                  header: true,
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: bounds.maxWidth >= 880 ? 26 : 22,
                        letterSpacing: -.45,
                        color: onNightSky ? Colors.white : warehouseInk,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: small ? 4 : 8),
              _Counter(
                id: 'header-level',
                label: _levelLabel(context),
                picture: 5,
                width: small ? 78 : 88,
                onTap: onLevel,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        level == null
                            ? '…'
                            : tr(
                                context,
                                ru: 'Ур. $level',
                                en: 'Ur $level',
                                be: 'Узр. $level',
                                zh: '$level 级',
                              ),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    if (progress == null)
                      const SizedBox(height: 4)
                    else
                      LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(4),
                        color: const Color(0xff68e7ba),
                        backgroundColor: const Color(0xff527870),
                      ),
                  ],
                ),
              ),
              SizedBox(width: small ? 3 : 8),
              _Counter(
                id: 'header-coins',
                label: onStore == null
                    ? tr(context, ru: 'Баланс пока недоступен', zh: '余额暂不可用')
                    : tr(
                        context,
                        ru: coins == null
                            ? 'Уточнить баланс в магазине'
                            : 'Монеты, $coins. Открыть магазин',
                        en: coins == null
                            ? 'Check balance in the store'
                            : 'Coins: $coins. Open store',
                        be: coins == null
                            ? 'Удакладніць баланс у краме'
                            : 'Манеты: $coins. Адкрыць краму',
                        zh: coins == null ? '前往商店核对余额' : '金币 $coins。打开商店',
                      ),
                picture: 4,
                width: math.min(
                  small ? 84 : 116,
                  (small ? 55.0 : 62.0) + (coins?.toString().length ?? 1) * 9,
                ),
                onTap: onStore,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    coins?.toString() ?? '…',
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({
    required this.id,
    required this.picture,
    required this.width,
    required this.label,
    required this.onTap,
    required this.child,
  });
  final String id, label;
  final int picture;
  final double width;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    button: onTap != null,
    onTap: onTap,
    excludeSemantics: true,
    child: Tooltip(
      message: label,
      child: InkWell(
        key: ValueKey(id),
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          width: width,
          height: 48,
          child: Stack(
            alignment: Alignment.centerLeft,
            children: [
              Positioned(
                left: 10,
                right: 0,
                child: Container(
                  height: 32,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.only(left: 23, right: 10),
                  decoration: const ShapeDecoration(
                    shape: StadiumBorder(),
                    color: warehouseInk,
                    shadows: [
                      BoxShadow(color: Color(0x28132a28), offset: Offset(0, 2)),
                    ],
                  ),
                  child: child,
                ),
              ),
              WarehouseArt.hud(
                picture,
                width: picture == 4 || width < 80 ? 32 : 36,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
