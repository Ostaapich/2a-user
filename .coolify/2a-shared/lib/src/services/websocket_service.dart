import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as IO;

import '../models/common/delta_event.dart';

/// Статус подключения WebSocket
enum SocketConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
}

/// Диагностическое событие WebSocket для клиентских логов.
class SocketDiagnosticEvent {
  const SocketDiagnosticEvent({
    required this.type,
    required this.level,
    required this.message,
    this.status,
    this.data,
  });

  final String type;
  final String level;
  final String message;
  final SocketConnectionStatus? status;
  final Map<String, dynamic>? data;

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'level': level,
      'message': message,
      if (status != null) 'status': status!.name,
      if (data != null && data!.isNotEmpty) 'data': data,
    };
  }
}

/// Сервис для управления WebSocket подключением
class WebSocketService {
  IO.Socket? _socket;
  String? _token;
  final _rejectedTokensByUrl = <String, String>{};
  int _connectionGeneration = 0;
  bool _authenticationRecoveryAttempted = false;
  Timer? _authenticationRecoveryTimer;
  final String _serverUrl;
  final Future<String?> Function(String rejectedToken, String serverUrl)?
  _onAuthenticationRejected;

  final _connectionStatusController =
      StreamController<SocketConnectionStatus>.broadcast();
  Stream<SocketConnectionStatus> get connectionStatus =>
      _connectionStatusController.stream;

  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messages => _messageController.stream;

  final _conversationUpdateController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get conversationUpdates =>
      _conversationUpdateController.stream;

  final _typingController = StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get typing => _typingController.stream;

  final _presenceController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get presence => _presenceController.stream;

  final _messageEditedController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messageEdited =>
      _messageEditedController.stream;

  final _messageDeletedController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messageDeleted =>
      _messageDeletedController.stream;

  final _messagesReadController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get messagesRead =>
      _messagesReadController.stream;

  final _dataChangedController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get dataChanged => _dataChangedController.stream;

  final _taskPresenceController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get taskPresence =>
      _taskPresenceController.stream;

  final _taskPresenceDisconnectController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get taskPresenceDisconnect =>
      _taskPresenceDisconnectController.stream;

  final _taskDeltaController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get taskDelta => _taskDeltaController.stream;

  final _assemblyDeltaController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get assemblyDelta =>
      _assemblyDeltaController.stream;

  final _employeeChatPresenceController =
      StreamController<Map<String, dynamic>>.broadcast();
  Stream<Map<String, dynamic>> get employeeChatPresence =>
      _employeeChatPresenceController.stream;

  // === Delta Sync streams ===
  final _deltaController = StreamController<DeltaEvent>.broadcast();
  Stream<DeltaEvent> get deltas => _deltaController.stream;

  final _deltaBatchController = StreamController<DeltaBatchEvent>.broadcast();
  Stream<DeltaBatchEvent> get deltaBatches => _deltaBatchController.stream;

  /// Fires when connection is restored after a disconnect.
  /// Providers should do a full refetch when this fires.
  final _reconnectedController = StreamController<void>.broadcast();
  Stream<void> get reconnected => _reconnectedController.stream;

  final _diagnosticController =
      StreamController<SocketDiagnosticEvent>.broadcast();
  Stream<SocketDiagnosticEvent> get diagnostics => _diagnosticController.stream;

  bool _wasConnected = false;
  bool _refreshAfterBackground = false;
  DateTime? _disconnectedAt;
  DateTime? _connectStateStartedAt;
  String? _lastConnectionError;

  // Heartbeat & force reconnect
  String? _lastConnectedUrl;
  Timer? _heartbeatTimer;
  Timer? _connectWatchdogTimer;
  bool _isForceReconnecting = false;
  static const _heartbeatInterval = Duration(seconds: 30);
  static const _forceReconnectAfter = Duration(seconds: 120);
  static const _connectTimeout = Duration(seconds: 20);
  static const _staleConnectingAfter = Duration(seconds: 25);
  static const _authenticationRecoveryDelay = Duration(minutes: 1);

  SocketConnectionStatus _currentStatus = SocketConnectionStatus.disconnected;
  SocketConnectionStatus get currentStatus => _currentStatus;

  final Map<String, dynamic> _authMetadata;

  WebSocketService({
    required String serverUrl,
    Map<String, dynamic> authMetadata = const {},
    Future<String?> Function(String rejectedToken, String serverUrl)?
    onAuthenticationRejected,
  }) : _serverUrl = serverUrl,
       _authMetadata = Map.unmodifiable(authMetadata),
       _onAuthenticationRejected = onAuthenticationRejected;

  dynamic _normalizeSocketValue(dynamic value) {
    if (value is Map) {
      return value.map(
        (key, nestedValue) =>
            MapEntry(key.toString(), _normalizeSocketValue(nestedValue)),
      );
    }
    if (value is List) {
      return value.map(_normalizeSocketValue).toList();
    }
    return value;
  }

  Map<String, dynamic>? _normalizeSocketMap(dynamic data) {
    final normalized = _normalizeSocketValue(data);
    if (normalized is Map<String, dynamic>) {
      return normalized;
    }
    return null;
  }

  void _emitDiagnostic({
    required String type,
    required String level,
    required String message,
    Map<String, dynamic>? data,
  }) {
    if (_diagnosticController.isClosed) return;
    _diagnosticController.add(
      SocketDiagnosticEvent(
        type: type,
        level: level,
        message: message,
        status: _currentStatus,
        data: {
          if (_lastConnectedUrl != null) 'serverUrl': _lastConnectedUrl,
          if (_lastConnectionError != null)
            'lastConnectionError': _lastConnectionError,
          if (_connectStateStartedAt != null)
            'connectStateAgeMs': DateTime.now()
                .difference(_connectStateStartedAt!)
                .inMilliseconds,
          if (data != null) ...data,
        },
      ),
    );
  }

  void _emitReconnectedIfDisconnectedLongEnough(String source) {
    final disconnectedAt = _disconnectedAt;
    _disconnectedAt = null;

    if (disconnectedAt == null) {
      print(
        'WebSocket $source without disconnect timestamp — skipping refetch',
      );
      return;
    }

    final disconnectDuration = DateTime.now().difference(disconnectedAt);
    if (disconnectDuration.inSeconds >= 5) {
      print(
        'WebSocket $source after ${disconnectDuration.inSeconds}s — triggering full refetch',
      );
      if (!_reconnectedController.isClosed) {
        _reconnectedController.add(null);
      }
    } else {
      print(
        'WebSocket $source after ${disconnectDuration.inMilliseconds}ms — skipping refetch (too short)',
      );
    }
  }

  bool _isConnectingState(SocketConnectionStatus status) {
    return status == SocketConnectionStatus.connecting ||
        status == SocketConnectionStatus.reconnecting;
  }

  bool _isConnectStateStale() {
    if (!_isConnectingState(_currentStatus)) return false;
    final startedAt = _connectStateStartedAt;
    if (startedAt == null) return true;
    return DateTime.now().difference(startedAt) >= _staleConnectingAfter;
  }

  void _startConnectWatchdog() {
    _connectWatchdogTimer?.cancel();
    _connectWatchdogTimer = Timer(_connectTimeout, () {
      if (_socket?.connected == true) return;
      if (!_isConnectingState(_currentStatus)) return;
      _emitDiagnostic(
        type: 'connect_timeout',
        level: 'warning',
        message: 'WebSocket connection attempt timed out',
        data: {'timeoutMs': _connectTimeout.inMilliseconds},
      );
      unawaited(_forceReconnect(reason: 'connect_timeout'));
    });
  }

  void _closeSocket() {
    _connectWatchdogTimer?.cancel();
    _heartbeatTimer?.cancel();
    final socket = _socket;
    _socket = null;
    socket?.dispose();
  }

  void _destroySocketForReconnect(String reason) {
    _closeSocket();
    _disconnectedAt ??= DateTime.now();
    _updateStatus(SocketConnectionStatus.disconnected);
    _emitDiagnostic(
      type: 'socket_destroyed_for_reconnect',
      level: 'warning',
      message: 'WebSocket socket destroyed before reconnect',
      data: {'reason': reason},
    );
  }

  /// Подключиться к WebSocket серверу.
  /// [serverUrl] — если передан, переопределяет URL, указанный при создании сервиса.
  /// Это позволяет использовать актуальный хост (EU или HK) в момент соединения,
  /// даже если режим прокси был изменён после создания провайдера.
  /// Смена токена или хоста заменяет действующее соединение.
  Future<void> connect(String token, {String? serverUrl}) async {
    final url = serverUrl ?? _serverUrl;
    if (_connectionStatusController.isClosed ||
        token == _rejectedTokensByUrl[url]) {
      return;
    }
    final socket = _socket;
    if (socket != null) {
      final sameToken = token == _token;
      final sameUrl = url == _lastConnectedUrl;
      if (sameToken &&
          sameUrl &&
          (socket.connected ||
              (_isConnectingState(_currentStatus) &&
                  !_isConnectStateStale()))) {
        return;
      }
      final reason = !sameToken
          ? 'access_token_changed'
          : !sameUrl
          ? 'server_url_changed'
          : 'stale_${_currentStatus.name}';
      _destroySocketForReconnect(reason);
    }

    _authenticationRecoveryTimer?.cancel();
    _connectionGeneration++;
    _token = token;
    _lastConnectedUrl = url;
    _lastConnectionError = null;
    _updateStatus(SocketConnectionStatus.connecting);
    _emitDiagnostic(
      type: 'connect_start',
      level: 'info',
      message: 'WebSocket connection attempt started',
      data: {'serverUrl': url},
    );

    final newSocket = IO.io(
      url,
      IO.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .disableAutoConnect()
          // A cached manager can retain the previous namespace auth options.
          .enableForceNew()
          .enableReconnection()
          .setReconnectionDelay(2000)
          .setReconnectionDelayMax(30000)
          .setReconnectionAttempts(999999999)
          .setTimeout(_connectTimeout.inMilliseconds)
          .setAuth({..._authMetadata, 'token': token})
          .build(),
    );

    _socket = newSocket;
    _setupListeners(newSocket, token, url);
    _startConnectWatchdog();
    _startHeartbeat();
    newSocket.connect();
  }

  void _handleAuthenticationRejection(
    String token,
    String url,
    String message,
  ) {
    _rejectedTokensByUrl[url] = token;
    _lastConnectionError = message;
    _closeSocket();
    _disconnectedAt ??= DateTime.now();
    _updateStatus(SocketConnectionStatus.disconnected);
    _emitDiagnostic(
      type: 'authentication_rejected',
      level: 'warning',
      message: 'WebSocket authentication rejected',
    );
    print('[WS] Authentication rejected: $message');

    if (_onAuthenticationRejected == null || _authenticationRecoveryAttempted) {
      return;
    }
    _authenticationRecoveryAttempted = true;
    unawaited(_recoverAuthentication(token, url, retryIfUnavailable: true));
  }

  Future<void> _recoverAuthentication(
    String token,
    String url, {
    required bool retryIfUnavailable,
  }) async {
    final generation = _connectionGeneration;
    try {
      final renewed = await _onAuthenticationRejected?.call(token, url);
      if (generation != _connectionGeneration) return;
      if (renewed != null && renewed.isNotEmpty && renewed != token) {
        await connect(renewed, serverUrl: url);
        return;
      }
    } catch (_) {
      if (generation != _connectionGeneration) return;
      _emitDiagnostic(
        type: 'authentication_recovery_failed',
        level: 'warning',
        message: 'Could not recover WebSocket authentication',
      );
    }

    // Retry only credential recovery after a temporary failure. The WebSocket
    // stays disconnected until a different token is available for this host.
    if (retryIfUnavailable) {
      _authenticationRecoveryTimer = Timer(_authenticationRecoveryDelay, () {
        unawaited(
          _recoverAuthentication(token, url, retryIfUnavailable: false),
        );
      });
    }
  }

  void _setupListeners(IO.Socket socket, String token, String url) {
    socket.onConnect((_) {
      if (!identical(_socket, socket)) return;
      print('WebSocket connected');
      _connectWatchdogTimer?.cancel();
      _lastConnectionError = null;
      _authenticationRecoveryAttempted = false;
      final wasDisconnected = _wasConnected;
      _wasConnected = true;
      _updateStatus(SocketConnectionStatus.connected);
      _emitDiagnostic(
        type: 'connected',
        level: 'info',
        message: 'WebSocket connected',
      );
      // A suspension can hide missed events even when the old transport
      // appeared healthy. Consume the request only after namespace approval.
      if (_refreshAfterBackground) {
        _refreshAfterBackground = false;
        _disconnectedAt = null;
        _reconnectedController.add(null);
      } else if (wasDisconnected) {
        _emitReconnectedIfDisconnectedLongEnough('reconnected');
      }
    });

    socket.onDisconnect((reason) {
      if (!identical(_socket, socket)) return;
      print('WebSocket disconnected');
      _connectWatchdogTimer?.cancel();
      _disconnectedAt = DateTime.now();
      _updateStatus(SocketConnectionStatus.disconnected);
      _emitDiagnostic(
        type: 'disconnected',
        level: 'warning',
        message: 'WebSocket disconnected',
        data: {'reason': reason?.toString() ?? 'unknown'},
      );
    });

    socket.onReconnectAttempt((attempt) {
      if (!identical(_socket, socket)) return;
      print('WebSocket reconnecting...');
      _updateStatus(SocketConnectionStatus.reconnecting);
      _startConnectWatchdog();
      _emitDiagnostic(
        type: 'reconnecting',
        level: 'warning',
        message: 'WebSocket reconnecting',
        data: {'attempt': attempt?.toString() ?? 'unknown'},
      );
    });

    socket.onConnectError((error) {
      if (!identical(_socket, socket)) return;
      final message = error is Map ? error['message'] : error;
      if (message is String &&
          const {
            'Authentication error: Invalid token',
            'Authentication error: No token',
            'Authentication error: User disabled or agent inactive',
            'Authentication error: access changed',
          }.contains(message)) {
        _handleAuthenticationRejection(token, url, message);
        return;
      }
      print('WebSocket connection error: $error');
      _lastConnectionError = error?.toString();
      _emitDiagnostic(
        type: 'connect_error',
        level: 'warning',
        message: 'WebSocket connection error',
        data: {'error': error?.toString() ?? 'unknown'},
      );
    });

    socket.onError((error) {
      if (!identical(_socket, socket)) return;
      print('WebSocket error: $error');
      _lastConnectionError = error?.toString();
      _emitDiagnostic(
        type: 'error',
        level: 'warning',
        message: 'WebSocket error',
        data: {'error': error?.toString() ?? 'unknown'},
      );
    });

    socket.onReconnectFailed((_) {
      if (!identical(_socket, socket)) return;
      print('[WS] All reconnection attempts exhausted — force reconnecting');
      _forceReconnect(reason: 'reconnect_failed');
    });

    socket.onReconnectError((error) {
      if (!identical(_socket, socket)) return;
      print('[WS] Reconnect error: $error');
      _lastConnectionError = error?.toString();
      _emitDiagnostic(
        type: 'reconnect_error',
        level: 'warning',
        message: 'WebSocket reconnect error',
        data: {'error': error?.toString() ?? 'unknown'},
      );
    });

    // Chat events
    _socket!.on('new_message', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _messageController.add(normalized);
      }
    });

    _socket!.on('conversation_updated', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _conversationUpdateController.add(normalized);
      }
    });

    _socket!.on('user_typing', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _typingController.add(normalized);
      }
    });

    _socket!.on('user_presence', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _presenceController.add(normalized);
      }
    });

    _socket!.on('messages_read', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        if (!_messagesReadController.isClosed) {
          _messagesReadController.add(normalized);
        }
      }
    });

    _socket!.on('message_edited', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _messageEditedController.add(normalized);
      }
    });

    _socket!.on('message_deleted', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _messageDeletedController.add(normalized);
      }
    });

    // Data change events (real-time sync)
    _socket!.on('data_changed', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _dataChangedController.add(normalized);
      }
    });

    // Warehouse task presence events
    _socket!.on('task_presence', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _taskPresenceController.add(normalized);
      }
    });

    _socket!.on('task_presence_disconnect', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _taskPresenceDisconnectController.add(normalized);
      }
    });

    // Delta events for warehouse workers (real-time task/assembly updates)
    _socket!.on('task_delta', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _taskDeltaController.add(normalized);
      }
    });

    _socket!.on('assembly_delta', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _assemblyDeltaController.add(normalized);
      }
    });

    _socket!.on('employee_chat_presence', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        _employeeChatPresenceController.add(normalized);
      }
    });

    // === Delta Sync events (universal) ===
    _socket!.on('delta', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        try {
          final event = DeltaEvent.fromJson(normalized);
          if (!_deltaController.isClosed) {
            _deltaController.add(event);
          }
        } catch (e) {
          print('WebSocket delta parse error: $e');
        }
      }
    });

    _socket!.on('delta_batch', (data) {
      final normalized = _normalizeSocketMap(data);
      if (normalized != null) {
        try {
          final batch = DeltaBatchEvent.fromJson(normalized);
          if (!_deltaBatchController.isClosed) {
            _deltaBatchController.add(batch);
          }
        } catch (e) {
          print('WebSocket delta_batch parse error: $e');
        }
      }
    });
  }

  /// Запуск периодического heartbeat для обнаружения мёртвых соединений
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) => _checkHealth());
  }

  /// Проверка здоровья соединения
  void _checkHealth() {
    if (_isForceReconnecting) return;

    final socketConnected = _socket?.connected ?? false;

    if (!socketConnected && _isConnectStateStale() && _token != null) {
      print(
        '[WS Health] ${_currentStatus.name} for too long — force reconnecting',
      );
      _emitDiagnostic(
        type: 'stale_connect_healthcheck',
        level: 'warning',
        message: 'WebSocket connect/reconnect state is stale',
        data: {'status': _currentStatus.name},
      );
      _forceReconnect(reason: 'stale_${_currentStatus.name}_healthcheck');
      return;
    }

    // Статус connected, но сокет на самом деле мёртв
    if (!socketConnected &&
        _currentStatus == SocketConnectionStatus.connected) {
      print('[WS Health] Socket dead — status was connected, correcting');
      _disconnectedAt ??= DateTime.now();
      _updateStatus(SocketConnectionStatus.disconnected);
    }

    // Статус disconnected, но сокет на самом деле жив (маловероятно, но защита)
    if (socketConnected && _currentStatus != SocketConnectionStatus.connected) {
      print(
        '[WS Health] Socket alive but status was ${_currentStatus.name}, correcting',
      );
      _updateStatus(SocketConnectionStatus.connected);
      return;
    }

    // Слишком долго без соединения — пересоздаём сокет полностью
    if (!socketConnected && _disconnectedAt != null && _token != null) {
      final disconnectedFor = DateTime.now().difference(_disconnectedAt!);
      if (disconnectedFor >= _forceReconnectAfter) {
        print(
          '[WS Health] Disconnected for ${disconnectedFor.inSeconds}s — force reconnecting',
        );
        _forceReconnect(reason: 'disconnected_healthcheck');
      }
    }
  }

  /// Полное пересоздание сокета (когда socket.io reconnect зависает).
  /// Приватная реализация — вызывается из внутренних health-check и
  /// reconnect_failed handler. Для внешнего использования см. [forceReconnect].
  Future<void> _forceReconnect({
    String reason = 'manual',
    bool refreshAfterBackground = false,
  }) async {
    if (_isForceReconnecting) return;
    final token = _token;
    final url = _lastConnectedUrl ?? _serverUrl;
    if (token == null || token == _rejectedTokensByUrl[url]) return;
    if (refreshAfterBackground) _refreshAfterBackground = true;
    _isForceReconnecting = true;

    try {
      print('[WS] Force reconnect: destroying old socket (reason=$reason)');
      _emitDiagnostic(
        type: 'force_reconnect_start',
        level: 'warning',
        message: 'WebSocket force reconnect started',
        data: {'reason': reason},
      );
      _destroySocketForReconnect(reason);

      _isForceReconnecting = false;
      await connect(token, serverUrl: url);
    } catch (e) {
      print('[WS] Force reconnect error: $e');
      _lastConnectionError = e.toString();
      _emitDiagnostic(
        type: 'force_reconnect_error',
        level: 'warning',
        message: 'WebSocket force reconnect failed',
        data: {'reason': reason, 'error': e.toString()},
      );
      _isForceReconnecting = false;
      // Heartbeat перезапустится при следующем connect()
    }
  }

  /// После длительной приостановки приложения обновляем данные через
  /// [reconnected], даже если само переподключение заняло меньше пяти секунд.
  Future<void> reconnectAfterBackground() =>
      _forceReconnect(reason: 'app_resumed', refreshAfterBackground: true);

  /// Для обычного переподключения сохраняется порог длительности разрыва.
  Future<void> forceReconnect({String reason = 'manual'}) =>
      _forceReconnect(reason: reason);

  /// Полностью пересоздаёт сокет на новом ingress.
  Future<void> forceReconnectTo({
    required String serverUrl,
    String reason = 'server_url_changed',
  }) async {
    final token = _token;
    if (token == null || token == _rejectedTokensByUrl[serverUrl]) return;
    _lastConnectedUrl = serverUrl;
    await _forceReconnect(reason: reason);
  }

  /// Присоединиться к комнате разговора
  void joinConversation(int conversationId) {
    _socket?.emit('join_conversation', conversationId);
  }

  /// Покинуть комнату разговора
  void leaveConversation(int conversationId) {
    _socket?.emit('leave_conversation', conversationId);
  }

  /// Отправить индикатор набора текста
  void sendTyping(int conversationId, bool isTyping) {
    _socket?.emit('typing', {
      'conversationId': conversationId,
      'isTyping': isTyping,
    });
  }

  /// Отправить уведомление о прочтении сообщения
  void sendMessageRead(int conversationId, int messageId) {
    _socket?.emit('message_read', {
      'conversationId': conversationId,
      'messageId': messageId,
    });
  }

  /// Отправить статус присутствия
  void sendPresence(int conversationId, bool isOpen) {
    _socket?.emit('presence', {
      'conversationId': conversationId,
      'isOpen': isOpen,
    });
  }

  /// Отправить фокус на задаче/сборке (warehouse presence)
  void sendTaskFocus(String taskId) {
    _socket?.emit('task_focus', {'taskId': taskId});
  }

  /// Отправить blur с задачи/сборки (warehouse presence)
  void sendTaskBlur(String taskId) {
    _socket?.emit('task_blur', {'taskId': taskId});
  }

  void _updateStatus(SocketConnectionStatus status) {
    if (_currentStatus != status) {
      _connectStateStartedAt = _isConnectingState(status)
          ? DateTime.now()
          : null;
    } else if (_isConnectingState(status)) {
      _connectStateStartedAt ??= DateTime.now();
    }
    _currentStatus = status;
    if (!_connectionStatusController.isClosed) {
      _connectionStatusController.add(status);
    }
  }

  /// Отключиться от WebSocket сервера
  Future<void> disconnect() async {
    if (_token == null && _socket == null) return;
    _authenticationRecoveryTimer?.cancel();
    _connectionGeneration++;
    _token = null;
    _rejectedTokensByUrl.clear();
    _authenticationRecoveryAttempted = false;
    _isForceReconnecting = false;
    _closeSocket();
    _wasConnected = false;
    _refreshAfterBackground = false;
    _disconnectedAt = null;
    _connectStateStartedAt = null;
    _lastConnectionError = null;
    _updateStatus(SocketConnectionStatus.disconnected);
  }

  /// Освободить ресурсы
  void dispose() {
    _connectWatchdogTimer?.cancel();
    _heartbeatTimer?.cancel();
    disconnect();
    _connectionStatusController.close();
    _messageController.close();
    _conversationUpdateController.close();
    _typingController.close();
    _presenceController.close();
    _messageEditedController.close();
    _messageDeletedController.close();
    _messagesReadController.close();
    _dataChangedController.close();
    _taskPresenceController.close();
    _taskPresenceDisconnectController.close();
    _taskDeltaController.close();
    _assemblyDeltaController.close();
    _employeeChatPresenceController.close();
    _deltaController.close();
    _deltaBatchController.close();
    _reconnectedController.close();
    _diagnosticController.close();
  }

  /// Проверить статус подключения
  bool get isConnected => _currentStatus == SocketConnectionStatus.connected;
}
