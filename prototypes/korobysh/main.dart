import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SharedPreferencesAsync();
  GameProgress? progress;
  bool error = false;
  try {
    final saved = await storage.getString(GameProgress.saveKey);
    if (saved != null) {
      progress = GameProgress.decode(saved);
    } else {
      progress = GameProgress();
      await storage.setString(GameProgress.saveKey, progress.encode());
    }
  } catch (_) {
    error = true;
  }
  runApp(
    WarehouseApp(
      game: progress,
      save: error
          ? null
          : (data) => storage.setString(GameProgress.saveKey, data),
      localError: error,
    ),
  );
}

class WarehouseApp extends StatefulWidget {
  const WarehouseApp({
    super.key,
    this.images,
    this.game,
    this.save,
    this.localError = false,
  });
  final ImageProvider Function(String)? images;
  final GameProgress? game;
  final Future<void> Function(String)? save;
  final bool localError;

  @override
  State<WarehouseApp> createState() => _AppState();
}

class _AppState extends State<WarehouseApp> {
  late final game = widget.game ?? GameProgress();
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    onGenerateTitle: (context) => tr(context, ru: 'Коробыш', zh: '小龙'),
    supportedLocales: const [Locale('ru'), Locale('zh')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: warehouseTheme(),
    home: WarehouseGame(
      game: game,
      save: widget.save,
      localError: widget.localError,
      images: widget.images ?? modelPreview,
    ),
  );
}
