import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/agent_palette.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_background.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/auth_pixso.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/cargo_home_widgets.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_product_surface.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';

import '../../helpers/pixso_render.dart';

void main() {
  setUpAll(loadPixsoFonts);
  const reference = [
    (0xFFE7F1EB, 0xFF111C18, 0xFF268B5C, 0xFF34A872),
    (0xFFEBEDF0, 0xFF13161A, 0xFF010000, 0xFFEE540B),
    (0xFFE8F1F9, 0xFF111D2D, 0xFF152F5F, 0xFF51ACE0),
    (0xFFF1EFE9, 0xFF1A1917, 0xFFFF6B35, 0xFFFF5F02),
    (0xFFECEEF8, 0xFF151827, 0xFF00003E, 0xFF120B8F),
  ];

  for (final (index, colors) in reference.indexed) {
    final id = index + 1;
    for (final mode in [ThemeMode.light, ThemeMode.dark]) {
      testWidgets('preset $id $mode reaches Cargo, store, and auth', (
        tester,
      ) async {
        final dark = mode == ThemeMode.dark;
        tester.view.physicalSize = Size(dark ? 320 : 440, 900);
        tester.view.devicePixelRatio = 1;
        tester.binding.platformDispatcher.platformBrightnessTestValue = dark
            ? Brightness.light
            : Brightness.dark;
        addTearDown(tester.view.reset);
        addTearDown(
          tester.binding.platformDispatcher.clearPlatformBrightnessTestValue,
        );
        final brand = BrandColors.fromHex(
          '#111111',
          '#222222',
          themePreset: id,
        );
        final boundary = GlobalKey();
        late CargoDesign design;
        late AuthPalette auth;
        late ColorScheme scheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightWithColors(brand),
            darkTheme: AppTheme.darkWithColors(brand),
            themeMode: mode,
            builder: (_, child) => RepaintBoundary(key: boundary, child: child),
            home: Scaffold(
              body: Builder(
                builder: (context) {
                  design = CargoDesign(context);
                  auth = AuthPalette.of(context);
                  scheme = Theme.of(context).colorScheme;
                  return Stack(
                    children: [
                      const Positioned.fill(child: AppBackground()),
                      ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          const AuthCard(child: Text('Вход в личный кабинет')),
                          OtcommerceProductSurface(
                            enabled: true,
                            child: const Text('Магазин'),
                          ),
                          CargoHomeStages(
                            title: 'Сборки',
                            container: true,
                            stages: [
                              (
                                title: 'На складе',
                                icon: 'warehouse',
                                count: 2,
                                onTap: () {},
                              ),
                              (
                                title: 'Отправлены',
                                icon: 'truck',
                                count: 1,
                                onTap: () {},
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(design.dark, dark);
        expect(design.background, Color(dark ? colors.$2 : colors.$1));
        expect(auth.background, design.background);
        expect(auth.surface, design.surface);
        expect(scheme.surface, design.surface);
        expect(scheme.outline, design.border);
        expect(design.accent, Color(colors.$3));
        expect(design.strongAccent, Color(colors.$4));
        expect(scheme.primary, design.accent);
        expect(auth.accent, design.accent);
        expect(
          tester
              .widgetList<Container>(
                find.descendant(
                  of: find.byType(OtcommerceProductSurface),
                  matching: find.byType(Container),
                ),
              )
              .any(
                (container) =>
                    (container.decoration as BoxDecoration?)?.color ==
                    design.surface,
              ),
          isTrue,
        );
        expect(tester.takeException(), isNull);
        await savePixsoRender(
          tester,
          boundary,
          'agent-$id-${dark ? 'dark' : 'light'}',
          environmentKey: 'PIXSO_AGENT_RENDER_DIR',
        );
        final result = showBlurredModalBottomSheet<void>(
          context: tester.element(find.byType(AuthCard)),
          builder: (_) => const SizedBox(height: 120, child: Text('Действия')),
        );
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<Material>(
                find.ancestor(
                  of: find.text('Действия'),
                  matching: find.byType(Material),
                ),
              )
              .any((material) => material.color == design.surface),
          isTrue,
        );
        Navigator.of(tester.element(find.text('Действия'))).pop();
        await tester.pumpAndSettle();
        await result;
      });
    }
  }

  test('an older server response preserves the older color pair', () {
    final brand = BrandColors.fromHex(
      '#268B5C',
      '#34A872',
      themePreset: AgentPalette.fromAgentData({}),
    );
    final theme = AppTheme.lightWithColors(brand);
    expect(theme.extension<AgentPalette>(), isNull);
    expect(theme.colorScheme.primary, const Color(0xFF268B5C));
    expect(theme.colorScheme.secondary, const Color(0xFF34A872));
  });

  test('an unassigned or unknown preset uses the default Pixso theme', () {
    for (final preset in [null, 0, 6, '3']) {
      expect(AgentPalette.fromAgentData({'clientThemePreset': preset}), 4);
    }
    expect(AgentPalette.fromAgentData({'clientThemePreset': 2}), 2);
  });

  test(
    'profile decoding distinguishes a legacy response from a preset reset',
    () {
      final legacy = AgentInfo.fromJson({'id': 1, 'colorPrimary': '#102030'});
      final reset = AgentInfo.fromJson({'id': 1, 'clientThemePreset': null});
      final invalid = AgentInfo.fromJson({'id': 1, 'clientThemePreset': '3'});
      final configured = AgentInfo.fromJson({'id': 1, 'clientThemePreset': 3});
      expect(legacy.hasClientThemePreset, isFalse);
      expect(reset.hasClientThemePreset, isTrue);
      expect(reset.clientThemePreset, isNull);
      expect(invalid.clientThemePreset, isNull);
      expect(configured.clientThemePreset, 3);
    },
  );
}
