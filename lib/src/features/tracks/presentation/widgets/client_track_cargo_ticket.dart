part of 'client_track_compact_card.dart';

class _ClientTrackCargoTicket extends StatelessWidget {
  const _ClientTrackCargoTicket({required this.card});

  final ClientTrackCompactCard card;

  Future<void> _openActions(BuildContext context) async {
    final actions = [
      ...card.actions.where((action) => action.label == 'Заметка'),
      ...card.actions.where((action) => action.label != 'Заметка'),
      for (final indicator in card.indicators.skip(3))
        ClientTrackQuickAction(
          icon: indicator.icon,
          label: 'Возвраты',
          onTap: () => card.onOpenDetails(indicator.tabIndex),
        ),
    ];
    final selected = await showCargoTrackSheet<ClientTrackQuickAction>(
      context: context,
      builder: (context) {
        final design = CargoDesign(context);
        return TrackSheetSurface(
          cargo: true,
          icon: Icons.more_horiz,
          title: tr(context, ru: 'Действия с треком', zh: '运单操作'),
          subtitle: card.trackNumber,
          sectionGap: 12,
          contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
          child: Material(
            clipBehavior: Clip.antiAlias,
            color: design.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
              side: BorderSide(color: design.border),
            ),
            child: Column(
              children: [
                for (var i = 0; i < actions.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 12,
                      endIndent: 12,
                      color: design.border,
                    ),
                  _actionRow(context, design, actions[i]),
                ],
              ],
            ),
          ),
        );
      },
    );
    if (context.mounted) selected?.onTap();
  }

  Widget _actionRow(
    BuildContext context,
    CargoDesign design,
    ClientTrackQuickAction action,
  ) {
    final label = switch (action.label) {
      'Перенести' => tr(context, ru: 'Перенести на другой код', zh: '转至其他客户代码'),
      'Заметка' => tr(context, ru: 'Заметка', zh: '备注'),
      'Возврат' => tr(context, ru: 'Запросить возврат', zh: '申请退货'),
      'Возвраты' => tr(context, ru: 'Возвраты', zh: '退货'),
      'Удалить' => tr(context, ru: 'Удалить трек', zh: '删除运单'),
      _ => action.label,
    };
    final ink = action.destructive
        ? design.dark
              ? const Color(0xFFFFA29A)
              : const Color(0xFFB42322)
        : design.ink;
    final iconAsset = switch (action.label) {
      'Заметка' => 'trackActionNote',
      'Перенести' => 'trackDetailTransfer',
      'Возврат' || 'Возвраты' => 'trackDetailReturn',
      'Удалить' => 'trackDetailTrash',
      _ => null,
    };
    return InkWell(
      onTap: () => Navigator.of(context).pop(action),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 47),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            spacing: 8,
            children: [
              if (iconAsset == null)
                Icon(action.icon, size: 20, color: ink)
              else
                CargoIcon(iconAsset, width: 20, height: 20, color: ink),
              Expanded(
                child: Text(
                  label,
                  style: design.text(
                    15,
                    FontWeight.w800,
                    color: ink,
                    lineHeight: 19,
                  ),
                ),
              ),
              CargoIcon(
                'trackActionNext',
                width: 17,
                height: 17,
                color: action.destructive ? ink : design.secondary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final assembly = card.cargoAssembly;
    final number = card.trackNumber;
    final label = card.productName.trim();
    final subtabs = card.indicators.take(3).toList();
    final status = card.onOpenStatus;
    Widget title = _trainingTarget(
      card.trainingOpenId,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 2,
            children: [
              Flexible(
                child: Text(
                  number,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: design.text(
                    assembly ? 18 : 17,
                    FontWeight.w800,
                    lineHeight: assembly ? 23 : 22,
                  ),
                ),
              ),
              if (!assembly && card.showCopyAction)
                Tooltip(
                  message: tr(
                    context,
                    ru: 'Копировать трек-номер',
                    zh: '复制运单号',
                  ),
                  child: InkWell(
                    onTap: card.onCopyTrack,
                    borderRadius: BorderRadius.circular(8),
                    child: SizedBox(
                      width: 40,
                      height: 25,
                      child: Center(
                        child: CargoIcon(
                          'copy',
                          width: 16,
                          height: 16,
                          color: design.ink,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (!assembly && label.isNotEmpty)
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: design.text(
                14,
                FontWeight.w700,
                lineHeight: 18,
                color: design.secondary,
              ),
            ),
        ],
      ),
      onActivate: () => card.onOpenDetails(0),
    );
    Widget statusChip = _trainingTarget(
      card.trainingStatusId,
      InkWell(
        onTap: status,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            assembly ? 4 : 0,
            5,
            assembly ? 0 : 4,
            5,
          ),
          child: Text(
            card.status,
            textAlign: assembly ? TextAlign.right : TextAlign.left,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: design.text(
              13,
              FontWeight.w700,
              color: card.statusColor,
              lineHeight: 17,
            ),
          ),
        ),
      ),
      onActivate: status,
    );
    Widget? more;
    if (!assembly && (card.actions.isNotEmpty || card.indicators.length > 3)) {
      more = Tooltip(
        message: tr(context, ru: 'Действия с треком', zh: '运单操作'),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _openActions(context),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: CargoIcon(
                'more',
                width: 18.06,
                height: 3.69,
                color: design.ink,
              ),
            ),
          ),
        ),
      );
      for (final action in card.actions.reversed) {
        more = _trainingTarget(
          action.trainingTargetId,
          more!,
          onActivate: action.onTap,
        );
      }
    }
    return Semantics(
      button: true,
      selected: card.selected,
      label: '${card.entityLabel} $number, ${card.status}',
      child: Material(
        color: design.surface,
        clipBehavior: Clip.antiAlias,
        borderOnForeground: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: card.selected ? design.accent : design.border,
          ),
        ),
        child: InkWell(
          key: ValueKey('client-track-card-$number'),
          onTap: () => card.onOpenDetails(0),
          onLongPress: card.onToggleSelection,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(12, assembly ? 0 : 6, 12, 0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: assembly ? 46 : 44),
                  child: LayoutBuilder(
                    builder: (context, constraints) => assembly
                        ? Row(
                            spacing: 10,
                            children: [
                              Expanded(child: title),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * 0.45,
                                ),
                                child: statusChip,
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              if (card.selectable)
                                _trainingTarget(
                                  card.trainingSelectionId,
                                  _SelectionButton(
                                    selected: card.selected,
                                    accent: design.accent,
                                    onTap: card.onToggleSelection!,
                                    cargo: true,
                                  ),
                                ),
                              Expanded(child: title),
                              const SizedBox(width: 8),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: constraints.maxWidth * 0.37,
                                ),
                                child: statusChip,
                              ),
                              if (more != null) ...[
                                const SizedBox(width: 4),
                                more,
                              ],
                            ],
                          ),
                  ),
                ),
              ),
              CargoPerforation(
                background: design.background,
                height: 10,
                lineInset: 12,
                strokeWidth: assembly ? 1 : 0,
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(12, 0, 12, assembly ? 4 : 0),
                child: Row(
                  children: [
                    for (var i = 0; i < subtabs.length; i++) ...[
                      if (i > 0)
                        ColoredBox(
                          color: design.border,
                          child: SizedBox(width: 1, height: assembly ? 25 : 15),
                        ),
                      Expanded(
                        child: _tab(context, design, subtabs[i], assembly),
                      ),
                    ],
                  ],
                ),
              ),
              if (card.footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                  child: card.footer!,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _tabLabel(
    BuildContext context,
    ClientTrackIndicator tab,
    bool assembly,
  ) {
    final String zh;
    if (assembly) {
      zh = switch (tab.tabIndex) {
        4 => '运单',
        3 => '件数',
        _ => '配送',
      };
    } else {
      zh = switch (tab.tabIndex) {
        0 => '商品',
        2 => '照片',
        _ => '问题',
      };
    }
    return tr(context, ru: tab.title, zh: zh);
  }

  Widget _tab(
    BuildContext context,
    CargoDesign design,
    ClientTrackIndicator tab,
    bool assembly,
  ) {
    final photoReady = tab.photoState == ClientTrackPhotoState.ready;
    final photoRequested = tab.photoState == ClientTrackPhotoState.requested;
    final label = photoReady
        ? tr(context, ru: 'Фото готово', zh: '照片已就绪')
        : _tabLabel(context, tab, assembly);
    return _trainingTarget(
      tab.trainingTargetId,
      Tooltip(
        message: tab.label,
        child: InkWell(
          key: ValueKey('client-track-indicator-${tab.tabIndex}'),
          onTap: () => card.onOpenDetails(tab.tabIndex),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: assembly ? 58 : 44),
            child: assembly
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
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
                            lineHeight: 16,
                            color: design.secondary,
                          ),
                        ),
                        Text(
                          tab.value.isEmpty ? '—' : tab.value,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: design.text(
                            14,
                            FontWeight.w800,
                            lineHeight: 17,
                          ),
                        ),
                      ],
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: 4,
                      children: [
                        if (!photoReady)
                          CargoIcon(
                            switch (tab.tabIndex) {
                              0 => 'trackProduct',
                              2 => 'trackPhoto',
                              _ => 'trackQuestion',
                            },
                            width: 16,
                            height: 16,
                            color: design.ink,
                          ),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: design.text(
                              13,
                              FontWeight.w700,
                              lineHeight: 17,
                              color: photoReady
                                  ? design.statusInk('delivered')
                                  : design.ink,
                            ),
                          ),
                        ),
                        if (photoRequested)
                          SizedBox.square(
                            dimension: 6,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: design.statusInk('return_requested'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
      onActivate: () => card.onOpenDetails(tab.tabIndex),
    );
  }
}
