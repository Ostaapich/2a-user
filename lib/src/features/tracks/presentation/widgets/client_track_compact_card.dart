import 'package:flutter/material.dart';

import '../../../../core/ui/app_colors.dart';
import '../../../training/presentation/training_target.dart';

import '../../../../core/ui/cargo_design.dart';
import '../../../../core/utils/locale_text.dart';
import 'track_sheet_surface.dart';

part 'client_track_cargo_ticket.dart';

Widget _trainingTarget(String? id, Widget child, {VoidCallback? onActivate}) =>
    id == null
    ? child
    : TrainingTarget(id: id, onActivate: onActivate, child: child);

enum ClientTrackPhotoState { requested, ready }

class ClientTrackIndicator {
  final IconData icon;
  final String title;
  final String value;
  final String label;
  final Color color;
  final int tabIndex;
  final String? trainingTargetId;
  final ClientTrackPhotoState? photoState;
  final VoidCallback? onTap;

  const ClientTrackIndicator({
    required this.icon,
    required this.title,
    required this.value,
    required this.label,
    required this.color,
    required this.tabIndex,
    this.trainingTargetId,
    this.photoState,
    this.onTap,
  });
}

class ClientTrackQuickAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final String? trainingTargetId;

  const ClientTrackQuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.trainingTargetId,
  });
}

class ClientTrackCompactCard extends StatelessWidget {
  final String trackNumber;
  final String status;
  final String? statusCode;
  final Color statusColor;
  final String productName;
  final bool? productComplete;
  final bool selectable;
  final bool selected;
  final VoidCallback? onToggleSelection;
  final VoidCallback onCopyTrack;
  final ValueChanged<int> onOpenDetails;
  final List<ClientTrackIndicator> indicators;
  final List<ClientTrackQuickAction> actions;
  final Widget? footer;
  final String entityLabel;
  final IconData leadingIcon;
  final bool showCopyAction;
  final String? trainingOpenId;
  final String? trainingStatusId;
  final String? trainingSelectionId;
  final bool cargoStyle;
  final bool cargoAssembly;
  final VoidCallback? onOpenStatus;

  const ClientTrackCompactCard({
    super.key,
    required this.trackNumber,
    required this.status,
    this.statusCode,
    required this.statusColor,
    required this.productName,
    this.productComplete,
    required this.selectable,
    required this.selected,
    required this.onToggleSelection,
    required this.onCopyTrack,
    required this.onOpenDetails,
    required this.indicators,
    required this.actions,
    this.footer,
    this.entityLabel = 'Трек',
    this.leadingIcon = Icons.local_shipping_rounded,
    this.showCopyAction = true,
    this.trainingOpenId,
    this.trainingStatusId,
    this.trainingSelectionId,
    this.cargoStyle = false,
    this.cargoAssembly = false,
    this.onOpenStatus,
  });

  @override
  Widget build(BuildContext context) {
    if (cargoStyle) return _ClientTrackCargoTicket(card: this);
    final accent = context.brandPrimary;
    final displayProductName = productName.trim();
    final largeText = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final borderWidth = selected ? 1.5 : 1.0;
    final contentInset = 14 + borderWidth;
    final endsWithActions = actions.isNotEmpty && footer == null;
    final indicatorBottomInset = indicators.isNotEmpty && actions.isNotEmpty
        ? 12.0
        : 0.0;
    return Semantics(
      button: true,
      selected: selected,
      label: '$entityLabel $trackNumber, $status',
      onTap: () => onOpenDetails(0),
      child: Material(
        color: Colors.white,
        elevation: 0,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.64)
                  : Colors.black.withValues(alpha: 0.035),
              width: borderWidth,
            ),
          ),
          child: InkWell(
            key: ValueKey('client-track-card-$trackNumber'),
            onTap: () => onOpenDetails(0),
            borderRadius: BorderRadius.circular(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    contentInset,
                    contentInset,
                    contentInset,
                    indicatorBottomInset,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (selectable) ...[
                            _trainingTarget(
                              trainingSelectionId,
                              _SelectionButton(
                                selected: selected,
                                accent: accent,
                                onTap: onToggleSelection!,
                              ),
                            ),
                            const SizedBox(width: 10),
                          ] else ...[
                            _TrackIconTile(accent: accent, icon: leadingIcon),
                            const SizedBox(width: 10),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: _trainingTarget(
                                        trainingOpenId,
                                        Text(
                                          trackNumber,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: 'Gilroy',
                                            fontSize: 16,
                                            height: 1.1,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: 0.1,
                                            color: context.appInk,
                                          ),
                                        ),
                                        onActivate: () => onOpenDetails(0),
                                      ),
                                    ),
                                    if (showCopyAction) ...[
                                      const SizedBox(width: 2),
                                      _CopyButton(onTap: onCopyTrack),
                                    ],
                                  ],
                                ),
                                if (displayProductName.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Transform.translate(
                                    offset: Offset(
                                      0,
                                      showCopyAction && !largeText ? -10 : 0,
                                    ),
                                    child: Text(
                                      displayProductName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontFamily: 'Gilroy',
                                        fontSize: 11.5,
                                        height: 1.05,
                                        fontWeight: FontWeight.w700,
                                        color: context.appInk.withValues(
                                          alpha: 0.68,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 7),
                          _trainingTarget(
                            trainingStatusId,
                            _StatusPill(text: status, color: statusColor),
                          ),
                        ],
                      ),
                      if (indicators.isNotEmpty) ...[
                        const SizedBox(height: 11),
                        _IndicatorPanel(
                          indicators: indicators,
                          onOpenDetails: onOpenDetails,
                        ),
                      ],
                    ],
                  ),
                ),
                if (actions.isNotEmpty)
                  _QuickActionPanel(
                    actions: actions,
                    showTopShadow: indicatorBottomInset > 0,
                    padding: EdgeInsets.fromLTRB(
                      contentInset + 4,
                      18 - indicatorBottomInset,
                      contentInset + 4,
                      6 + (endsWithActions ? borderWidth : 0),
                    ),
                  ),
                if (footer != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      contentInset,
                      10,
                      contentInset,
                      0,
                    ),
                    child: footer!,
                  ),
                if (!endsWithActions) SizedBox(height: 13 + borderWidth),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ClientTrackDetailTabs extends StatelessWidget {
  static const labels = [
    'Основное',
    'До склада',
    'Фото',
    'Вопросы',
    'Возвраты',
  ];
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<int> visibleIndices;

  const ClientTrackDetailTabs({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.visibleIndices = const [0, 1, 2, 3, 4],
  });

  @override
  Widget build(BuildContext context) {
    final localized = switch (AppCopy.languageOf(context)) {
      'zh' => const ['基本', '入仓物流', '照片', '问题', '退货'],
      'be' => const ['Асноўнае', 'Да склада', 'Фота', 'Пытанні', 'Вяртанні'],
      'en' => const [
        'Overview',
        'To warehouse',
        'Photos',
        'Questions',
        'Returns',
      ],
      _ => labels,
    };
    return CargoTrackTabs(
      tabs: [
        for (final index in visibleIndices)
          (
            index: index,
            label: localized[index],
            key: ValueKey('client-track-detail-tab-$index'),
            target: null,
          ),
      ],
      selected: selectedIndex,
      onSelected: onSelected,
      compactIndex: 2,
    );
  }
}

class _SelectionButton extends StatelessWidget {
  final bool selected;
  final Color accent;
  final VoidCallback onTap;
  final bool cargo;

  const _SelectionButton({
    required this.selected,
    required this.accent,
    required this.onTap,
    this.cargo = false,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      button: true,
      checked: selected,
      label: selected
          ? tr(context, ru: 'Убрать трек из выбора', zh: '取消选择运单')
          : tr(context, ru: 'Выбрать трек для сборки', zh: '选择用于集运的运单'),
      child: InkResponse(
        key: const ValueKey('client-track-selection'),
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Align(
            alignment: cargo ? Alignment.centerLeft : Alignment.center,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: cargo ? 24 : 30,
              height: cargo ? 24 : 30,
              decoration: BoxDecoration(
                color: selected
                    ? accent
                    : cargo
                    ? design.inset
                    : const Color(0xFFF5F5F7),
                borderRadius: BorderRadius.circular(cargo ? 7 : 10),
                border: cargo
                    ? Border.all(color: selected ? accent : design.border)
                    : null,
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      size: 17,
                      color: Colors.white,
                    )
                  : cargo
                  ? null
                  : Icon(
                      Icons.add_rounded,
                      size: 17,
                      color: context.appSecondaryInk.withValues(alpha: 0.72),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CopyButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CopyButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr(
        context,
        ru: 'Скопировать трек-номер',
        en: 'Copy tracking number',
        be: 'Скапіраваць трэк-нумар',
        zh: '复制跟踪编号',
      ),
      child: InkResponse(
        key: const ValueKey('client-track-copy'),
        onTap: onTap,
        radius: 20,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                color: context.brandPrimary.withValues(alpha: 0.075),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                Icons.copy_rounded,
                size: 14,
                color: context.brandInk,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackIconTile extends StatelessWidget {
  final Color accent;
  final IconData icon;

  const _TrackIconTile({required this.accent, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, size: 20, color: accent),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String text;
  final Color color;

  const _StatusPill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 112),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.115),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _IndicatorPanel extends StatelessWidget {
  final List<ClientTrackIndicator> indicators;
  final ValueChanged<int> onOpenDetails;

  const _IndicatorPanel({
    required this.indicators,
    required this.onOpenDetails,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var index = 0; index < indicators.length; index++) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: _trainingTarget(
              indicators[index].trainingTargetId,
              _IndicatorCell(
                indicator: indicators[index],
                onTap:
                    indicators[index].onTap ??
                    () => onOpenDetails(indicators[index].tabIndex),
              ),
              onActivate: indicators[index].onTap,
            ),
          ),
        ],
      ],
    );
  }
}

class _IndicatorCell extends StatelessWidget {
  final ClientTrackIndicator indicator;
  final VoidCallback onTap;

  const _IndicatorCell({required this.indicator, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: indicator.label,
      excludeSemantics: true,
      child: Material(
        color: indicator.color.withValues(alpha: 0.075),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          key: ValueKey('client-track-indicator-${indicator.tabIndex}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(indicator.icon, size: 14, color: indicator.color),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      indicator.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 11,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: indicator.color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickActionPanel extends StatelessWidget {
  final List<ClientTrackQuickAction> actions;
  final EdgeInsets padding;
  final bool showTopShadow;

  const _QuickActionPanel({
    required this.actions,
    required this.padding,
    required this.showTopShadow,
  });

  @override
  Widget build(BuildContext context) {
    return Ink(
      key: const ValueKey('client-track-action-panel'),
      color: const Color(0xFFF7F8FB),
      child: Stack(
        children: [
          if (showTopShadow)
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 12,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x11000000),
                        Color(0x05000000),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: padding,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final largeText =
                    MediaQuery.textScalerOf(context).scale(1) > 1.3;
                final columns = actions.length <= 4 && !largeText
                    ? actions.length
                    : (largeText
                          ? 2
                          : constraints.maxWidth >= 350
                          ? 4
                          : 3);
                final width =
                    (constraints.maxWidth - 4 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final action in actions)
                      SizedBox(
                        width: width,
                        child: _QuickActionButton(action: action),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionButton extends StatelessWidget {
  final ClientTrackQuickAction action;

  const _QuickActionButton({required this.action});

  @override
  Widget build(BuildContext context) {
    final color = action.destructive ? Colors.redAccent : context.brandPrimary;
    return _trainingTarget(
      action.trainingTargetId,
      Semantics(
        button: true,
        label: action.label,
        excludeSemantics: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('client-track-action-${action.label}'),
            onTap: action.onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 25,
                      height: 25,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(action.icon, size: 14, color: color),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      action.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Gilroy',
                        fontSize: 11,
                        height: 1,
                        fontWeight: FontWeight.w800,
                        color: action.destructive
                            ? color
                            : context.appInk.withValues(alpha: 0.76),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
