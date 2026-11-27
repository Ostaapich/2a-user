import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/ui/app_refresh_indicator.dart';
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
                  Container(
                    constraints: BoxConstraints(
                      minHeight: 100 * scale,
                      maxWidth: 345.56 * scale,
                    ),
                    alignment: Alignment.center,
                    padding: EdgeInsets.symmetric(
                      horizontal: 12 * scale,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: palette.surface,
                      border: Border.all(color: palette.border),
                    ),
                    child: Text(
                      tr(context, ru: 'Личный кабинет', zh: '个人中心'),
                      textAlign: TextAlign.center,
                      style: authText(
                        context,
                        40 * scale,
                        57.2 * scale,
                        weight: FontWeight.w900,
                      ).copyWith(letterSpacing: -1),
                    ),
                  ),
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
