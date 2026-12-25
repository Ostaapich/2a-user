// ignore_for_file: deprecated_member_use
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../support/presentation/chat_draft_send.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../../../core/ui/tutorial_card.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_keyboard_dismiss.dart';
import '../../../core/services/app_foreground.dart';
import '../../../core/services/push_notification_service.dart';
import '../../../core/services/chat_presence_service.dart';
import '../../../core/utils/locale_text.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../post/presentation/post_widgets.dart';
import '../../post/presentation/post_payment.dart';
import '../../invoices/presentation/cargo_invoice_design.dart';
import '../../notifications/application/notifications_controller.dart';
import '../../notifications/domain/notification_item.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import '../data/payment_chat_provider.dart';
import '../../chat/presentation/cargo_chat_design.dart';
import '../../chat/presentation/cargo_chat_message.dart';
import '../../chat/presentation/cargo_chat_message_actions.dart';
import '../../chat/presentation/cargo_chat_quick_send.dart';

class PaymentChatScreen extends ConsumerStatefulWidget {
  final bool postDelivery;
  final String? initialMessage;
  final String? invoiceId;
  final String? invoiceNumber;
  final double? amount;
  final double? totalCostCny;
  final double? totalCostRub;
  final double? clientRubRate;
  final double? clientYuanRate;

  const PaymentChatScreen({
    super.key,
    this.initialMessage,
    this.postDelivery = false,
    this.invoiceId,
    this.invoiceNumber,
    this.amount,
    this.totalCostCny,
    this.totalCostRub,
    this.clientRubRate,
    this.clientYuanRate,
  });

  @override
  ConsumerState<PaymentChatScreen> createState() => _PaymentChatScreenState();
}

class _PaymentChatScreenState extends ConsumerState<PaymentChatScreen>
    with CargoChatMessageActions<PaymentChatScreen> {
  final _scrollController = ScrollController();

  @override
  Future<bool> editChatMessage(ChatMessage message, String content) =>
      _paymentChatController.editMessage(message, content);

  @override
  Future<bool> deleteChatMessage(ChatMessage message) =>
      _paymentChatController.deleteMessage(message);

  final bool _showQuickActions = false;

  // Локальный флаг защиты от двойной отправки (синхронный, выставляется раньше isSending в контроллере)

  // Флаг защиты от вызова ref после disposal
  bool _isDisposed = false;
  bool _started = false;
  bool _opening = true;
  bool _routeVisible = false;
  bool _foreground = false;
  bool _active = false;
  late final IsPaymentChatScreenOpenNotifier _screenOpenNotifier;
  late final ChatPresenceService _chatPresenceService;
  late final PushNotificationService _notificationService;
  late final PaymentChatController _paymentChatController;

  final GlobalKey _messagesAreaKey = GlobalKey();
  final GlobalKey _inputAreaKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _screenOpenNotifier = ref.read(isPaymentChatScreenOpenProvider.notifier);
    _chatPresenceService = ref.read(chatPresenceServiceProvider);
    _notificationService = ref.read(pushNotificationServiceProvider);
    _paymentChatController = ref.read(paymentChatControllerProvider.notifier);
    ref.listenManual(appForegroundProvider, (_, visible) {
      _foreground = visible;
      _syncActivity();
    }, fireImmediately: true);
    _initNotifications();

    // Загружаем чат и открываем presence
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!chatIsMounted) return;
      _started = true;
      _syncActivity(initial: true);
      await _paymentChatController.loadConversation();
      if (!chatIsMounted) return;
      setState(() => _opening = false);

      // Если есть начальное сообщение об оплате счёта - отправляем его сразу
      if (widget.invoiceId != null && widget.initialMessage != null) {
        await _sendInitialInvoiceMessage();
        if (!chatIsMounted) return;
      } else if (widget.initialMessage != null &&
          widget.initialMessage!.isNotEmpty) {
        // Просто устанавливаем текст в поле (старое поведение)
        chatTextController.text = widget.initialMessage!;
      }

      // Уведомляем сервер что чат открыт (для блокировки push-уведомлений)
      await _notifyServerChatOpened();
    });

    // Очищаем уведомления при открытии чата
  }

  @override
  bool get chatIsMounted => mounted && !_isDisposed;

  /// Уведомить сервер что чат открыт
  Future<void> _notifyServerChatOpened() async {
    if (!chatIsMounted || !_active || !_foreground || !_routeVisible) return;
    final chatState = ref.read(paymentChatControllerProvider);
    final conversationId = chatState.conversation?.id;
    await _chatPresenceService.openChat(
      ChatType.payment,
      conversationId: conversationId,
    );
  }

  Future<void> _initNotifications() async {
    await _notificationService.initialize();
  }

  @override
  void dispose() {
    _isDisposed = true;

    try {
      _screenOpenNotifier.set(false);
      _paymentChatController.setRealtimeActive(false);
      _chatPresenceService.closeChat(ChatType.payment);
    } catch (_) {}

    chatTextController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (_routeVisible == visible) return;
    _routeVisible = visible;
    if (_started) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncActivity());
    }
  }

  void _syncActivity({bool initial = false}) {
    if (!chatIsMounted || !_started) return;
    final active = _foreground && _routeVisible;
    if (_active == active) return;
    _active = active;
    _screenOpenNotifier.set(active);
    _paymentChatController.setRealtimeActive(active);
    if (active) {
      unawaited(
        ref.read(notificationsControllerProvider.notifier).markTypesRead({
          NotificationType.paymentChatMessage,
        }),
      );
      if (!initial && !ref.read(paymentChatControllerProvider).isLoading) {
        unawaited(_notifyServerChatOpened());
      }
    } else if (_foreground) {
      unawaited(_chatPresenceService.closeChat(ChatType.payment));
    } else {
      unawaited(_chatPresenceService.onAppPaused());
    }
  }

  // Флаг чтобы отправить начальное сообщение только один раз
  bool _initialMessageSent = false;

  Future<void> _handleMessageSend(
    String text, {
    Map<String, dynamic>? metadata,
  }) async {
    if (!chatIsMounted) return;
    if (isSendingLocally || savingMessage) return;
    if (editingMessage case final message?) {
      await saveMessageEdit(message, text.trim());
      return;
    }
    final replyTo = quotedReply;

    final chatState = ref.read(paymentChatControllerProvider);
    final pendingAttachments = chatState.pendingAttachments;

    // Если нет текста и нет вложений - ничего не делаем
    if (text.trim().isEmpty && pendingAttachments.isEmpty) return;

    isSendingLocally = true;
    try {
      HapticFeedback.lightImpact();
      // Собираем ID вложений
      final attachmentIds = pendingAttachments
          .map((a) => a['id'] as int)
          .toList();

      final success = await sendChatDraft(
        controller: chatTextController,
        text: text,
        isMounted: () => mounted && chatIsMounted,
        send: () => ref
            .read(paymentChatControllerProvider.notifier)
            .sendMessage(
              text.isEmpty ? tr(context, ru: 'Файл', zh: '文件') : text,
              metadata: metadata,
              attachmentIds: attachmentIds,
              replyToMessageId: replyTo?.id,
            ),
      );

      if (success && chatIsMounted) {
        if (quotedReply == replyTo) setState(() => quotedReply = null);
        // Очищаем pending attachments
        ref
            .read(paymentChatControllerProvider.notifier)
            .clearPendingAttachments();
        // Прокрутка вниз после отправки
        _scrollToBottom();
      } else if (mounted && chatIsMounted) {
        showChatError(
          tr(
            context,
            ru: 'Не удалось отправить сообщение. Текст и вложения сохранены.',
            zh: '无法发送消息，文本和附件已保留。',
          ),
        );
      }
    } finally {
      isSendingLocally = false;
    }
  }

  /// Показать диалог выбора типа вложения
  void _showAttachmentPicker() => showCargoChatAttachmentPicker(
    context,
    forReceipts: true,
    onCamera: _pickImageFromCamera,
    onGallery: _pickImageFromGallery,
    onDocument: _pickDocumentFile,
  );

  /// Выбрать изображение с камеры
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
        showChatError(tr(context, ru: 'Ошибка при съёмке', zh: '拍照时出错'));
      }
    }
  }

  /// Выбрать изображение из системной галереи.
  Future<void> _pickImageFromGallery() async {
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (image == null) return;

      final bytes = await image.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) {
          showChatError(
            tr(context, ru: 'Не удалось прочитать изображение', zh: '无法读取图片'),
          );
        }
        return;
      }

      final fileName = image.name.isNotEmpty
          ? image.name
          : 'image_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await _uploadFileFromBytes(bytes, fileName);
    } catch (_) {
      if (mounted) {
        showChatError(
          tr(context, ru: 'Ошибка при выборе изображения', zh: '选择图片时出错'),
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
                zh: '文件太大。最大10 MB',
              ),
            );
          }
          return;
        }

        final fileName = file.name.isNotEmpty
            ? file.name
            : 'document_${DateTime.now().millisecondsSinceEpoch}.pdf';

        await _uploadFileFromBytes(bytes, fileName);
      }
    } catch (_) {
      if (mounted) {
        showChatError(
          tr(context, ru: 'Ошибка при выборе файла', zh: '选择文件时出错'),
        );
      }
    }
  }

  /// Загрузить файл из bytes на сервер (для iOS)
  Future<void> _uploadFileFromBytes(Uint8List bytes, String fileName) async {
    if (!chatIsMounted) return;
    final chatState = ref.read(paymentChatControllerProvider);
    final conversationId = chatState.conversation?.id;

    if (conversationId == null) {
      if (mounted) {
        showChatError(tr(context, ru: 'Чат не инициализирован', zh: '聊天未初始化'));
      }
      return;
    }

    if (bytes.isEmpty) {
      if (mounted) {
        showChatError(tr(context, ru: 'Файл пустой', zh: '文件为空'));
      }
      return;
    }

    final result = await ref
        .read(paymentChatControllerProvider.notifier)
        .uploadFileFromBytes(bytes, fileName, conversationId);

    if (result == null) {
      if (!mounted || _isDisposed) return;
      showChatError(tr(context, ru: 'Ошибка при загрузке файла', zh: '文件上传失败'));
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

  /// Отправить начальное сообщение с информацией о счёте (если есть)
  Future<void> _sendInitialInvoiceMessage() async {
    if (_initialMessageSent) return;
    if (widget.initialMessage == null || widget.initialMessage!.isEmpty) return;

    _initialMessageSent = true;

    Map<String, dynamic>? metadata;
    if (widget.invoiceId != null) {
      metadata = {
        'type': 'invoice_payment_request',
        'invoiceId': widget.invoiceId,
        'invoiceNumber': widget.invoiceNumber,
        'amount': widget.amount,
        if (widget.totalCostCny != null) 'totalCostCny': widget.totalCostCny,
        if (widget.totalCostRub != null) 'totalCostRub': widget.totalCostRub,
        if (widget.clientRubRate != null) 'clientRubRate': widget.clientRubRate,
        if (widget.clientYuanRate != null)
          'clientYuanRate': widget.clientYuanRate,
      };
    }

    await _handleMessageSend(widget.initialMessage!, metadata: metadata);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showQuickSendSheet() =>
      showCargoChatQuickSendSheet(context, _handleMessageSend);

  @override
  Widget build(BuildContext context) {
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    ref.listen(paymentChatControllerProvider, (previous, next) {
      final previousLast = previous?.messages.lastOrNull?.id;
      final nextLast = next.messages.lastOrNull?.id;
      if (nextLast != null &&
          nextLast != previousLast &&
          (!_scrollController.hasClients ||
              _scrollController.position.extentAfter < 160)) {
        _scrollToBottom();
      }
    });
    if (widget.postDelivery) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: PostSectionTitle(
              tr(context, ru: 'Чат по оплате', zh: '付款聊天'),
              subtitle: tr(
                context,
                ru: 'Карта нероссийского банка',
                zh: '非俄罗斯银行卡',
              ),
              onBack: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(height: 16),
          Expanded(key: _messagesAreaKey, child: _buildMessagesList()),
          _buildInputField(),
          const SizedBox(height: 12),
        ],
      );
    }
    final bottomSafeInset = MediaQuery.viewPaddingOf(context).bottom;
    final composerBottomInset =
        AppKeyboardDismissRegion.isKeyboardVisibleOf(context)
        ? keyboardInset + 10
        : bottomSafeInset + 12;

    return TutorialScreenWrapper(
      screenKey: 'payment_chat',
      steps: [
        TutorialStep(
          icon: Icons.payments_rounded,
          title: tr(
            context,
            ru: 'Чат по оплате',
            en: 'Payment chat',
            be: 'Чат па аплаце',
            zh: '付款聊天',
          ),
          description: tr(
            context,
            ru: 'Здесь обсуждается оплата счетов. Напишите, если есть вопросы по сумме или реквизитам.',
            en: 'Here we discuss the payment of invoices, write if there are any questions about the amount or the details.',
            be: 'Тут абмяркоўваецца аплата рахункаў. Напішыце, калі ёсць пытанні па суме або рэквізітам.',
            zh: '我们在这里讨论账单的支付问题, 写下是否有关于金额或细节的疑问。',
          ),
          targetKey: _messagesAreaKey,
        ),
        TutorialStep(
          icon: Icons.receipt_rounded,
          title: tr(
            context,
            ru: 'Прикрепить чек',
            en: 'Attach the receipt',
            be: 'Прымацаваць чэк',
            zh: '附上收据',
          ),
          description: tr(
            context,
            ru: 'После оплаты нажмите значок скрепки и прикрепите скриншот или чек — это ускорит подтверждение платежа.',
            en: 'Once paid, press the clip pin and attach a screenchamber or receipt — this will speed up the payment confirmation.',
            be: 'Пасля аплаты націсніце значок скрепки і прымацуйце скрыншот або чэк - гэта паскорыць пацверджанне плацяжу.',
            zh: '一旦付款,按剪贴针,并附上屏幕复印机或收据——这将加快付款确认。',
          ),
          targetKey: _inputAreaKey,
        ),
      ],
      child: Scaffold(
        backgroundColor: CargoDesign(context).background,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            SafeArea(
              top: false, // Контент скроллится под топ-меню
              bottom: false,
              child: Column(
                children: [
                  SizedBox(
                    height:
                        AppLayout.topBarTopMarginFor(context) +
                        AppLayout.topBarHeightFor(context) +
                        AppLayout.topBarBottomGapFor(context),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: CargoChatPageHeader(
                      title: tr(context, ru: 'Чат по оплате', zh: '付款聊天'),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Список сообщений
                  Expanded(key: _messagesAreaKey, child: _buildMessagesList()),

                  // Панель быстрых действий
                  if (_showQuickActions) _buildQuickActionsBar(),
                ],
              ),
            ),
          ],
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
    final chatState = ref.watch(paymentChatControllerProvider);

    if (chatState.messages.isEmpty && (_opening || chatState.isLoading)) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AppSkeleton(
          kind: SkeletonKind.chat,
          post: widget.postDelivery,
          label: tr(context, ru: 'Загружаем переписку', zh: '正在加载聊天记录'),
        ),
      );
    }

    if (chatState.error != null && chatState.messages.isEmpty) {
      final design = CargoDesign(context);
      return Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(12),
          decoration: design.box(color: design.inset, radius: 13),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              Text(
                tr(context, ru: 'Не удалось загрузить чат', zh: '无法加载聊天'),
                style: design.text(15, FontWeight.w800),
              ),
              OutlinedButton(
                style: design.outline(),
                onPressed: _paymentChatController.loadConversation,
                child: Text(tr(context, ru: 'Повторить', zh: '重试')),
              ),
            ],
          ),
        ),
      );
    }

    final messages = chatState.messages;

    if (messages.isEmpty) {
      return _buildEmptyState();
    }

    // Older history is prepended; it must not send the reader to the bottom.
    if (!_scrollController.hasClients) _scrollToBottom();
    final quotes = ChatMessageQuotes(messages);

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      itemCount: messages.length + (chatState.hasMoreHistory ? 1 : 0),
      addAutomaticKeepAlives: false,
      addSemanticIndexes: false,
      itemBuilder: (context, index) {
        if (chatState.hasMoreHistory && index == 0) {
          return TextButton(
            onPressed: chatState.isLoadingHistory
                ? null
                : () async {
                    final previousExtent = _scrollController.hasClients
                        ? _scrollController.position.maxScrollExtent
                        : 0.0;
                    final previousOffset = _scrollController.hasClients
                        ? _scrollController.offset
                        : 0.0;
                    await ref
                        .read(paymentChatControllerProvider.notifier)
                        .loadOlderMessages();
                    if (!mounted) return;
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted && _scrollController.hasClients) {
                        final position = _scrollController.position;
                        _scrollController.jumpTo(
                          (previousOffset +
                                  position.maxScrollExtent -
                                  previousExtent)
                              .clamp(0.0, position.maxScrollExtent),
                        );
                      }
                    });
                  },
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
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (i == 0 ||
                !DateUtils.isSameDay(
                  messages[i - 1].createdAt.toLocal(),
                  message.createdAt.toLocal(),
                ))
              CargoChatDateDivider(date: message.createdAt.toLocal()),
            CargoChatSwipeRow(
              key: ValueKey('payment.chat.swipe.${message.id}'),
              actionsOpen: openMessageActionsId == message.id,
              onActionsChanged: (open) => setMessageActions(message, open),
              onReply: () => beginReply(message),
              actions: messageActions(message),
              child: _buildMessageBubble(message, quotes),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMessageBubble(ChatMessage message, ChatMessageQuotes quotes) {
    final meta = message.metadata;
    if (meta != null && meta['type'] == 'invoice_payment_request') {
      final invoiceId = meta['invoiceId']?.toString();
      if (invoiceId != null) {
        return _InvoicePaymentBubble(
          message: message,
          invoiceId: invoiceId,
          post: widget.postDelivery && invoiceId == widget.invoiceId,
        );
      }
    }

    return CargoChatMessageBubble(
      post: widget.postDelivery,
      message: message,
      quotedMessage: quotes[message.replyToMessageId],
      staffIcon: 'invoiceWallet',
      bubbleKey: ValueKey('payment.chat.message.${message.id}'),
    );
  }

  Widget _buildEmptyState() => CargoChatEmptyState(
    icon: 'menuPayment',
    description: tr(
      context,
      ru: 'Здесь можно уточнить сумму счёта или отправить чек после оплаты.',
      zh: '你可以在此查询账单金额或在付款后发送凭证。',
    ),
  );

  Widget _buildQuickActionsBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
      ),
      child: Row(
        children: [
          Expanded(
            child: _QuickActionButton(
              icon: Icons.local_shipping_rounded,
              label: tr(context, ru: 'Отправить трек', zh: '发送运单'),
              onTap: _showQuickSendSheet,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _QuickActionButton(
              icon: Icons.receipt_long_rounded,
              label: tr(context, ru: 'Отправить счёт', zh: '发送发票'),
              onTap: _showQuickSendSheet,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField() {
    final chatState = ref.watch(paymentChatControllerProvider);
    return CargoChatComposer(
      post: widget.postDelivery,
      key: _inputAreaKey,
      controller: chatTextController,
      trainingTargetId: 'payment.message',
      editing: editingMessage,
      replyTo: quotedReply,
      attachments: [
        for (final file in chatState.pendingAttachments)
          (
            name:
                file['fileName']?.toString() ??
                tr(context, ru: 'Чек', zh: '凭证'),
            remove: file['id'] == null
                ? null
                : () => _paymentChatController.removePendingAttachment(
                    file['id'].toString(),
                  ),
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

class _QuickActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuickActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFE8F5E9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF4CAF50).withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 18, color: const Color(0xFF4CAF50)),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Color(0xFF4CAF50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InvoicePaymentBubble extends ConsumerWidget {
  const _InvoicePaymentBubble({
    required this.message,
    required this.invoiceId,
    required this.post,
  });
  final bool post;

  final ChatMessage message;
  final String invoiceId;

  double? _metadataDouble(Map<String, dynamic> metadata, String key) {
    final value = metadata[key];
    if (value is num) return value.toDouble();
    return value is String
        ? double.tryParse(value.trim().replaceAll(',', '.'))
        : null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invoice = ref.watch(invoiceByIdProvider(invoiceId)).asData?.value;
    final design = CargoDesign(context);
    final meta = message.metadata ?? const <String, dynamic>{};
    final number =
        invoice?.invoiceNumber ?? meta['invoiceNumber']?.toString() ?? '—';
    final code = invoice?.status ?? meta['invoiceStatus']?.toString();
    final amounts = NumberFormat.decimalPatternDigits(
      locale: AppCopy.languageOf(context),
      decimalDigits: 2,
    );
    final totalUsd = invoice?.totalCostUsd ?? _metadataDouble(meta, 'amount');
    final totalCny =
        invoice?.totalCostCny ?? _metadataDouble(meta, 'totalCostCny');
    final totalRub =
        invoice?.totalCostRub ?? _metadataDouble(meta, 'totalCostRub');
    final rubRate =
        invoice?.clientRubRate ?? _metadataDouble(meta, 'clientRubRate');
    final yuanRate =
        invoice?.clientYuanRate ?? _metadataDouble(meta, 'clientYuanRate');
    final isMe = message.isFromClient;
    if (post && isMe) {
      return PostPaymentRequest(
        number: number,
        rub: totalRub,
        usd: totalUsd,
        status: code,
      );
    }

    Widget amount(String label, String value) => Row(
      spacing: 8,
      children: [
        Expanded(
          child: Text(
            label,
            style: design.text(13, FontWeight.w600, color: design.secondary),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: design.text(14, FontWeight.w800),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: LayoutBuilder(
        builder: (context, constraints) => Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: (constraints.maxWidth - (isMe ? 54 : 40)).clamp(0.0, 480.0),
            padding: const EdgeInsets.all(12),
            decoration: design.box(
              color: isMe ? design.muted : design.surface,
              radius: 15,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Row(
                  spacing: 7,
                  children: [
                    CargoIcon('invoiceReceipt', width: 18, color: design.ink),
                    Expanded(
                      child: Text(
                        tr(context, ru: 'Запрос на оплату', zh: '付款请求'),
                        style: design.text(15, FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                Text(
                  tr(
                    context,
                    ru: 'Счёт $number',
                    en: 'Invoice $number',
                    be: 'Рахунак $number',
                    zh: '账单 $number',
                  ),
                  style: design.text(15, FontWeight.w800),
                ),
                if (code != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CargoInvoiceStatus(
                      cargoInvoiceStatus(
                        context,
                        code,
                        fallback: invoice?.statusName,
                      ),
                      filled: true,
                    ),
                  ),
                if (totalUsd != null)
                  amount(
                    tr(context, ru: 'Доллары', zh: '美元'),
                    '\$${amounts.format(totalUsd)}',
                  ),
                if (totalRub != null && totalRub > 0)
                  amount(
                    tr(context, ru: 'Рубли', zh: '卢布'),
                    '${amounts.format(totalRub)} ₽',
                  ),
                if (totalCny != null && totalCny > 0)
                  amount(
                    tr(context, ru: 'Юани', zh: '人民币'),
                    '${amounts.format(totalCny)} ¥',
                  ),
                if (rubRate != null || yuanRate != null) ...[
                  Divider(height: 1, color: design.border),
                  if (rubRate != null)
                    amount(
                      tr(context, ru: r'Курс $/₽', zh: r'汇率 $/₽'),
                      amounts.format(rubRate),
                    ),
                  if (yuanRate != null)
                    amount(
                      tr(context, ru: r'Курс $/¥', zh: r'汇率 $/¥'),
                      amounts.format(yuanRate),
                    ),
                ],
                Text(
                  DateFormat('HH:mm').format(message.createdAt.toLocal()),
                  textAlign: TextAlign.end,
                  style: design.text(
                    12,
                    FontWeight.w600,
                    color: design.secondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
