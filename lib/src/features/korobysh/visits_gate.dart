part of 'visits.dart';

/// Scoped to the selected warehouse. The scene stays in sync even when the
/// player switches tabs before the server has acknowledged a gate change.
class WarehouseGate extends ChangeNotifier {
  final open = ValueNotifier<bool?>(null);
  int _version = -1;
  bool? _listed;
  bool _allowPublishing = false;
  bool _busy = false, _disposed = false, _checked = false;
  Object? _error;

  void accept(bool value, int version) {
    if (_disposed || version < _version) return;
    if (version > _version) _listed = null;
    _version = version;
    open.value = value;
    notifyListeners();
  }

  void _acceptBook(VisitBook book) {
    if (_disposed || book.version < _version) return;
    _version = book.version;
    _listed = book.listed;
    _allowPublishing = book.day != null;
    open.value = book.open;
    _error = null;
    notifyListeners();
  }

  Future<void> _load(
    VisitsApi api, {
    Future<VisitBook> Function()? write,
  }) async {
    if (_busy || _disposed) return;
    _busy = true;
    _checked = false;
    _error = null;
    notifyListeners();
    try {
      _acceptBook(await (write ?? api.book)());
    } catch (error) {
      if (_disposed) return;
      if (write == null) {
        _error = error;
      } else {
        // A timeout may follow a committed write. Re-read, never replay.
        try {
          _acceptBook(await api.book());
          _checked = true;
        } catch (checkError) {
          _error = checkError;
        }
      }
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    open.dispose();
    super.dispose();
  }
}

class GatePanel extends StatefulWidget {
  const GatePanel({
    super.key,
    required this.gate,
    required this.api,
    required this.game,
    required this.visit,
  });
  final WarehouseGate gate;
  final VisitsApi api;
  final GameProgress game;
  final VoidCallback visit;

  @override
  State<GatePanel> createState() => _GatePanelState();
}

class _GatePanelState extends State<GatePanel> {
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.gate._load(widget.api));
    });
  }

  Future<void> _close(int version) async {
    if (widget.gate._busy ||
        widget.gate._version != version ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    final yes = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => Theme(
        data: _theme(),
        child: AlertDialog(
          scrollable: true,
          title: Text(t('Закрыть ворота?', '关闭大门？')),
          content: Text(
            t(
              'Гости вернутся домой. Склад исчезнет из подборки.',
              '访客将回到自己的仓库，你的仓库会从列表中移除。',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Отмена', '取消')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(t('Закрыть', '关闭')),
            ),
          ],
        ),
      ),
    );
    if (!mounted || yes != true || widget.gate._version != version) return;
    final api = widget.api;
    await widget.gate._load(api, write: () => api.close(version));
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.gate,
    builder: (context, _) {
      final gate = widget.gate;
      final api = widget.api;
      final game = widget.game;
      final version = gate._version;
      final open = gate.open.value == true;
      final listed = gate._listed == true;
      final ready = gate._listed != null && gate._error == null;
      final enabled = ready && !gate._busy;
      final retry = gate._error != null || (!ready && !gate._busy);
      final caption = gate._error != null
          ? _failure(context, gate._error!)
          : retry
          ? t('Состояние ворот изменилось. Обновите сведения.', '大门状态已更新，请刷新。')
          : !ready
          ? t('Проверяем ворота…', '正在确认大门状态…')
          : listed
          ? t(
              'Соседи вашего агента видят псевдоним, зал и наряд на момент открытия.',
              '同一代理的邻居可以看到你的昵称、仓库和开门时的装扮。',
            )
          : !gate._allowPublishing
          ? t('Подборка соседей пока недоступна.', '暂时无法获取邻居列表。')
          : open
          ? t(
              'Действует старое приглашение. Откройте склад для соседей своего агента или закройте ворота.',
              '旧邀请仍有效。可以向同一代理的邻居开放仓库，也可以关闭大门。',
            )
          : t(
              'Соседи вашего агента увидят только псевдоним и игровой зал. Посылки скрыты.',
              '仅向同一代理的邻居展示昵称与游戏大厅。包裹保密。',
            );
      void publish() {
        // The previous button may still be hit before the next frame.
        if (gate._version != version || gate._busy || gate._error != null) {
          return;
        }
        unawaited(gate._load(api, write: () => api.open(version, game)));
      }

      final action = retry
          ? t('Проверить', '重新检查')
          : open
          ? t('Закрыть ворота', '关闭大门')
          : t('Открыть ворота', '打开大门');
      final button = FilledButton(
        key: ValueKey(
          retry
              ? 'gate-check'
              : open
              ? 'visit-close'
              : 'visit-open',
        ),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          minimumSize: const Size(0, 46),
          backgroundColor: _forest,
          disabledBackgroundColor: const Color(0xffdeebe6),
          disabledForegroundColor: _forest,
          foregroundColor: Colors.white,
        ),
        onPressed: retry
            ? () => gate._load(api)
            : !enabled
            ? null
            : open
            ? () => _close(version)
            : gate._allowPublishing
            ? publish
            : null,
        child: Text(
          action,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      );
      final travel = _TravelButton(
        label: t('В гости', '拜访朋友'),
        onPressed: widget.visit,
        id: 'gate-travel',
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [
            BoxShadow(
              color: Color(0x11123f36),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const WarehouseArt.hud(0, width: 48),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t('Общие ворота', '仓库大门'),
                          style: _title.copyWith(fontSize: 18),
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            !ready
                                ? t('Вход для соседей', '邻居入口')
                                : open
                                ? (listed
                                      ? t('Открыты для гостей', '已对访客开放')
                                      : t('По приглашению', '仅限受邀访客'))
                                : t('Закрыты', '已关闭'),
                            style: _copy.copyWith(
                              fontWeight: FontWeight.w800,
                              color: open && ready
                                  ? _forest
                                  : const Color(0xff99520c),
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (open && gate._allowPublishing && ready)
                    IconButton(
                      key: const ValueKey('visit-update'),
                      tooltip: listed
                          ? t('Обновить вид', '更新外观')
                          : t('Открыть для соседей', '向邻居开放'),
                      icon: Icon(
                        listed ? Icons.sync_rounded : Icons.people_alt_outlined,
                      ),
                      color: warehouseJade,
                      onPressed: enabled ? publish : null,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(caption, style: _copy.copyWith(fontSize: 14)),
              if (gate._checked)
                Text(
                  t(
                    'Проверьте результат. Состояние обновлено с сервера.',
                    '状态已重新加载，请确认结果。',
                  ),
                  style: _copy,
                ),
              const SizedBox(height: 8),
              if (gate._busy)
                const LinearProgressIndicator(
                  minHeight: 2,
                  color: warehouseJade,
                  backgroundColor: warehouseSky,
                )
              else
                const SizedBox(height: 2),
              const SizedBox(height: 3),
              LayoutBuilder(
                builder: (context, box) =>
                    box.maxWidth < MediaQuery.textScalerOf(context).scale(233)
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [button, const SizedBox(height: 6), travel],
                      )
                    : Row(
                        children: [
                          Expanded(flex: 6, child: button),
                          const SizedBox(width: 8),
                          Expanded(flex: 5, child: travel),
                        ],
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
