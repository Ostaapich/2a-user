import 'package:flutter/widgets.dart';

import '../../core/utils/locale_text.dart';
import 'cabinet_game.dart' deferred as game;
import 'warehouse_opening.dart';

/// Keep the game out of the initial web bundle and load it only on navigation.
class WarehouseEntry extends StatefulWidget {
  const WarehouseEntry({super.key});

  static const segment = 'warehouse';
  static const path = '/profile/$segment';

  @override
  State<WarehouseEntry> createState() => _WarehouseEntryState();
}

class _WarehouseEntryState extends State<WarehouseEntry> {
  late Future<void> _loading = game.loadLibrary();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _loading,
    builder: (context, state) {
      if (state.connectionState != ConnectionState.done) {
        return const WarehouseOpening();
      }
      if (!state.hasError) return game.CabinetGame();
      return WarehouseOpening(
        notice: WarehouseNotice(
          title: tr(context, ru: 'Не удалось открыть склад', zh: '无法打开仓库'),
          message: tr(
            context,
            ru: 'Проверьте подключение и попробуйте ещё раз.',
            zh: '请检查网络连接后重试。',
          ),
          onRetry: () => setState(() {
            _loading = game.loadLibrary();
          }),
        ),
      );
    },
  );
}
