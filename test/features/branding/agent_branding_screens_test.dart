import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/branding/company_branding_provider.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/shop/presentation/marketplace_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/splash/presentation/splash_screen.dart';

void main() {
  for (final width in [280.0, 390.0]) {
    testWidgets(
      'Splash reflects agent theme changes without overflow at $width',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 800));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final preset = ValueNotifier(1);
        addTearDown(preset.dispose);
        await tester.pumpWidget(
          ValueListenableBuilder(
            valueListenable: preset,
            builder: (context, id, _) => MaterialApp(
              theme: AppTheme.lightWithColors(
                BrandColors.fromHex(null, null, themePreset: id),
              ),
              home: const SplashScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final scaffold = find.byType(Scaffold);
        expect(
          tester.widget<Scaffold>(scaffold).backgroundColor,
          const Color(0xFFE7F1EB),
        );
        expect(find.text('Загрузка кабинета…'), findsOneWidget);
        preset.value = 3;
        await tester.pumpAndSettle();
        expect(
          tester.widget<Scaffold>(scaffold).backgroundColor,
          const Color(0xFFE8F1F9),
        );
        expect(find.text('Загрузка кабинета…'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Unavailable marketplace uses full agent name at $width', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            companyNameProvider.overrideWithValue(
              'Компания Северная логистика международные перевозки',
            ),
            shopAvailabilityProvider.overrideWith(
              (ref) async => MarketplaceAvailability.unavailable,
            ),
          ],
          child: const MaterialApp(
            home: Scaffold(
              body: MarketplaceAccessGate(child: Text('Каталог доступен')),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(
        find.text('Компания Северная логистика международные перевозки'),
        findsOneWidget,
      );
      expect(find.text('2A'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
