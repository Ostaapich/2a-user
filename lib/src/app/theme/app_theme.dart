import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/ui/agent_palette.dart';
import '../../core/ui/app_colors.dart';
import '../../core/ui/app_input_decoration.dart';
import '../../core/ui/app_interface_style.dart';
import '../../core/ui/bubble_agent_palette.dart';
import 'web_cjk_font.dart';

class AppTheme {
  const AppTheme._();

  static const _cupertinoText = TextStyle(
    fontFamily: 'Gilroy',
    fontFamilyFallback: webCjkFallback,
  );

  // Button styles replace the inherited label style, including its fallback.
  static const _buttonText = WidgetStatePropertyAll(
    TextStyle(
      fontFamily: 'Gilroy',
      fontFamilyFallback: webCjkFallback,
      fontWeight: FontWeight.w600,
      fontSize: 15,
    ),
  );

  /// Создать тему со статическими цветами (дефолт)
  static ThemeData light() {
    return lightWithColors(BrandColors.defaultColors);
  }

  /// Создать тему с динамическими цветами бренда
  static ThemeData lightWithColors(
    BrandColors brand, {
    AppInterfaceStyle style = AppInterfaceStyle.strict,
  }) => _withColors(brand, Brightness.light, style);

  static ThemeData darkWithColors(
    BrandColors brand, {
    AppInterfaceStyle style = AppInterfaceStyle.strict,
  }) => _withColors(brand, Brightness.dark, style);

  static ThemeData withPalette(
    AgentPalette palette, {
    required Brightness brightness,
    required AppInterfaceStyle style,
  }) => _withColors(
    BrandColors.fromPalette(palette),
    brightness,
    style,
    paletteOverride: palette,
  );

  static ThemeData _withColors(
    BrandColors legacy,
    Brightness brightness,
    AppInterfaceStyle style, {
    AgentPalette? paletteOverride,
  }) {
    final bubble = style == AppInterfaceStyle.bubble;
    final palette =
        paletteOverride ??
        (bubble
            ? bubbleAgentPalette(legacy, brightness)
            : AgentPalette.forPreset(legacy.themePreset, brightness));
    final inputRadius = bubble ? 18.0 : kAppInputRadius;
    final buttonShape = bubble
        ? const StadiumBorder()
        : RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
    final brand = palette == null ? legacy : BrandColors.fromPalette(palette);
    final dark = brightness == Brightness.dark;
    final surface =
        palette?.surface ?? (dark ? const Color(0xFF262420) : Colors.white);
    final ink =
        palette?.ink ??
        (dark ? const Color(0xFFF7F3EC) : AppColors.textPrimary);
    final secondary =
        palette?.secondary ??
        (dark ? const Color(0xFFCEC9BB) : AppColors.textSecondary);
    final border =
        palette?.border ??
        (dark ? const Color(0xFF565146) : Colors.white.withValues(alpha: 0.70));
    final accentInk = palette?.foregroundOn(surface) ?? brand.primary;
    final inputBorderColor = palette?.inputBorder ?? border;
    final secondaryInk = bubble
        ? (ThemeData.estimateBrightnessForColor(brand.primaryLight) ==
                  Brightness.dark
              ? Colors.white
              : const Color(0xFF151F33))
        : palette?.onPrimary;
    final base = ThemeData(
      useMaterial3: true,
      fontFamily: 'Gilroy',
      fontFamilyFallback: webCjkFallback,
      extensions: [if (palette != null) palette, AppInterfaceTheme(style)],
      colorScheme:
          ColorScheme.fromSeed(
            seedColor: brand.primary,
            brightness: brightness,
          ).copyWith(
            primary: brand.primary,
            secondary: brand.primaryLight,
            onPrimary: palette?.onPrimary,
            onSecondary: secondaryInk,
            surface: palette != null || dark ? surface : null,
            surfaceContainerLowest: palette?.background,
            surfaceContainerLow: palette?.inset,
            surfaceContainer: palette?.inset,
            surfaceContainerHigh: palette?.muted,
            surfaceContainerHighest: palette?.muted,
            onSurface: palette != null || dark ? ink : null,
            onSurfaceVariant: palette != null || dark ? secondary : null,
            outline: palette != null || dark ? border : null,
            outlineVariant: palette?.border,
          ),
    );

    return base.copyWith(
      scaffoldBackgroundColor: palette?.background ?? Colors.transparent,
      textTheme: base.textTheme.apply(
        fontFamily: 'Gilroy',
        bodyColor: palette?.ink,
        displayColor: palette?.ink,
      ),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'Gilroy'),
      dialogTheme: palette == null
          ? null
          : DialogThemeData(
              backgroundColor: surface,
              surfaceTintColor: Colors.transparent,
            ),
      bottomSheetTheme: palette == null
          ? null
          : BottomSheetThemeData(
              backgroundColor: surface,
              modalBackgroundColor: surface,
              surfaceTintColor: Colors.transparent,
              dragHandleColor: border,
              shape: bubble
                  ? const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(29),
                      ),
                    )
                  : null,
            ),
      popupMenuTheme: palette == null
          ? null
          : PopupMenuThemeData(
              color: surface,
              surfaceTintColor: Colors.transparent,
            ),
      progressIndicatorTheme: palette == null
          ? null
          : ProgressIndicatorThemeData(color: accentInk),
      textSelectionTheme: palette == null
          ? null
          : TextSelectionThemeData(
              cursorColor: accentInk,
              selectionHandleColor: accentInk,
              selectionColor: accentInk.withValues(alpha: .24),
            ),
      cupertinoOverrideTheme: CupertinoThemeData(
        primaryColor: palette == null ? null : accentInk,
        barBackgroundColor: palette?.surface,
        scaffoldBackgroundColor: palette?.background,
        textTheme: const CupertinoTextThemeData(
          textStyle: _cupertinoText,
          actionTextStyle: _cupertinoText,
          navTitleTextStyle: _cupertinoText,
          navLargeTitleTextStyle: _cupertinoText,
          pickerTextStyle: _cupertinoText,
          dateTimePickerTextStyle: _cupertinoText,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        indicatorColor: brand.primary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontFamily: 'Gilroy',
            fontFamilyFallback: webCjkFallback,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? accentInk : secondary,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: isSelected ? accentInk : secondary,
          );
        }),
      ),
      cardTheme: CardThemeData(
        color:
            palette?.surface ??
            (dark ? surface : Colors.white.withValues(alpha: 0.72)),
        surfaceTintColor: Colors.transparent,
        elevation: bubble ? 4 : 0,
        shadowColor: bubble ? Color(dark ? 0x5701020C : 0x1D152246) : null,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(bubble ? 24 : 20),
          side: BorderSide(
            color:
                palette?.border ??
                (dark ? border : Colors.white.withValues(alpha: 0.45)),
            width: 0.8,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor:
            (bubble ? palette?.inset : palette?.surface) ??
            (dark ? surface : Colors.white.withValues(alpha: 0.75)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: appInputBorder(inputBorderColor, radius: inputRadius),
        enabledBorder: appInputBorder(inputBorderColor, radius: inputRadius),
        focusedBorder: appInputBorder(
          accentInk,
          radius: inputRadius,
          width: 1.5,
        ),
        errorBorder: appInputBorder(
          const Color(0xFFE53935),
          radius: inputRadius,
        ),
        focusedErrorBorder: appInputBorder(
          const Color(0xFFE53935),
          radius: inputRadius,
          width: 1.5,
        ),
        disabledBorder: appInputBorder(
          dark ? border : Colors.white.withValues(alpha: 0.45),
          radius: inputRadius,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return brand.primary.withValues(alpha: 0.5);
            }
            if (states.contains(WidgetState.pressed)) {
              return brand.primaryDark;
            }
            if (states.contains(WidgetState.hovered)) {
              return brand.primary.withValues(alpha: 0.9);
            }
            return brand.primary;
          }),
          foregroundColor: WidgetStateProperty.all(
            palette?.onPrimary ?? Colors.white,
          ),
          shape: WidgetStateProperty.all(buttonShape),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          ),
          textStyle: _buttonText,
          elevation: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) return 0;
            return 2;
          }),
          shadowColor: WidgetStateProperty.all(
            brand.primary.withValues(alpha: 0.3),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return surface.withValues(alpha: 0.5);
            }
            if (states.contains(WidgetState.pressed)) {
              return brand.primary.withValues(alpha: 0.1);
            }
            if (states.contains(WidgetState.hovered)) {
              return brand.primary.withValues(alpha: 0.05);
            }
            return surface;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return brand.primary.withValues(alpha: 0.5);
            }
            return accentInk;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return BorderSide(
                color: brand.primary.withValues(alpha: 0.3),
                width: 1.5,
              );
            }
            return BorderSide(color: accentInk, width: 1.5);
          }),
          shape: WidgetStateProperty.all(buttonShape),
          padding: WidgetStateProperty.all(
            const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          ),
          textStyle: _buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return brand.primary.withValues(alpha: 0.5);
            }
            return accentInk;
          }),
          textStyle: _buttonText,
          shape: WidgetStateProperty.all(buttonShape),
        ),
      ),
    );
  }
}
