import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/features/purchase_blanks/data/purchase_blank_model.dart';
import 'package:twoalogisticcabineuser/src/features/purchase_blanks/data/purchase_blanks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/purchase_blanks/presentation/procurement_ui.dart';
import 'package:twoalogisticcabineuser/src/features/purchase_blanks/presentation/purchase_blanks_screen.dart';

import '../../helpers/pixso_render.dart';

class _BlankListFixture extends PurchaseBlanksNotifier {
  @override
  PurchaseBlanksState build() => PurchaseBlanksState(
    blanks: [
      for (final (index, status) in PurchaseBlankStatus.values.indexed)
        PurchaseBlank.fromJson({
          'id': 604 - index,
          'clientId': 1,
          'agentId': 1,
          'createdAt': [
            '2026-11-26T11:20:00',
            '2026-11-25T16:40:00',
            '2026-11-24T14:10:00',
            '2026-11-21T12:05:00',
            '2026-11-20T10:00:00',
          ][index],
          'updatedAt': '2026-11-26T11:20:00',
          'status': status.code,
          'totalAmountCny': [314, 486, 720, 341.7, 128][index],
          'items': [
            for (int i = 0; i < [2, 3, 4, 2, 1][index]; i++)
              {
                'id': i + 1,
                'blankId': 604 - index,
                'productName': 'Товар',
                'createdAt': '2026-11-26T11:20:00',
                'updatedAt': '2026-11-26T11:20:00',
              },
          ],
        }),
    ],
  );

  @override
  Future<void> reload() async {}
}

void main() {
  setUpAll(loadPixsoFonts);

  testWidgets(
    'blank directory matches reference width and applies or resets its filter',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(440, 956);
      addTearDown(tester.view.reset);
      final boundary = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            purchaseBlanksProvider.overrideWith(_BlankListFixture.new),
          ],
          child: MaterialApp(
            locale: const Locale('ru'),
            supportedLocales: const [Locale('ru')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: AppTheme.light(),
            builder: (context, child) =>
                RepaintBoundary(key: boundary, child: child),
            home: const Scaffold(
              backgroundColor: Color(0xFFF1EFE9),
              body: PurchaseBlanksScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.byType(ProcurementHeader)),
        const Offset(16, 72),
      );
      expect(
        tester.getSize(find.byType(ProcurementHeader)),
        const Size(408, 46),
      );
      expect(find.text('2 позиции'), findsWidgets);
      expect(find.text('¥314,00'), findsOneWidget);
      expect(find.text('Бланк №600'), findsOneWidget);
      await savePixsoRender(
        tester,
        boundary,
        '07-blank-list',
        environmentKey: 'PIXSO07_RENDER_DIR',
      );

      await tester.tap(find.widgetWithText(OutlinedButton, 'Все статусы'));
      await tester.pumpAndSettle();
      await savePixsoRender(
        tester,
        boundary,
        '07-blank-filter',
        environmentKey: 'PIXSO07_RENDER_DIR',
      );
      await tester.tap(find.text('В работе').hitTestable());
      await tester.tap(find.text('Показать бланки'));
      await tester.pumpAndSettle();
      expect(find.text('Бланк №602'), findsOneWidget);
      expect(find.text('Бланк №604'), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'В работе'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      expect(find.text('Бланк №604'), findsOneWidget);
      expect(find.byType(CargoPerforation), findsNWidgets(5));
      expect(tester.takeException(), isNull);
    },
  );
}
