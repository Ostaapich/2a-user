import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_launch.dart';
import 'package:twoalogisticcabineuser/src/core/ui/freight/freight_scene.dart';
import 'package:twoalogisticcabineuser/src/core/ui/startup_screen.dart';

const _scene = ValueKey('cargo.launch.scene');
const _ready = ValueKey('ready');
const _app = CargoLaunch(child: SizedBox.expand(key: _ready));

List<Object?> _recordHaptics(WidgetTester tester, {bool fail = false}) {
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final calls = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'HapticFeedback.vibrate') {
      calls.add(call.arguments);
      if (fail) throw PlatformException(code: 'unavailable');
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return calls;
}

void main() {
  testWidgets(
    'one launch spans bootstrap and the ready app without remounting it',
    (tester) async {
      final calls = _recordHaptics(tester);
      await tester.pumpWidget(const CargoLaunch(child: SizedBox()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.byKey(_scene), findsOneWidget);
      expect(calls, isEmpty);

      await tester.pumpWidget(_app);
      final ready = tester.element(find.byKey(_ready));
      await tester.pump(const Duration(milliseconds: 170));
      expect(find.byKey(_scene), findsOneWidget);
      final mobile =
          !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.iOS ||
              defaultTargetPlatform == TargetPlatform.android);
      final expected = [if (mobile) 'HapticFeedbackType.lightImpact'];
      expect(calls, expected);

      await tester.pump(const Duration(milliseconds: 580));
      expect(find.byKey(_scene), findsNothing);
      expect(tester.element(find.byKey(_ready)), same(ready));
      await tester.pumpWidget(const CargoLaunch(child: SizedBox()));
      await tester.pump(const Duration(milliseconds: 320));
      expect(find.byKey(_scene), findsNothing);
      expect(calls, expected);
    },
    variant: TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

  testWidgets(
    'storage and session share one moving loader until the destination is ready',
    (tester) async {
      final calls = _recordHaptics(tester);
      const loading = CargoLaunch(child: StartupScreen());
      await tester.pumpWidget(loading);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 290));
      expect(calls, kIsWeb ? isEmpty : hasLength(1));
      final active = tester.element(find.byKey(_scene));
      FreightFrame frame() =>
          (tester
                      .widget<CustomPaint>(
                        find.descendant(
                          of: find.byKey(_scene),
                          matching: find.byWidgetPredicate(
                            (w) =>
                                w is CustomPaint && w.painter is FreightLaunch,
                          ),
                        ),
                      )
                      .painter!
                  as FreightLaunch)
              .frame
              .value;
      await tester.pump(const Duration(milliseconds: 850));
      final first = frame();
      expect(first.progress, FreightLaunch.reveal);
      expect(first.cruise, greaterThan(0));
      await tester.pumpWidget(
        const CargoLaunch(
          child: KeyedSubtree(key: ValueKey('session'), child: StartupScreen()),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.element(find.byKey(_scene)), same(active));
      expect(frame().progress, first.progress);
      expect(frame().cruise, greaterThan(first.cruise));
      expect(calls, kIsWeb ? isEmpty : hasLength(1));
      await tester.pumpWidget(_app);
      await tester.pump();
      expect(find.byKey(_ready), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 180));
      expect(find.byKey(_scene), findsNothing);
      expect(tester.takeException(), isNull);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );

  testWidgets('skipping while waiting keeps an accessible loading state', (
    tester,
  ) async {
    final calls = _recordHaptics(tester);
    tester.platformDispatcher.localesTestValue = const [Locale('ru')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    await tester.pumpWidget(const CargoLaunch(child: StartupScreen()));
    await tester.tapAt(const Offset(120, 140));
    await tester.pump();
    expect(find.byKey(_scene), findsNothing);
    expect(find.text('Загрузка кабинета…'), findsOneWidget);
    await tester.pumpWidget(_app);
    expect(find.byKey(_ready), findsOneWidget);
    expect(find.byKey(_scene), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('reduced motion skips the scene and feedback', (tester) async {
    final calls = _recordHaptics(tester);
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: _app,
      ),
    );
    expect(find.byKey(_ready), findsOneWidget);
    expect(find.byKey(_scene), findsNothing);
    await tester.pump(const Duration(milliseconds: 320));
    expect(calls, isEmpty);
  });

  testWidgets('a startup error interrupts the scene and retry stays quiet', (
    tester,
  ) async {
    final calls = _recordHaptics(tester);
    await tester.pumpWidget(_app);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(const CargoLaunch(skip: true, child: SizedBox()));
    expect(find.byKey(_scene), findsNothing);
    await tester.pumpWidget(_app);
    await tester.pump(const Duration(milliseconds: 320));
    expect(find.byKey(_scene), findsNothing);
    expect(calls, isEmpty);
  });

  testWidgets('the first tap skips without activating a hidden action', (
    tester,
  ) async {
    final calls = _recordHaptics(tester);
    var taps = 0;
    await tester.pumpWidget(
      CargoLaunch(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SizedBox.expand(key: _ready),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final point = tester.getCenter(find.byKey(_ready));
    await tester.tapAt(point);
    await tester.pump();
    expect(find.byKey(_scene), findsNothing);
    expect(taps, 0);
    await tester.tapAt(point);
    await tester.pump(const Duration(milliseconds: 320));
    expect(taps, 1);
    expect(calls, isEmpty);
  });

  testWidgets('an exposed control responds during the reveal', (tester) async {
    final calls = _recordHaptics(tester);
    var taps = 0;
    await tester.pumpWidget(
      CargoLaunch(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => taps++,
          child: const SizedBox.expand(key: _ready),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 738));
    expect(find.byKey(_scene), findsOneWidget);
    final size = tester.getSize(find.byKey(_ready));
    await tester.tapAt(Offset(size.width * .1, size.height / 2));
    await tester.pump();
    expect(taps, 1);
    expect(find.byKey(_scene), findsOneWidget);
    // The first frame after a stall must not play a late impact.
    expect(calls, isEmpty);
    await tester.pumpAndSettle();
  });

  testWidgets('returning from background never replays launch', (tester) async {
    final calls = _recordHaptics(tester);
    await tester.pumpWidget(_app);
    await tester.pump(const Duration(milliseconds: 100));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(_scene), findsNothing);
    expect(find.byKey(_ready), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets('a failed haptic does not interrupt launch', (tester) async {
    final calls = _recordHaptics(tester, fail: true);
    await tester.pumpWidget(_app);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(calls, kIsWeb ? isEmpty : hasLength(1));
    await tester.pumpAndSettle();
    expect(find.byKey(_scene), findsNothing);
    expect(find.byKey(_ready), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
