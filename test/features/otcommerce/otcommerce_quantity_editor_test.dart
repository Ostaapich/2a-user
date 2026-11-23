import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_quantity_editor.dart';

void main() {
  testWidgets(
    'bulk quantity validates minimum, step and known stock before one confirmation',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.reset);
      int? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showOtcommerceQuantityEditor(
                    context,
                    quantity: 10,
                    minimum: 10,
                    step: 5,
                    maximum: 200,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('quantity-editor-input'));
      FilledButton confirm() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Применить'),
      );
      for (final invalid in ['3', '11', '201', '']) {
        await tester.enterText(field, invalid);
        await tester.pump();
        expect(confirm().onPressed, isNull);
        expect(result, isNull);
      }
      await tester.enterText(field, '120');
      await tester.pump();
      expect(confirm().onPressed, isNotNull);
      await tester.tap(find.text('Применить'));
      await tester.pumpAndSettle();
      expect(result, 120);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('large-text quantity editor stays scrollable above keyboard', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.5)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showOtcommerceQuantityEditor(context, quantity: 1),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Применить'));
    expect(tester.takeException(), isNull);
  });
  testWidgets('supplier stock cannot override the global quantity limit', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showOtcommerceQuantityEditor(
                context,
                quantity: 1,
                maximum: 2000000,
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('quantity-editor-input')),
      '1000001',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Применить'))
          .onPressed,
      isNull,
    );
    expect(find.text('Максимум 1000000 шт.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('quantity-editor-input')),
      '1000000',
    );
    await tester.pump();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Применить'))
          .onPressed,
      isNotNull,
    );
  });
}
