import 'package:flutter/material.dart';

/// Named color roles read from the light and dark agent frames in Pixso.
@immutable
class AgentPalette extends ThemeExtension<AgentPalette> {
  const AgentPalette({
    required this.background,
    required this.surface,
    required this.border,
    required this.ink,
    required this.secondary,
    required this.inset,
    required this.muted,
    required this.primary,
    required this.secondaryAccent,
    required this.notification,
    required this.assemblyTop,
    required this.assemblyEnd,
    this.onPrimary = Colors.white,
    this.accentForeground,
    this.inputBorder,
    this.divider,
    this.brandSurface,
    this.decorativeAccent,
    this.secondaryActionForeground,
  });

  final Color background;
  final Color surface;
  final Color border;
  final Color ink;
  final Color secondary;
  final Color inset;
  final Color muted;
  final Color primary;
  final Color secondaryAccent;
  final Color notification;
  final Color assemblyTop;
  final Color assemblyEnd;

  final Color onPrimary;
  final Color? accentForeground;
  final Color? inputBorder;
  final Color? divider;
  final Color? brandSurface;
  final Color? decorativeAccent;
  final Color? secondaryActionForeground;

  /// Accent for text or line icons drawn on a neutral surface.
  Color foregroundOn(Color surface) {
    final base = surface.computeLuminance();
    for (final color in [
      if (accentForeground case final accent?) accent,
      primary,
      secondaryAccent,
      ink,
    ]) {
      final light = color.computeLuminance();
      final ratio = light >= base
          ? (light + .05) / (base + .05)
          : (base + .05) / (light + .05);
      if (ratio >= 4.5) return color;
    }
    return ink;
  }

  static AgentPalette? of(BuildContext context) =>
      Theme.of(context).extension<AgentPalette>();

  static const defaultPreset = 4;

  static int? parsePreset(Object? value) =>
      value is int && _presets.containsKey(value) ? value : null;

  static int? fromAgentData(Map<Object?, Object?> data) =>
      data.containsKey('clientThemePreset')
      ? parsePreset(data['clientThemePreset']) ?? defaultPreset
      : null;

  static AgentPalette? forPreset(int? id, Brightness brightness) {
    final entry = _presets[id];
    return brightness == Brightness.dark ? entry?.$2 : entry?.$1;
  }

  @override
  AgentPalette copyWith() => this;

  @override
  AgentPalette lerp(AgentPalette? other, double t) {
    if (other == null || identical(this, other)) return this;
    return AgentPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      border: Color.lerp(border, other.border, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      inset: Color.lerp(inset, other.inset, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      notification: Color.lerp(notification, other.notification, t)!,
      assemblyTop: Color.lerp(assemblyTop, other.assemblyTop, t)!,
      assemblyEnd: Color.lerp(assemblyEnd, other.assemblyEnd, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      accentForeground: Color.lerp(accentForeground, other.accentForeground, t),
      inputBorder: Color.lerp(inputBorder, other.inputBorder, t),
      divider: Color.lerp(divider ?? border, other.divider ?? other.border, t),
      brandSurface: Color.lerp(
        brandSurface ?? primary,
        other.brandSurface ?? other.primary,
        t,
      ),
      decorativeAccent: Color.lerp(
        decorativeAccent ?? secondaryAccent,
        other.decorativeAccent ?? other.secondaryAccent,
        t,
      ),
      secondaryActionForeground:
          secondaryActionForeground == null &&
              other.secondaryActionForeground == null
          ? null
          : Color.lerp(
              secondaryActionForeground ?? ink,
              other.secondaryActionForeground ?? other.ink,
              t,
            ),
    );
  }

  static const _presets = <int, (AgentPalette, AgentPalette)>{
    1: (
      AgentPalette(
        background: Color(0xFFE7F1EB),
        surface: Color(0xFFFCFEFC),
        border: Color(0xFFB9CDC1),
        ink: Color(0xFF152B23),
        secondary: Color(0xFF405E51),
        inset: Color(0xFFEEF4EF),
        muted: Color(0xFFDCEAE2),
        primary: Color(0xFF268B5C),
        secondaryAccent: Color(0xFF34A872),
        notification: Color(0xFF142632),
        assemblyTop: Color(0xFFEEF4EF),
        assemblyEnd: Color(0xFFB9CDC1),
      ),
      AgentPalette(
        background: Color(0xFF111C18),
        surface: Color(0xFF1B2A23),
        border: Color(0xFF40584C),
        ink: Color(0xFFEEF7F1),
        secondary: Color(0xFFB4CABC),
        inset: Color(0xFF203129),
        muted: Color(0xFF22362C),
        primary: Color(0xFF268B5C),
        secondaryAccent: Color(0xFF34A872),
        notification: Color(0xFFEDF4F7),
        assemblyTop: Color(0xFF40584C),
        assemblyEnd: Color(0xFF1B2A23),
      ),
    ),
    2: (
      AgentPalette(
        background: Color(0xFFEBEDF0),
        surface: Color(0xFFFEFEFE),
        border: Color(0xFFC3CCD5),
        ink: Color(0xFF18212B),
        secondary: Color(0xFF4C5966),
        inset: Color(0xFFF1F3F5),
        muted: Color(0xFFDFE4E9),
        primary: Color(0xFF010000),
        secondaryAccent: Color(0xFFEE540B),
        notification: Color(0xFF010000),
        assemblyTop: Color(0xFFF1F3F5),
        assemblyEnd: Color(0xFFC3CCD5),
      ),
      AgentPalette(
        background: Color(0xFF13161A),
        surface: Color(0xFF20262C),
        border: Color(0xFF495463),
        ink: Color(0xFFF2F5F7),
        secondary: Color(0xFFBCC6CE),
        inset: Color(0xFF262D34),
        muted: Color(0xFF2B333B),
        primary: Color(0xFF010000),
        secondaryAccent: Color(0xFFEE540B),
        notification: Color(0xFFEDF4F7),
        assemblyTop: Color(0xFF495463),
        assemblyEnd: Color(0xFF20262C),
      ),
    ),
    3: (
      AgentPalette(
        background: Color(0xFFE8F1F9),
        surface: Color(0xFFFBFDFF),
        border: Color(0xFFBDCEE0),
        ink: Color(0xFF142A44),
        secondary: Color(0xFF425E75),
        inset: Color(0xFFEFF5FB),
        muted: Color(0xFFDCEAF6),
        primary: Color(0xFF152F5F),
        secondaryAccent: Color(0xFF51ACE0),
        notification: Color(0xFF152F5F),
        assemblyTop: Color(0xFFEFF5FB),
        assemblyEnd: Color(0xFFBDCEE0),
      ),
      AgentPalette(
        background: Color(0xFF111D2D),
        surface: Color(0xFF192A3F),
        border: Color(0xFF44617D),
        ink: Color(0xFFECF4FB),
        secondary: Color(0xFFB9CEE0),
        inset: Color(0xFF203249),
        muted: Color(0xFF233950),
        primary: Color(0xFF152F5F),
        secondaryAccent: Color(0xFF51ACE0),
        notification: Color(0xFF51ACE0),
        assemblyTop: Color(0xFF44617D),
        assemblyEnd: Color(0xFF192A3F),
      ),
    ),
    4: (
      AgentPalette(
        background: Color(0xFFF1EFE9),
        surface: Color(0xFFFFFDFA),
        border: Color(0xFFCEC9BB),
        ink: Color(0xFF292822),
        secondary: Color(0xFF555348),
        inset: Color(0xFFF5F2EB),
        muted: Color(0xFFE7E4DA),
        primary: Color(0xFFFF6B35),
        secondaryAccent: Color(0xFFFF5F02),
        notification: Color(0xFF142632),
        assemblyTop: Color(0xFFF5F2EB),
        assemblyEnd: Color(0xFFCEC9BB),
      ),
      AgentPalette(
        background: Color(0xFF1A1917),
        surface: Color(0xFF262420),
        border: Color(0xFF565146),
        ink: Color(0xFFF7F3EC),
        secondary: Color(0xFFCFC7BB),
        inset: Color(0xFF2D2A25),
        muted: Color(0xFF332F29),
        primary: Color(0xFFFF6B35),
        secondaryAccent: Color(0xFFFF5F02),
        notification: Color(0xFFEDF4F7),
        assemblyTop: Color(0xFF565146),
        assemblyEnd: Color(0xFF262420),
      ),
    ),
    5: (
      AgentPalette(
        background: Color(0xFFECEEF8),
        surface: Color(0xFFFDFDFF),
        border: Color(0xFFC3CAE1),
        ink: Color(0xFF202543),
        secondary: Color(0xFF4E5872),
        inset: Color(0xFFF2F3FA),
        muted: Color(0xFFE0E4F3),
        primary: Color(0xFF00003E),
        secondaryAccent: Color(0xFF120B8F),
        notification: Color(0xFF00003E),
        assemblyTop: Color(0xFFF2F3FA),
        assemblyEnd: Color(0xFFC3CAE1),
      ),
      AgentPalette(
        background: Color(0xFF151827),
        surface: Color(0xFF232741),
        border: Color(0xFF4B587A),
        ink: Color(0xFFF0F2FA),
        secondary: Color(0xFFBDC5DF),
        inset: Color(0xFF272D48),
        muted: Color(0xFF2B3250),
        primary: Color(0xFF00003E),
        secondaryAccent: Color(0xFF120B8F),
        notification: Color(0xFFEDF4F7),
        assemblyTop: Color(0xFF4B587A),
        assemblyEnd: Color(0xFF232741),
      ),
    ),
    // Navy / Orange / Blue — Pixso 32:203558.
    6: (
      AgentPalette(
        background: Color(0xFFF5F7FA),
        surface: Color(0xFFFFFFFF),
        border: Color(0xFFC1CEE0),
        divider: Color(0xFFCDD8E7),
        ink: Color(0xFF0B1F3B),
        secondary: Color(0xFF425873),
        inset: Color(0xFFE9EFF7),
        muted: Color(0xFFE2EBF7),
        primary: Color(0xFFC45200),
        secondaryAccent: Color(0xFF1F4E8C),
        accentForeground: Color(0xFF1F4E8C),
        secondaryActionForeground: Color(0xFF1F4E8C),
        brandSurface: Color(0xFF1F4E8C),
        decorativeAccent: Color(0xFFFF7A00),
        notification: Color(0xFFC45200),
        assemblyTop: Color(0xFFF6F9FD),
        assemblyEnd: Color(0xFFD0DDEE),
      ),
      AgentPalette(
        background: Color(0xFF0B1F3B),
        surface: Color(0xFF142D4D),
        border: Color(0xFF486281),
        divider: Color(0xFF3A5270),
        ink: Color(0xFFF6F9FF),
        secondary: Color(0xFFB8CBE5),
        inset: Color(0xFF193756),
        muted: Color(0xFF1B3858),
        primary: Color(0xFFC45200),
        secondaryAccent: Color(0xFF1F4E8C),
        accentForeground: Color(0xFF91BEF8),
        secondaryActionForeground: Color(0xFF91BEF8),
        brandSurface: Color(0xFF1F4E8C),
        decorativeAccent: Color(0xFFFF7A00),
        notification: Color(0xFFFF7A00),
        assemblyTop: Color(0xFF314E70),
        assemblyEnd: Color(0xFF1B3858),
      ),
    ),
  };
}
