import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/web_cjk_font.dart';
import '../../../core/ui/agent_palette.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/freight/freight_scene.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../notifications/presentation/notifications_bell_button.dart';
import '../../otcommerce/data/otcommerce_markets.dart';
import '../../otcommerce/presentation/otcommerce_market_labels.dart';
import '../../shell/presentation/side_navigation_header.dart';
import '../../shell/presentation/wide_navigation_icon.dart';
import 'post_mode_labels.dart';
import 'post_mode_transition.dart';

part 'post_mobile_navigation.dart';
part 'post_mode_banner.dart';
part 'post_wide_scaffold.dart';

// Pixso 34:207626 and 34:219695 use a dedicated postal palette. The visual
// mode follows the user's interface preference independently of system theme.
class PostDesign {
  const PostDesign(this.context);
  final BuildContext context;

  bool get wide => MediaQuery.sizeOf(context).width >= 760;
  bool get desktop => AppLayout.useExpandedSideNavigation(context);
  double get gutter => desktop ? 32 : 24;
  bool get bubble => AppInterfaceStyle.isBubble(context);
  Color get background =>
      bubble ? const Color(0xffe8f1f6) : const Color(0xff102528);
  Color get surface => bubble ? Colors.white : const Color(0xff193236);
  Color get border =>
      bubble ? const Color(0xffcddfe4) : const Color(0xff426065);
  Color get ink => bubble ? const Color(0xff142d35) : const Color(0xfff3fcf6);
  Color get secondary =>
      bubble ? const Color(0xff425e66) : const Color(0xffb6cdc8);
  Color get inset => bubble ? const Color(0xfff0f7f9) : const Color(0xff233e42);
  Color get accent => bubble ? const Color(0xff156551) : mint;
  Color get mint => bubble ? const Color(0xff92ecc8) : const Color(0xffa0f3c8);
  Color get deep => bubble ? const Color(0xff0b3028) : const Color(0xff0b2524);
  Color get warning =>
      bubble ? const Color(0xff805000) : const Color(0xffffdf9c);
  Color get success =>
      bubble ? const Color(0xffddf6ef) : const Color(0xff244b43);
  double get radius => bubble ? 21 : 11;
  double get controlRadius => bubble ? 17 : 8;

  TextStyle text(
    double size,
    FontWeight weight, {
    Color? color,
    double? height,
  }) => TextStyle(
    fontFamily: 'Gilroy',
    fontFamilyFallback: webCjkFallback,
    fontWeight: weight,
    fontSize: size,
    height: height ?? 1.2,
    color: color ?? ink,
    letterSpacing: 0,
  );

  BoxDecoration card({double? radius, Color? color, bool? shadow}) =>
      BoxDecoration(
        color: color ?? surface,
        borderRadius: BorderRadius.circular(radius ?? this.radius),
        border: Border.all(color: border),
        boxShadow: (shadow ?? bubble)
            ? [
                BoxShadow(
                  color: wide
                      ? const Color(0x0e245866)
                      : const Color(0x17245866),
                  offset: const Offset(0, 4),
                  blurRadius: wide ? 14 : 11,
                ),
              ]
            : null,
      );

  AgentPalette get palette => AgentPalette(
    background: background,
    surface: surface,
    border: border,
    ink: ink,
    secondary: secondary,
    inset: inset,
    muted: inset,
    primary: mint,
    secondaryAccent: accent,
    notification: ink,
    assemblyTop: success,
    assemblyEnd: surface,
    onPrimary: deep,
    accentForeground: accent,
  );

  ThemeData get theme {
    final base = Theme.of(context);
    final scheme =
        ColorScheme.fromSeed(
          seedColor: mint,
          brightness: bubble ? Brightness.light : Brightness.dark,
        ).copyWith(
          primary: accent,
          onPrimary: deep,
          surface: surface,
          onSurface: ink,
          onSurfaceVariant: secondary,
          outline: border,
          surfaceContainerHighest: inset,
          secondaryContainer: success,
          onSecondaryContainer: accent,
        );
    OutlineInputBorder outline(Color c) => OutlineInputBorder(
      borderSide: BorderSide(color: c),
      borderRadius: BorderRadius.circular(controlRadius),
    );
    return base.copyWith(
      extensions: [
        ...base.extensions.values.where(
          (extension) => extension is! AgentPalette,
        ),
        palette,
      ],
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: surface,
      dividerColor: border,
      iconTheme: IconThemeData(color: ink),
      textTheme: base.textTheme.apply(
        fontFamily: 'Gilroy',
        bodyColor: ink,
        displayColor: ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        isDense: true,
        filled: true,
        fillColor: surface,
        labelStyle: text(13, FontWeight.w600, color: secondary),
        hintStyle: text(14, FontWeight.w500, color: secondary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 11,
          vertical: 13,
        ),
        enabledBorder: outline(border),
        border: outline(border),
        focusedBorder: outline(accent),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 48),
          foregroundColor: deep,
          backgroundColor: mint,
          disabledBackgroundColor: inset,
          disabledForegroundColor: secondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bubble ? 24 : 8),
          ),
          textStyle: text(15, FontWeight.w800),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(44, 48),
          foregroundColor: ink,
          backgroundColor: surface,
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(bubble ? 24 : 8),
          ),
          textStyle: text(15, FontWeight.w800),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accent),
      ),
    );
  }
}

class PostIcon extends StatelessWidget {
  const PostIcon(this.name, {super.key, this.size = 20, this.color});
  final String name;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tint = color ?? PostDesign(context).accent;
    if (name == 'plus') return Icon(Icons.add_rounded, color: tint, size: size);
    return SvgPicture.asset(
      'assets/images/2a_post/$name.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(tint, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}

class PostModeSwitch extends StatelessWidget {
  const PostModeSwitch({
    super.key,
    required this.post,
    required this.onTap,
    this.sideMenuLogo,
  });
  final bool post;
  final VoidCallback onTap;
  final Widget? sideMenuLogo;
  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final cargo = CargoDesign(context);
    final ink = post ? d.ink : cargo.ink;
    final radius = BorderRadius.circular(d.bubble ? (d.wide ? 18 : 22) : 8);
    final cargoName = cargoModeName(context);
    final current = post ? postModeName : cargoName;
    final target = post ? cargoName : postModeName;
    final label = tr(
      context,
      ru: '$current, переключиться на $target',
      en: '$current, switch to $target',
      be: '$current, пераключыцца на $target',
      zh: '$current，切换到$target',
    );
    Widget button(Widget child) => Semantics(
      label: label,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: child,
    );
    if (sideMenuLogo case final logo?) {
      return button(
        Tooltip(
          message: label,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: radius,
              onTap: onTap,
              child: _SideMenuModeLabel(logo: logo, title: current, post: post),
            ),
          ),
        ),
      );
    }
    final brand =
        cargo.palette != null || cargo.accent != const Color(0xffff6b35)
        ? cargo.accent
        : d.bubble
        ? const Color(0xffb64521)
        : const Color(0xffb73f1a);
    return button(
      SizedBox(
        width: post && MediaQuery.sizeOf(context).width <= 320 ? 136 : 148,
        height: 44,
        child: Material(
          color: post ? d.surface : cargo.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: post ? d.border : cargo.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.only(left: 7, right: 13),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: post ? d.mint : brand,
                      borderRadius: BorderRadius.circular(d.bubble ? 15 : 7),
                    ),
                    child: PostIcon(
                      post ? 'box' : 'truck',
                      color: post ? d.deep : cargo.onAccent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Text(
                        current,
                        style: d.text(
                          14.8,
                          FontWeight.w800,
                          color: ink,
                          height: 18 / 14.8,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  PostIcon('swap', size: 18, color: post ? d.accent : brand),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PostHeader extends ConsumerWidget {
  const PostHeader({super.key, required this.onCargo});
  final VoidCallback? onCargo;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = PostDesign(context);
    return Padding(
      padding: d.wide
          ? EdgeInsets.symmetric(horizontal: d.gutter)
          : const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (onCargo case final switchToCargo?)
            Flexible(child: PostModeSwitch(post: true, onTap: switchToCargo))
          else
            const Spacer(),
          const SizedBox(width: 8),
          Semantics(
            label: tr(context, ru: 'Уведомления', zh: '通知'),
            button: true,
            child: Material(
              color: d.surface,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
                side: BorderSide(color: d.border),
              ),
              child: InkWell(
                onTap: () {
                  final code = ref.read(activeClientCodeProvider);
                  if (code != null) {
                    showClientNotifications(context, clientCode: code);
                  }
                },
                child: SizedBox.square(
                  dimension: 44,
                  child: Center(child: PostIcon('bell', color: d.ink)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void navigatePostTab(BuildContext context, PostTab next) {
  final router = GoRouter.maybeOf(context);
  if (router == null) {
    Navigator.maybePop(context);
    return;
  }
  void open() {
    Navigator.of(
      context,
    ).popUntil((route) => route.isFirst || route.settings is Page);
    router.go(switch (next) {
      PostTab.shop => '/shop?delivery=post',
      PostTab.support => '/post/support',
      PostTab.profile => '/post/passport',
      _ => Uri(path: '/post', queryParameters: {'tab': next.name}).toString(),
    });
  }

  if (next == PostTab.shop) {
    PostModeTransition.toShop(context, open);
  } else {
    open();
  }
}

class PostPage extends StatelessWidget {
  const PostPage({
    super.key,
    required this.child,
    this.bottomNavigationBar,
    this.tab = PostTab.home,
    this.onSelect,
    this.onCargo,
    this.root = false,
    this.navigation = true,
    this.loadingNavigation = false,
  });
  final Widget child;
  final Widget? bottomNavigationBar;
  final PostTab tab;
  final ValueChanged<PostTab>? onSelect;
  final VoidCallback? onCargo;
  final bool root, navigation, loadingNavigation;

  void _navigate(BuildContext context, PostTab next) {
    if (next == tab && (tab == PostTab.profile || tab == PostTab.support)) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    if (onSelect != null) {
      onSelect!(next);
      return;
    }
    navigatePostTab(context, next);
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final showRail = d.wide && (navigation || loadingNavigation);
    final switchToCargo = onCargo ?? () => PostModeTransition.toCargo(context);
    // Without a rail (e.g. after an access error), keep the return action.
    final header = PostHeader(
      onCargo: showRail && d.desktop ? null : switchToCargo,
    );
    return Theme(
      data: d.theme,
      child: Scaffold(
        backgroundColor: d.background,
        bottomNavigationBar: d.wide ? null : bottomNavigationBar,
        body: SafeArea(
          bottom: d.wide || (!root && bottomNavigationBar == null),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showRail)
                _PostRail(
                  tab: tab,
                  onCargo: switchToCargo,
                  onSelect: navigation
                      ? (next) => _navigate(context, next)
                      : null,
                ),
              // The same content subtree stays mounted across breakpoints.
              Expanded(
                key: const ValueKey('post.content'),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: d.wide ? double.infinity : 680,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (d.wide)
                          Container(
                            height: 79,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(color: d.border),
                              ),
                            ),
                            child: header,
                          )
                        else
                          header,
                        Expanded(
                          child: Padding(
                            padding: d.wide
                                ? EdgeInsets.all(d.gutter)
                                : EdgeInsets.only(top: root ? 0 : 13),
                            child: child,
                          ),
                        ),
                      ],
                    ),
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
