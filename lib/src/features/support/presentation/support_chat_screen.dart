// ignore_for_file: deprecated_member_use
import '../../../core/ui/app_skeleton.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'chat_draft_send.dart';
import 'support_ai_typing_indicator.dart';
import 'support_chat_status.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/ui/tutorial_card.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_keyboard_dismiss.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../core/services/chat_presence_service.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/domain/notification_item.dart';
import '../../shell/application/shell_branch_provider.dart';
import '../../chat/presentation/cargo_chat_design.dart';
import '../../chat/presentation/cargo_chat_message.dart';
import '../../chat/presentation/cargo_chat_message_actions.dart';
import '../../chat/presentation/cargo_chat_quick_send.dart';
import '../../../core/ui/cargo_design.dart';
import '../../post/presentation/post_design.dart';
import '../data/chat_provider.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import '../../../core/utils/locale_text.dart';

class SupportChatScreen extends ConsumerStatefulWidget {
  final String? initialMessage;
  final bool standalone;
  final bool post;

  const SupportChatScreen({
    super.key,
    this.initialMessage,
    this.standalone = false,
    this.post = false,
  });

  @override
  ConsumerState<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends ConsumerState<SupportChatScreen>
    with WidgetsBindingObserver, CargoChatMessageActions<SupportChatScreen> {
  @override
  bool get chatIsMounted => mounted && !_isDisposed;

  @override
  Future<bool> editChatMessage(ChatMessage message, String content) =>
      _chatController.editMessage(message, content);

  @override
  Future<bool> deleteChatMessage(ChatMessage message) =>
      _chatController.deleteMessage(message);

  final _scrollController = ScrollController();
  bool _isDisposed = false;
  bool _opening = true;
  bool? _standaloneRouteActive;
  late final IsChatScreenOpenNotifier _screenOpenNotifier;
  late final ChatPresenceService _chatPresenceService;
  late final PushNotificationService _notificationService;
  late final ChatController _chatController;

  final GlobalKey _messagesAreaKey = GlobalKey();
  final GlobalKey _inputAreaKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _screenOpenNotifier = ref.read(isChatScreenOpenProvider.notifier);
    _chatPresenceService = ref.read(chatPresenceServiceProvider);
    _notificationService = ref.read(pushNotificationServiceProvider);
    _chatController = ref.read(chatControllerProvider.notifier);
    WidgetsBinding.instance.addObserver(this);
    _initNotifications();

    // Загружаем чат и открываем presence
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _isDisposed) return;
      final isActive = _isCurrentSupportView && _appIsForeground;
      if (widget.standalone) _standaloneRouteActive = isActive;
      _screenOpenNotifier.set(isActive);
      _chatController.setRealtimeActive(isActive);
      if (isActive) {
        unawaited(
          ref.read(notificationsControllerProvider.notifier).markTypesRead({
            NotificationType.chatMessage,
          }),
        );
      }
      await _chatController.loadConversation();
      if (!mounted || _isDisposed) return;
      setState(() => _opening = false);

      // Если есть начальное сообщение - устанавливаем его в текстовое поле
      if (widget.initialMessage != null && widget.initialMessage!.isNotEmpty) {
        chatTextController.text = widget.initialMessage!;
      }

      if (isActive && _isCurrentSupportView && _appIsForeground) {
        await _notifyServerChatOpened();
      }
    });

    // Очищаем уведомления при открытии чата
  }

  /// Уведомить сервер что чат открыт
  Future<void> _notifyServerChatOpened() async {
    final chatState = ref.read(chatControllerProvider);
    final conversationId = chatState.conversation?.id;
    await _chatPresenceService.openChat(
      ChatType.support,
      conversationId: conversationId,
    );
  }

  Future<void> _initNotifications() async {
    await _notificationService.initialize();
  }

  bool get _isCurrentSupportView => widget.standalone
      ? (ModalRoute.of(context)?.isCurrent ?? false)
      : ref.read(activeShellBranchIndexProvider) == ShellBranchIndex.support;

  bool get _appIsForeground {
    final state = WidgetsBinding.instance.lifecycleState;
    return state == null || state == AppLifecycleState.resumed;
  }

  void _syncStandaloneRouteActivity() {
    final active = _isCurrentSupportView && _appIsForeground;
    if (_standaloneRouteActive == active) return;
    _standaloneRouteActive = active;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDisposed || _standaloneRouteActive != active) return;
      _setScreenActive(active);
    });
  }

  void _setScreenActive(bool isActive) {
    if (_isDisposed) return;
    _screenOpenNotifier.set(isActive);
    _chatController.setRealtimeActive(isActive);

    if (isActive) {
      unawaited(
        ref.read(notificationsControllerProvider.notifier).markTypesRead({
          NotificationType.chatMessage,
        }),
      );
      unawaited(_notifyServerChatOpened());
      return;
    }

    unawaited(_chatPresenceService.closeChat(ChatType.support));
  }

  @override
  void dispose() {
    _isDisposed = true;

    try {
      _screenOpenNotifier.set(false);
      _chatController.setRealtimeActive(false);
      unawaited(_chatPresenceService.closeChat(ChatType.support));
    } catch (_) {}

    // Не используем ref в dispose() - это небезопасно
    // ref.read() выполняется асинхронно при деактивации виджета

    WidgetsBinding.instance.removeObserver(this);
    chatTextController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted || _isDisposed) return;
    if (!_isCurrentSupportView) return;
    _screenOpenNotifier.set(state == AppLifecycleState.resumed);
    if (widget.standalone) {
      final active = state == AppLifecycleState.resumed;
      _standaloneRouteActive = active;
      if (!active) unawaited(_chatPresenceService.closeChat(ChatType.support));
    }
    debugPrint('App lifecycle state changed to: $state');

    if (state == AppLifecycleState.resumed) {
      _chatController.setRealtimeActive(true);
      // setRealtimeActive restores visible history, including edits and deletions.
      // Уведомляем сервер что чат снова открыт
      _notifyServerChatOpened();
    } else {
      _chatController.setRealtimeActive(false);
      if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.hidden) {
        // Уведомляем сервер что приложение ушло в фон
        ref.read(chatPresenceServiceProvider).onAppPaused();
      }
    }
  }

  Future<void> _handleMessageSend(String text) async {
    if (!chatIsMounted || isSendingLocally || savingMessage) return;
    if (editingMessage case final message?) {
      await saveMessageEdit(message, text.trim());
      return;
    }
    final replyTo = quotedReply;
    final chatState = ref.read(chatControllerProvider);
    if (chatState.isSending || chatState.isUploading) return;
    final attachments = chatState.pendingAttachments;
    if (text.trim().isEmpty && attachments.isEmpty) return;

    setState(() => isSendingLocally = true);
    try {
      HapticFeedback.lightImpact();
      final success = await sendChatDraft(
        controller: chatTextController,
        text: text,
        isMounted: () => chatIsMounted,
        send: () => _chatController.sendMessage(
          text,
          attachmentIds: attachments.map((file) => file.id).toList(),
          replyToMessageId: replyTo?.id,
        ),
      );
      if (!mounted || _isDisposed) return;
      if (success) {
        if (quotedReply == replyTo) setState(() => quotedReply = null);
        _scrollToBottom();
      } else {
        showChatError(
          tr(
            context,
            ru: 'Не удалось отправить сообщение. Текст и вложения сохранены.',
            zh: '无法发送消息，文本和附件已保留。',
          ),
        );
      }
    } finally {
      if (chatIsMounted) setState(() => isSendingLocally = false);
    }
  }

  void _showAttachmentPicker() => showCargoChatAttachmentPicker(
    context,
    forReceipts: false,
    onCamera: _pickImageFromCamera,
    onGallery: _pickImageFromGallery,
    onDocument: _pickDocumentFile,
  );

  void _showQuickSendSheet() =>
      showCargoChatQuickSendSheet(context, _handleMessageSend);

  Future<void> _pickImageFromCamera() async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
        requestFullMetadata: false, // Конвертирует HEIC в JPEG на iOS
      );
      if (image != null) {
        // Читаем bytes напрямую из XFile для избежания проблем с iOS sandbox
        final bytes = await image.readAsBytes();
        final fileName = image.name.isNotEmpty
            ? image.name
            : 'photo_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await _uploadFileFromBytes(bytes, fileName);
      }
    } catch (_) {
      if (mounted) {
        showChatError(tr(context, ru: 'Ошибка при съёмке', zh: '拍照错误'));
      }
    }
  }

  /// Выбрать изображение из галереи
  Future<void> _pickImageFromGallery() async {
    debugPrint('📷 [Gallery] Starting image picker via file_picker...');
    try {
      // Используем file_picker вместо image_picker для обхода проблемы с HDR на iOS
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        allowCompression: false,
        compressionQuality: 0,
      );

      debugPrint(
        '📷 [Gallery] file_picker returned: ${result != null ? "file selected" : "null/cancelled"}',
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        debugPrint('📷 [Gallery] File name: ${file.name}');
        debugPrint('📷 [Gallery] File size: ${file.size}');

        final bytes = await file.xFile.readAsBytes();

        if (bytes.isEmpty) {
          debugPrint('📷 [Gallery] ERROR: could not read file bytes');
          if (mounted) {
            showChatError(
              tr(context, ru: 'Не удалось прочитать файл', zh: '无法读取文件'),
            );
          }
          return;
        }

        debugPrint('📷 [Gallery] Bytes read: ${bytes.length}');

        // Определяем имя файла
        String fileName = file.name;
        if (fileName.isEmpty) {
          fileName = 'image_${DateTime.now().millisecondsSinceEpoch}.jpg';
        }

        debugPrint('📷 [Gallery] Uploading ${bytes.length} bytes as $fileName');
        await _uploadFileFromBytes(bytes, fileName);
        debugPrint('📷 [Gallery] Upload completed');
      }
    } catch (e, stack) {
      debugPrint('📷 [Gallery] ERROR: $e');
      debugPrint('📷 [Gallery] Stack: $stack');
      if (mounted) {
        showChatError(
          tr(context, ru: 'Ошибка при выборе изображения', zh: '选择图片错误'),
        );
      }
    }
  }

  /// Выбрать документ (PDF, Word, Excel и др.)
  Future<void> _pickDocumentFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'pdf',
          'doc',
          'docx',
          'xls',
          'xlsx',
          'csv',
          'ppt',
          'pptx',
          'txt',
          'rtf',
          'zip',
          'rar',
          '7z',
        ],
      );
      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;

        final bytes = await file.xFile.readAsBytes();

        if (bytes.isEmpty) {
          if (mounted) {
            showChatError(
              tr(context, ru: 'Не удалось прочитать файл', zh: '无法读取文件'),
            );
          }
          return;
        }

        // Проверка размера (10MB)
        if (bytes.length > 10 * 1024 * 1024) {
          if (mounted) {
            showChatError(
              tr(
                context,
                ru: 'Файл слишком большой. Максимум 10 МБ',
                zh: '文件太大。最大 10 MB',
              ),
            );
          }
          return;
        }

        final fileName = file.name.isNotEmpty
            ? file.name
            : 'document_${DateTime.now().millisecondsSinceEpoch}';

        await _uploadFileFromBytes(bytes, fileName);
      }
    } catch (_) {
      if (mounted) {
        showChatError(tr(context, ru: 'Ошибка при выборе файла', zh: '选择文件错误'));
      }
    }
  }

  /// Загрузить файл из bytes на сервер (для iOS)
  Future<void> _uploadFileFromBytes(Uint8List bytes, String fileName) async {
    debugPrint(
      '📤 [Upload] _uploadFileFromBytes called with ${bytes.length} bytes, fileName: $fileName',
    );

    final chatState = ref.read(chatControllerProvider);
    final conversationId = chatState.conversation?.id;

    debugPrint('📤 [Upload] conversationId: $conversationId');

    if (conversationId == null) {
      debugPrint('📤 [Upload] ERROR: conversationId is null!');
      if (mounted) {
        showChatError(tr(context, ru: 'Чат не инициализирован', zh: '聊天未初始化'));
      }
      return;
    }

    if (bytes.isEmpty) {
      debugPrint('📤 [Upload] ERROR: bytes are empty!');
      if (mounted) {
        showChatError(tr(context, ru: 'Файл пустой', zh: '文件为空'));
      }
      return;
    }

    debugPrint('📤 [Upload] Calling controller.uploadFileFromBytes...');
    final result = await ref
        .read(chatControllerProvider.notifier)
        .uploadFileFromBytes(bytes, fileName);

    debugPrint(
      '📤 [Upload] Result: ${result != null ? "success" : "null/error"}',
    );
    if (result == null && mounted) {
      showChatError(tr(context, ru: 'Ошибка при загрузке файла', zh: '上传文件错误'));
    }
  }

  @override
  void showChatError(String message) {
    if (!mounted) return;
    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.fixed,
      ),
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // Хранение контекста Showcase для вызова next()

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(activeShellBranchIndexProvider, (previous, next) {
      if (widget.standalone || previous == next) return;
      _setScreenActive(next == ShellBranchIndex.support && _appIsForeground);
    });
    if (widget.standalone) _syncStandaloneRouteActivity();
    ref.listen(chatControllerProvider, (before, next) {
      final previousLast = before?.messages.lastOrNull?.id;
      final latest = next.messages.lastOrNull?.id;
      if (latest != null &&
          latest != previousLast &&
          (!_scrollController.hasClients ||
              _scrollController.position.extentAfter < 160)) {
        _scrollToBottom();
      }
    });

    final postal = widget.post ? PostDesign(context) : null;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final shellBottomInset = widget.standalone && !widget.post
        ? AppLayout.bottomBarObstruction(context) + 12
        : MediaQuery.viewPaddingOf(context).bottom + 12;
    final keyboardBottomInset = widget.post ? 10.0 : keyboardInset + 10;
    final composerBottomInset =
        AppKeyboardDismissRegion.isKeyboardVisibleOf(context)
        ? keyboardBottomInset
        : shellBottomInset;

    return TutorialScreenWrapper(
      screenKey: 'support',
      steps: [
        TutorialStep(
          icon: Icons.support_agent_rounded,
          title: tr(
            context,
            ru: 'Чат поддержки',
            en: 'Support chat',
            be: 'Чат падтрымкі',
            zh: '支持聊天',
          ),
          description: tr(
            context,
            ru: 'Напишите нам любой вопрос. Менеджер ответит в рабочее время. История сообщений сохраняется.',
            en: 'Write us any questions. Manager will answer during working hours. Message history is saved.',
            be: 'Напішыце нам любое пытанне. Менеджэр адкажа ў працоўны час. Гісторыя паведамленняў захоўваецца.',
            zh: '给我们写任何问题。 经理会在工作时间回答。 信息历史被保存 。',
          ),
          targetKey: _messagesAreaKey,
        ),
        TutorialStep(
          icon: Icons.attach_file_rounded,
          title: tr(
            context,
            ru: 'Вложения',
            en: 'Investments',
            be: 'Далучэнні',
            zh: '投资',
          ),
          description: tr(
            context,
            ru: 'Прикрепите фото или файл к сообщению — это поможет быстрее разобраться с вопросом.',
            en: 'Attach the photo or file to the message, which will help us to understand the question more quickly.',
            be: 'Прымацуйце фота або файл да паведамлення - гэта дапаможа хутчэй разабрацца з пытаннем.',
            zh: '将照片或文件附在信息后,这将有助于我们更迅速地理解问题。',
          ),
          targetKey: _inputAreaKey,
        ),
        TutorialStep(
          icon: Icons.send_rounded,
          title: tr(
            context,
            ru: 'Отправка',
            en: 'Send',
            be: 'Адпраўка',
            zh: '发送',
          ),
          description: tr(
            context,
            ru: 'Введите текст или выберите вложение и нажмите отправку.',
            en: 'Enter the text or select an attachment and press the dispatch.',
            be: 'Увядзіце тэкст або выберыце далучэнне і націсніце адпраўку.',
            zh: '输入文本或选择附件并按发件人键。',
          ),
          targetKey: _inputAreaKey,
        ),
      ],
      child: Scaffold(
        backgroundColor: postal != null
            ? (postal.wide ? postal.surface : postal.background)
            : CargoDesign(context).background,
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          top: false,
          bottom: false,
          child: Column(
            children: [
              if (!widget.standalone) ...[
                if (!AppLayout.useSideNavigation(context))
                  SizedBox(height: AppLayout.topBarTotalHeight(context) - 3),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: CargoChatPageHeader(
                    title: tr(context, ru: 'Чат поддержки', zh: '客服聊天'),
                    spacing: 8,
                  ),
                ),
                const SizedBox(height: 13),
              ],
              Expanded(key: _messagesAreaKey, child: _buildMessagesList()),
            ],
          ),
        ),
        bottomNavigationBar: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: EdgeInsets.only(bottom: composerBottomInset),
          child: _buildInputField(),
        ),
      ),
    );
  }

  Widget _buildMessagesList() {
    final chatState = ref.watch(chatControllerProvider);

    if ((_opening || chatState.isLoading) && chatState.messages.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AppSkeleton(
          kind: SkeletonKind.chat,
          post: widget.post,
          label: tr(context, ru: 'Загружаем переписку', zh: '正在加载聊天记录'),
        ),
      );
    }
    final messages = chatState.messages;
    if (messages.isEmpty) {
      final failure = chatState.loadFailure;
      return SupportChatStatus(
        failure: failure,
        onRetry:
            failure == null ||
                failure == SupportChatLoadFailure.denied ||
                failure == SupportChatLoadFailure.session
            ? null
            : _chatController.loadConversation,
      );
    }
    if (!_scrollController.hasClients) _scrollToBottom();
    final quotes = ChatMessageQuotes(messages);

    final list = ListView.builder(
      controller: _scrollController,
      padding: widget.post && PostDesign(context).wide
          ? const EdgeInsets.symmetric(horizontal: 19, vertical: 6)
          : const EdgeInsets.symmetric(horizontal: 16),
      itemCount: messages.length + (chatState.hasMoreHistory ? 1 : 0),
      addAutomaticKeepAlives: false,
      addSemanticIndexes: false,
      itemBuilder: (context, index) {
        if (chatState.hasMoreHistory && index == 0) {
          return TextButton(
            onPressed: chatState.isLoadingHistory ? null : _loadOlderMessages,
            child: Text(
              tr(
                context,
                ru: chatState.isLoadingHistory
                    ? 'Загрузка…'
                    : chatState.historyError
                    ? 'Не удалось загрузить. Повторить'
                    : 'Предыдущие сообщения',
                zh: chatState.isLoadingHistory
                    ? '加载中…'
                    : chatState.historyError
                    ? '加载失败，重试'
                    : '更早的消息',
              ),
            ),
          );
        }
        final i = index - (chatState.hasMoreHistory ? 1 : 0);
        final message = messages[i];
        final date = message.createdAt.toLocal();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0 ||
                !DateUtils.isSameDay(messages[i - 1].createdAt.toLocal(), date))
              CargoChatDateDivider(
                date: date,
                padding: widget.post
                    ? const EdgeInsets.only(top: 13, bottom: 7)
                    : const EdgeInsets.only(bottom: 13),
              ),
            CargoChatSwipeRow(
              key: ValueKey('support.chat.swipe.${message.id}'),
              actionsOpen: openMessageActionsId == message.id,
              onActionsChanged: (open) => setMessageActions(message, open),
              onReply: () => beginReply(message),
              actions: messageActions(message),
              child: CargoChatMessageBubble(
                post: widget.post,
                message: message,
                quotedMessage: quotes[message.replyToMessageId],
                staffIcon: 'supportChatAvatar',
                staffIconSize: 20,
                bubbleKey: ValueKey('support.chat.message.${message.id}'),
              ),
            ),
          ],
        );
      },
    );
    return Column(
      children: [
        Expanded(child: list),
        if (chatState.isAssistantTyping)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: SupportAiTypingIndicator(),
          ),
      ],
    );
  }

  Future<void> _loadOlderMessages() async {
    if (!_scrollController.hasClients) return;
    final offset = _scrollController.offset;
    final oldExtent = _scrollController.position.maxScrollExtent;
    await _chatController.loadOlderMessages();
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      _scrollController.jumpTo(
        (offset + position.maxScrollExtent - oldExtent).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    });
  }

  Widget _buildInputField() {
    final chatState = ref.watch(chatControllerProvider);
    return CargoChatComposer(
      post: widget.post,
      key: _inputAreaKey,
      controller: chatTextController,
      trainingTargetId: 'support.message',
      editing: editingMessage,
      replyTo: quotedReply,
      attachments: [
        for (final file in chatState.pendingAttachments)
          (
            name: file.fileName,
            remove: () => _chatController.removePendingAttachment(file.id),
          ),
      ],
      isUploading: chatState.isUploading,
      busy: chatState.isSending || isSendingLocally || savingMessage,
      savingEdit: savingMessage,
      onFocusAvailable: (node) => composerFocus = node,
      onCancelEdit: finishEditing,
      onCancelReply: () => setState(() => quotedReply = null),
      onAttach: _showAttachmentPicker,
      onQuickSend: _showQuickSendSheet,
      onSend: _handleMessageSend,
    );
  }
}
