import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';

import '../../../core/utils/locale_text.dart';
import 'cargo_chat_design.dart';

mixin CargoChatMessageActions<T extends ConsumerStatefulWidget>
    on ConsumerState<T> {
  final chatTextController = TextEditingController();
  ChatMessage? quotedReply;
  int? openMessageActionsId;
  ChatMessage? editingMessage;
  FocusNode? composerFocus;
  String? _draftBeforeEdit;
  bool savingMessage = false;
  bool isSendingLocally = false;

  bool get chatIsMounted;
  Future<bool> editChatMessage(ChatMessage message, String content);
  Future<bool> deleteChatMessage(ChatMessage message);
  void showChatError(String error);

  bool _canManageMessage(ChatMessage message) =>
      message.isFromClient &&
      message.channel == 'app' &&
      message.contentType == 'text' &&
      message.metadata == null &&
      message.attachments.isEmpty;

  void finishEditing() {
    final draft = _draftBeforeEdit ?? '';
    setState(() {
      editingMessage = null;
      _draftBeforeEdit = null;
      chatTextController.value = TextEditingValue(
        text: draft,
        selection: TextSelection.collapsed(offset: draft.length),
      );
    });
  }

  Future<void> saveMessageEdit(ChatMessage message, String text) async {
    if (text.isEmpty || !chatIsMounted) return;
    setState(() => savingMessage = true);
    try {
      final saved = await editChatMessage(message, text);
      if (chatIsMounted && saved) finishEditing();
    } catch (error) {
      if (chatIsMounted) _showMessageActionError(error, deleting: false);
    } finally {
      if (chatIsMounted) setState(() => savingMessage = false);
    }
  }

  void _showMessageActionError(Object error, {required bool deleting}) {
    final status = error is DioException ? error.response?.statusCode : null;
    showChatError(switch (status) {
      401 => tr(
        context,
        ru: 'Войдите снова, чтобы продолжить.',
        zh: '请重新登录后继续。',
      ),
      403 || 404 => tr(
        context,
        ru: 'Это сообщение больше недоступно для изменения.',
        zh: '无法再修改此消息。',
      ),
      409 =>
        deleting
            ? tr(
                context,
                ru: 'Сообщение изменилось. Повторите удаление.',
                zh: '消息已更改，请重试删除。',
              )
            : tr(
                context,
                ru: 'Сообщение уже изменилось. Закройте редактирование и откройте его снова.',
                zh: '消息已更改，请关闭编辑后重新打开。',
              ),
      _ =>
        deleting
            ? tr(
                context,
                ru: 'Не удалось удалить сообщение. Попробуйте ещё раз.',
                zh: '无法删除消息，请重试。',
              )
            : tr(
                context,
                ru: 'Не удалось сохранить изменение. Текст остался в поле.',
                zh: '无法保存修改，文本仍在输入框中。',
              ),
    });
  }

  void beginReply(ChatMessage message) {
    if (!chatIsMounted || savingMessage || isSendingLocally) return;
    if (editingMessage != null) finishEditing();
    setState(() {
      openMessageActionsId = null;
      quotedReply = message;
    });
    composerFocus?.requestFocus();
  }

  void setMessageActions(ChatMessage message, bool open) {
    if (open && savingMessage) return;
    if (!open && openMessageActionsId != message.id) return;
    setState(() => openMessageActionsId = open ? message.id : null);
  }

  void _beginEditing(ChatMessage message) {
    if (!chatIsMounted ||
        !_canManageMessage(message) ||
        savingMessage ||
        isSendingLocally) {
      return;
    }
    if (editingMessage == null) _draftBeforeEdit = chatTextController.text;
    setState(() {
      openMessageActionsId = null;
      editingMessage = message;
      chatTextController.value = TextEditingValue(
        text: message.content,
        selection: TextSelection.collapsed(offset: message.content.length),
      );
    });
    composerFocus?.requestFocus();
  }

  List<Widget> messageActions(ChatMessage message) {
    final canManage = _canManageMessage(message);
    return [
      if (message.content.isNotEmpty)
        CargoChatActionIcon(
          label: tr(context, ru: 'Скопировать текст', zh: '复制文本'),
          icon: 'paymentChatCopy',
          onPressed: () {
            setMessageActions(message, false);
            Clipboard.setData(ClipboardData(text: message.content));
          },
        ),
      if (canManage) ...[
        CargoChatActionIcon(
          label: tr(context, ru: 'Изменить', zh: '编辑'),
          icon: 'paymentChatEdit',
          onPressed: () => _beginEditing(message),
        ),
        CargoChatActionIcon(
          label: tr(context, ru: 'Удалить сообщение', zh: '删除消息'),
          icon: 'paymentChatTrash',
          danger: true,
          onPressed: () {
            setMessageActions(message, false);
            _confirmMessageDeletion(message);
          },
        ),
      ],
    ];
  }

  Future<void> _confirmMessageDeletion(ChatMessage message) async {
    final confirmed = await confirmCargoChatMessageDeletion(context, message);
    if (!chatIsMounted ||
        confirmed != true ||
        savingMessage ||
        isSendingLocally) {
      return;
    }
    setState(() => savingMessage = true);
    try {
      final deleted = await deleteChatMessage(message);
      if (chatIsMounted && deleted) {
        if (editingMessage?.id == message.id) finishEditing();
        if (quotedReply?.id == message.id) setState(() => quotedReply = null);
      }
    } catch (error) {
      if (chatIsMounted) _showMessageActionError(error, deleting: true);
    } finally {
      if (chatIsMounted) setState(() => savingMessage = false);
    }
  }
}
