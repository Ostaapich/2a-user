import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:phone_form_field/phone_form_field.dart';

import '../../../app/theme/web_cjk_font.dart';
import '../../../core/ui/agent_palette.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'auth_pixso_icons.dart';

class AuthPalette {
  const AuthPalette(this.dark, [this.agent, this.bubble = false]);
  factory AuthPalette.of(BuildContext context) => AuthPalette(
    Theme.of(context).brightness == Brightness.dark,
    AgentPalette.of(context),
    AppInterfaceStyle.isBubble(context),
  );

  final bool dark;
  final AgentPalette? agent;
  final bool bubble;
  Color get background =>
      agent?.background ??
      (dark ? const Color(0xff1a1917) : const Color(0xfff1efe9));
  Color get surface =>
      agent?.surface ??
      (dark ? const Color(0xff262420) : const Color(0xfffffdfa));
  Color get inset =>
      agent?.inset ??
      (dark ? const Color(0xff2d2a25) : const Color(0xfff5f2eb));
  Color get border =>
      agent?.border ??
      (dark ? const Color(0xff565146) : const Color(0xffcec9bb));
  Color get ink =>
      agent?.ink ?? (dark ? const Color(0xfff7f3ec) : const Color(0xff292822));
  Color get muted =>
      agent?.secondary ??
      (dark ? const Color(0xffcfc7bb) : const Color(0xff555348));
  static const primary = Color(0xffff6b35);
  Color get accent => agent?.primary ?? primary;
  Color get accentInk => agent?.foregroundOn(surface) ?? accent;
  Color get onAccent =>
      bubble ? agent?.onPrimary ?? Colors.white : Colors.white;
  Color get subdued => agent?.muted ?? inset;
  double get fieldRadius => bubble ? 24 : 11;
}

enum AuthTone {
  info(0xffe1effb, 0xff225c98, 0xff233747, 0xffa3d3ff),
  success(0xffdef1e5, 0xff206148, 0xff243a31, 0xff92d9b3),
  warning(0xfffff0d1, 0xff815000, 0xff423522, 0xffffd18d),
  error(0xfffbe6e3, 0xffa22922, 0xff4a2c28, 0xffffb3ac),
  neutral(0xfff5f2eb, 0xff292822, 0xff2d2a25, 0xfff7f3ec);

  const AuthTone(this.lightFill, this.lightInk, this.darkFill, this.darkInk);
  final int lightFill;
  final int lightInk;
  final int darkFill;
  final int darkInk;
  Color fill(AuthPalette palette) => this == neutral
      ? palette.inset
      : Color(palette.dark ? darkFill : lightFill);
  Color ink(AuthPalette palette) =>
      this == neutral ? palette.ink : Color(palette.dark ? darkInk : lightInk);
}

TextStyle authText(
  BuildContext context,
  double size,
  double line, {
  FontWeight weight = FontWeight.w800,
  Color? color,
}) => TextStyle(
  fontFamily: 'Gilroy',
  fontFamilyFallback: webCjkFallback,
  fontSize: size,
  height: line / size,
  color: color ?? AuthPalette.of(context).ink,
  fontWeight: weight,
);

class AuthGlyph extends StatelessWidget {
  const AuthGlyph(this.name, {super.key, this.size = 17, this.color});
  final String name;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.string(
      authPixsoIcons[name]!,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(
        color ?? AuthPalette.of(context).ink,
        BlendMode.srcIn,
      ),
    );
  }
}

class AuthPage extends StatelessWidget {
  const AuthPage({super.key, required this.children, this.top = 36});
  final List<Widget> children;
  final double top;

  @override
  Widget build(BuildContext context) {
    final bottom = math.max(30.0, MediaQuery.paddingOf(context).bottom + 12);
    return Scaffold(
      backgroundColor: AuthPalette.of(context).background,
      body: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, top, 16, bottom),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}

class AuthCard extends StatelessWidget {
  const AuthCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(13),
    this.borderOnForeground = true,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool borderOnForeground;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final radius = BorderRadius.circular(palette.bubble ? 28 : 15);
    final card = Material(
      color: palette.surface,
      borderOnForeground: borderOnForeground,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: palette.border),
      ),
      child: Padding(padding: padding, child: child),
    );
    return CargoDesign(context).withCardShadow(card, radius: 28);
  }
}

class AuthBadge extends StatelessWidget {
  const AuthBadge(
    this.icon, {
    super.key,
    this.size = 42,
    this.iconSize = 23,
    this.radius = 12,
    this.fill,
    this.color,
  });
  final String icon;
  final double size;
  final double iconSize;
  final double radius;
  final Color? fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill ?? palette.accent,
        borderRadius: BorderRadius.circular(palette.bubble ? size / 2 : radius),
      ),
      child: AuthGlyph(icon, size: iconSize, color: color ?? palette.onAccent),
    );
  }
}

class AuthHeading extends StatelessWidget {
  const AuthHeading({
    super.key,
    required this.title,
    required this.icon,
    this.onBack,
  });
  final String title;
  final String icon;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return Row(
      children: [
        if (onBack != null) ...[
          SizedBox.square(
            dimension: 44,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              onPressed: onBack,
              padding: EdgeInsets.zero,
              style: IconButton.styleFrom(
                backgroundColor: palette.surface,
                side: BorderSide(color: palette.border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(palette.bubble ? 22 : 12),
                ),
              ),
              icon: const AuthGlyph('back', size: 18),
            ),
          ),
          const SizedBox(width: 8),
        ],
        AuthBadge(icon),
        const SizedBox(width: 8),
        Expanded(child: Text(title, style: authText(context, 22, 27))),
      ],
    );
  }
}

class AuthSteps extends StatelessWidget {
  const AuthSteps({super.key, required this.labels, required this.current});
  final List<String> labels;
  final int current;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9.5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: List.generate(labels.length, (i) {
          final active = i == current;
          return Expanded(
            child: Semantics(
              selected: active,
              child: palette.bubble
                  ? Container(
                      constraints: const BoxConstraints(minHeight: 30),
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: active
                            ? palette.accent
                            : (i < current ? palette.subdued : palette.surface),
                        borderRadius: BorderRadius.circular(15),
                        border: i > current
                            ? Border.all(color: palette.border)
                            : null,
                      ),
                      child: Text(
                        labels[i],
                        textAlign: TextAlign.center,
                        style: authText(
                          context,
                          12,
                          16,
                          weight: active ? FontWeight.w800 : FontWeight.w700,
                          color: active
                              ? palette.onAccent
                              : (i < current ? palette.ink : palette.muted),
                        ),
                      ),
                    )
                  : Column(
                      spacing: 4,
                      children: [
                        Container(
                          height: 3,
                          decoration: BoxDecoration(
                            color: active
                                ? palette.accent
                                : (i < current ? palette.ink : palette.border),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Text(
                          labels[i],
                          textAlign: TextAlign.center,
                          style: authText(
                            context,
                            12,
                            16,
                            weight: active ? FontWeight.w800 : FontWeight.w700,
                            color: active ? palette.ink : palette.muted,
                          ),
                        ),
                      ],
                    ),
            ),
          );
        }),
      ),
    );
  }
}

enum AuthButtonKind { primary, outline, text }

class AuthButton extends StatelessWidget {
  const AuthButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.kind = AuthButtonKind.primary,
    this.height = 52,
    this.fontSize = 15,
    this.busy = false,
    this.outlineFill,
  });
  final String label;
  final VoidCallback? onPressed;
  final String? icon;
  final AuthButtonKind kind;
  final double height;
  final double fontSize;
  final bool busy;
  final Color? outlineFill;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final enabled = onPressed != null && !busy;
    final color = !enabled
        ? palette.muted
        : switch (kind) {
            AuthButtonKind.primary => palette.onAccent,
            AuthButtonKind.text when palette.bubble => palette.accentInk,
            _ => palette.ink,
          };
    return TextButton(
      onPressed: busy ? null : onPressed,
      style: ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, height)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.standard,
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        ),
        backgroundColor: WidgetStatePropertyAll(switch (kind) {
          AuthButtonKind.primary =>
            onPressed == null || busy ? palette.inset : palette.accent,
          AuthButtonKind.outline => outlineFill ?? palette.surface,
          AuthButtonKind.text => Colors.transparent,
        }),
        foregroundColor: WidgetStatePropertyAll(color),
        side: WidgetStatePropertyAll(
          kind == AuthButtonKind.outline
              ? BorderSide(color: palette.border)
              : BorderSide.none,
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
              palette.bubble ? height / 2 : 12,
            ),
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 8,
        children: [
          if (busy)
            SizedBox.square(
              dimension: 15,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.accentInk,
              ),
            )
          else if (icon != null)
            AuthGlyph(icon!, size: 18, color: color),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: authText(
                context,
                fontSize,
                height <= 42 ? 18 : 20,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration authDecoration(
  BuildContext context, {
  String? hint,
  bool invalid = false,
}) {
  final palette = AuthPalette.of(context);
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(palette.fieldRadius),
    borderSide: BorderSide(color: color),
  );
  final idle = invalid
      ? AuthTone.error.ink(palette)
      : (palette.bubble ? CargoDesign(context).inputBorder : palette.border);
  return InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: authText(
      context,
      14,
      19,
      color: palette.muted,
      weight: FontWeight.w600,
    ),
    filled: true,
    fillColor: palette.bubble ? palette.inset : palette.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 14),
    border: border(idle),
    enabledBorder: border(idle),
    disabledBorder: border(idle),
    focusedBorder: border(invalid ? idle : palette.accentInk),
  );
}

class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    this.icon,
    this.error,
    this.obscure = false,
    this.onShow,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.action = TextInputAction.next,
    this.autofillHints,
    this.readOnly = false,
    this.enabled = true,
    this.focusNode,
  });

  final TextEditingController controller;
  final String label;
  final String hint;
  final String? icon;
  final String? error;
  final bool obscure;
  final VoidCallback? onShow;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final TextInputAction action;
  final List<String>? autofillHints;
  final bool readOnly;
  final bool enabled;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final prefix = icon == null ? null : AuthGlyph(icon!, color: palette.muted);
    return AuthFieldGroup(
      label: label,
      error: error,
      child: Semantics(
        label: label,
        child: TextField(
          controller: controller,
          readOnly: readOnly,
          enabled: enabled,
          focusNode: focusNode,
          obscureText: obscure,
          keyboardType: keyboardType,
          textInputAction: action,
          autocorrect: false,
          enableSuggestions: onShow == null,
          autofillHints: autofillHints,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: authText(context, 14, 19, weight: FontWeight.w600),
          decoration:
              authDecoration(
                context,
                hint: hint,
                invalid: error != null,
              ).copyWith(
                prefixIconConstraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 48,
                ),
                prefixIcon: prefix == null
                    ? null
                    : Center(
                        widthFactor: 1,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: prefix,
                        ),
                      ),
                suffixIconConstraints: const BoxConstraints(
                  minWidth: 42,
                  minHeight: 48,
                ),
                suffixIcon: onShow == null
                    ? null
                    : IconButton(
                        tooltip: obscure
                            ? tr(context, ru: 'Показать пароль', zh: '显示密码')
                            : tr(context, ru: 'Скрыть пароль', zh: '隐藏密码'),
                        padding: EdgeInsets.zero,
                        onPressed: onShow,
                        icon: obscure
                            ? const AuthGlyph('eye', size: 18)
                            : const Icon(
                                Icons.visibility_off_outlined,
                                size: 18,
                              ),
                      ),
              ),
        ),
      ),
    );
  }
}

class AuthFieldGroup extends StatelessWidget {
  const AuthFieldGroup({
    super.key,
    required this.label,
    required this.child,
    this.error,
  });
  final String label;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: authText(context, 13, 17, weight: FontWeight.w700)),
      const SizedBox(height: 5),
      child,
      if (error != null) ...[
        const SizedBox(height: 5),
        Semantics(
          liveRegion: true,
          child: Text(
            error!,
            style: authText(
              context,
              12,
              16,
              weight: FontWeight.w700,
              color: AuthTone.error.ink(AuthPalette.of(context)),
            ),
          ),
        ),
      ],
    ],
  );
}

class AuthNotice extends StatelessWidget {
  const AuthNotice(
    this.title, {
    super.key,
    this.detail,
    this.tone = AuthTone.info,
    this.icon = 'phone',
  });
  final String title;
  final String? detail;
  final AuthTone tone;
  final String icon;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final ink = tone.ink(palette);
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: tone.fill(palette),
          borderRadius: BorderRadius.circular(palette.bubble ? 20 : 12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            AuthBadge(
              icon,
              size: 31,
              iconSize: 20,
              radius: 9,
              fill: palette.surface,
              color: ink,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(title, style: authText(context, 15, 19, color: ink)),
                  if (detail != null)
                    Text(
                      detail!,
                      style: authText(
                        context,
                        13,
                        18,
                        color: palette.muted,
                        weight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<T?> showAuthSheet<T>(BuildContext context, WidgetBuilder builder) {
  final palette = AuthPalette.of(context);
  return showBlurredModalBottomSheet<T>(
    context: context,
    backgroundColor: palette.surface,
    barrierColor: palette.bubble
        ? (palette.dark ? const Color(0x8c01020c) : const Color(0x54151f33))
        : const Color(0x54171611),
    mobileBorderRadius: BorderRadius.vertical(
      top: Radius.circular(palette.bubble ? 32 : 28),
    ),
    useRootNavigator: true,
    isScrollControlled: true,
    builder: builder,
  );
}

class AuthSheet extends StatelessWidget {
  const AuthSheet({
    super.key,
    required this.title,
    required this.body,
    this.footer,
    this.icon,
    this.bodyMaxHeight,
  });
  final String title;
  final Widget body;
  final Widget? footer;
  final String? icon;
  final double? bodyMaxHeight;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 22),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 11, 16, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 5,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
            ),
            const SizedBox(height: 13),
            if (icon == null)
              Text(title, style: authText(context, 24, 29))
            else
              Row(
                spacing: 9,
                children: [
                  AuthBadge(icon!, size: 36, iconSize: 20, radius: 9),
                  Expanded(
                    child: Text(title, style: authText(context, 22, 28)),
                  ),
                ],
              ),
            const SizedBox(height: 13),
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: bodyMaxHeight ?? double.infinity,
                ),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: body,
                ),
              ),
            ),
            if (footer != null) ...[const SizedBox(height: 13), footer!],
          ],
        ),
      ),
    );
  }
}

class AuthPhoneField extends StatelessWidget {
  const AuthPhoneField({
    super.key,
    required this.controller,
    this.error,
    this.enabled = true,
    this.onChanged,
  });

  final PhoneController controller;
  final String? error;
  final bool enabled;
  final ValueChanged<PhoneNumber>? onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final label = tr(context, ru: 'Телефон', zh: '手机号码');
    return AuthFieldGroup(
      label: label,
      error: error,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final number = controller.value;
          final code = '+${number.countryCode}';
          Future<void> selectCountry() async {
            final selected = await showAuthSheet<IsoCode>(
              context,
              (_) => _AuthCountries(number.isoCode),
            );
            if (!context.mounted ||
                selected == null ||
                selected == number.isoCode) {
              return;
            }
            controller.changeCountry(selected);
            onChanged?.call(controller.value);
          }

          return Stack(
            alignment: Alignment.centerLeft,
            children: [
              Semantics(
                label: label,
                child: PhoneFormField(
                  controller: controller,
                  enabled: enabled,
                  onChanged: onChanged,
                  isCountrySelectionEnabled: false,
                  isCountryButtonPersistent: true,
                  textInputAction: TextInputAction.done,
                  style: authText(context, 14, 19, weight: FontWeight.w600),
                  decoration:
                      authDecoration(
                        context,
                        hint: '••• •••-••-••',
                        invalid: error != null,
                      ).copyWith(
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 74,
                          minHeight: 48,
                        ),
                        contentPadding: const EdgeInsets.fromLTRB(
                          9,
                          14,
                          11,
                          14,
                        ),
                      ),
                  countryButtonStyle: const CountryButtonStyle(
                    padding: EdgeInsets.zero,
                    showFlag: false,
                    showDialCode: false,
                    showIsoCode: false,
                    showDropdownIcon: false,
                  ),
                ),
              ),
              SizedBox(
                width: 74,
                height: 46,
                child: Row(
                  children: [
                    Expanded(
                      child: Tooltip(
                        message: tr(context, ru: 'Код страны', zh: '国家区号'),
                        child: InkWell(
                          onTap: enabled ? selectCountry : null,
                          borderRadius: BorderRadius.horizontal(
                            left: Radius.circular(palette.fieldRadius),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            spacing: 3,
                            children: [
                              const AuthGlyph('globe', size: 15),
                              Text(code, style: authText(context, 13, 18)),
                              const AuthGlyph('down', size: 12),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Container(width: 1, height: 21, color: palette.border),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _AuthCountries extends StatefulWidget {
  const _AuthCountries(this.selected);
  final IsoCode selected;

  @override
  State<_AuthCountries> createState() => _AuthCountriesState();
}

class _AuthCountriesState extends State<_AuthCountries> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    const favorites = [IsoCode.RU, IsoCode.KZ, IsoCode.BY, IsoCode.CN];
    final countries = [
      ...favorites,
      ...IsoCode.values.where((code) => !favorites.contains(code)),
    ];
    String countryName(IsoCode code) => switch (code) {
      IsoCode.RU => tr(context, ru: 'Россия', zh: '俄罗斯'),
      IsoCode.KZ => tr(context, ru: 'Казахстан', zh: '哈萨克斯坦'),
      IsoCode.BY => tr(context, ru: 'Беларусь', zh: '白俄罗斯'),
      IsoCode.CN => tr(context, ru: 'Китай', zh: '中国'),
      IsoCode.KG => tr(context, ru: 'Кыргызстан', zh: '吉尔吉斯斯坦'),
      IsoCode.UZ => tr(context, ru: 'Узбекистан', zh: '乌兹别克斯坦'),
      _ => code.name,
    };
    final query = _search.text.trim().toLowerCase();
    final filtered = countries.where((code) {
      final name = countryName(code);
      return name.toLowerCase().contains(query) ||
          '+${PhoneNumber(isoCode: code, nsn: '').countryCode}'.contains(
            query,
          ) ||
          code.name.toLowerCase().contains(query);
    }).toList();
    return AuthSheet(
      title: tr(context, ru: 'Код страны', zh: '国家区号'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            style: authText(context, 14, 19, weight: FontWeight.w600),
            decoration:
                authDecoration(
                  context,
                  hint: tr(context, ru: 'Страна или код', zh: '国家或区号'),
                ).copyWith(
                  prefixIcon: const Center(
                    widthFactor: 1,
                    child: AuthGlyph('search', size: 18),
                  ),
                ),
          ),
          if (filtered.isEmpty)
            Text(
              tr(context, ru: 'Страна не найдена', zh: '未找到国家'),
              style: authText(context, 14, 19),
            )
          else
            AuthCard(
              padding: EdgeInsets.zero,
              child: SizedBox(
                height: math.min(filtered.length * 52.0, 208),
                child: ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 1, thickness: 1, color: palette.border),
                  itemBuilder: (context, index) {
                    final code = filtered[index];
                    return InkWell(
                      onTap: () => Navigator.pop(context, code),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 51),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          child: Row(
                            spacing: 10,
                            children: [
                              AuthBadge(
                                code == widget.selected ? 'check' : 'globe',
                                size: 33,
                                iconSize: 20,
                                radius: 9,
                                fill: palette.inset,
                                color: palette.ink,
                              ),
                              Expanded(
                                child: Text(
                                  countryName(code),
                                  style: authText(context, 15, 19),
                                ),
                              ),
                              Text(
                                '+${PhoneNumber(isoCode: code, nsn: '').countryCode}',
                                style: authText(context, 14, 19),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String authMaskedPhone(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  if (digits.length < 7) return '•••';
  if (digits.startsWith('7') && digits.length == 11) {
    return '+7 ${digits.substring(1, 4)} •••-••-${digits.substring(9)}';
  }
  return '+${digits.substring(0, 2)} •••• ${digits.substring(digits.length - 2)}';
}

String authCallSource(String number) {
  final digits = number.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 11 && digits.startsWith('7')) {
    return '+7 ${digits.substring(1, 4)} ${digits.substring(4, 7)}-${digits.substring(7, 9)}-${digits.substring(9)}';
  }
  return number.startsWith('+') ? number : '+$number';
}

class AuthCallCard extends StatelessWidget {
  const AuthCallCard({
    super.key,
    required this.callNumber,
    required this.sourceNumber,
    required this.seconds,
    required this.onCall,
    required this.onVerify,
    required this.checking,
    this.notice,
  });

  final String callNumber;
  final String sourceNumber;
  final int seconds;
  final VoidCallback onCall;
  final VoidCallback onVerify;
  final bool checking;
  final String? notice;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    final countdown =
        '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';
    return AuthCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 9,
        children: [
          Row(
            spacing: 10,
            children: [
              AuthBadge(
                'phone',
                size: 34,
                iconSize: 20,
                radius: 9,
                fill: palette.inset,
                color: palette.ink,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr(context, ru: 'Номер для звонка', zh: '拨打此号码'),
                      style: authText(
                        context,
                        12,
                        16,
                        weight: FontWeight.w600,
                        color: palette.muted,
                      ),
                    ),
                    Text(callNumber, style: authText(context, 20, 25)),
                  ],
                ),
              ),
              Text(
                countdown,
                style: authText(
                  context,
                  14,
                  18,
                  color: AuthTone.warning.ink(palette),
                ),
              ),
            ],
          ),
          Divider(height: 1, thickness: 1, color: palette.border),
          Text(
            tr(
              context,
              ru: 'Позвоните с номера $sourceNumber. Бесплатный звонок сбросится автоматически.',
              en: 'Call $sourceNumber. A free call will be dropped automatically.',
              be: 'Патэлефануйце з нумара $sourceNumber. Бясплатны званок скінуцца аўтаматычна.',
              zh: '请用 $sourceNumber 拨打。电话免费，会自动挂断。',
            ),
            style: authText(
              context,
              13,
              18,
              weight: FontWeight.w600,
              color: palette.muted,
            ),
          ),
          if (notice != null)
            Text(
              notice!,
              style: authText(
                context,
                13,
                18,
                color: AuthTone.warning.ink(palette),
              ),
            ),
          AuthButton(
            tr(context, ru: 'Позвонить', zh: '拨打'),
            icon: 'phone',
            onPressed: onCall,
          ),
          AuthButton(
            checking
                ? tr(context, ru: 'Проверяем звонок…', zh: '正在验证通话…')
                : tr(context, ru: 'Я позвонил', zh: '我已拨打'),
            kind: AuthButtonKind.outline,
            icon: 'check',
            busy: checking,
            onPressed: onVerify,
          ),
        ],
      ),
    );
  }
}

class AuthDatumCard extends StatelessWidget {
  const AuthDatumCard({super.key, required this.values});
  final List<({String label, String value, String icon})> values;

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return AuthCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < values.length; i++) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: palette.border),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                spacing: 10,
                children: [
                  AuthBadge(
                    values[i].icon,
                    size: 33,
                    iconSize: 20,
                    radius: 9,
                    fill: palette.inset,
                    color: palette.ink,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          values[i].label,
                          style: authText(
                            context,
                            12,
                            16,
                            weight: FontWeight.w600,
                            color: palette.muted,
                          ),
                        ),
                        Text(values[i].value, style: authText(context, 15, 19)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
