import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/agent_palette.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_background.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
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
    (0xFFF5F7FA, 0xFF0B1F3B, 0xFFC45200, 0xFF1F4E8C),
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
                            assembly: true,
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

  test('Bubble uses all five Pixso agent accents in light and dark mode', () {
    const reference = [
      (0xFF34A872, 0xFF34A872, 0xFF092316, 0xFF092316),
      (0xFFEE540B, 0xFFEE540B, 0xFFFFFFFF, 0xFFFFFFFF),
      (0xFF51ACE0, 0xFF51ACE0, 0xFF152F5F, 0xFF152F5F),
      (0xFFFF6B35, 0xFFFF6B35, 0xFFFFFFFF, 0xFFFFFFFF),
      (0xFF120B8F, 0xFF7B70FE, 0xFFFFFFFF, 0xFF0A0A28),
    ];
    const style = AppInterfaceStyle.bubble;
    for (final (index, colors) in reference.indexed) {
      final brand = BrandColors.fromHex(null, null, themePreset: index + 1);
      final light = AppTheme.lightWithColors(brand, style: style);
      final dark = AppTheme.darkWithColors(brand, style: style);
      expect(light.scaffoldBackgroundColor, const Color(0xFFEAF0F8));
      expect(dark.scaffoldBackgroundColor, const Color(0xFF111B2B));
      expect(light.colorScheme.primary, Color(colors.$1));
      expect(dark.colorScheme.primary, Color(colors.$2));
      expect(light.colorScheme.onPrimary, Color(colors.$3));
      expect(dark.colorScheme.onPrimary, Color(colors.$4));
      expect(light.extension<AppInterfaceTheme>()?.style, style);
      expect(dark.extension<AppInterfaceTheme>()?.style, style);
    }
  });

  test('Bubble keeps a legacy agent brand without a palette preset', () {
    final brand = BrandColors.fromHex('#268B5C', '#34A872');
    final theme = AppTheme.lightWithColors(
      brand,
      style: AppInterfaceStyle.bubble,
    );
    expect(theme.scaffoldBackgroundColor, const Color(0xFFEAF0F8));
    expect(theme.colorScheme.primary, const Color(0xFF268B5C));
    expect(theme.colorScheme.secondary, const Color(0xFF34A872));
  });

  for (final style in AppInterfaceStyle.values) {
    testWidgets('preset 6 keeps its Pixso roles in ${style.name} auto mode', (
      tester,
    ) async {
      final dispatcher = tester.binding.platformDispatcher;
      dispatcher.platformBrightnessTestValue = Brightness.light;
      addTearDown(dispatcher.clearPlatformBrightnessTestValue);
      final brand = BrandColors.fromHex('#111111', '#222222', themePreset: 6);
      const screenKey = ValueKey('preset-6-surface');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightWithColors(brand, style: style),
          darkTheme: AppTheme.darkWithColors(brand, style: style),
          themeMode: ThemeMode.system,
          home: const Scaffold(key: screenKey),
        ),
      );

      void expectRoles(Brightness brightness) {
        final dark = brightness == Brightness.dark;
        final bubble = style == AppInterfaceStyle.bubble;
        final context = tester.element(find.byKey(screenKey));
        final theme = Theme.of(context);
        final palette = AgentPalette.of(context)!;
        final (background, surface, border, divider) = switch ((bubble, dark)) {
          (false, false) => (0xFFF5F7FA, 0xFFFFFFFF, 0xFFC1CEE0, 0xFFCDD8E7),
          (false, true) => (0xFF0B1F3B, 0xFF142D4D, 0xFF486281, 0xFF3A5270),
          (true, false) => (0xFFEAF2FF, 0xFFFFFFFF, 0xFFCFDDF0, 0xFFD4E1F2),
          (true, true) => (0xFF08172B, 0xFF122B4D, 0xFF37567D, 0xFF345271),
        };
        expect(theme.brightness, brightness);
        expect(theme.scaffoldBackgroundColor, Color(background));
        expect(theme.colorScheme.surface, Color(surface));
        expect(
          theme.colorScheme.onSurface,
          Color(dark ? 0xFFF6F9FF : 0xFF0B1F3B),
        );
        expect(theme.colorScheme.primary, const Color(0xFFC45200));
        expect(theme.colorScheme.onPrimary, Colors.white);
        expect(theme.colorScheme.secondary, const Color(0xFF1F4E8C));
        expect(theme.colorScheme.outline, Color(border));
        expect(palette.divider, Color(divider));
        expect(palette.brandSurface, const Color(0xFF1F4E8C));
        expect(palette.decorativeAccent, const Color(0xFFFF7A00));
        expect(
          palette.foregroundOn(palette.surface),
          Color(dark ? 0xFF91BEF8 : 0xFF1F4E8C),
        );
      }

      expectRoles(Brightness.light);
      dispatcher.platformBrightnessTestValue = Brightness.dark;
      await tester.pumpAndSettle();
      expectRoles(Brightness.dark);
    });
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
    for (final preset in [null, 0, 7, '3']) {
      expect(AgentPalette.fromAgentData({'clientThemePreset': preset}), 4);
    }
    expect(AgentPalette.fromAgentData({'clientThemePreset': 2}), 2);
    expect(AgentPalette.fromAgentData({'clientThemePreset': 6}), 6);
  });

  test(
    'profile decoding distinguishes a legacy response from a preset reset',
    () {
      final legacy = AgentInfo.fromJson({'id': 1, 'colorPrimary': '#102030'});
      final reset = AgentInfo.fromJson({'id': 1, 'clientThemePreset': null});
      final invalid = AgentInfo.fromJson({'id': 1, 'clientThemePreset': '3'});
      final configured = AgentInfo.fromJson({'id': 1, 'clientThemePreset': 6});
      expect(legacy.hasClientThemePreset, isFalse);
      expect(reset.hasClientThemePreset, isTrue);
      expect(reset.clientThemePreset, isNull);
      expect(invalid.clientThemePreset, isNull);
      expect(configured.clientThemePreset, 6);
    },
  );
}
