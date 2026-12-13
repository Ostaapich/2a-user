import 'package:flutter/material.dart';

import '../../../../core/ui/app_colors.dart';
import '../../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../../core/ui/cargo_design.dart';
import '../../../../core/ui/sheet_handle.dart';
import '../../../training/presentation/training_target.dart';

Future<T?> showCargoTrackSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double radius = 29,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
}) => showBlurredModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: isScrollControlled,
  isDismissible: isDismissible,
  enableDrag: enableDrag,
  backgroundColor: CargoDesign(context).surface,
  barrierColor: const Color(0x5E14110F),
  backdropBlurSigma: 6,
  mobileBorderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
  builder: builder,
);

class TrackSheetSurface extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  /// The body owns its viewport and padding, including the bottom safe area.
  final bool childScrolls;
  final Widget? pinnedChild;
  final Widget? header;
  final Widget? titleAction;
  final Widget? footer;
  final EdgeInsetsGeometry contentPadding;
  final double sectionGap;
  final double footerBottom;
  final bool keyboardAware;
  final ScrollController? scrollController;
  final bool useMaxHeight;
  final bool animateHeight;
  final bool showHandle;
  final bool fullScreen;
  final bool cargo;

  const TrackSheetSurface({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.childScrolls = false,
    this.pinnedChild,
    this.header,
    this.titleAction,
    this.footer,
    this.contentPadding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
    this.sectionGap = 14,
    this.footerBottom = 12,
    this.keyboardAware = false,
    this.scrollController,
    this.useMaxHeight = false,
    this.animateHeight = false,
    this.showHandle = true,
    this.fullScreen = false,
    this.cargo = false,
  });

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final keyboardInset = keyboardAware
        ? MediaQuery.viewInsetsOf(context).bottom
        : 0.0;
    final maxSheetHeight =
        MediaQuery.sizeOf(context).height * (fullScreen ? 1 : 0.9);
    final design = CargoDesign(context);
    final surface = cargo ? design.surface : Colors.white;

    final sheet = Stack(
      children: [
        if (keyboardInset > 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: keyboardInset,
            child: ColoredBox(color: surface),
          ),
        AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(bottom: keyboardInset),
          child: SafeArea(
            top: false,
            bottom: false,
            child: Container(
              height: useMaxHeight ? maxSheetHeight : null,
              constraints: BoxConstraints(maxHeight: maxSheetHeight),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: fullScreen
                    ? BorderRadius.zero
                    : BorderRadius.vertical(
                        top: Radius.circular(cargo ? 29 : 30),
                      ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (showHandle)
                    Center(
                      child: TrainingTarget(
                        id: 'track.sheet.dismiss-handle',
                        onActivate: () => Navigator.of(context).pop(),
                        child: SizedBox(
                          width: 42,
                          child: cargo
                              ? SheetHandle(color: design.border, bottom: 12)
                              : const SheetHandle(),
                        ),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      showHandle ? 0 : 16,
                      16,
                      sectionGap,
                    ),
                    child:
                        header ??
                        (cargo
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: 2,
                                children: [
                                  if (titleAction case final action?)
                                    Row(
                                      spacing: 8,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            title,
                                            style: design.text(
                                              24,
                                              FontWeight.w800,
                                              lineHeight: 30,
                                            ),
                                          ),
                                        ),
                                        action,
                                      ],
                                    )
                                  else
                                    Text(
                                      title,
                                      style: design.text(
                                        24,
                                        FontWeight.w800,
                                        lineHeight: 29,
                                      ),
                                    ),
                                  if (subtitle.isNotEmpty)
                                    Text(
                                      subtitle,
                                      style: design.text(
                                        14,
                                        FontWeight.w700,
                                        lineHeight: 19,
                                        color: design.secondary,
                                      ),
                                    ),
                                ],
                              )
                            : _TrackSheetHeader(
                                icon: icon,
                                title: title,
                                subtitle: subtitle,
                              )),
                  ),
                  if (pinnedChild != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, sectionGap),
                      child: pinnedChild,
                    ),
                  Flexible(
                    child: childScrolls
                        ? child
                        : SingleChildScrollView(
                            controller: scrollController,
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: footer == null
                                ? contentPadding.add(
                                    EdgeInsets.only(bottom: bottomPadding),
                                  )
                                : contentPadding,
                            child: child,
                          ),
                  ),
                  if (footer != null) ...[
                    ColoredBox(
                      color: surface,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(16, 12, 16, footerBottom),
                        child: footer,
                      ),
                    ),
                    if (bottomPadding > 0) SizedBox(height: bottomPadding),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
    return animateHeight ? _TrackSheetHeight(child: sheet) : sheet;
  }
}

class _TrackSheetHeight extends StatefulWidget {
  const _TrackSheetHeight({required this.child});

  final Widget child;

  @override
  State<_TrackSheetHeight> createState() => _TrackSheetHeightState();
}

class _TrackSheetHeightState extends State<_TrackSheetHeight> {
  final _contentKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final child = KeyedSubtree(key: _contentKey, child: widget.child);
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return LayoutBuilder(
      builder: (context, constraints) {
        // The route already handles changes to the available height, including the IME.
        return AnimatedSize(
          key: ValueKey(constraints),
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: child,
        );
      },
    );
  }
}

class _TrackSheetHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _TrackSheetHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: context.brandGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: context.brandPrimary.withValues(alpha: 0.18),
            blurRadius: 22,
            spreadRadius: -12,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white).withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: Colors.white, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: 'Gilroy',
                    fontSize: 21,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.25,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.appSurface(const Color(0xE6FFFFFF)),
                    fontFamily: 'Gilroy',
                    fontSize: 12.8,
                    height: 1.15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class TrackSheetOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback? onTap;
  final int titleMaxLines;
  final bool radioIndicator;

  const TrackSheetOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.titleMaxLines = 1,
    this.radioIndicator = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? accent.withValues(alpha: 0.10)
                : context.appInset(const Color(0xFFF8FAFC)),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected
                  ? accent.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.035),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: selected
                      ? accent.withValues(alpha: 0.13)
                      : Colors.white,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  color: selected ? accent : context.appSecondaryInk,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: titleMaxLines,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? accent : context.appInk,
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontFamily: 'Gilroy',
                        fontSize: 12.5,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: selected ? accent : Colors.white,
                  borderRadius: BorderRadius.circular(radioIndicator ? 14 : 10),
                  border: Border.all(
                    color: selected
                        ? accent
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: selected
                    ? Icon(
                        radioIndicator ? Icons.circle : Icons.check_rounded,
                        color: Colors.white,
                        size: radioIndicator ? 12 : 18,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TrackSheetPrimaryButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool cargo;
  final bool showIcon;

  const TrackSheetPrimaryButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.cargo = false,
    this.showIcon = true,
  });

  @override
  Widget build(BuildContext context) {
    if (cargo) {
      final design = CargoDesign(context);
      final style = design.filled().copyWith(
        textStyle: WidgetStatePropertyAll(
          design.text(14, FontWeight.w800, lineHeight: 18),
        ),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? design.inset
              : design.accent,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.disabled)
              ? design.secondary
              : design.onAccent,
        ),
      );
      return SizedBox(
        width: double.infinity,
        child: showIcon
            ? FilledButton.icon(
                onPressed: onTap,
                style: style,
                icon: Icon(icon, size: 17),
                label: Text(label, textAlign: TextAlign.center),
              )
            : FilledButton(
                onPressed: onTap,
                style: style,
                child: Text(label, textAlign: TextAlign.center),
              ),
      );
    }
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          height: 48,
          decoration: BoxDecoration(
            gradient: onTap == null ? null : context.brandGradient,
            color: onTap == null ? const Color(0xFFE8EAEE) : null,
            borderRadius: BorderRadius.circular(16),
            boxShadow: onTap == null
                ? null
                : [
                    BoxShadow(
                      color: context.brandPrimary.withValues(alpha: 0.18),
                      blurRadius: 14,
                      spreadRadius: -8,
                      offset: const Offset(0, 8),
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: onTap == null ? context.appSecondaryInk : Colors.white,
                size: 19,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onTap == null
                        ? context.appSecondaryInk
                        : Colors.white,
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    height: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CargoTrackTabs extends StatelessWidget {
  const CargoTrackTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onSelected,
    this.compactIndex,
  });

  final List<({int index, String label, Key? key, String? target})> tabs;
  final int selected;
  final ValueChanged<int> onSelected;
  final int? compactIndex;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final fontSize = tabs.length == 5 ? 11.0 : 13.0;
    final spacing = compactIndex == null || tabs.length == 4 ? 2.0 : 3.0;
    final horizontalPadding = compactIndex != null && tabs.length == 5
        ? 2.0
        : 3.0;
    final scale = MediaQuery.textScalerOf(context).scale(fontSize) / fontSize;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: design.muted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: 3,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrowTab = compactIndex != null && tabs.length == 5;
            final narrowWidth = 44 * scale;
            final width =
                ((constraints.maxWidth -
                            (tabs.length - 1) * spacing -
                            (narrowTab ? narrowWidth : 0)) /
                        (tabs.length - (narrowTab ? 1 : 0)))
                    .clamp(
                      (tabs.length == 5 ? 55 : 65) * scale,
                      double.infinity,
                    );
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: spacing,
                children: [
                  for (final tab in tabs)
                    SizedBox(
                      width: narrowTab && tab.index == compactIndex
                          ? narrowWidth
                          : width,
                      child: _tab(context, design, tab, fontSize),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    CargoDesign design,
    ({int index, String label, Key? key, String? target}) tab,
    double fontSize,
  ) {
    final active = tab.index == selected;
    void open() => onSelected(tab.index);
    final child = Semantics(
      button: true,
      selected: active,
      label: tab.label,
      excludeSemantics: true,
      onTap: active ? null : open,
      child: Material(
        color: active ? design.surface : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compactIndex == null ? 8 : 9),
          side: active ? BorderSide(color: design.border) : BorderSide.none,
        ),
        child: InkWell(
          key: tab.key,
          onTap: active ? null : open,
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
              child: Center(
                child: Text(
                  tab.label,
                  textAlign: TextAlign.center,
                  style: design.text(
                    fontSize,
                    active ? FontWeight.w800 : FontWeight.w700,
                    lineHeight: compactIndex == null ? 16 : 18,
                    color: active ? design.ink : design.secondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return tab.target == null
        ? child
        : TrainingTarget(
            id: tab.target!,
            onActivate: active ? null : open,
            child: child,
          );
  }
}
