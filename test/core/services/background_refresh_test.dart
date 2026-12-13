import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/services/chat_presence_service.dart';
import 'package:twoalogisticcabineuser/src/core/services/delta_sync_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/websocket_provider.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/presentation/notifications_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/payments/data/payment_operator_status.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/presentation/self_buyout_screen.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';

class _Notifications extends NotificationsController {
  int count = 0;
  @override
  Future<List<NotificationItem>> build() async => [];
  @override
  Future<void> refresh() async {
    count++;
  }
}

class _Buyout extends SelfBuyoutService {
  _Buyout() : super(ApiClient());
  int count = 0;
  @override
  Future<SelfBuyoutAvailability> getAvailability() async {
    count++;
    return const SelfBuyoutAvailability(
      available: true,
      clientCnyRubRate: 12,
      verification: SelfBuyoutVerification(required: true, status: 'pending'),
    );
  }

  @override
  Future<List<SelfBuyoutRequest>> getRequests() async => [];
}

class _OperatorStatus extends PaymentOperatorStatusService {
  _OperatorStatus() : super(ApiClient());
  int count = 0;
  @override
  Future<PaymentOperatorStatus> getStatus() async {
    count++;
    return PaymentOperatorStatus.workingFallback;
  }
}

class _Socket extends WebSocketService {
  _Socket() : super(serverUrl: 'http://localhost');
  final reconnects = StreamController<void>.broadcast();
  @override
  Stream<void> get reconnected => reconnects.stream;

  final events = StreamController<DeltaEvent>.broadcast();
  @override
  Stream<DeltaEvent> get deltas => events.stream;
  void emit([String type = 'tracks', String id = '1']) => events.add(
    DeltaEvent(
      type: type,
      action: 'updated',
      id: id,
      timestamp: DateTime.now(),
    ),
  );
  @override
  void dispose() {
    unawaited(events.close());
    unawaited(reconnects.close());
    super.dispose();
  }
}

class _PresenceApi extends ApiClient {
  final gate = Completer<void>();
  int opens = 0, clears = 0;
  @override
  Future<Response<T>> put<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    opens++;
    await gate.future;
    return Response<T>(requestOptions: RequestOptions(path: path));
  }

  @override
  Future<Response<T>> delete<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    clears++;
    return Response<T>(requestOptions: RequestOptions(path: path));
  }
}

void main() {
  testWidgets('late presence response cannot restart a paused heartbeat', (
    tester,
  ) async {
    final api = _PresenceApi();
    final presence = ChatPresenceService(api);
    addTearDown(presence.dispose);
    final opening = presence.openChat(ChatType.payment, conversationId: 1);
    await presence.onAppPaused();
    await presence.onAppPaused();
    api.gate.complete();
    await opening;
    await tester.pump(const Duration(minutes: 2));
    expect(api.clears, 1);
    expect(api.opens, 1);
    await presence.onAppResumed(ChatType.payment, 1);
    await tester.pump(const Duration(minutes: 2));
    expect(api.opens, 3);
    presence.stopForLogout();
    await tester.pump(const Duration(minutes: 2));
    expect(api.opens, 3);
  });

  testWidgets('reconnect timer waits for resume and skips unopened SP lists', (
    tester,
  ) async {
    final socket = _Socket();
    int digest = 0;
    int postLoads = 0;
    final container = ProviderContainer(
      overrides: [
        webSocketServiceProvider.overrideWithValue(socket),
        postOverviewProvider.overrideWith((ref) async {
          postLoads++;
          return {'companyEnabled': postLoads > 1};
        }),
        tracksDigestProvider.overrideWith((ref, code) async {
          digest++;
          return [];
        }),
      ],
    );
    addTearDown(socket.dispose);
    addTearDown(container.dispose);
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.resumed);
    container.listen(deltaSyncProvider, (_, _) {});
    container.listen(tracksDigestProvider('TEST'), (_, _) {});
    container.listen(postOverviewProvider, (_, _) {});
    await tester.pump();
    expect(postLoads, 1);
    socket.emit('tariffs', 'post');
    socket.emit('tariffs', 'post');
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(postLoads, 2);
    expect(container.read(postOverviewProvider).value?['companyEnabled'], true);
    socket.reconnects.add(null);
    await tester.pump();
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    socket.reconnects.add(null);
    socket.emit('assemblies');
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(digest, 1);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(digest, 2);
    expect(postLoads, 3);
    expect(container.read(spAssembliesControllerProvider.exists), isFalse);
  });

  testWidgets(
    'hidden reads resume once per source after a burst of track events',
    (tester) async {
      final notifications = _Notifications();
      final buyout = _Buyout();
      final operatorStatus = _OperatorStatus();
      final socket = _Socket();
      int digest = 0;
      final container = ProviderContainer(
        overrides: [
          notificationsControllerProvider.overrideWith(() => notifications),
          paymentOperatorStatusServiceProvider.overrideWithValue(
            operatorStatus,
          ),
          selfBuyoutServiceProvider.overrideWithValue(buyout),
          webSocketServiceProvider.overrideWithValue(socket),
          tracksDigestProvider.overrideWith((ref, code) async {
            digest++;
            return [];
          }),
        ],
      );
      addTearDown(socket.dispose);
      addTearDown(container.dispose);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(880, 950);
      addTearDown(tester.view.reset);
      final lifecycle = tester.binding.handleAppLifecycleStateChanged;
      lifecycle(AppLifecycleState.resumed);
      container.listen(deltaSyncProvider, (_, _) {});
      container.listen(tracksDigestProvider('TEST'), (_, _) {});
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            home: Scaffold(
              body: Row(
                children: [
                  const Expanded(child: SelfBuyoutScreen()),
                  Expanded(
                    child: NotificationsSheet(
                      clientCode: 'TEST',
                      onNavigate: (_) {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      List<int> reads() => [
        notifications.count,
        buyout.count,
        operatorStatus.count,
        digest,
      ];
      final initial = reads();
      expect(initial.skip(1), everyElement(greaterThan(0)));
      socket.emit();
      await tester.pump();
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.paused);
      for (int i = 0; i < 12; i++) {
        socket.emit();
        await tester.pump();
        await tester.pump(const Duration(seconds: 10));
      }
      expect(reads(), initial);
      lifecycle(AppLifecycleState.hidden);
      lifecycle(AppLifecycleState.inactive);
      lifecycle(AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(reads(), [for (final count in initial) count + 1]);

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      unawaited(
        navigator.push<void>(
          MaterialPageRoute(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();
      final covered = reads();
      await tester.pump(const Duration(minutes: 1));
      expect(reads(), covered);
      navigator.pop();
      await tester.pumpAndSettle();
      expect(notifications.count, covered[0] + 1);
      expect(buyout.count, covered[1] + 1);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );
}
