import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';

import '../models/status_timeline_entry.dart';
import '../utils/locale_text.dart';
import 'app_colors.dart';
import 'cargo_design.dart';
import 'sheet_handle.dart';

class StatusTimelineStatus {
  final String code;
  final String name;
  final Color? color;
  final int sortOrder;

  const StatusTimelineStatus({
    required this.code,
    required this.name,
    this.color,
    this.sortOrder = 0,
  });
}

Future<void> showStatusTimelineSheet({
  required BuildContext context,
  required String title,
  required String currentStatusCode,
  required String currentStatusName,
  required Color? currentStatusColor,
  required List<StatusTimelineEntry> history,
  required List<StatusTimelineStatus> statuses,
  String? cargoSubtitle,
  bool assembly = false,
}) {
  final cargo = cargoSubtitle != null;
  return showBlurredModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: cargo ? CargoDesign(context).surface : null,
    barrierColor: cargo ? const Color(0x5E14110F) : null,
    backdropBlurSigma: cargo ? 6 : 4,
    mobileBorderRadius: BorderRadius.vertical(
      top: Radius.circular(cargo ? 29 : 30),
    ),
    shape: cargo
        ? null
        : const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
    builder: (_) => StatusTimelineSheet(
      title: title,
      currentStatusCode: currentStatusCode,
      currentStatusName: currentStatusName,
      currentStatusColor: currentStatusColor,
      history: history,
      statuses: statuses,
      cargoSubtitle: cargoSubtitle,
      assembly: assembly,
    ),
  );
}

class StatusTimelineSheet extends StatelessWidget {
  final String title;
  final String currentStatusCode;
  final String currentStatusName;
  final Color? currentStatusColor;
  final List<StatusTimelineEntry> history;
  final List<StatusTimelineStatus> statuses;
  final String? cargoSubtitle;
  final bool assembly;

  const StatusTimelineSheet({
    super.key,
    required this.title,
    required this.currentStatusCode,
    required this.currentStatusName,
    required this.currentStatusColor,
    required this.history,
    required this.statuses,
    this.cargoSubtitle,
    this.assembly = false,
  });

  @override
  Widget build(BuildContext context) {
    final sortedStatuses = [...statuses]
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final statusByCode = {
      for (final status in sortedStatuses) status.code: status,
    };
    final entries = _normalizedHistory();

    if (cargoSubtitle case final subtitle?) {
      return _buildCargo(context, subtitle, entries, statusByCode);
    }

    return SafeArea(
      top: false,
      bottom: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SheetHandle(),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: context.appForeground(const Color(0xFF2F2F2F)),
                      fontFamily: 'Gilroy',
                      fontSize: 22,
                      height: 26 / 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _CurrentStatusCard(
                    text: localizedStatusName(context, currentStatusName),
                    color: currentStatusColor ?? context.brandPrimary,
                  ),
                  const SizedBox(height: 18),
                  const _SectionTitle('Хронология статусов'),
                  const SizedBox(height: 10),
                  if (entries.isEmpty)
                    const _EmptyText(
                      'История изменения статуса пока не записана.',
                    )
                  else
                    ...entries.map(
                      (entry) => _TimelineRow(
                        entry: entry,
                        status: statusByCode[entry.statusCode],
                        fallbackName: entry.statusCode == currentStatusCode
                            ? currentStatusName
                            : entry.statusCode,
                        fallbackColor: entry.statusCode == currentStatusCode
                            ? currentStatusColor
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCargo(
    BuildContext context,
    String subtitle,
    List<StatusTimelineEntry> entries,
    Map<String, StatusTimelineStatus> statusByCode,
  ) {
    final design = CargoDesign(context);
    final currentIndex = entries.indexWhere(
      (entry) => entry.statusCode == currentStatusCode,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SheetHandle(color: design.border, bottom: 12),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              22 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: design.text(24, FontWeight.w800, lineHeight: 29),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: design.text(
                    14,
                    FontWeight.w700,
                    color: design.secondary,
                    lineHeight: 19,
                  ),
                ),
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: design.inset,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: entries.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            tr(
                              context,
                              ru: 'История статусов пока пуста',
                              zh: '暂无状态记录',
                            ),
                            style: design.text(14, FontWeight.w600),
                          ),
                        )
                      : Column(
                          children: [
                            for (var i = 0; i < entries.length; i++)
                              _CargoTimelineRow(
                                entry: entries[i],
                                status: statusByCode[entries[i].statusCode],
                                description: _cargoDescription(
                                  context,
                                  entries[i].description,
                                  statusByCode,
                                ),
                                current: i == currentIndex,
                                fallbackName:
                                    entries[i].statusCode == currentStatusCode
                                    ? currentStatusName
                                    : entries[i].statusCode,
                                fallbackColor:
                                    entries[i].statusCode == currentStatusCode
                                    ? currentStatusColor
                                    : null,
                                assembly: assembly,
                                first: i == 0,
                                last: i == entries.length - 1,
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String? _cargoDescription(
    BuildContext context,
    String? description,
    Map<String, StatusTimelineStatus> statuses,
  ) {
    final text = description?.trim();
    if (!assembly || text == null) return text;
    final transition = _assemblyTransition.firstMatch(text);
    if (transition == null) return text;

    String label(String value) {
      final code = value.toLowerCase();
      final name = statuses[code]?.name;
      if (name != null && name.toLowerCase() != code)
        return localizedStatusName(context, name);
      return code == 'new'
          ? tr(context, ru: 'Новая', zh: '新建')
          : localizedStatusName(context, value);
    }

    final from = label(transition[1]!.trim());
    final to = label(transition[2]!.trim());
    return tr(
      context,
      ru: 'Статус изменён: $from → $to',
      en: 'Status changed: $from → $to',
      be: 'Статус зменены: $from → $to',
      zh: '状态已变更：$from → $to',
    );
  }

  static final _assemblyTransition = RegExp(
    r'^Статус измен[её]н:\s*(.+?)\s*→\s*(.+)$',
  );

  List<StatusTimelineEntry> _normalizedHistory() {
    final entries = history
        .where((entry) => entry.statusCode.trim().isNotEmpty)
        .toList(growable: true);
    entries.sort((a, b) {
      final ad = a.createdAt;
      final bd = b.createdAt;
      if (ad == null && bd == null) return 0;
      if (ad == null) return 1;
      if (bd == null) return -1;
      return bd.compareTo(ad);
    });

    final hasCurrent = entries.any(
      (entry) => entry.statusCode == currentStatusCode,
    );
    if (!hasCurrent && currentStatusCode.trim().isNotEmpty) {
      entries.insert(
        0,
        StatusTimelineEntry(
          statusCode: currentStatusCode,
          description: 'Текущий статус',
        ),
      );
    }

    return entries;
  }
}

class _CargoTimelineRow extends StatelessWidget {
  const _CargoTimelineRow({
    required this.entry,
    required this.status,
    required this.description,
    required this.current,
    required this.fallbackName,
    required this.fallbackColor,
    required this.assembly,
    required this.first,
    required this.last,
  });

  final StatusTimelineEntry entry;
  final StatusTimelineStatus? status;
  final String? description;
  final bool current;
  final String fallbackName;
  final Color? fallbackColor;
  final bool assembly;
  final bool first;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final color = design.statusInk(
      entry.statusCode,
      fallback: status?.color ?? fallbackColor,
    );
    final date = entry.createdAt;
    final description = this.description;
    final author = entry.createdByName?.trim();
    return Stack(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(assembly ? 43 : 47, 8, 12, 8),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: assembly ? 40 : 52),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: assembly ? 1 : 2,
                    children: [
                      Text(
                        localizedStatusName(
                          context,
                          status?.name ?? fallbackName,
                        ),
                        style: design.text(
                          assembly ? 15 : 17,
                          FontWeight.w800,
                          lineHeight: assembly ? 20 : 22,
                        ),
                      ),
                      if (current)
                        Text(
                          tr(context, ru: 'Текущий статус', zh: '当前状态'),
                          style: design.text(
                            12,
                            FontWeight.w700,
                            color: design.secondary,
                            lineHeight: 16,
                          ),
                        ),
                      if (description != null &&
                          description.isNotEmpty &&
                          description != 'Текущий статус')
                        Text(
                          description,
                          style: design.text(12, FontWeight.w600),
                        ),
                      if (author != null && author.isNotEmpty)
                        Text(author, style: design.text(12, FontWeight.w600)),
                    ],
                  ),
                ),
                if (date != null)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 1,
                    children: [
                      Text(
                        DateFormat('dd.MM.yyyy').format(date),
                        style: design.text(
                          assembly ? 12 : 13,
                          FontWeight.w700,
                          color: assembly ? design.secondary : design.ink,
                          lineHeight: assembly ? 16 : 17,
                        ),
                      ),
                      if (!assembly)
                        Text(
                          DateFormat('HH:mm').format(date),
                          style: design.text(
                            12,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 15,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Positioned(
          left: 12,
          top: 0,
          bottom: 0,
          width: assembly ? 22 : 25,
          child: Column(
            children: [
              Expanded(
                child: SizedBox(
                  width: 1,
                  child: first ? null : ColoredBox(color: design.border),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: SizedBox.square(
                  dimension: (assembly ? 8 : 9) + (current ? 4 : 0),
                ),
              ),
              Expanded(
                child: SizedBox(
                  width: 1,
                  child: last ? null : ColoredBox(color: design.border),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CurrentStatusCard extends StatelessWidget {
  final String text;
  final Color color;

  const _CurrentStatusCard({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.22)),
      ),
      child: Row(
        children: [
          Icon(Icons.radio_button_checked_rounded, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: context.appForeground(const Color(0xFF2F2F2F)),
                fontFamily: 'Gilroy',
                fontSize: 18,
                height: 22 / 18,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;

  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: context.appForeground(const Color(0xFF2F2F2F)),
        fontFamily: 'Gilroy',
        fontSize: 18,
        height: 22 / 18,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final StatusTimelineEntry entry;
  final StatusTimelineStatus? status;
  final String fallbackName;
  final Color? fallbackColor;

  const _TimelineRow({
    required this.entry,
    required this.status,
    required this.fallbackName,
    required this.fallbackColor,
  });

  @override
  Widget build(BuildContext context) {
    final color = status?.color ?? fallbackColor ?? context.brandPrimary;
    final dateText = entry.createdAt == null
        ? null
        : DateFormat('dd.MM.yyyy HH:mm', 'ru').format(entry.createdAt!);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(Icons.circle_rounded, color: color, size: 12),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  localizedStatusName(context, status?.name ?? fallbackName),
                  style: TextStyle(
                    color: context.appForeground(const Color(0xFF2F2F2F)),
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    height: 20 / 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (entry.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 3),
                  Text(
                    entry.description!.trim() == 'Текущий статус'
                        ? tr(context, ru: 'Текущий статус', zh: '当前状态')
                        : entry.description!.trim(),
                    style: const TextStyle(
                      color: Color(0x99000000),
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      height: 18 / 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
                if (dateText != null || entry.createdByName != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (dateText != null) dateText,
                      if (entry.createdByName?.trim().isNotEmpty == true)
                        entry.createdByName!.trim(),
                    ].join(' • '),
                    style: const TextStyle(
                      color: Color(0x66000000),
                      fontFamily: 'Gilroy',
                      fontSize: 13,
                      height: 16 / 13,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyText extends StatelessWidget {
  final String text;

  const _EmptyText(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: Color(0x99000000),
        fontFamily: 'Gilroy',
        fontSize: 14,
        height: 18 / 14,
        fontWeight: FontWeight.w400,
      ),
    );
  }
}
