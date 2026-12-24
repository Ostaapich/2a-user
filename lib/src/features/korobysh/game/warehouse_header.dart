import 'package:flutter/widgets.dart';

import 'growth_panel.dart';
import 'progress.dart';
import 'warehouse_hud.dart';

class WarehouseHeader extends StatelessWidget {
  const WarehouseHeader({
    super.key,
    required this.title,
    required this.game,
    required this.onStore,
    required this.onExit,
    required this.freightAlbum,
  });

  final String title;
  final GameProgress game;
  final VoidCallback onStore;
  final VoidCallback? onExit;
  final Widget? freightAlbum;

  @override
  Widget build(BuildContext context) => WarehouseHud(
    title: title,
    level: game.levelNumber,
    progress: game.levelProgress,
    xp: game.xp,
    coins: game.visibleCoins,
    onLevel: () => showGameAchievements(context, game, freightAlbum),
    onStore: onStore,
    onExit: onExit,
  );
}
