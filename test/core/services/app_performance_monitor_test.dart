import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/logging/client_log_service.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_performance_monitor.dart';

void main() {
  final monitor = AppPerformanceMonitor.instance;
  List<Map<String, dynamic>> frames() => ClientLogService.instance
      .lastLogs()
      .where((log) => log['type'] == 'app_resume_frame')
      .toList();

  setUp(() => monitor.start());
  tearDown(() => monitor.stop());

  testWidgets('one resume marker only after Flutter finishes the frame', (
    tester,
  ) async {
    final before = frames().length;
    monitor.onLifecycleChanged(AppLifecycleState.resumed);
    monitor.onLifecycleChanged(AppLifecycleState.resumed);
    expect(frames(), hasLength(before));
    await tester.pump();
    await tester.pump();
    expect(frames(), hasLength(before + 1));
    expect(frames().last['data'], {'elapsedMs': isNonNegative});
  });

  testWidgets('cancelled frames do not report time spent in background', (
    tester,
  ) async {
    final before = frames().length;
    monitor.onLifecycleChanged(AppLifecycleState.resumed);
    monitor.onLifecycleChanged(AppLifecycleState.inactive);
    monitor.onLifecycleChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(frames(), hasLength(before));
    monitor.onLifecycleChanged(AppLifecycleState.resumed);
    monitor.stop();
    monitor.start();
    await tester.pump();
    expect(frames(), hasLength(before));
    monitor.onLifecycleChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(frames(), hasLength(before + 1));
  });
}
