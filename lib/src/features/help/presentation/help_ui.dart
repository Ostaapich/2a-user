import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';

Color helpInset(CargoDesign design) =>
    design.palette?.inset ??
    (design.dark ? const Color(0xFF2D2A25) : design.inset);

class HelpPageHeader extends StatelessWidget {
  const HelpPageHeader(this.title, {super.key, this.fallback = '/'});

  final String title;
  final String fallback;

  @override
  Widget build(BuildContext context) => CargoProfileHeader(
    title: title,
    onBack: () {
      final router = GoRouter.maybeOf(context);
      if (router == null) {
        Navigator.of(context).maybePop();
      } else if (router.canPop()) {
        router.pop();
      } else {
        router.go(fallback);
      }
    },
  );
}

class HelpPageList extends StatelessWidget {
  const HelpPageList({
    super.key,
    required this.controller,
    required this.children,
    this.listKey,
    this.onRefresh,
  });

  final ScrollController controller;
  final List<Widget> children;
  final GlobalKey? listKey;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      key: listKey,
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: cargoProfilePagePadding(context),
      children: children,
    );
    return Stack(
      children: [
        if (onRefresh case final refresh?)
          AppRefreshIndicator(onRefresh: refresh, child: list)
        else
          list,
        ScrollToTopButton(controller: controller),
      ],
    );
  }
}

class HelpStateCard extends StatelessWidget {
  const HelpStateCard({
    super.key,
    required this.title,
    this.message,
    this.onRetry,
    this.loading = false,
    this.icon = 'helpBook',
  });

  final String title;
  final String? message;
  final VoidCallback? onRetry;
  final bool loading;
  final String icon;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final danger = onRetry != null;
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Semantics(
                liveRegion: true,
                child: Row(
                  spacing: 10,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: danger
                            ? cargoProfileDangerFill(context)
                            : helpInset(design),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: CargoIcon(
                        danger ? 'helpInfo' : icon,
                        width: 20,
                        height: 20,
                        color: danger
                            ? cargoProfileDanger(context)
                            : design.ink,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 3,
                        children: [
                          Text(
                            title,
                            style: design.text(
                              16,
                              FontWeight.w700,
                              lineHeight: 21,
                            ),
                          ),
                          if (message case final detail?)
                            Text(
                              detail,
                              style: design.text(
                                13,
                                FontWeight.w600,
                                color: design.secondary,
                                lineHeight: 18,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (loading)
                for (final width in [195.0, 143.0, 164.0])
                  Container(
                    width: width,
                    height: 12,
                    decoration: BoxDecoration(
                      color: design.muted,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              if (onRetry != null)
                OutlinedButton(
                  style: design
                      .outline(height: 42, radius: 10)
                      .copyWith(
                        minimumSize: const WidgetStatePropertyAll(
                          Size(110, 42),
                        ),
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 11),
                        ),
                        textStyle: WidgetStatePropertyAll(
                          design.text(13, FontWeight.w800, lineHeight: 18),
                        ),
                      ),
                  onPressed: onRetry,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      CargoIcon('helpRetry', width: 17, color: design.ink),
                      Text(tr(context, ru: 'Повторить', zh: '重试')),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class HelpLinkRow extends StatelessWidget {
  const HelpLinkRow({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.leading,
    this.height = 60,
    this.inset = 0,
    this.titleSize = 16,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final double height;
  final double inset;
  final double titleSize;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: height),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: inset, vertical: 5),
            child: Row(
              spacing: 10,
              children: [
                if (leading != null) leading!,
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: design.text(
                          titleSize,
                          FontWeight.w800,
                          lineHeight: 19,
                        ),
                      ),
                      if (subtitle case final text?)
                        Text(
                          text,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 18,
                          ),
                        ),
                    ],
                  ),
                ),
                CargoIcon(
                  'helpNext',
                  width: 17,
                  height: 17,
                  color: design.secondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
