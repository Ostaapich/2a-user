import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/bubble_press_feedback.dart';

const _target = ValueKey('action');

Widget _surface({required VoidCallback onTap, bool reduceMotion = false}) =>
    MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(disableAnimations: reduceMotion),
          child: Center(
            child: BubblePressFeedback(
              child: SizedBox(
                key: _target,
                width: 160,
                height: 48,
                child: InkWell(
                  onTap: onTap,
                  child: const Center(child: Text('Открыть')),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('press scales the paint and returns to idle after release', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(_surface(onTap: () => taps++));
    final target = find.byKey(_target);
    final rest = tester.getRect(target);
    final touch = Offset(rest.right - 1, rest.center.dy);
    final gesture = await tester.startGesture(touch);

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getRect(target).width, lessThan(rest.width));
    expect(tester.getSize(target), rest.size);
    await gesture.up();
    await tester.pumpAndSettle();

    expect(taps, 1);
    expect(tester.getRect(target), rest);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('scroll movement releases the feedback before lifting a finger', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(_surface(onTap: () => taps++));
    final target = find.byKey(_target);
    final rest = tester.getRect(target);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getRect(target).width, lessThan(rest.width));

    await gesture.moveBy(const Offset(0, 36));
    await tester.pumpAndSettle();
    expect(tester.getRect(target), rest);
    await gesture.up();
    expect(taps, 0);
  });

  testWidgets('Reduce Motion keeps the control static and tappable', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(_surface(onTap: () => taps++, reduceMotion: true));
    final target = find.byKey(_target);
    final rest = tester.getRect(target);
    final gesture = await tester.startGesture(rest.center);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(tester.getRect(target), rest);
    await gesture.up();
    expect(taps, 1);
  });
}
