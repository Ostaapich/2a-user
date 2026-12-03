import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/presentation/auth_pixso.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AuthPalette.of(context);
    return Scaffold(
      backgroundColor: palette.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final scale = math.min(1.0, constraints.maxWidth / 440);
          final top = (constraints.maxHeight / 2 - 100).clamp(
            MediaQuery.paddingOf(context).top,
            math.max(
              MediaQuery.paddingOf(context).top,
              constraints.maxHeight - 207,
            ),
          );
          return Align(
            alignment: Alignment.topCenter,
            child: SingleChildScrollView(
              padding: EdgeInsets.only(top: top.toDouble()),
              child: Column(
                children: [
                  _SplashTitle(scale: scale),
                  const SizedBox(height: 34),
                  if (kIsWeb)
                    const ExcludeSemantics(child: AppParcelLoadingIndicator())
                  else
                    const AuthGlyph('splash', size: 35),
                  const SizedBox(height: 11),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      tr(context, ru: 'Загрузка...', zh: '正在加载…'),
                      style: authText(
                        context,
                        14,
                        20,
                        weight: FontWeight.w500,
                        color: palette.muted,
                      ).copyWith(letterSpacing: .25),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SplashTitle extends StatelessWidget {
  const _SplashTitle({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final palette = AuthPalette.of(context);
    final radius = design.corners(16, 35);
    final label = Text(
      tr(context, ru: 'Личный кабинет', zh: '个人中心'),
      textAlign: TextAlign.center,
      style: authText(
        context,
        40 * scale,
        57.2 * scale,
        weight: FontWeight.w900,
        color: design.bubble ? const Color(0xFFF5F8FF) : null,
      ).copyWith(letterSpacing: -1),
    );
    return design.withCardShadow(
      Container(
        constraints: BoxConstraints(
          minHeight: 100 * scale,
          maxWidth: 345.56 * scale,
        ),
        alignment: Alignment.center,
        padding: design.bubble
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(horizontal: 12 * scale, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: radius,
          color: design.bubble ? const Color(0xFF14223A) : palette.surface,
          border: Border.all(color: palette.border),
        ),
        clipBehavior: design.bubble ? Clip.antiAlias : Clip.none,
        child: design.bubble
            ? Stack(
                alignment: Alignment.center,
                children: [
                  for (final (size, right, top, color) in [
                    (94.0, -12.0, -37.0, palette.accent.withValues(alpha: .24)),
                    (68.0, -27.0, 35.0, Colors.white.withValues(alpha: .16)),
                  ])
                    Positioned(
                      right: right * scale,
                      top: top * scale,
                      width: size * scale,
                      height: size * scale,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color,
                        ),
                      ),
                    ),
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: 98 * scale),
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12 * scale,
                        vertical: 10,
                      ),
                      child: Center(child: label),
                    ),
                  ),
                ],
              )
            : label,
      ),
      radius: 35,
    );
  }
}
