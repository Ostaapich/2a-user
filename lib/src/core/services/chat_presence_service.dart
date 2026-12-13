import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/api_client.dart';

/// Тип чата для отслеживания присутствия
enum ChatType { support, payment }

/// Состояние присутствия клиента в чатах
class ChatPresenceState {
  final ChatType? openChat;
  final int? conversationId;
  final bool isAppInBackground;

  const ChatPresenceState({
    this.openChat,
    this.conversationId,
    this.isAppInBackground = false,
  });

  ChatPresenceState copyWith({
    ChatType? openChat,
    int? conversationId,
    bool? isAppInBackground,
    bool clearChat = false,
  }) {
    return ChatPresenceState(
      openChat: clearChat ? null : (openChat ?? this.openChat),
      conversationId: clearChat
          ? null
          : (conversationId ?? this.conversationId),
      isAppInBackground: isAppInBackground ?? this.isAppInBackground,
    );
  }
}

/// Провайдер для ChatPresenceService
final chatPresenceServiceProvider = Provider<ChatPresenceService>((ref) {
  final service = ChatPresenceService(ref.read(apiClientProvider));
  ref.onDispose(service.dispose);
  return service;
});

/// Сервис для управления присутствием клиента в чатах
///
/// Когда клиент открывает чат, сервис информирует сервер.
/// Сервер не будет отправлять push-уведомления пока чат открыт.
class ChatPresenceService {
  final ApiClient _apiClient;
  Timer? _heartbeatTimer;
  int _revision = 0;
  ChatType? _active;
  bool _paused = false;

  // Интервал heartbeat (каждые 2 минуты)
  static const Duration _heartbeatInterval = Duration(minutes: 2);

  ChatPresenceService(this._apiClient);

  /// Уведомить сервер что клиент открыл чат
  Future<void> openChat(ChatType chatType, {int? conversationId}) async {
    _stopHeartbeat();
    _paused = false;
    _active = chatType;
    final revision = _revision;
    try {
      await _apiClient.put(
        '/client/chat-presence',
        data: {
          'chatType': chatType.name,
          'conversationId': conversationId,
          'isOpen': true,
        },
      );
      debugPrint(
        '[ChatPresence] Opened ${chatType.name} chat (conversation: $conversationId)',
      );

      // A close, logout or another chat may have superseded this request.
      if (revision == _revision) _startHeartbeat(chatType, conversationId);
    } catch (e) {
      debugPrint('[ChatPresence] Error opening chat: $e');
      // Не выбрасываем ошибку - это не критично для работы приложения
    }
  }

  /// Уведомить сервер что клиент закрыл чат
  Future<void> closeChat(ChatType chatType) async {
    try {
      if (_active == chatType) _stopHeartbeat();

      await _apiClient.put(
        '/client/chat-presence',
        data: {'chatType': chatType.name, 'isOpen': false},
      );
      debugPrint('[ChatPresence] Closed ${chatType.name} chat');
    } catch (e) {
      debugPrint('[ChatPresence] Error closing chat: $e');
    }
  }

  /// Уведомить сервер что приложение ушло в фон
  /// Закрывает все чаты
  Future<void> onAppPaused() async {
    if (_paused) return;
    _paused = true;
    _stopHeartbeat();
    final revision = _revision;
    try {
      await _apiClient.delete('/client/chat-presence');
      debugPrint('[ChatPresence] App paused - cleared all presence');
    } catch (e) {
      if (revision == _revision) _paused = false;
      debugPrint('[ChatPresence] Error clearing presence on pause: $e');
    }
  }

  /// Уведомить сервер что приложение вернулось из фона
  /// Нужно заново открыть чат если он был открыт
  Future<void> onAppResumed(ChatType? currentChat, int? conversationId) async {
    if (currentChat != null) {
      await openChat(currentChat, conversationId: conversationId);
    }
  }

  /// Запустить heartbeat для поддержания присутствия
  void _startHeartbeat(ChatType chatType, int? conversationId) {
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) async {
      try {
        await _apiClient.put(
          '/client/chat-presence',
          data: {
            'chatType': chatType.name,
            'conversationId': conversationId,
            'isOpen': true,
          },
        );
        debugPrint('[ChatPresence] Heartbeat sent for ${chatType.name} chat');
      } catch (e) {
        debugPrint('[ChatPresence] Heartbeat error: $e');
      }
    });
  }

  /// Остановить heartbeat
  void _stopHeartbeat() {
    _revision++;
    _active = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  /// Сразу останавливает heartbeat перед очисткой токена.
  void stopForLogout() {
    _stopHeartbeat();
  }

  /// Освободить ресурсы
  void dispose() {
    _stopHeartbeat();
  }
}
