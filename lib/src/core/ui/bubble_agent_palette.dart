import 'package:flutter/material.dart';

import 'agent_palette.dart';
import 'app_colors.dart';

/// Colour roles sampled from the Bubble agent frames in Pixso.
AgentPalette bubbleAgentPalette(BrandColors brand, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  if (brand.themePreset == 6) {
    // Navy / Orange / Blue — Pixso 32:204098 and 32:204305.
    return AgentPalette(
      background: Color(dark ? 0xFF08172B : 0xFFEAF2FF),
      surface: Color(dark ? 0xFF122B4D : 0xFFFFFFFF),
      border: Color(dark ? 0xFF37567D : 0xFFCFDDF0),
      divider: Color(dark ? 0xFF345271 : 0xFFD4E1F2),
      inputBorder: Color(dark ? 0xFF72839B : 0xFF818C9D),
      ink: Color(dark ? 0xFFF6F9FF : 0xFF0B1F3B),
      secondary: Color(dark ? 0xFFB8CBE5 : 0xFF425873),
      inset: Color(dark ? 0xFF1B3456 : 0xFFEFF5FF),
      muted: Color(dark ? 0xFF193A64 : 0xFFE3EEFC),
      primary: const Color(0xFFC45200),
      secondaryAccent: const Color(0xFF1F4E8C),
      accentForeground: Color(dark ? 0xFF91BEF8 : 0xFF1F4E8C),
      secondaryActionForeground: Color(dark ? 0xFF91BEF8 : 0xFF1F4E8C),
      brandSurface: const Color(0xFF1F4E8C),
      decorativeAccent: const Color(0xFFFF7A00),
      notification: Color(dark ? 0xFFFF7A00 : 0xFFC45200),
      assemblyTop: Color(dark ? 0xFF314E70 : 0xFFF6F9FD),
      assemblyEnd: Color(dark ? 0xFF1B3858 : 0xFFD0DDEE),
    );
  }
  const darkInk = Color(0xFF151F33);
  final (
    primary,
    secondaryAccent,
    onPrimary,
    accentForeground,
  ) = switch (brand.themePreset) {
    1 => (
      const Color(0xFF34A872),
      const Color(0xFF34A872),
      const Color(0xFF092316),
      dark ? const Color(0xFF61C790) : const Color(0xFF176B45),
    ),
    2 => (
      const Color(0xFFEE540B),
      const Color(0xFFEE540B),
      Colors.white,
      dark ? const Color(0xFFFF9260) : const Color(0xFF9F3404),
    ),
    3 => (
      const Color(0xFF51ACE0),
      const Color(0xFF51ACE0),
      const Color(0xFF152F5F),
      dark ? const Color(0xFF76CAF7) : const Color(0xFF1B537B),
    ),
    4 => (
      const Color(0xFFFF6B35),
      const Color(0xFFFF5F02),
      Colors.white,
      dark ? const Color(0xFFFF9671) : const Color(0xFF993B18),
    ),
    5 => (
      dark ? const Color(0xFF7B70FE) : const Color(0xFF120B8F),
      const Color(0xFF120B8F),
      dark ? const Color(0xFF0A0A28) : Colors.white,
      dark ? const Color(0xFFB6ADFF) : const Color(0xFF201196),
    ),
    _ => (
      brand.primary,
      brand.primaryLight,
      ThemeData.estimateBrightnessForColor(brand.primary) == Brightness.dark
          ? Colors.white
          : darkInk,
      null,
    ),
  };
  final surface = dark ? const Color(0xFF1A2740) : Colors.white;
  final border = dark ? const Color(0xFF354761) : const Color(0xFFD5DFED);
  final ink = dark ? const Color(0xFFF5F8FF) : darkInk;
  return AgentPalette(
    background: dark ? const Color(0xFF111B2B) : const Color(0xFFEAF0F8),
    surface: surface,
    border: border,
    inputBorder: Color(dark ? 0xFF72839B : 0xFF818C9D),
    ink: ink,
    secondary: dark ? const Color(0xFFBBC9DF) : const Color(0xFF445573),
    inset: dark ? const Color(0xFF202F47) : const Color(0xFFF3F6FC),
    muted: dark ? const Color(0xFF293C56) : const Color(0xFFE5EDF9),
    primary: primary,
    secondaryAccent: secondaryAccent,
    onPrimary: onPrimary,
    accentForeground: accentForeground,
    notification: accentForeground ?? ink,
    assemblyTop: surface,
    assemblyEnd: surface,
  );
}
