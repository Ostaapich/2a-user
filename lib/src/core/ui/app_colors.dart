import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/data/auth_provider.dart';
import '../../features/auth/data/client_partner_invite_provider.dart';
import '../../features/profile/data/profile_provider.dart';
import 'agent_palette.dart';

/// Состояние брендовых цветов
class BrandColors {
  final Color primary;
  final Color primaryDark;
  final Color primaryLight;
  final int? themePreset;

  const BrandColors({
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    this.themePreset,
  });

  /// Нейтральные цвета до загрузки профиля агента.
  static const defaultColors = BrandColors(
    primary: Color(0xFF6B7280),
    primaryDark: Color(0xFF4B5563),
    primaryLight: Color(0xFF9CA3AF),
  );

  /// Создать из HEX строки
  factory BrandColors.fromHex(
    String? primaryHex,
    String? secondaryHex, {
    int? themePreset,
  }) {
    final preset = AgentPalette.parsePreset(themePreset);
    if ((primaryHex == null || primaryHex.isEmpty) && preset == null) {
      return defaultColors;
    }

    final primary = primaryHex == null
        ? defaultColors.primary
        : _parseColor(primaryHex) ?? defaultColors.primary;
    final secondary = secondaryHex != null && secondaryHex.isNotEmpty
        ? _parseColor(secondaryHex)
        : null;

    return BrandColors(
      primary: primary,
      primaryDark: _darken(primary, 0.1),
      primaryLight: secondary ?? _lighten(primary, 0.15),
      themePreset: preset,
    );
  }

  factory BrandColors.fromPalette(AgentPalette palette) => BrandColors(
    primary: palette.primary,
    primaryDark: _darken(palette.primary, 0.1),
    primaryLight: palette.secondaryAccent,
  );

  /// Парсинг HEX цвета
  static Color? _parseColor(String hex) {
    try {
      String cleanHex = hex.replaceAll('#', '');
      if (cleanHex.length == 6) {
        cleanHex = 'FF$cleanHex';
      }
      return Color(int.parse(cleanHex, radix: 16));
    } catch (_) {
      return null;
    }
  }

  /// Затемнить цвет
  static Color _darken(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness - amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// Осветлить цвет
  static Color _lighten(Color color, double amount) {
    final hsl = HSLColor.fromColor(color);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  /// Градиент бренда
  LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primaryDark, primaryLight],
  );
}

/// Провайдер брендовых цветов (загружаются из профиля агента)
final brandColorsProvider = Provider<BrandColors>((ref) {
  final profileAsync = ref.watch(clientProfileProvider);
  final authState = ref.watch(authProvider);
  if (!authState.isLoggedIn) {
    final invite = ref.watch(clientPartnerInviteProvider);
    return invite.isValidated && invite.clientThemePreset != null
        ? BrandColors.fromHex(
            invite.colorPrimary,
            invite.colorSecondary,
            themePreset: invite.clientThemePreset,
          )
        : BrandColors.defaultColors;
  }
  final authAgent = authState.clientData?['agent'];

  BrandColors fromAuthData() {
    final agent = authAgent;
    if (agent is Map<String, dynamic>) {
      return BrandColors.fromHex(
        agent['colorPrimary'] as String?,
        agent['colorSecondary'] as String?,
        themePreset: AgentPalette.fromAgentData(agent),
      );
    }
    return BrandColors.defaultColors;
  }

  return profileAsync.when(
    data: (profile) {
      final agent = profile?.agent;
      if (agent != null &&
          (authAgent is! Map ||
              authAgent['id'] == null ||
              authAgent['id'] == agent.id)) {
        return BrandColors.fromHex(
          agent.colorPrimary,
          agent.colorSecondary,
          themePreset: agent.hasClientThemePreset
              ? agent.clientThemePreset ?? AgentPalette.defaultPreset
              : authAgent is Map
              ? AgentPalette.fromAgentData(authAgent)
              : agent.clientThemePreset,
        );
      }
      return fromAuthData();
    },
    loading: fromAuthData,
    error: (_, _) => fromAuthData(),
  );
});

class AppColors {
  const AppColors._();

  // Legacy aliases. Keep them neutral so old widgets do not flash an
  // unrelated agent color before real brand colors are loaded.
  static const brandOrangeDark = Color(0xFF4B5563);
  static const brandOrange = Color(0xFF6B7280);
  static const brandOrangeLight = Color(0xFF9CA3AF);

  static const brandBg = Color(0xFFF2F2F7);

  static const textPrimary = Color(0xFF111111);
  static const textSecondary = Color(0xFF6B7280);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brandOrangeDark, brandOrangeLight],
  );
}

/// Расширение для получения брендовых цветов через context
extension BrandColorsExtension on BuildContext {
  /// Получить primary цвет из темы (загруженный из БД)
  Color get brandPrimary => Theme.of(this).colorScheme.primary;

  /// Получить secondary цвет из темы (загруженный из БД)
  Color get brandSecondary => Theme.of(this).colorScheme.secondary;

  Color get brandInk {
    final palette = AgentPalette.of(this);
    return palette?.foregroundOn(palette.surface) ?? brandPrimary;
  }

  Color get onBrandPrimary => AgentPalette.of(this)?.onPrimary ?? Colors.white;

  Color get appInk => AgentPalette.of(this)?.ink ?? AppColors.textPrimary;
  Color get appSecondaryInk =>
      AgentPalette.of(this)?.secondary ?? AppColors.textSecondary;

  Color appBackground(Color fallback) =>
      AgentPalette.of(this)?.background ?? fallback;
  Color appSurface(Color fallback) =>
      AgentPalette.of(this)?.surface.withValues(alpha: fallback.a) ?? fallback;
  Color appInset(Color fallback) => AgentPalette.of(this)?.inset ?? fallback;
  Color appMuted(Color fallback) => AgentPalette.of(this)?.muted ?? fallback;
  Color appBorder(Color fallback) => AgentPalette.of(this)?.border ?? fallback;
  Color appForeground(Color fallback) {
    final palette = AgentPalette.of(this);
    if (palette == null) return fallback;
    return fallback.a <= Colors.black54.a ? palette.secondary : palette.ink;
  }

  /// Создать градиент с цветами бренда
  LinearGradient get brandGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      HSLColor.fromColor(brandPrimary)
          .withLightness(
            (HSLColor.fromColor(brandPrimary).lightness - 0.1).clamp(0.0, 1.0),
          )
          .toColor(),
      brandSecondary,
    ],
  );
}
