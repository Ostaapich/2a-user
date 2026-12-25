import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import 'package:intl/intl.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/calculator_cargo_places.dart';

/// The parent owns scrolling and may keep this mounted offstage across modes.
class CalculatorCargoPlacesEditor extends StatefulWidget {
  const CalculatorCargoPlacesEditor({super.key, required this.onChanged});

  final ValueChanged<CargoPlacesTotals?> onChanged;

  @override
  State<CalculatorCargoPlacesEditor> createState() =>
      _CalculatorCargoPlacesEditorState();
}

class _CargoPlaceRow {
  _CargoPlaceRow(this.id);
  final int id;
  final length = TextEditingController();
  final width = TextEditingController();
  final height = TextEditingController();
  final weight = TextEditingController();

  double _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.')) ??
      double.nan;

  CargoPlaceDimensions get dimensions => CargoPlaceDimensions(
    lengthCm: _number(length),
    widthCm: _number(width),
    heightCm: _number(height),
    weightKg: _number(weight),
  );

  void dispose() {
    length.dispose();
    width.dispose();
    height.dispose();
    weight.dispose();
  }
}

class _CalculatorCargoPlacesEditorState
    extends State<CalculatorCargoPlacesEditor> {
  final _rows = [_CargoPlaceRow(0)];
  final _retiredRows = <_CargoPlaceRow>{};
  int _nextId = 1;

  void _emit() {
    widget.onChanged(
      calculateCargoPlacesTotals(_rows.map((row) => row.dimensions).toList()),
    );
  }

  void _add() {
    FocusScope.of(context).unfocus();
    setState(() => _rows.add(_CargoPlaceRow(_nextId++)));
    _emit();
  }

  void _remove(_CargoPlaceRow row) {
    if (_rows.length == 1) return;
    FocusScope.of(context).unfocus();
    setState(() => _rows.remove(row));
    // The old EditableText stays attached until this frame rebuilds. Keep
    // ownership here so disposing the editor before that frame is also safe.
    _retiredRows.add(row);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_retiredRows.remove(row)) row.dispose();
    });
    _emit();
  }

  @override
  void dispose() {
    for (final row in [..._rows, ..._retiredRows]) {
      row.dispose();
    }
    _retiredRows.clear();
    super.dispose();
  }

  Widget _field(
    BuildContext context,
    _CargoPlaceRow row,
    String part,
    TextEditingController controller,
    String label,
  ) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        const SizedBox(height: 5),
        TextField(
          key: ValueKey('cargo-place-${row.id}-$part'),
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          scrollPadding: const EdgeInsets.all(24),
          onSubmitted: (_) => FocusScope.of(context).unfocus(),
          onChanged: (_) {
            setState(() {});
            _emit();
          },
          style: design.text(15, FontWeight.w700, lineHeight: 20),
          decoration: appInputDecoration(
            context,
            hintText: '0',
            radius: 11,
            focusedWidth: 1.6,
            isDense: true,
            fillColor: design.surface,
            borderColor: design.border,
            focusedBorderColor: design.accent,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 13,
            ),
          ).copyWith(constraints: const BoxConstraints(minHeight: 48)),
        ),
      ],
    );
  }

  Widget _place(BuildContext context, _CargoPlaceRow row, int index) {
    final design = CargoDesign(context);
    final volume = calculateCargoPlacesTotals([row.dimensions])?.volumeM3;
    final formatted = volume == null
        ? '—'
        : NumberFormat('0.####', AppCopy.languageOf(context)).format(volume);
    return Container(
      key: ValueKey('cargo-place-row-${row.id}'),
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: design.surface,
        borderRadius: BorderRadius.circular(15),
      ),
      foregroundDecoration: design.box(radius: 15, color: Colors.transparent),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    context,
                    ru: 'Место ${index + 1}',
                    en: 'Place ${index + 1}',
                    be: 'Месца ${index + 1}',
                    zh: '第 ${index + 1} 件',
                  ),
                  style: design.text(16, FontWeight.w800, lineHeight: 21),
                ),
              ),
              OutlinedButton(
                key: ValueKey('cargo-place-remove-${row.id}'),
                style: design
                    .outline(radius: 10, height: 42)
                    .copyWith(
                      minimumSize: const WidgetStatePropertyAll(Size(95, 42)),
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      ),
                      textStyle: WidgetStatePropertyAll(
                        design.text(13, FontWeight.w800, lineHeight: 18),
                      ),
                    ),
                onPressed: _rows.length > 1 ? () => _remove(row) : null,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 6,
                  children: [
                    CargoIcon(
                      'helpMinus',
                      width: 17,
                      color: _rows.length > 1 ? design.ink : design.secondary,
                    ),
                    Text(tr(context, ru: 'Удалить', zh: '删除')),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  context,
                  row,
                  'length',
                  row.length,
                  tr(context, ru: 'Длина, см', zh: '长度，厘米'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _field(
                  context,
                  row,
                  'width',
                  row.width,
                  tr(context, ru: 'Ширина, см', zh: '宽度，厘米'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _field(
                  context,
                  row,
                  'height',
                  row.height,
                  tr(context, ru: 'Высота, см', zh: '高度，厘米'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _field(
                  context,
                  row,
                  'weight',
                  row.weight,
                  tr(context, ru: 'Вес, кг', zh: '重量，公斤'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 19),
            child: Text(
              tr(
                context,
                ru: 'Объём $formatted м³',
                en: 'Interpretation $formatted m³',
                be: 'Аб’ём $formatted м³',
                zh: '体积 $formatted m³',
              ),
              style: design.text(
                13,
                FontWeight.w600,
                lineHeight: 18,
                color: design.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var index = 0; index < _rows.length; index++)
        _place(context, _rows[index], index),
      OutlinedButton(
        key: const ValueKey('cargo-place-add'),
        onPressed: _add,
        style: CargoDesign(context)
            .outline(radius: 12, height: 52)
            .copyWith(
              textStyle: WidgetStatePropertyAll(
                CargoDesign(context).text(15, FontWeight.w800, lineHeight: 20),
              ),
            ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            CargoIcon('helpPlus', width: 18, color: CargoDesign(context).ink),
            Text(tr(context, ru: 'Добавить место', zh: '添加货件')),
          ],
        ),
      ),
    ],
  );
}
