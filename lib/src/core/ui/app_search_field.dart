import 'package:flutter/material.dart';

import '../utils/locale_text.dart';
import 'app_input_decoration.dart';
import 'app_colors.dart';
import 'cargo_design.dart';
import 'app_keyboard_dismiss.dart';

/// Shared appearance only: callers keep query, filtering and request ownership.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.textInputAction = TextInputAction.done,
    this.autofocus = false,
    this.focusNode,
    this.scrollController,
    this.keepFocusOnScroll = false,
    this.hasError = false,
    this.trailingAction,
    this.cargo = false,
    this.height = 48,
    this.radius,
    this.bubbleRadius,
    this.cargoIcon = 'cargoSearch',
    this.trailingBeforeClear = false,
    this.prefixWidth = 44,
    this.cargoClearIcon,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final TextInputAction textInputAction;
  final bool autofocus;

  /// Borrowed from the caller; its lifecycle remains caller-owned.
  final FocusNode? focusNode;
  final ScrollController? scrollController;
  final bool keepFocusOnScroll;
  final bool hasError;

  /// Optional feature action inside the field, after the ordinary clear action.
  final Widget? trailingAction;
  final bool cargo;
  final double height;
  final double? radius;
  final double? bubbleRadius;
  final String cargoIcon;
  final bool trailingBeforeClear;
  final double prefixWidth;
  final String? cargoClearIcon;

  @override
  Widget build(
    BuildContext context,
  ) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: controller,
    builder: (context, value, _) => AppOutlinedInputFrame(
      height: height,
      radius: radius ?? (cargo ? 12 : 16),
      bubbleRadius: bubbleRadius ?? height * .4,
      fillColor: cargo
          ? CargoDesign(context).inputSurface
          : context.appInset(const Color(0xFFF8FAFC)),
      borderColor: hasError
          ? const Color(0xFFE53935)
          : cargo
          ? CargoDesign(context).inputBorder
          : CargoDesign(context).bubble
          ? null
          : const Color(0xFFE3E7EE),
      focusedBorderColor: hasError
          ? const Color(0xFFE53935)
          : cargo
          ? CargoDesign(context).accent
          : null,
      builder: (context, frameFocusNode) {
        final design = CargoDesign(context);
        final inputFocusNode = focusNode ?? frameFocusNode;
        final clearAction = value.text.isEmpty
            ? null
            : IconButton(
                tooltip: tr(context, ru: 'Очистить поиск', zh: '清除搜索'),
                onPressed: () {
                  controller.clear();
                  if (onClear != null) {
                    onClear!();
                  } else {
                    onChanged('');
                  }
                },
                icon: cargo
                    ? CargoIcon(
                        cargoClearIcon ?? 'catalogClose',
                        width: cargoClearIcon == null ? 20 : 17,
                        color: design.secondary,
                      )
                    : Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: context.appSecondaryInk,
                      ),
              );
        final field = TextField(
          controller: controller,
          focusNode: inputFocusNode,
          scrollController: scrollController,
          textInputAction: textInputAction,
          textAlignVertical: cargo ? TextAlignVertical.center : null,
          autofocus: autofocus,
          onChanged: onChanged,
          onSubmitted: (value) {
            AppKeyboardDismissRegion.dismiss(scope: FocusScope.of(context));
            onSubmitted?.call(value);
          },
          onTapOutside: (_) {
            // The enclosing page handles taps after gesture recognition.
            // A pointer down outside the text field can begin a scroll.
            if (!keepFocusOnScroll) {
              AppKeyboardDismissRegion.dismiss(scope: FocusScope.of(context));
            }
          },
          style: TextStyle(
            fontFamily: 'Gilroy',
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: cargo ? design.ink : context.appInk,
          ),
          decoration: InputDecoration(
            filled: design.bubble ? false : null,
            isDense: cargo ? true : null,
            visualDensity: cargo ? VisualDensity.standard : null,
            hintText: hintText,
            hintStyle: TextStyle(
              fontFamily: 'Gilroy',
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: cargo ? design.secondary : context.appSecondaryInk,
            ),
            prefixIcon: cargo
                ? Center(
                    widthFactor: 1,
                    child: CargoIcon(cargoIcon, width: 19, color: design.ink),
                  )
                : inputFocusNode.hasFocus
                ? null
                : Icon(Icons.search_rounded, color: context.brandInk, size: 22),
            prefixIconConstraints: cargo
                ? BoxConstraints(minWidth: prefixWidth)
                : null,
            suffixIcon: trailingAction == null
                ? clearAction
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (trailingBeforeClear) trailingAction!,
                      if (clearAction != null) clearAction,
                      if (!trailingBeforeClear) trailingAction!,
                    ],
                  ),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(
              horizontal: 14,
              vertical: cargo ? 0 : 12,
            ),
          ),
        );
        // The frame observes descendant focus without adopting or disposing
        // a caller-owned node, and without adding another tab stop.
        return focusNode == null
            ? field
            : Focus(
                focusNode: frameFocusNode,
                skipTraversal: true,
                canRequestFocus: false,
                child: field,
              );
      },
    ),
  );
}
