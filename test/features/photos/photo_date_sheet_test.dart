import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/features/photos/presentation/photo_date_sheet.dart';

void main() {
  setUpAll(() async {
    await loadKeyboardAcceptanceFonts();
    await initializeDateFormatting('ru');
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final apply in [true, false]) {
      testWidgets('branded date sheet ${size.width} apply=$apply', (t) async {
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1;
        t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
        t.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
        addTearDown(t.view.reset);
        DateTime? result;
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightWithColors(
              BrandColors.fromHex('#F2783C', '#F79345'),
            ),
            builder: (_, child) => RepaintBoundary(
              key: const ValueKey('date-sheet-render'),
              child: ProviderScope(child: child!),
            ),
            locale: const Locale('ru'),
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            supportedLocales: const [Locale('ru')],
            home: Builder(
              builder: (context) => Scaffold(
                backgroundColor: AppColors.brandBg,
                body: TextButton(
                  onPressed: () async {
                    result = await showPhotoDateSheet(
                      context: context,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2026, 11, 30),
                      initialDate: DateTime(2026, 11, 10),
                    );
                  },
                  child: const Text('Открыть'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Открыть'));
        await t.pumpAndSettle();
        expect(find.byType(DatePickerDialog), findsNothing);
        if (size.width == 390 && apply) {
          await t.runAsync(() async {
            final boundary = t.renderObject<RenderRepaintBoundary>(
              find.byKey(const ValueKey('date-sheet-render')),
            );
            final picture = await boundary.toImage(pixelRatio: 1);
            final bytes = await picture.toByteData(
              format: ui.ImageByteFormat.png,
            );
            final file = File(
              '../outputs/2026-11-10-ui-followup/photo-date-sheet-390.png',
            );
            await file.parent.create(recursive: true);
            await file.writeAsBytes(bytes!.buffer.asUint8List());
            picture.dispose();
          });
        }

        expect(find.byType(PhotoDateSheet), findsOneWidget);
        expect(find.text('Дата фотоотчётов'), findsOneWidget);
        expect(find.text('Ноябрь 2026'), findsOneWidget);
        final next = find.byWidgetPredicate(
          (widget) =>
              widget is IconButton && widget.tooltip == 'Следующий месяц',
        );
        expect(t.widget<IconButton>(next).onPressed, isNull);
        await t.tap(find.byTooltip('Предыдущий месяц'));
        await t.pumpAndSettle();
        expect(find.text('Октябрь 2026'), findsOneWidget);
        await t.tap(find.byTooltip('Следующий месяц'));
        await t.pumpAndSettle();
        final day = find.text('15');
        await t.ensureVisible(day);
        await t.pumpAndSettle();
        await t.tap(day);
        await t.pumpAndSettle();
        final action = find.text(apply ? 'Показать' : 'Отмена');
        expect(t.getRect(action).bottom, lessThanOrEqualTo(size.height - 34));
        await t.tap(action);
        await t.pumpAndSettle();
        expect(result, apply ? DateTime(2026, 11, 15) : isNull);
        expect(find.byType(PhotoDateSheet), findsNothing);
        expect(t.takeException(), isNull);
      });
    }
  }
}
