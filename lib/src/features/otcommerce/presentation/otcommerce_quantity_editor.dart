import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/utils/locale_text.dart';

// store-state.ts rejects a larger quantity even if the supplier has more.
const otcommerceQuantityLimit = 100000;
int otcommerceQuantityMaximum(int? stock) =>
    (stock ?? otcommerceQuantityLimit).clamp(0, otcommerceQuantityLimit);

/// One confirmed change, also suitable for wholesale quantities.
Future<int?> showOtcommerceQuantityEditor(
  BuildContext context, {
  required int quantity,
  int minimum = 1,
  int step = 1,
  int? maximum,
}) => showBlurredModalBottomSheet<int>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _QuantityEditor(
    quantity: quantity,
    minimum: minimum < 1 ? 1 : minimum,
    step: step < 1 ? 1 : step,
    maximum: maximum,
  ),
);

class _QuantityEditor extends StatefulWidget {
  const _QuantityEditor({
    required this.quantity,
    required this.minimum,
    required this.step,
    required this.maximum,
  });
  final int quantity, minimum, step;
  final int? maximum;
  @override
  State<_QuantityEditor> createState() => _QuantityEditorState();
}

class _QuantityEditorState extends State<_QuantityEditor> {
  late final _controller = TextEditingController(text: '${widget.quantity}');
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = int.tryParse(_controller.text);
    final maximum = otcommerceQuantityMaximum(widget.maximum);
    final String? error = value == null
        ? tr(context, ru: 'Введите количество', zh: '请输入数量')
        : value < widget.minimum
        ? tr(
            context,
            ru: 'Минимум ${widget.minimum} шт.',
            en: 'Minimum ${widget.minimum} units',
            be: 'Мінімум ${widget.minimum} шт.',
            zh: '最少 ${widget.minimum} 件',
          )
        : value > maximum
        ? tr(
            context,
            ru: 'Максимум $maximum шт.',
            en: 'Maximum $maximum units',
            be: 'Максімум $maximum шт.',
            zh: '最多 $maximum 件',
          )
        : (value - widget.minimum) % widget.step != 0
        ? tr(
            context,
            ru: 'Количество: ${widget.minimum}, ${widget.minimum + widget.step}, ${widget.minimum + widget.step * 2}…',
            en: 'Number: ${widget.minimum}, ${widget.minimum + widget.step}, ${widget.minimum + widget.step * 2}…',
            be: 'Колькасць: ${widget.minimum}, ${widget.minimum + widget.step}, ${widget.minimum + widget.step * 2}…',
            zh: '数量：${widget.minimum}、${widget.minimum + widget.step}、${widget.minimum + widget.step * 2}…',
          )
        : null;
    void confirm() {
      if (error == null) Navigator.of(context).pop(value);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(context, ru: 'Количество', zh: '数量'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('quantity-editor-input'),
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(7),
            ],
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => confirm(),
            decoration: appInputDecoration(
              context,
              labelText: tr(context, ru: 'Количество, шт.', zh: '数量，件'),
              fillColor: context.appInset(const Color(0xFFF8FAFC)),
              borderColor: context.appBorder(const Color(0xFFE3E7EE)),
              radius: 14,
            ).copyWith(errorText: error, errorMaxLines: 3),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: error == null ? confirm : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(tr(context, ru: 'Применить', zh: '应用')),
          ),
        ],
      ),
    );
  }
}
