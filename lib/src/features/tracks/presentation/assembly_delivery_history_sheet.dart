part of 'tracks_screen.dart';

class _AssemblyDeliveryHistoryButton extends ConsumerWidget {
  const _AssemblyDeliveryHistoryButton({
    required this.assemblyId,
    required this.enabled,
    required this.onSelected,
    this.allowedMethod,
  });

  final int assemblyId;
  final bool enabled;
  final ValueChanged<AssemblyDeliveryHistoryEntry> onSelected;
  final String? allowedMethod;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clientId = ref.watch(
      authProvider.select((auth) => auth.isLoggedIn ? auth.clientId : null),
    );
    if (clientId == null || ref.watch(demoModeProvider)) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      key: const ValueKey('assembly-delivery-history'),
      icon: const Icon(Icons.history_rounded, size: 20),
      label: Text(tr(context, ru: 'Выбрать из истории', zh: '从历史记录中选择')),
      style: CargoDesign(context).outline(radius: 12, height: 44),
      onPressed: !enabled
          ? null
          : () async {
              final session = ref.read(authProvider.notifier);
              final generation = session.clientSessionGeneration;
              if (!session.isCurrentClientSession(clientId, generation)) return;
              FocusManager.instance.primaryFocus?.unfocus();
              final entry =
                  await showCargoTrackSheet<AssemblyDeliveryHistoryEntry>(
                    context: context,
                    builder: (_) => _AssemblyDeliveryHistorySheet(
                      clientId: clientId,
                      generation: generation,
                      assemblyId: assemblyId,
                      allowedMethod: allowedMethod,
                    ),
                  );
              if (!context.mounted ||
                  entry == null ||
                  !session.isCurrentClientSession(clientId, generation)) {
                return;
              }
              onSelected(entry);
            },
    );
  }
}

class _AssemblyDeliveryHistorySheet extends ConsumerStatefulWidget {
  const _AssemblyDeliveryHistorySheet({
    required this.assemblyId,
    required this.clientId,
    required this.generation,
    required this.allowedMethod,
  });

  final int assemblyId;
  final int clientId;
  final int generation;
  final String? allowedMethod;

  @override
  ConsumerState<_AssemblyDeliveryHistorySheet> createState() =>
      _AssemblyDeliveryHistorySheetState();
}

class _AssemblyDeliveryHistorySheetState
    extends ConsumerState<_AssemblyDeliveryHistorySheet> {
  final _entries = <AssemblyDeliveryHistoryEntry>[];
  final _seen = <AssemblyDeliveryHistoryIdentity>{};
  int? _nextOffset = 0;
  bool _loading = false;
  Object? _error;

  bool get _sessionIsCurrent => ref
      .read(authProvider.notifier)
      .isCurrentClientSession(widget.clientId, widget.generation);

  @override
  void initState() {
    super.initState();
    unawaited(_loadPage());
  }

  Future<void> _loadPage() async {
    final offset = _nextOffset;
    if (offset == null || _loading || !_sessionIsCurrent) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await fetchAssemblyDeliveryHistory(
        ref.read(apiClientProvider),
        assemblyId: widget.assemblyId,
        offset: offset,
      );
      if (!mounted || !_sessionIsCurrent) return;
      setState(() {
        _entries.addAll(
          page.entries.where((entry) => _seen.add(entry.identity)),
        );
        _nextOffset = page.nextOffset;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || !_sessionIsCurrent) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Widget _choice(BuildContext context, AssemblyDeliveryHistoryEntry entry) {
    final pickup = entry.method == 'self_pickup';
    final design = CargoDesign(context);
    final compatible =
        widget.allowedMethod == null || entry.method == widget.allowedMethod;
    return ListTile(
      key: ValueKey('assembly-delivery-history-${entry.assemblyNumber}'),
      enabled: compatible,
      leading: Icon(
        pickup ? Icons.storefront_rounded : Icons.local_shipping_outlined,
        color: compatible ? design.ink : design.secondary,
      ),
      title: Text(
        pickup
            ? tr(context, ru: 'Самовывоз', zh: '自提')
            : entry.transportCompanyName,
        style: design.text(
          15,
          FontWeight.w800,
          color: compatible ? design.ink : design.secondary,
        ),
      ),
      subtitle: Text(
        [
          if (!pickup) ...[
            entry.recipientName,
            entry.recipientCity,
            entry.recipientPhone,
          ],
          entry.assemblyNumber,
        ].join(' · '),
        style: design.text(13, FontWeight.w600, color: design.secondary),
      ),
      trailing: compatible
          ? Icon(Icons.chevron_right_rounded, color: design.secondary)
          : null,
      onTap: compatible
          ? () {
              if (_sessionIsCurrent) Navigator.of(context).pop(entry);
            }
          : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final clientId = ref.watch(
      authProvider.select((auth) => auth.isLoggedIn ? auth.clientId : null),
    );
    final active = clientId == widget.clientId && _sessionIsCurrent;
    final error = _error;
    return _TrackSheetSurface(
      icon: Icons.history_rounded,
      title: tr(context, ru: 'История доставки', zh: '收货历史'),
      subtitle: tr(
        context,
        ru: 'Выбранные данные подставятся в форму.',
        zh: '所选信息将填入表单。',
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (!active)
            Text(
              tr(
                context,
                ru: 'Откройте форму доставки заново.',
                zh: '请重新打开收货表单。',
              ),
            )
          else ...[
            if (_entries.isNotEmpty)
              _CargoPanel(
                children: [
                  for (final entry in _entries) _choice(context, entry),
                ],
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator.adaptive()),
              )
            else if (error != null) ...[
              Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
              TextButton(
                onPressed: _loadPage,
                child: Text(tr(context, ru: 'Повторить', zh: '重试')),
              ),
            ] else ...[
              if (_entries.isEmpty)
                _TrackDetailEmptyState(
                  icon: Icons.history_rounded,
                  text: _nextOffset == null
                      ? tr(
                          context,
                          ru: 'Сохранённых данных пока нет.',
                          zh: '暂无已保存的收货信息。',
                        )
                      : tr(
                          context,
                          ru: 'В последних сборках нет данных доставки.',
                          zh: '近期集运单暂无收货信息。',
                        ),
                ),
              if (_nextOffset != null)
                TextButton(
                  onPressed: _loadPage,
                  child: Text(
                    tr(context, ru: 'Показать более ранние', zh: '显示更早记录'),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}
