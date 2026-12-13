import 'dart:async';

import 'package:flutter/material.dart';

import '../logging/client_log_service.dart';
import 'app_colors.dart';
import 'cargo_design.dart';

class AppToast {
  AppToast._();

  static OverlayEntry? _entry;
  static Timer? _timer;

  static void show(
    BuildContext context,
    String message, {
    bool isError = false,
    IconData? icon,
    Color? backgroundColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    ClientLogService.instance.shownMessage(
      message,
      isError: isError,
      source: 'app_toast',
    );

    final content = Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: context.appSurface(Colors.white).withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon ??
                (isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded),
            color: Colors.white,
            size: 20,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'Gilroy',
              fontWeight: FontWeight.w600,
              fontSize: 14,
              height: 1.25,
            ),
          ),
        ),
      ],
    );

    showContent(
      context,
      content: content,
      isError: isError,
      backgroundColor: backgroundColor,
      duration: duration,
    );
  }

  static void showCargo(
    BuildContext context,
    String title, {
    String? message,
    bool isError = false,
    double? bottomInset,
    Duration duration = const Duration(seconds: 3),
  }) {
    final design = CargoDesign(context);
    final compact = bottomInset != null;
    final iconColor = isError
        ? (design.dark ? const Color(0xFFFFB2AC) : const Color(0xFFA03436))
        : (design.dark ? const Color(0xFFA4E5BB) : const Color(0xFF206148));
    final iconFill = isError
        ? (design.dark ? const Color(0xFF432425) : const Color(0xFFFBE6E3))
        : (design.dark ? const Color(0xFF1A382B) : const Color(0xFFDEF1E5));
    ClientLogService.instance.shownMessage(
      title,
      isError: isError,
      source: 'app_toast',
    );
    showContent(
      context,
      cargo: true,
      bottomInset: bottomInset,
      duration: duration,
      content: Semantics(
        liveRegion: true,
        child: Row(
          crossAxisAlignment: compact && message != null
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Container(
              width: compact ? 32 : 34,
              height: compact ? 32 : 34,
              decoration: BoxDecoration(
                color: iconFill,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Center(
                child: CargoIcon(
                  compact
                      ? (isError ? 'referralWarning' : 'referralNoticeCheck')
                      : (isError ? 'warehouseToastError' : 'warehouseToastOk'),
                  width: compact ? 20 : 18,
                  color: iconColor,
                ),
              ),
            ),
            SizedBox(width: compact ? 9 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: design.text(
                      15,
                      FontWeight.w800,
                      lineHeight: compact ? 19 : 20,
                    ),
                  ),
                  if (message != null) ...[
                    SizedBox(height: compact ? 3 : 2),
                    Text(
                      message,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.dark
                            ? const Color(0xFFCFC7BB)
                            : design.secondary,
                        lineHeight: compact ? 18 : 17,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static void showFromSnackBar(BuildContext context, SnackBar snackBar) {
    final snackText = _extractText(snackBar.content);
    final inferredError = _looksLikeError(snackText);
    ClientLogService.instance.shownMessage(
      snackText ?? 'SnackBar content: ${snackBar.content.runtimeType}',
      isError: inferredError,
      source: 'snackbar',
      data: {
        'contentType': snackBar.content.runtimeType.toString(),
        'hasAction': snackBar.action != null,
      },
    );

    final action = snackBar.action;
    final content = action == null
        ? snackBar.content
        : Row(
            children: [
              Expanded(child: snackBar.content),
              const SizedBox(width: 12),
              action,
            ],
          );

    showContent(
      context,
      content: content,
      isError: inferredError,
      backgroundColor: snackBar.backgroundColor,
      duration: snackBar.duration,
    );
  }

  static void showContent(
    BuildContext context, {
    required Widget content,
    bool isError = false,
    bool cargo = false,
    double? bottomInset,
    Color? backgroundColor,
    Duration duration = const Duration(seconds: 3),
  }) {
    if (!context.mounted) return;

    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        switch (context) {
          StatefulElement(state: OverlayState state) => state,
          _ => null,
        };
    if (overlay == null) return;

    hide();

    final color =
        backgroundColor ??
        (isError ? const Color(0xFFE53935) : context.brandPrimary);

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _TopToastOverlay(
        backgroundColor: color,
        onDismiss: hide,
        cargo: cargo,
        bottomInset: bottomInset,
        child: content,
      ),
    );

    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(duration, hide);
  }

  static void hide() {
    _timer?.cancel();
    _timer = null;
    _entry?.remove();
    _entry = null;
  }

  static String? _extractText(Widget widget) {
    if (widget is Text) {
      return widget.data ?? widget.textSpan?.toPlainText();
    }
    if (widget is RichText) {
      return widget.text.toPlainText();
    }
    return null;
  }

  static bool _looksLikeError(String? message) {
    if (message == null) return false;
    final value = message.toLowerCase();
    return value.contains('ошиб') ||
        value.contains('не удалось') ||
        value.contains('не авториз') ||
        value.contains('failed') ||
        value.contains('exception') ||
        value.contains('timeout') ||
        value.contains('denied');
  }
}

class _TopToastOverlay extends StatefulWidget {
  const _TopToastOverlay({
    required this.child,
    required this.backgroundColor,
    required this.onDismiss,
    required this.cargo,
    required this.bottomInset,
  });

  final Widget child;
  final Color backgroundColor;
  final VoidCallback onDismiss;
  final bool cargo;
  final double? bottomInset;

  @override
  State<_TopToastOverlay> createState() => _TopToastOverlayState();
}

class _TopToastOverlayState extends State<_TopToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _offset;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic);
    _offset = Tween<Offset>(
      begin: Offset(0, widget.bottomInset == null ? -0.18 : 0.18),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final fromBottom = widget.bottomInset;

    return Positioned(
      left: widget.cargo ? 16 : 14,
      right: widget.cargo ? 16 : 14,
      top: fromBottom == null ? padding.top + 8 : null,
      bottom: fromBottom?.clamp(padding.bottom, double.infinity),
      child: SafeArea(
        bottom: false,
        top: fromBottom == null,
        child: SlideTransition(
          position: _offset,
          child: FadeTransition(
            opacity: _opacity,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onDismiss,
              child: widget.cargo
                  ? _CargoToastSurface(
                      compact: fromBottom != null,
                      child: widget.child,
                    )
                  : Material(
                      color: Colors.transparent,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: widget.backgroundColor,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: widget.backgroundColor.withValues(
                                alpha: 0.28,
                              ),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: DefaultTextStyle.merge(
                            style: const TextStyle(
                              color: Colors.white,
                              fontFamily: 'Gilroy',
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                              height: 1.25,
                            ),
                            child: IconTheme.merge(
                              data: const IconThemeData(color: Colors.white),
                              child: widget.child,
                            ),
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

class _CargoToastSurface extends StatelessWidget {
  const _CargoToastSurface({required this.child, required this.compact});
  final bool compact;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 52 : 58),
            decoration: design
                .box(radius: 14)
                .copyWith(
                  boxShadow: design.dark || compact
                      ? const []
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: .10),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
            padding: EdgeInsets.all(compact ? 10 : 11),
            child: child,
          ),
        ),
      ),
    );
  }
}
