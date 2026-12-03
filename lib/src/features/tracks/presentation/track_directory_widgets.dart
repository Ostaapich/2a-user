part of 'tracks_screen.dart';

class _TrackDirectoryHeader extends StatelessWidget {
  const _TrackDirectoryHeader({
    required this.assemblies,
    required this.onModeChanged,
    required this.onCreate,
    required this.onFilter,
    required this.onSort,
    required this.filterKey,
    required this.createKey,
    required this.query,
    required this.onSearch,
    required this.filtered,
    required this.sorted,
    required this.chips,
  });

  final bool assemblies, filtered, sorted;
  final void Function(ViewMode) onModeChanged;
  final VoidCallback onCreate, onFilter, onSort;
  final Key filterKey, createKey;
  final String query;
  final ValueChanged<String> onSearch;
  final List<({String label, VoidCallback clear})> chips;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final createLabel = assemblies
        ? tr(context, ru: 'Создать сборку', zh: '创建集运单')
        : tr(context, ru: 'Добавить трек', zh: '添加运单');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            if (WidePageHeaderScope.isVisible(context))
              const Spacer()
            else
              Expanded(
                child: Text(
                  tr(context, ru: 'Треки и сборки', zh: '运单与集运单'),
                  style: design.text(21, FontWeight.w800, lineHeight: 27),
                ),
              ),
            TrainingTarget(
              id: assemblies ? 'assembly.create' : 'tracks.add',
              onActivate: onCreate,
              child: OutlinedButton(
                key: createKey,
                onPressed: onCreate,
                style: design
                    .outline(radius: 12)
                    .copyWith(
                      minimumSize: WidgetStatePropertyAll(
                        Size(assemblies ? 141 : 137, 44),
                      ),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                      ),
                    ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    CargoIcon(
                      'trackAdd',
                      width: 16,
                      height: 16,
                      color: design.ink,
                    ),
                    Text(
                      createLabel,
                      style: design.text(13, FontWeight.w800, lineHeight: 18),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: design.muted,
            borderRadius: design.corners(13, 22),
          ),
          child: Padding(
            padding: const EdgeInsets.all(3),
            child: Row(
              spacing: 3,
              children: [
                Expanded(
                  child: _DirectoryMode(
                    id: assemblies
                        ? 'tracks.view.switch-to-singles'
                        : 'tracks.view.singles.active',
                    label: tr(context, ru: 'Треки', zh: '运单'),
                    selected: !assemblies,
                    onTap: () => onModeChanged(ViewMode.singles),
                  ),
                ),
                Expanded(
                  child: TrainingTarget(
                    id: 'tracks.view.groups',
                    child: _DirectoryMode(
                      id: assemblies
                          ? 'tracks.view.groups.active'
                          : 'tracks.view.switch-to-groups',
                      label: tr(context, ru: 'Сборки', zh: '集运单'),
                      selected: assemblies,
                      onTap: () => onModeChanged(ViewMode.groups),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: TrainingTarget(
                id: 'tracks.search',
                child: _TracksSearchField(
                  query: query,
                  assemblies: assemblies,
                  onChanged: onSearch,
                ),
              ),
            ),
            TrainingTarget(
              id: 'tracks.filter',
              child: _DirectoryTool(
                key: filterKey,
                asset: 'trackFilter',
                tooltip: tr(context, ru: 'Фильтр', zh: '筛选'),
                active: filtered,
                onTap: onFilter,
              ),
            ),
            _DirectoryTool(
              asset: 'trackSort',
              tooltip: tr(context, ru: 'Сортировка', zh: '排序'),
              active: sorted,
              onTap: onSort,
            ),
          ],
        ),
        if (chips.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final chip in chips)
                Tooltip(
                  message: tr(
                    context,
                    ru: 'Сбросить фильтр ${chip.label}',
                    zh: '清除筛选 ${chip.label}',
                  ),
                  child: Material(
                    color: design.muted,
                    borderRadius: design.corners(9, 16),
                    child: InkWell(
                      borderRadius: design.corners(9, 16),
                      onTap: chip.clear,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 32),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          child: Row(
                            spacing: 5,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  chip.label,
                                  style: design.text(
                                    13,
                                    FontWeight.w700,
                                    lineHeight: 17,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.close_rounded,
                                size: 15,
                                color: design.ink,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
      ],
    );
  }
}

class _DirectoryMode extends StatelessWidget {
  const _DirectoryMode({
    required this.id,
    required this.selected,
    required this.label,
    required this.onTap,
  });

  final String id, label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final corners = design.corners(10, selected ? 19 : 10);
    return TrainingTarget(
      id: id,
      onActivate: onTap,
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? design.surface : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: corners,
            side: selected ? BorderSide(color: design.border) : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: corners,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 38),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                child: Center(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: design.text(
                      15,
                      selected ? FontWeight.w800 : FontWeight.w700,
                      lineHeight: 20,
                      color: selected ? design.ink : design.secondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectoryTool extends StatelessWidget {
  const _DirectoryTool({
    super.key,
    required this.asset,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  final String asset, tooltip;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final corners = design.corners(12, 22);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? design.inset : design.surface,
        shape: RoundedRectangleBorder(
          borderRadius: corners,
          side: BorderSide(color: active ? design.accent : design.border),
        ),
        child: InkWell(
          borderRadius: corners,
          onTap: onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: CargoIcon(asset, width: 21, height: 21, color: design.ink),
            ),
          ),
        ),
      ),
    );
  }
}

class _TracksSearchField extends StatefulWidget {
  const _TracksSearchField({
    required this.query,
    required this.assemblies,
    required this.onChanged,
  });

  final String query;
  final bool assemblies;
  final ValueChanged<String> onChanged;

  @override
  State<_TracksSearchField> createState() => _TracksSearchFieldState();
}

class _TracksSearchFieldState extends State<_TracksSearchField> {
  late final _controller = TextEditingController(text: widget.query);

  @override
  void didUpdateWidget(covariant _TracksSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query && _controller.text != widget.query) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final textHeight = MediaQuery.textScalerOf(context).scale(14) * 19 / 14;
    return AppOutlinedInputFrame(
      height: textHeight + 25,
      compact: false,
      radius: 13,
      bubbleRadius: 17.6,
      fillColor: design.inputSurface,
      borderColor: design.inputBorder,
      focusedBorderColor: design.accent,
      builder: (context, focusNode) => TextField(
        focusNode: focusNode,
        controller: _controller,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        style: design.text(14, FontWeight.w600, lineHeight: 19),
        decoration: InputDecoration(
          filled: false,
          isDense: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.fromLTRB(0, 12.5, 8, 12.5),
          prefixIconConstraints: const BoxConstraints.tightFor(width: 37),
          prefixIcon: Align(
            heightFactor: 1,
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(left: 11),
              child: CargoIcon(
                'trackSearch',
                width: 19,
                height: 19,
                color: design.ink,
              ),
            ),
          ),
          hintText: widget.assemblies
              ? tr(context, ru: 'Найти сборку', zh: '查找集运单')
              : tr(context, ru: 'Трек или товар', zh: '运单或商品'),
          hintStyle: design.text(
            14,
            FontWeight.w600,
            lineHeight: 19,
            color: design.secondary,
          ),
          suffixIcon: _controller.text.isEmpty
              ? null
              : IconButton(
                  tooltip: tr(context, ru: 'Очистить поиск', zh: '清除搜索'),
                  onPressed: () {
                    _controller.clear();
                    setState(() {});
                    widget.onChanged('');
                  },
                  icon: Icon(
                    Icons.close_rounded,
                    color: design.secondary,
                    size: 17,
                  ),
                ),
        ),
        onChanged: (value) {
          setState(() {});
          widget.onChanged(value);
        },
        onSubmitted: widget.onChanged,
      ),
    );
  }
}

String _trackFilterStatusLabel(BuildContext context, TrackStatus status) =>
    isZh(context) && status.nameZh?.trim().isNotEmpty == true
    ? status.nameZh!
    : status.nameRu;

String _fallbackTrackFilterLabel(
  BuildContext context,
  String code,
  bool assemblies,
) => switch (code) {
  'pending' => tr(context, ru: 'В ожидании', zh: '待入库'),
  'in_warehouse' => tr(context, ru: 'На складе', zh: '在仓库'),
  'in_assembly' => tr(context, ru: 'На сборке', zh: '集运处理中'),
  'shipped' => tr(context, ru: 'Отправлены', zh: '已发货'),
  'delivered' => tr(context, ru: 'Доставлено', zh: '已送达'),
  'arrived' => tr(context, ru: 'Прибыли', zh: '已到达'),
  _ => tr(
    context,
    ru: assemblies ? 'Статус сборки' : 'Статус',
    zh: assemblies ? '集运单状态' : '状态',
  ),
};

class _DirectoryState extends StatelessWidget {
  const _DirectoryState({
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.onAction,
    this.error = false,
    this.loading = false,
  });

  final IconData icon;
  final String title;
  final String? message, action;
  final VoidCallback? onAction;
  final bool error, loading;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredBox(color: design.border, child: const SizedBox(height: 1)),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: message == null && action == null
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          spacing: 12,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: error
                    ? (design.dark
                          ? const Color(0xFF472829)
                          : const Color(0xFFFBE6E3))
                    : design.muted,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SizedBox.square(
                dimension: 40,
                child: loading
                    ? Center(
                        child: SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: design.accentInk,
                          ),
                        ),
                      )
                    : Icon(
                        icon,
                        size: 20,
                        color: error ? design.dangerInk : design.ink,
                      ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      title,
                      style: design.text(17, FontWeight.w800, lineHeight: 22),
                    ),
                  ),
                  if (message case final text?) ...[
                    const SizedBox(height: 3),
                    Text(
                      text,
                      style: design.text(
                        14,
                        FontWeight.w600,
                        lineHeight: 19,
                        color: design.secondary,
                      ),
                    ),
                  ],
                  if (action case final label?) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: onAction,
                      style: design
                          .outline(radius: 11)
                          .copyWith(
                            textStyle: WidgetStatePropertyAll(
                              design.text(15, FontWeight.w800, lineHeight: 19),
                            ),
                          ),
                      child: Text(label),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DirectorySheetHeader extends StatelessWidget {
  const _DirectorySheetHeader(this.title, {this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 1),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 39),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              title,
              style: CargoDesign(
                context,
              ).text(25, FontWeight.w800, lineHeight: 31),
            ),
          ),
          if (action case final button?) button,
        ],
      ),
    ),
  );
}

class _DirectoryFilterRow extends StatelessWidget {
  const _DirectoryFilterRow({
    required this.title,
    required this.value,
    required this.onTap,
    this.height = 47,
    this.asset,
  });

  final String title;
  final String value;
  final VoidCallback onTap;
  final double height;
  final String? asset;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: height),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            asset == null ? 13 : 12,
            0,
            asset == null ? 13 : 10,
            0,
          ),
          child: Row(
            children: [
              if (asset case final icon?) ...[
                SizedBox(
                  width: 29,
                  child: Center(
                    child: CargoIcon(
                      icon,
                      width: 21,
                      height: 21,
                      color: design.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
              ],
              Expanded(
                child: Text(
                  title,
                  style: asset == null
                      ? design.text(16, FontWeight.w800, lineHeight: 23)
                      : design.text(15, FontWeight.w700, lineHeight: 21),
                ),
              ),
              if (value.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    value,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: design.text(14, FontWeight.w700, lineHeight: 19),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              CargoIcon(
                'trackActionNext',
                width: 16,
                height: 16,
                color: design.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DirectoryQuickStatus extends StatelessWidget {
  const _DirectoryQuickStatus({
    required this.label,
    required this.asset,
    required this.selected,
    required this.onTap,
  });

  final String label, asset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final corners = BorderRadius.circular(11);
    return Semantics(
      button: true,
      selected: selected,
      child: Ink(
        decoration: BoxDecoration(
          color: selected ? design.muted : null,
          borderRadius: corners,
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: corners,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                SizedBox(
                  height: 29,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      CargoIcon(
                        asset,
                        width: 25,
                        height: 25,
                        color: design.ink,
                      ),
                      Icon(
                        selected
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked,
                        size: 22,
                        color: selected ? design.ink : design.border,
                      ),
                    ],
                  ),
                ),
                Text(
                  label,
                  style: design.text(15, FontWeight.w800, lineHeight: 19),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectoryFilterOptions<T extends Object> extends StatelessWidget {
  const _DirectoryFilterOptions({
    required this.title,
    required this.selected,
    required this.entries,
    this.icons,
  });

  final String title;
  final T selected;
  final List<(T, String)> entries;
  final List<IconData>? icons;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return _TrackSheetSurface(
      icon: Icons.filter_alt_outlined,
      title: '',
      subtitle: '',
      header: Row(
        spacing: 10,
        children: [
          IconButton(
            tooltip: tr(context, ru: 'К фильтрам', zh: '返回筛选'),
            onPressed: () => Navigator.of(context).pop<T>(),
            style: design
                .outline(fill: design.inset, radius: 13)
                .copyWith(
                  fixedSize: const WidgetStatePropertyAll(Size.square(44)),
                  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
                ),
            icon: Icon(Icons.chevron_left_rounded, size: 24, color: design.ink),
          ),
          Expanded(
            child: Text(
              title,
              style: design.text(24, FontWeight.w800, lineHeight: 29),
            ),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Material(
        color: design.inset,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0 &&
                    entries[i].$1 != selected &&
                    entries[i - 1].$1 != selected)
                  Divider(
                    height: 1,
                    thickness: 1,
                    indent: 6,
                    endIndent: 6,
                    color: design.border,
                  ),
                Semantics(
                  button: true,
                  selected: entries[i].$1 == selected,
                  child: Ink(
                    decoration: BoxDecoration(
                      color: entries[i].$1 == selected ? design.muted : null,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => Navigator.of(context).pop<T>(entries[i].$1),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: icons == null ? 46 : 53,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            spacing: 10,
                            children: [
                              if (icons case final rowIcons?)
                                Icon(rowIcons[i], size: 22, color: design.ink),
                              Expanded(
                                child: Text(
                                  entries[i].$2,
                                  style: design.text(
                                    15,
                                    FontWeight.w800,
                                    lineHeight: 20,
                                  ),
                                ),
                              ),
                              Icon(
                                entries[i].$1 == selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked,
                                color: design.ink,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackDetailOverview extends StatelessWidget {
  const _TrackDetailOverview({
    required this.status,
    required this.statusCode,
    required this.statusColor,
    required this.added,
    required this.updated,
    required this.onHistory,
    this.assembly = false,
  });

  final String status, statusCode, added, updated;
  final Color? statusColor;
  final VoidCallback onHistory;
  final bool assembly;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final stateColor = statusColor ?? design.secondary;
    final statusFill = design.dark
        ? stateColor.withValues(alpha: 0.13)
        : switch (statusCode) {
            'new' || 'pending' || 'ready_to_ship' => const Color(0xFFE1EFFB),
            'in_warehouse' ||
            'arrived_terminal' ||
            'ready_for_pickup' ||
            'delivered' => const Color(0xFFDEF1E5),
            'shipped' => const Color(0xFFEFE5FA),
            _ => stateColor.withValues(alpha: 0.13),
          };
    Widget date(String label, String value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 1,
          children: [
            Text(
              label,
              textAlign: TextAlign.center,
              style: design.text(
                12,
                FontWeight.w600,
                lineHeight: assembly ? 16 : 15,
                color: design.secondary,
              ),
            ),
            Text(
              value,
              textAlign: TextAlign.center,
              style: design.text(
                assembly ? 14 : 15,
                FontWeight.w800,
                lineHeight: 19,
              ),
            ),
          ],
        ),
      ),
    );

    return _CargoPanel(
      inset: true,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: assembly ? 52 : 54),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: assembly ? 11 : 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 6,
              children: [
                Flexible(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: statusFill,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: assembly ? 5 : 6,
                        horizontal: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          SizedBox.square(
                            dimension: 6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: stateColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              status,
                              style: design.text(
                                13,
                                FontWeight.w800,
                                lineHeight: 17,
                                color: stateColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Flexible(
                  child: TextButton(
                    onPressed: onHistory,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 3,
                      children: [
                        Flexible(
                          child: Text(
                            tr(context, ru: 'История статусов', zh: '状态记录'),
                            style: design.text(
                              13,
                              FontWeight.w700,
                              lineHeight: 17,
                            ),
                          ),
                        ),
                        CargoIcon(
                          'trackActionNext',
                          width: assembly ? 16 : 15,
                          height: assembly ? 16 : 15,
                          color: assembly ? design.secondary : design.ink,
                        ),
                      ],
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
          strokeWidth: assembly ? 1 : 0,
        ),
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: assembly ? 60 : 52),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: assembly ? 8 : 12),
            child: Row(
              children: [
                date(
                  assembly
                      ? tr(context, ru: 'Добавлена', zh: '已添加')
                      : tr(context, ru: 'Добавлен', zh: '已添加'),
                  added,
                ),
                SizedBox(
                  width: 1,
                  height: assembly ? 34 : 30,
                  child: ColoredBox(color: design.border),
                ),
                date(
                  assembly
                      ? tr(context, ru: 'Обновлена', zh: '已更新')
                      : tr(context, ru: 'Обновлён', zh: '已更新'),
                  updated,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TrackPhotoNotice extends StatelessWidget {
  const _TrackPhotoNotice({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return DecoratedBox(
      decoration: design.box(color: design.inset, radius: 14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          spacing: 10,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: design.muted,
                borderRadius: BorderRadius.circular(9),
              ),
              child: SizedBox.square(
                dimension: 32,
                child: Center(
                  child: CargoIcon(
                    'trackPhoto',
                    width: 18,
                    height: 18,
                    color: design.ink,
                  ),
                ),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    style: design.text(15, FontWeight.w800, lineHeight: 20),
                  ),
                  Text(
                    description,
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 17,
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
