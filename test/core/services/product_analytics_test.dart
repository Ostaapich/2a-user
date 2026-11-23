import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/screen_view_tracking.dart';
import 'package:twoalogisticcabineuser/src/core/services/analytics_service.dart';

void main() {
  testWidgets('reports screen visits and track actions through AppMetrica', (
    tester,
  ) async {
    final events = _mockAppMetrica(tester);
    final pushCalls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.twoalogistic.user/appmetrica_push'),
      (call) async {
        pushCalls.add(call.method);
        return null;
      },
    );
    late StatefulNavigationShell shell;
    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          name: 'splash',
          builder: (_, _) => const SizedBox.shrink(),
        ),
        StatefulShellRoute.indexedStack(
          builder: (_, _, navigationShell) {
            shell = navigationShell;
            return Scaffold(body: navigationShell);
          },
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/',
                  name: 'home',
                  builder: (_, _) => const Text('Home'),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/tracks',
                  name: 'tracks',
                  builder: (_, _) => const Text('Tracks'),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/photo/:id',
          name: 'photo-detail',
          builder: (_, _) => const Text('Photo'),
        ),
      ],
    );
    final stop = trackScreenViews(router, AnalyticsService.logScreenView);
    addTearDown(() {
      stop();
      router.dispose();
    });

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    router.go('/');
    await tester.pumpAndSettle();
    shell.goBranch(1);
    await tester.pumpAndSettle();
    router.go('/tracks?clientCode=PRIVATE-CODE');
    await tester.pumpAndSettle();
    expect(events, isEmpty);
    expect(pushCalls, isEmpty);

    final originalErrorHandler = FlutterError.onError;
    try {
      await AnalyticsService.initialize();
    } finally {
      FlutterError.onError = originalErrorHandler;
    }
    await AnalyticsService.initialize();
    expect(pushCalls, ['activate']);

    AnalyticsService.logTrackSearch(assemblies: false);
    AnalyticsService.logTrackDetailsOpened(inAssembly: false);
    for (final stage in [
      WorkflowStage.viewed,
      WorkflowStage.started,
      WorkflowStage.succeeded,
    ]) {
      AnalyticsService.logPhotoReportRequest(stage);
    }

    final context = tester.element(find.text('Tracks'));
    unawaited(
      showDialog<void>(context: context, builder: (_) => const AlertDialog()),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.byType(AlertDialog))).pop();
    await tester.pumpAndSettle();

    unawaited(router.push<void>('/photo/PRIVATE-ID'));
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    shell.goBranch(0);
    await tester.pumpAndSettle();
    shell.goBranch(1);
    await tester.pumpAndSettle();

    expect(events, [
      [
        'screen_view',
        {'screen_name': 'home'},
      ],
      [
        'screen_view',
        {'screen_name': 'tracks'},
      ],
      [
        'track_search',
        {'scope': 'tracks'},
      ],
      [
        'track_details_opened',
        {'scope': 'single'},
      ],
      [
        'photo_report_request',
        {'stage': 'viewed'},
      ],
      [
        'photo_report_request',
        {'stage': 'started'},
      ],
      [
        'photo_report_request',
        {'stage': 'succeeded'},
      ],
      [
        'screen_view',
        {'screen_name': 'photo-detail'},
      ],
      [
        'screen_view',
        {'screen_name': 'tracks'},
      ],
      [
        'screen_view',
        {'screen_name': 'home'},
      ],
      [
        'screen_view',
        {'screen_name': 'tracks'},
      ],
    ]);

    stop();
    router.go('/');
    await tester.pumpAndSettle();
    expect(events, hasLength(11));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

List<List<Object?>> _mockAppMetrica(WidgetTester tester) {
  const pigeon = 'dev.flutter.pigeon.appmetrica_plugin';
  const appMetrica = '$pigeon.AppMetricaPigeon';
  const codec = StandardMessageCodec();
  final messenger = tester.binding.defaultBinaryMessenger;
  for (final channel in [
    '$appMetrica.activate',
    '$appMetrica.handlePluginInitFinished',
    '$pigeon.InitialDeepLinkHolderPigeon.getInitialDeeplink',
  ]) {
    messenger.setMockMessageHandler(
      channel,
      (_) async => codec.encodeMessage(<Object?>[null]),
    );
  }
  final events = <List<Object?>>[];
  messenger.setMockDecodedMessageHandler(
    const BasicMessageChannel<Object?>(
      '$appMetrica.reportEventWithJson',
      codec,
    ),
    (message) async {
      final args = message as List<Object?>;
      events.add([args.first, jsonDecode(args[1] as String)]);
      return <Object?>[null];
    },
  );
  return events;
}
