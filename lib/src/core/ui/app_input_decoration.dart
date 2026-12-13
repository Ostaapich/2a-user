import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_layout.dart';
import 'cargo_design.dart';

const double kAppInputRadius = 10;
const double kAppInputLargeRadius = 14;
const double _bubbleInputRadius = 18.4;

typedef AppOutlinedInputFrameBuilder =
    Widget Function(BuildContext context, FocusNode focusNode);

OutlineInputBorder appInputBorder(
  Color color, {
  double radius = kAppInputRadius,
  double width = 1,
}) {
  return OutlineInputBorder(
    borderRadius: BorderRadius.circular(radius),
    borderSide: BorderSide(color: color, width: width),
  );
}

InputDecoration appInputDecoration(
  BuildContext context, {
  String? labelText,
  String? hintText,
  String? suffixText,
  Widget? prefixIcon,
  Widget? suffixIcon,
  TextStyle? hintStyle,
  TextStyle? labelStyle,
  EdgeInsetsGeometry? contentPadding,
  bool isDense = false,
  Color? fillColor,
  Color? borderColor,
  Color? focusedBorderColor,
  Color? errorBorderColor,
  double radius = kAppInputRadius,
  double focusedWidth = 1.5,
}) {
  final design = CargoDesign(context);
  final bubble = design.bubble;
  final resolvedBorderColor =
      borderColor ??
      (bubble ? design.inputBorder : Colors.white.withValues(alpha: 0.70));
  final resolvedFocusedColor = focusedBorderColor ?? context.brandPrimary;
  final resolvedErrorColor = errorBorderColor ?? const Color(0xFFE53935);
  final scale = AppLayout.compactScale(context);
  final effectiveRadius =
      (bubble ? math.max(radius, _bubbleInputRadius) : radius) * scale;
  final defaultPadding = EdgeInsets.symmetric(
    horizontal: 14 * scale,
    vertical: 12 * scale,
  );

  return InputDecoration(
    labelText: labelText,
    hintText: hintText,
    suffixText: suffixText,
    prefixIcon: prefixIcon,
    suffixIcon: suffixIcon,
    labelStyle: labelStyle,
    hintStyle: hintStyle,
    isDense: isDense,
    filled: true,
    fillColor:
        fillColor ??
        (bubble ? design.inset : Colors.white.withValues(alpha: 0.75)),
    contentPadding: contentPadding ?? defaultPadding,
    border: appInputBorder(resolvedBorderColor, radius: effectiveRadius),
    enabledBorder: appInputBorder(resolvedBorderColor, radius: effectiveRadius),
    focusedBorder: appInputBorder(
      resolvedFocusedColor,
      radius: effectiveRadius,
      width: focusedWidth,
    ),
    errorBorder: appInputBorder(resolvedErrorColor, radius: effectiveRadius),
    focusedErrorBorder: appInputBorder(
      resolvedErrorColor,
      radius: effectiveRadius,
      width: focusedWidth,
    ),
    disabledBorder: appInputBorder(
      resolvedBorderColor.withValues(alpha: 0.55),
      radius: effectiveRadius,
    ),
  );
}

class AppGradientInputFrame extends StatelessWidget {
  final Widget child;
  final double radius;
  final double borderWidth;
  final Color fillColor;
  final EdgeInsetsGeometry? margin;

  const AppGradientInputFrame({
    super.key,
    required this.child,
    this.radius = kAppInputLargeRadius,
    this.borderWidth = 1.5,
    this.fillColor = Colors.white,
    this.margin,
  });

  @override
  Widget build(BuildContext context) {
    final scale = AppLayout.compactScale(context);
    final design = CargoDesign(context);
    final bubble = design.bubble;
    final effectiveRadius =
        (bubble ? math.max(radius, _bubbleInputRadius) : radius) * scale;
    final innerRadius = (effectiveRadius - borderWidth)
        .clamp(0, effectiveRadius)
        .toDouble();

    Widget result = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [context.brandPrimary, context.brandSecondary],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(effectiveRadius),
      ),
      child: Padding(
        padding: EdgeInsets.all(borderWidth),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(innerRadius),
          child: ColoredBox(
            color: bubble && fillColor == Colors.white
                ? design.inset
                : fillColor,
            child: child,
          ),
        ),
      ),
    );

    if (margin != null) {
      result = Padding(padding: margin!, child: result);
    }

    return result;
  }
}

class AppOutlinedInputFrame extends StatefulWidget {
  final AppOutlinedInputFrameBuilder builder;
  final double? height;
  final double radius;
  final double? bubbleRadius;
  final double borderWidth;
  final double focusedBorderWidth;
  final Color fillColor;
  final Color? borderColor;
  final Color? focusedBorderColor;
  final bool enabled;
  final bool compact;
  final EdgeInsetsGeometry? margin;

  const AppOutlinedInputFrame({
    super.key,
    required this.builder,
    this.height,
    this.radius = kAppInputLargeRadius,
    this.bubbleRadius,
    this.borderWidth = 1,
    this.focusedBorderWidth = 1.5,
    this.fillColor = Colors.white,
    this.borderColor,
    this.focusedBorderColor,
    this.enabled = true,
    this.compact = true,
    this.margin,
  });

  @override
  State<AppOutlinedInputFrame> createState() => _AppOutlinedInputFrameState();
}

class _AppOutlinedInputFrameState extends State<AppOutlinedInputFrame> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_handleFocusChanged);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final bubble = design.bubble;
    final focused = widget.enabled && _focusNode.hasFocus;
    const defaultBorder = Color(0xFFE3E7EE);
    final normalBorderColor =
        widget.borderColor ?? (bubble ? design.inputBorder : defaultBorder);
    final borderColor = widget.enabled
        ? (focused
              ? widget.focusedBorderColor ?? context.brandPrimary
              : normalBorderColor)
        : normalBorderColor.withValues(alpha: 0.58);

    final scale = widget.compact ? AppLayout.compactScale(context) : 1.0;
    final effectiveRadius =
        (bubble
            ? widget.bubbleRadius ?? math.max(widget.radius, _bubbleInputRadius)
            : widget.radius) *
        scale;
    final effectiveHeight = widget.height == null
        ? null
        : widget.height! * scale;

    final fillColor = bubble && widget.fillColor == Colors.white
        ? design.inset
        : widget.fillColor;
    Widget result = AnimatedContainer(
      height: effectiveHeight,
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOutCubic,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.enabled ? fillColor : fillColor.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(effectiveRadius),
        boxShadow: focused
            ? [
                BoxShadow(
                  color: (widget.focusedBorderColor ?? context.brandPrimary)
                      .withValues(alpha: 0.12),
                  blurRadius: 16,
                  spreadRadius: -8,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: Border.all(
          color: borderColor,
          width: focused ? widget.focusedBorderWidth : widget.borderWidth,
        ),
      ),
      child: widget.builder(context, _focusNode),
    );

    if (widget.margin != null) {
      result = Padding(padding: widget.margin!, child: result);
    }

    return result;
  }
}

InputDecoration cargoModalInputDecoration(
  CargoDesign design,
  String hint, {
  bool numeric = false,
  bool requiredEmpty = false,
  Color? fillColor,
  Color? borderColor,
  Color? focusColor,
}) {
  final outline = appInputBorder(borderColor ?? design.border);
  return InputDecoration(
    hintText: hint,
    hintStyle: design.text(
      14,
      FontWeight.w600,
      color: design.secondary,
      lineHeight: 18,
    ),
    isDense: true,
    constraints: const BoxConstraints(minHeight: 36),
    prefixIconConstraints: const BoxConstraints(),
    enabledBorder: requiredEmpty ? appInputBorder(design.accent) : outline,
    disabledBorder: outline,
    focusedBorder: appInputBorder(focusColor ?? design.accent),
    filled: true,
    fillColor: fillColor ?? (numeric ? design.inset : design.surface),
    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
  );
}

class CargoDeclaredValueField extends StatelessWidget {
  const CargoDeclaredValueField({
    super.key,
    required this.label,
    required this.hint,
    required this.helper,
    required this.controller,
    required this.enabled,
    required this.error,
    required this.onChanged,
    this.fieldKey,
    this.fillColor,
    this.borderColor,
    this.focusColor,
  });

  final String label, hint, helper;
  final TextEditingController controller;
  final bool enabled;
  final String? error;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;
  final Color? fillColor, borderColor, focusColor;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 5,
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
        Semantics(
          label: label,
          child: TextField(
            key: fieldKey,
            controller: controller,
            enabled: enabled,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onChanged: onChanged,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            style: design.text(14, FontWeight.w700, lineHeight: 18),
            decoration:
                cargoModalInputDecoration(
                  design,
                  hint,
                  fillColor: fillColor,
                  borderColor: borderColor,
                  focusColor: focusColor,
                ).copyWith(
                  errorText: error,
                  errorBorder: appInputBorder(design.dangerInk),
                  focusedErrorBorder: appInputBorder(design.dangerInk),
                  errorMaxLines: 3,
                  errorStyle: TextStyle(color: design.dangerInk),
                ),
          ),
        ),
        Text(
          helper,
          style: design.text(
            12,
            FontWeight.w600,
            color: design.secondary,
            lineHeight: 16,
          ),
        ),
      ],
    );
  }
}
