import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import '../../features/auth/data/auth_provider.dart';
import '../logging/client_log_service.dart';
import '../network/api_client.dart';
import '../network/api_config.dart';

final webSocketServiceProvider = Provider<WebSocketService>((ref) {
  // WebSocket is proxied through nginx at /socket.io/ path
  final apiClient = ref.watch(apiClientProvider);
  final wsUrl = _socketUrlFromApiBase(apiClient.activeBaseUrl);

  final service = WebSocketService(
    serverUrl: wsUrl,
    onAuthenticationRejected: (rejectedToken, rejectedServerUrl) async {
      if (!ref.mounted) return null;
      final before = ref.read(authProvider);
      final origin = apiClient.activeBaseUrl;
      if (!before.isLoggedIn ||
          before.isLoading ||
          _socketUrlFromApiBase(origin) != rejectedServerUrl) {
        return null;
      }
      final token = await apiClient.getWebSocketToken(
        rejectedToken: rejectedToken,
      );
      if (!ref.mounted) return null;
      final after = ref.read(authProvider);
      return after.isLoggedIn &&
              !after.isLoading &&
              apiClient.activeBaseUrl == origin &&
              after.clientId == before.clientId
          ? token
          : null;
    },
  );

  ClientLogService.instance.add(
    type: 'websocket_config',
    level: 'info',
    message: 'Настроен WebSocket host 2a-user',
    data: {
      'wsUrl': wsUrl,
      'primaryBaseUrl': ApiConfig.baseUrl,
      'activeBaseUrl': apiClient.activeBaseUrl,
      'fallbackBaseUrl': ApiConfig.fallbackBaseUrl,
      'fallbackEnabled': ApiConfig.fallbackBaseUrl != null,
    },
  );

  final statusSub = service.connectionStatus.listen((status) {
    ClientLogService.instance.add(
      type: 'websocket_status',
      level: status == SocketConnectionStatus.connected ? 'info' : 'warning',
      message: 'WebSocket status: ${status.name}',
      data: {
        'status': status.name,
        'wsUrl': wsUrl,
        'activeBaseUrl': apiClient.activeBaseUrl,
        'fallbackEnabled': ApiConfig.fallbackBaseUrl != null,
      },
    );
  });

  final diagnosticsSub = service.diagnostics.listen((event) {
    ClientLogService.instance.add(
      type: 'websocket_${event.type}',
      level: event.level,
      message: event.message,
      data: {
        ...?event.data,
        if (event.status != null) 'status': event.status!.name,
        'wsUrl': wsUrl,
        'activeBaseUrl': apiClient.activeBaseUrl,
        'fallbackEnabled': ApiConfig.fallbackBaseUrl != null,
      },
    );
  });

  ref.onDispose(() {
    statusSub.cancel();
    diagnosticsSub.cancel();
    service.dispose();
  });

  return service;
});

String _socketUrlFromApiBase(String apiBaseUrl) {
  if (apiBaseUrl.endsWith('/api')) {
    return apiBaseUrl.substring(0, apiBaseUrl.length - 4);
  }
  if (apiBaseUrl.endsWith('/api/')) {
    return apiBaseUrl.substring(0, apiBaseUrl.length - 5);
  }
  return apiBaseUrl;
}

final webSocketConnectionStatusProvider =
    StreamProvider<SocketConnectionStatus>((ref) {
      final service = ref.watch(webSocketServiceProvider);
      return service.connectionStatus;
    });

/// Провайдер для автоматического подключения WebSocket при наличии токена.
/// Слушает authProvider — подключается после логина, отключается при логауте.
final webSocketAutoConnectProvider = Provider<void>((ref) {
  final (isLoggedIn, isLoading, _) = ref.watch(
    authProvider.select(
      (state) => (state.isLoggedIn, state.isLoading, state.clientId),
    ),
  );
  final revision = ref.watch(clientSocketCredentialRevisionProvider);
  final service = ref.watch(webSocketServiceProvider);
  final apiClient = ref.watch(apiClientProvider);
  final container = ref.container;
  final origin = apiClient.activeBaseUrl;
  var disposed = false;
  ref.onDispose(() => disposed = true);
  bool current() =>
      !disposed &&
      apiClient.activeBaseUrl == origin &&
      container.read(clientSocketCredentialRevisionProvider) == revision;

  if (!isLoggedIn || isLoading) {
    // Even a disconnected transport can have a credential queued for recovery.
    unawaited(service.disconnect());
    return;
  }

  unawaited(
    Future<void>.microtask(() async {
      if (!current()) return;
      try {
        final token = await apiClient.getWebSocketToken();
        if (!current()) return;
        if (token == null) {
          await service.disconnect();
          return;
        }
        await service.connect(token, serverUrl: _socketUrlFromApiBase(origin));
      } catch (error) {
        if (!current()) return;
        ClientLogService.instance.add(
          type: 'websocket_setup_error',
          level: 'warning',
          message: 'Не удалось начать подключение WebSocket',
          data: {'errorType': error.runtimeType.toString()},
        );
        debugPrint('[WS] Setup error: ${error.runtimeType}');
      }
    }),
  );
});
