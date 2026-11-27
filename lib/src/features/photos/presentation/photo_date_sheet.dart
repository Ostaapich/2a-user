import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'photo_design.dart';

Future<DateTime?> showPhotoDateSheet({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTime? initialDate,
}) {
  return showBlurredModalBottomSheet<DateTime>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: CargoDesign(context).surface,
    barrierColor: const Color(0x5E14110F),
    backdropBlurSigma: 6,
    mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
    builder: (_) => PhotoDateSheet(
      firstDate: DateUtils.dateOnly(firstDate),
      lastDate: DateUtils.dateOnly(lastDate),
      initialDate: DateUtils.dateOnly(initialDate ?? DateTime.now()),
    ),
  );
}

class PhotoDateSheet extends StatefulWidget {
  const PhotoDateSheet({
    super.key,
    required this.firstDate,
    required this.lastDate,
    required this.initialDate,
  });

  final DateTime firstDate;
  final DateTime lastDate;
  final DateTime initialDate;

  @override
  State<PhotoDateSheet> createState() => _PhotoDateSheetState();
}

class _PhotoDateSheetState extends State<PhotoDateSheet> {
  late DateTime _selected;
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialDate.isBefore(widget.firstDate)
        ? widget.firstDate
        : widget.initialDate.isAfter(widget.lastDate)
        ? widget.lastDate
        : widget.initialDate;
    _month = DateTime(_selected.year, _selected.month);
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bottom = math.max(22.0, MediaQuery.paddingOf(context).bottom);
    final actionText = design.text(14, FontWeight.w800, lineHeight: 18);
    return Material(
      color: design.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CargoSheetHandle(bottom: 12),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Semantics(
              header: true,
              child: Text(
                tr(context, ru: 'Дата фотоотчётов', zh: '照片报告日期'),
                style: design.text(24, FontWeight.w800, lineHeight: 29),
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _calendar(context, design),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, bottom),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: design.outline(radius: 12, height: 48),
                    child: Text(
                      tr(context, ru: 'Отмена', zh: '取消'),
                      style: actionText,
                    ),
                  ),
                ),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(_selected),
                    style: design.filled().copyWith(
                      textStyle: WidgetStatePropertyAll(actionText),
                    ),
                    child: Text(tr(context, ru: 'Показать', zh: '显示')),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendar(BuildContext context, CargoDesign design) {
    final locale = Localizations.localeOf(context).languageCode;
    final monthLabel = DateFormat(
      tr(context, ru: 'LLLL yyyy', zh: 'yyyy年M月'),
      locale,
    ).format(_month);
    final previousMonth = DateTime(_month.year, _month.month - 1);
    final nextMonth = DateTime(_month.year, _month.month + 1);
    final startOffset = _month.weekday - DateTime.monday;
    final dayCount = DateUtils.getDaysInMonth(_month.year, _month.month);
    final dayNames = locale == 'zh'
        ? const ['一', '二', '三', '四', '五', '六', '日']
        : const ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];

    return Material(
      color: design.inset,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side: BorderSide(color: design.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(5, 6, 5, 9),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  _monthButton(
                    context,
                    design,
                    icon: 'prev',
                    label: tr(context, ru: 'Предыдущий месяц', zh: '上个月'),
                    month: previousMonth,
                    enabled:
                        !_month.isBefore(widget.firstDate) &&
                        _month != widget.firstDate,
                  ),
                  Expanded(
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        monthLabel[0].toUpperCase() + monthLabel.substring(1),
                        textAlign: TextAlign.center,
                        style: design.text(16, FontWeight.w800, lineHeight: 21),
                      ),
                    ),
                  ),
                  _monthButton(
                    context,
                    design,
                    icon: 'next',
                    label: tr(context, ru: 'Следующий месяц', zh: '下个月'),
                    month: nextMonth,
                    enabled: !nextMonth.isAfter(widget.lastDate),
                  ),
                ],
              ),
            ),
            Row(
              spacing: 2,
              children: [
                for (final name in dayNames)
                  Expanded(
                    child: SizedBox(
                      height: 30,
                      child: Center(
                        child: Text(
                          name,
                          style: design.text(
                            12,
                            FontWeight.w700,
                            color: design.secondary,
                            lineHeight: 16,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            for (var week = 0; week < 6; week++)
              Row(
                spacing: 2,
                children: [
                  for (var column = 0; column < DateTime.daysPerWeek; column++)
                    Expanded(
                      child: _day(
                        context,
                        design,
                        week * DateTime.daysPerWeek + column - startOffset + 1,
                        dayCount,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _monthButton(
    BuildContext context,
    CargoDesign design, {
    required String icon,
    required String label,
    required DateTime month,
    required bool enabled,
  }) => IconButton(
    tooltip: label,
    style: IconButton.styleFrom(
      minimumSize: const Size(41, 46),
      padding: EdgeInsets.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: PhotoDesignIcon(
      icon,
      color: design.ink.withValues(alpha: enabled ? 1 : .36),
    ),
    onPressed: enabled ? () => setState(() => _month = month) : null,
  );

  Widget _day(BuildContext context, CargoDesign design, int day, int dayCount) {
    if (day < 1 || day > dayCount) return const SizedBox(height: 40);
    final date = DateTime(_month.year, _month.month, day);
    final enabled =
        !date.isBefore(widget.firstDate) && !date.isAfter(widget.lastDate);
    final selected = DateUtils.isSameDay(date, _selected);
    return SizedBox(
      height: 40,
      child: Semantics(
        label: MaterialLocalizations.of(context).formatFullDate(date),
        button: true,
        enabled: enabled,
        selected: selected,
        excludeSemantics: true,
        onTap: enabled ? () => setState(() => _selected = date) : null,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: enabled ? () => setState(() => _selected = date) : null,
          child: Center(
            child: Ink(
              height: 37,
              width: double.infinity,
              decoration: BoxDecoration(
                color: selected ? design.ink : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  '$day',
                  style: design.text(
                    14,
                    selected ? FontWeight.w800 : FontWeight.w700,
                    lineHeight: 18,
                    color: selected
                        ? design.surface
                        : design.ink.withValues(alpha: enabled ? 1 : .42),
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
