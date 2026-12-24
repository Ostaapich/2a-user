part of 'tracks_screen.dart';

/// An early failure lets the user retry while the other GET is still running.
/// Share only unfinished reads from this selection, never completed prices.
class _AssemblyReferenceRequests {
  _AssemblyReferenceRequests(this.scope);

  final String scope;
  Future<List<Tariff>>? _tariffs;
  Future<List<PackagingType>>? _packaging;

  Future<(List<Tariff>, List<PackagingType>)> load(WidgetRef ref) async {
    final tariffs = _tariffs ??= ref
        .refresh(tariffsProvider.future)
        .whenComplete(() => _tariffs = null);
    final packaging = _packaging ??= ref
        .refresh(packagingTypesProvider.future)
        .whenComplete(() => _packaging = null);
    await Future.wait<Object>([tariffs, packaging], eagerError: true);
    return (await tariffs, await packaging);
  }
}

extension on _TracksScreenState {
  Future<(List<Tariff>, List<PackagingType>)?> _loadAssemblyReferences(
    BuildContext context,
    String scope,
  ) async {
    if (_assemblyRequests?.scope != scope) {
      _assemblyRequests = _AssemblyReferenceRequests(scope);
    }
    final requests = _assemblyRequests!;
    try {
      return await requests.load(ref);
    } catch (_) {
      if (mounted &&
          context.mounted &&
          requests == _assemblyRequests &&
          scope == _currentAssemblyDraftScope()) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Не удалось загрузить тарифы или упаковку. Проверьте соединение и откройте форму снова.',
            zh: '无法加载运价或包装，请检查网络后重新打开表单。',
          ),
          isError: true,
        );
      }
      return null;
    }
  }
}

String? _assemblyTrackProductDescription(TrackItem track, {String? localName}) {
  final names = track.allProductInfos
      .map((product) => product.name?.trim() ?? '')
      .where((name) => name.isNotEmpty)
      .toSet();
  if (names.isNotEmpty) return names.join(' · ');
  final fallback = localName?.trim();
  return fallback == '' ? null : fallback;
}

final _assemblyTrackChoices = Provider.autoDispose
    .family<PaginatedTracksNotifier, ({String code, String search})>((
      ref,
      filter,
    ) {
      final notifier = PaginatedTracksNotifier(
        ref,
        TracksFilterParams(
          clientCode: filter.code,
          statusCode: 'in_warehouse',
          viewMode: 'singles',
          search: filter.search.isEmpty ? null : filter.search,
        ),
      );
      ref.onDispose(notifier.dispose);
      return notifier;
    });

class _AssemblyTrackPicker extends ConsumerStatefulWidget {
  const _AssemblyTrackPicker({
    required this.clientCode,
    required this.returns,
    required this.selectedTracks,
    required this.onToggle,
    required this.onNext,
  });

  final String clientCode;
  final Set<String> returns;
  final Iterable<TrackItem> selectedTracks;
  final void Function(String code, bool selected) onToggle;
  final Future<void> Function(List<TrackItem>) onNext;

  @override
  ConsumerState<_AssemblyTrackPicker> createState() =>
      _AssemblyTrackPickerState();
}

class _AssemblyTrackPickerState extends ConsumerState<_AssemblyTrackPicker> {
  late final _selection = {
    for (final track in widget.selectedTracks) track.code: track,
  };
  PaginatedTracksNotifier? _notifier;
  String _query = '';
  String _searchText = '';
  Timer? _debounce;
  bool _allPending = false;
  bool _preparingWizard = false;
  bool? _showBlocked;

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _notifier?.removeListener(_changed);
    super.dispose();
  }

  void _search(String value) {
    _debounce?.cancel();
    setState(() => _searchText = value);
    if (value.isEmpty) {
      setState(() => _query = '');
    } else {
      _debounce = Timer(const Duration(milliseconds: 350), () {
        if (mounted) setState(() => _query = value.trim());
      });
    }
  }

  bool _eligible(TrackItem track) =>
      track.id != null &&
      _assemblyTrackRestriction(track, widget.returns) == null;

  void _select(TrackItem track, bool selected) {
    if (selected) {
      _selection[track.code] = track;
    } else {
      _selection.remove(track.code);
    }
    widget.onToggle(track.code, selected);
  }

  Future<void> _selectAll(PaginatedTracksNotifier notifier) async {
    setState(() => _allPending = true);
    try {
      var batch = 0;
      while (notifier.state.hasMore &&
          notifier.state.error == null &&
          batch < 100) {
        await notifier.loadMore(pageSize: 200);
        if (!mounted || !identical(_notifier, notifier)) return;
        batch++;
      }
      if (!mounted || !identical(_notifier, notifier)) return;
      if (notifier.state.hasMore || notifier.state.error != null) {
        AppToast.showCargo(
          context,
          tr(context, ru: 'Не удалось выбрать все треки', zh: '无法选择全部运单'),
          message: tr(
            context,
            ru: 'Обновите список и попробуйте снова.',
            zh: '请刷新列表后重试。',
          ),
          isError: true,
        );
        return;
      }
      final visible = notifier.state.tracks.where(_eligible).toList();
      final alreadySelected = visible.every(
        (track) => _selection.containsKey(track.code),
      );
      setState(() {
        for (final track in visible) {
          _select(track, !alreadySelected);
        }
      });
    } finally {
      if (mounted) setState(() => _allPending = false);
    }
  }

  Future<void> _next() async {
    if (_preparingWizard || _selection.isEmpty) return;
    setState(() => _preparingWizard = true);
    try {
      await widget.onNext(_selection.values.toList());
    } finally {
      if (mounted) setState(() => _preparingWizard = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final notifier = ref.watch(
      _assemblyTrackChoices((code: widget.clientCode, search: _query)),
    );
    if (!identical(_notifier, notifier)) {
      _notifier?.removeListener(_changed);
      _notifier = notifier;
      notifier.addListener(_changed);
    }
    final state = notifier.state;
    final available = state.tracks.where(_eligible).toList();
    final blocked = state.tracks.where((track) => !_eligible(track)).toList();
    final showBlocked =
        _showBlocked ?? (available.isEmpty || _selection.isNotEmpty);
    final columns = <Widget>[
      _TracksSearchField(
        query: _searchText,
        assemblies: false,
        onChanged: _search,
      ),
      const SizedBox(height: 10),
      if (available.isNotEmpty)
        Material(
          color: design.surface,
          clipBehavior: Clip.antiAlias,
          borderOnForeground: false,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: BorderSide(color: design.border),
          ),
          child: Column(
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 49),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Text(
                          tr(context, ru: 'Доступные треки', zh: '可选运单'),
                          style: design.text(
                            15,
                            FontWeight.w800,
                            lineHeight: 20,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: state.isLoading || _allPending
                            ? null
                            : () => _selectAll(notifier),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          padding: EdgeInsets.zero,
                        ),
                        child: Text(
                          tr(context, ru: 'Выбрать все', zh: '全选'),
                          style: design.text(
                            13,
                            FontWeight.w700,
                            lineHeight: 17,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CargoPerforation(
                background: design.surface,
                height: 10,
                lineInset: 12,
              ),
              for (var i = 0; i < available.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 12,
                    endIndent: 12,
                    color: design.border,
                  ),
                _tile(context, design, available[i]),
              ],
            ],
          ),
        ),
      if (available.isEmpty && state.error == null && !state.isLoading)
        CargoModalNotice(
          icon: Icons.inventory_2_outlined,
          title: _query.isEmpty
              ? tr(context, ru: 'Пока нет доступных треков', zh: '暂无可选运单')
              : tr(context, ru: 'Ничего не найдено', zh: '没有找到结果'),
          message: _query.isEmpty
              ? tr(
                  context,
                  ru: 'Здесь появятся треки, которые можно отправить на сборку.',
                  zh: '可提交打包的运单将显示在这里。',
                )
              : tr(
                  context,
                  ru: 'Измените запрос и попробуйте снова.',
                  zh: '请更换搜索词后重试。',
                ),
        ),
      if (blocked.isNotEmpty) ...[
        const SizedBox(height: 10),
        _CargoPanel(
          inset: !showBlocked,
          children: [
            _CargoModalRow(
              height: showBlocked ? 42 : 48,
              title: tr(context, ru: 'Пока недоступны', zh: '暂不可选'),
              leading: showBlocked
                  ? null
                  : Icon(
                      Icons.info_outline_rounded,
                      color: design.ink,
                      size: 18,
                    ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  Text(
                    '${blocked.length}',
                    style: design.text(
                      13,
                      FontWeight.w700,
                      color: design.secondary,
                    ),
                  ),
                  Icon(
                    showBlocked
                        ? Icons.expand_less
                        : Icons.chevron_right_rounded,
                    size: 17,
                    color: design.ink,
                  ),
                ],
              ),
              onTap: () => setState(() => _showBlocked = !showBlocked),
            ),
            if (showBlocked)
              for (final track in blocked) ...[
                const _CargoDivider(),
                _CargoModalRow(
                  title: track.code,
                  description:
                      _assemblySelectionHint(context, track, widget.returns) ??
                      tr(
                        context,
                        ru: 'Трек пока нельзя добавить в сборку.',
                        zh: '暂时无法将此运单加入打包。',
                      ),
                  height: 51,
                ),
              ],
          ],
        ),
      ],
      if (state.isLoading)
        AppSkeleton(kind: SkeletonKind.row, count: state.tracks.isEmpty ? 3 : 1)
      else if (state.error != null)
        _DirectoryState(
          icon: Icons.error_outline,
          title: tr(context, ru: 'Не удалось загрузить треки', zh: '无法加载运单'),
          message: ErrorUtils.getErrorInfo(state.error!).getMessage(context),
          action: tr(context, ru: 'Повторить', zh: '重试'),
          error: true,
          onAction: () =>
              available.isEmpty ? notifier.loadInitial() : notifier.loadMore(),
        )
      else if (state.hasMore)
        TextButton(
          onPressed: notifier.loadMore,
          child: Text(tr(context, ru: 'Загрузить ещё', zh: '加载更多')),
        ),
    ];
    return _TrackSheetSurface(
      icon: Icons.inventory_2_outlined,
      title: tr(context, ru: 'Создать сборку', zh: '创建集运单'),
      subtitle: '',
      header: CargoAssemblyHeader(
        step: 1,
        label: tr(context, ru: 'Выбор треков', zh: '选择运单'),
        count: _selection.isEmpty ? null : _selection.length,
      ),
      sectionGap: 12,
      footerBottom: 22,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      footer: CargoAssemblyActions(
        back: OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: design.outline(radius: 12, height: 48),
          child: Text(tr(context, ru: 'Закрыть', zh: '关闭')),
        ),
        next: FilledButton(
          onPressed: _selection.isEmpty || _allPending || _preparingWizard
              ? null
              : _next,
          style: cargoAssemblyPrimary(design),
          child: Text(tr(context, ru: 'Далее', zh: '下一步')),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: columns,
      ),
    );
  }

  Widget _tile(BuildContext context, CargoDesign design, TrackItem track) {
    final selected = _selection.containsKey(track.code);
    final productName = _assemblyTrackProductDescription(track);
    return CheckboxListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 11),
      minTileHeight: 56,
      activeColor: design.accent,
      checkColor: design.onAccent,
      shape: const RoundedRectangleBorder(),
      checkboxShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(6),
      ),
      side: BorderSide(color: design.border),
      secondary: DecoratedBox(
        decoration: BoxDecoration(
          color: design.muted,
          borderRadius: BorderRadius.circular(9),
        ),
        child: SizedBox.square(
          dimension: 32,
          child: Center(
            child: CargoIcon(
              'trackProduct',
              width: 18,
              height: 18,
              color: design.ink,
            ),
          ),
        ),
      ),
      value: selected,
      title: Text(
        track.code,
        style: design.text(
          17,
          FontWeight.w800,
          lineHeight: 22,
          color: design.ink,
        ),
      ),
      subtitle: productName == null
          ? null
          : Text(
              productName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: design.text(
                13,
                FontWeight.w600,
                lineHeight: 17,
                color: design.secondary,
              ),
            ),
      onChanged: (value) => setState(() => _select(track, value == true)),
    );
  }
}
