import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import 'sp_finance_ui.dart';

Future<DateTimeRange?> showSpFinanceDateRangeSheet({
  required BuildContext context,
  required String title,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  DateTime? initialCalendarDate,
  String? subtitle,
  String startLabel = 'Дата начала',
  String endLabel = 'Дата окончания',
  String cancelText = 'Отмена',
  String confirmText = 'Применить',
}) {
  return showSpFinanceModalSheet<DateTimeRange>(
    context: context,
    builder: (context) => SpFinanceDateRangeSheet(
      title: title,
      subtitle: subtitle,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDateRange: initialDateRange,
      initialCalendarDate: initialCalendarDate,
      startLabel: startLabel,
      endLabel: endLabel,
      cancelText: cancelText,
      confirmText: confirmText,
    ),
  );
}

class SpFinanceDateRangeSheet extends StatefulWidget {
  final String title;
  final String? subtitle;
  final DateTime firstDate;
  final DateTime lastDate;
  final DateTimeRange? initialDateRange;
  final DateTime? initialCalendarDate;
  final String startLabel;
  final String endLabel;
  final String cancelText;
  final String confirmText;

  SpFinanceDateRangeSheet({
    super.key,
    required this.title,
    required this.firstDate,
    required this.lastDate,
    required this.startLabel,
    required this.endLabel,
    required this.cancelText,
    required this.confirmText,
    this.subtitle,
    this.initialDateRange,
    this.initialCalendarDate,
  }) : assert(!lastDate.isBefore(firstDate));

  @override
  State<SpFinanceDateRangeSheet> createState() =>
      _SpFinanceDateRangeSheetState();
}

class _SpFinanceDateRangeSheetState extends State<SpFinanceDateRangeSheet> {
  DateTime? _start;
  DateTime? _end;
  late DateTime _calendarDate;
  bool _selectingEnd = false;

  @override
  void initState() {
    super.initState();
    final initialStart = widget.initialDateRange?.start;
    final initialEnd = widget.initialDateRange?.end;
    _start = initialStart == null ? null : _clampDate(initialStart);
    _end = initialEnd == null ? null : _clampDate(initialEnd);
    if (_start != null && _end != null && _end!.isBefore(_start!)) {
      _end = _start;
    }
    _calendarDate = _clampDate(
      widget.initialCalendarDate ?? _start ?? DateTime.now(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SpFinanceModalSurface(
      key: const ValueKey('sp-finance-date-range-sheet'),
      icon: Icons.date_range_rounded,
      title: widget.title,
      subtitle:
          widget.subtitle ??
          tr(
            context,
            ru: 'Сначала выберите начало, затем окончание периода.',
            zh: '请先选择开始日期，再选择结束日期。',
          ),
      contentPadding: EdgeInsets.zero,
      showCloseButton: false,
      maxHeightFactor: 1,
      body: SingleChildScrollView(
        key: const ValueKey('sp-date-range-scroll'),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: _DateSelectionCard(
                      key: const ValueKey('sp-date-range-start'),
                      label: widget.startLabel,
                      date: _start,
                      selected: !_selectingEnd,
                      onTap: () => setState(() => _selectingEnd = false),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: CargoDesign(context).secondary,
                    ),
                  ),
                  Expanded(
                    child: _DateSelectionCard(
                      key: const ValueKey('sp-date-range-end'),
                      label: widget.endLabel,
                      date: _end,
                      selected: _selectingEnd,
                      onTap: () => setState(() => _selectingEnd = true),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Container(
                decoration: SpFinanceUi.cardDecoration(context),
                clipBehavior: Clip.antiAlias,
                child: Theme(
                  data: _calendarTheme(context),
                  child: CalendarDatePicker(
                    key: ValueKey(
                      '${_calendarDate.millisecondsSinceEpoch}-$_selectingEnd',
                    ),
                    initialDate: _calendarDate,
                    firstDate: widget.firstDate,
                    lastDate: widget.lastDate,
                    currentDate: DateTime.now(),
                    onDateChanged: _selectDate,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
      footer: ProcurementActions(
        confirmKey: const ValueKey('sp-date-range-confirm'),
        cancelLabel: widget.cancelText,
        confirmLabel: widget.confirmText,
        onCancel: () => Navigator.of(context).maybePop(),
        onConfirm: _start == null || _end == null ? null : _submit,
      ),
    );
  }

  ThemeData _calendarTheme(BuildContext context) {
    final theme = Theme.of(context);
    final design = CargoDesign(context);
    return theme.copyWith(
      colorScheme: theme.colorScheme.copyWith(
        primary: design.accent,
        onPrimary: design.onAccent,
        surface: design.surface,
        onSurface: design.ink,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: design.surface,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: design.inset,
        headerForegroundColor: design.ink,
        weekdayStyle: design.text(12, FontWeight.w700, color: design.secondary),
        dayStyle: const TextStyle(
          fontFamily: 'Gilroy',
          fontWeight: FontWeight.w700,
        ),
        yearStyle: const TextStyle(
          fontFamily: 'Gilroy',
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  void _selectDate(DateTime date) {
    final selected = DateUtils.dateOnly(date);
    setState(() {
      _calendarDate = selected;
      if (!_selectingEnd || _start == null) {
        _start = selected;
        if (_end != null && selected.isAfter(_end!)) {
          _end = null;
        }
        _selectingEnd = true;
        return;
      }

      if (selected.isBefore(_start!)) {
        _start = selected;
        _end = null;
        _selectingEnd = true;
        return;
      }

      _end = selected;
      _selectingEnd = false;
    });
  }

  DateTime _clampDate(DateTime date) {
    final selected = DateUtils.dateOnly(date);
    final first = DateUtils.dateOnly(widget.firstDate);
    final last = DateUtils.dateOnly(widget.lastDate);
    if (selected.isBefore(first)) return first;
    if (selected.isAfter(last)) return last;
    return selected;
  }

  void _submit() {
    Navigator.of(context).pop(DateTimeRange(start: _start!, end: _end!));
  }
}

class _DateSelectionCard extends StatelessWidget {
  final String label;
  final DateTime? date;
  final bool selected;
  final VoidCallback onTap;

  const _DateSelectionCard({
    super.key,
    required this.label,
    required this.date,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      selected: selected,
      button: true,
      child: OutlinedButton(
        onPressed: onTap,
        style: design.outline(
          fill: selected ? design.inset : design.surface,
          height: 58,
        ),
        child: Column(
          spacing: 3,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: design.text(
                13,
                FontWeight.w700,
                color: design.secondary,
                lineHeight: 17,
              ),
            ),
            Text(
              date == null
                  ? tr(context, ru: 'Выберите', zh: '请选择')
                  : DateFormat('dd.MM.yyyy').format(date!),
              style: design.text(15, FontWeight.w700, lineHeight: 20),
            ),
          ],
        ),
      ),
    );
  }
}
