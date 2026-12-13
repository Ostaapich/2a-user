import 'package:twoalogistic_shared/twoalogistic_shared.dart';

/// Optional pagination; old servers still return their complete conversation.
class ChatHistoryPage {
  const ChatHistoryPage(this.conversation, {this.hasMore = false});

  final ChatConversation conversation;
  final bool hasMore;

  factory ChatHistoryPage.fromJson(Map<String, dynamic> json) {
    final conversation = Map<String, dynamic>.from(json['conversation'] as Map);
    conversation['messages'] = json['messages'] as List? ?? const [];
    final pagination = json['pagination'];
    return ChatHistoryPage(
      ChatConversation.fromJson(conversation),
      hasMore: pagination is Map && pagination['hasMore'] == true,
    );
  }
}

/// Повторное событие прочтения сохраняет исходный список и не обновляет UI.
List<ChatMessage> markClientMessagesRead(List<ChatMessage> messages) {
  List<ChatMessage>? updated;
  for (var i = 0; i < messages.length; i++) {
    final message = messages[i];
    if (message.isFromClient && !message.isRead) {
      updated ??= List.of(messages);
      updated[i] = message.copyWith(isRead: true);
    }
  }
  return updated ?? messages;
}

/// Новые сообщения обычно приходят по порядку. Запоздалый ответ опроса
/// может содержать сообщения старше уже полученных через WebSocket.
List<ChatMessage> appendChatMessages(
  List<ChatMessage> current,
  List<ChatMessage> additions,
) {
  final merged = [...current, ...additions];
  for (var i = current.length; i < merged.length; i++) {
    if (i > 0 && merged[i - 1].id > merged[i].id) {
      merged.sort((a, b) => a.id.compareTo(b.id));
      break;
    }
  }
  return merged;
}
