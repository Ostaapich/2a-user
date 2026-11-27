import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/unsaved_changes_guard.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';

void main() {
  testWidgets('cancel retains dirty form; explicit discard returns', (
    tester,
  ) async {
    var discarded = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => UnsavedChangesGuard(
                    onDiscard: () => discarded++,
                    hasChanges: true,
                    child: Scaffold(appBar: null, body: Text('Draft remains')),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final context = tester.element(find.text('Draft remains'));
    Navigator.of(context).maybePop();
    await tester.pumpAndSettle();
    expect(find.text('Не сохранять изменения?'), findsOneWidget);
    await tester.tap(find.text('Продолжить редактирование'));
    await tester.pumpAndSettle();
    expect(find.text('Draft remains'), findsOneWidget);
    expect(discarded, 0);
    Navigator.of(context).maybePop();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Не сохранять'));
    await tester.pumpAndSettle();
    expect(discarded, 1);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Draft remains'), findsNothing);
  });

  testWidgets('sheet tap and drag share the unsaved changes guard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var discarded = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showBlurredModalBottomSheet<void>(
                context: context,
                builder: (_) => UnsavedChangesGuard(
                  hasChanges: true,
                  onDiscard: () => discarded++,
                  child: const SizedBox(
                    height: 260,
                    child: Center(child: Text('Draft')),
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(14, 100));
    await tester.pumpAndSettle();
    expect(find.text('Не сохранять изменения?'), findsOneWidget);
    await tester.tap(find.text('Продолжить редактирование'));
    await tester.pumpAndSettle();
    expect(discarded, 0);
    await tester.drag(find.text('Draft'), const Offset(0, 145));
    await tester.pumpAndSettle();
    expect(find.text('Не сохранять изменения?'), findsOneWidget);
    await tester.tap(find.text('Не сохранять'));
    await tester.pumpAndSettle();
    expect(find.text('Draft'), findsNothing);
    expect(discarded, 1);
  });
}
