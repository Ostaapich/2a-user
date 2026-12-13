import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import '../../helpers/keyboard_acceptance.dart';
import '../../helpers/pixso_render.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/desktop_side_nav.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/app_shell.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_skeleton.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/chat_presence_service.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_keyboard_dismiss.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/payment_chat/data/payment_chat_provider.dart';
import 'package:twoalogisticcabineuser/src/features/payment_chat/presentation/payment_chat_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/support/data/chat_provider.dart';
import 'package:twoalogisticcabineuser/src/features/support/presentation/support_chat_screen.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_support_screen.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_pricing.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/shell/application/shell_branch_provider.dart';

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['TEST'], activeCode: 'TEST');
}

class _Support extends ChatController {
  _Support({this.loadPending});
  final Completer<void>? loadPending;
  final activity = <bool>[];
  @override
  ChatState build() => const ChatState();
  @override
  Future<void> loadConversation() async {
    await loadPending?.future;
  }

  @override
  void setRealtimeActive(bool active) => activity.add(active);
  @override
  Future<void> pollNewMessages() async {}
}

class _Payment extends PaymentChatController {
  @override
  PaymentChatState build() => const PaymentChatState();
  @override
  Future<void> loadConversation() async {}
  @override
  void setRealtimeActive(bool active) => activity.add(active);
  final activity = <bool>[];
}

class _PaymentWithHistory extends _Payment {
  _PaymentWithHistory({this.withReceipt = false, this.post = false});
  final bool post;
  final bool withReceipt;
  int? quotedId;
  int? editedId;
  int? deletedId;
  bool failEdit = false;

  @override
  PaymentChatState build() {
    final date = DateTime(2026, 11, 20, 18);
    ChatMessage message(int id, String content, {bool fromClient = false}) =>
        ChatMessage(
          id: id,
          conversationId: 42,
          senderType: fromClient ? 'client' : 'employee',
          senderId: fromClient ? 1 : 2,
          senderName: fromClient ? 'Анна' : 'Менеджер',
          contentType: 'text',
          content: content,
          metadata: post && fromClient
              ? const {
                  'type': 'invoice_payment_request',
                  'invoiceId': '44',
                  'invoiceNumber': 'POST-0248',
                  'totalCostRub': 1490,
                }
              : null,
          channel: 'app',
          isRead: !fromClient,
          isEdited: false,
          createdAt: date.add(Duration(minutes: id)),
          updatedAt: date.add(Duration(minutes: id)),
        );
    return PaymentChatState(
      conversation: ChatConversation(
        id: 42,
        agentId: 1,
        status: 'open',
        priority: 'normal',
        createdAt: date,
        updatedAt: date,
      ),
      messages: [
        message(1, 'Готовы ответить на ваши вопросы по оплате.'),
        message(2, 'Спасибо, буду ждать.', fromClient: true),
      ],
      pendingAttachments: withReceipt
          ? [
              {'id': 3, 'fileName': 'Чек СЧ-403.pdf'},
            ]
          : [],
    );
  }

  @override
  Future<bool> sendMessage(
    String content, {
    Map<String, dynamic>? metadata,
    List<int>? attachmentIds,
    int? replyToMessageId,
  }) async {
    quotedId = replyToMessageId;
    state = state.copyWith(
      messages: [
        ...state.messages,
        state.messages.last.copyWith(
          id: state.messages.last.id + 1,
          content: content,
          replyToMessageId: replyToMessageId,
        ),
      ],
    );
    return true;
  }

  @override
  Future<bool> editMessage(ChatMessage message, String content) async {
    if (failEdit) throw StateError('failed');
    editedId = message.id;
    state = state.copyWith(
      messages: [
        for (final current in state.messages)
          current.id == message.id
              ? current.copyWith(content: content, isEdited: true)
              : current,
      ],
    );
    return true;
  }

  @override
  Future<bool> deleteMessage(ChatMessage message) async {
    deletedId = message.id;
    state = state.copyWith(
      messages: state.messages.where((item) => item.id != message.id).toList(),
    );
    return true;
  }
}

class _SupportWithHistory extends _Support {
  _SupportWithHistory({required this.withAttachment});

  final bool withAttachment;
  int? quotedId;
  int? editedId;
  int? deletedId;
  bool failEdit = false;

  @override
  ChatState build() {
    final fixture = _PaymentWithHistory().build();
    return ChatState(
      conversation: fixture.conversation,
      messages: fixture.messages,
      pendingAttachments: withAttachment
          ? const [
              ChatAttachment(
                id: 3,
                fileName: 'Чек СЧ-403.pdf',
                fileType: 'application/pdf',
                url: '/attachments/3',
              ),
            ]
          : [],
    );
  }

  @override
  Future<bool> sendMessage(
    String content, {
    List<int>? attachmentIds,
    int? replyToMessageId,
  }) async {
    quotedId = replyToMessageId;
    state = state.copyWith(
      messages: [
        ...state.messages,
        state.messages.last.copyWith(
          id: state.messages.last.id + 1,
          content: content,
          replyToMessageId: replyToMessageId,
        ),
      ],
      pendingAttachments: [],
    );
    return true;
  }

  @override
  Future<bool> editMessage(ChatMessage message, String content) async {
    if (failEdit) throw StateError('failed');
    editedId = message.id;
    state = state.copyWith(
      messages: [
        for (final current in state.messages)
          current.id == message.id
              ? current.copyWith(content: content, isEdited: true)
              : current,
      ],
    );
    return true;
  }

  @override
  Future<bool> deleteMessage(ChatMessage message) async {
    deletedId = message.id;
    state = state.copyWith(
      messages: state.messages.where((item) => item.id != message.id).toList(),
    );
    return true;
  }
}

class _Push implements PushNotificationService {
  @override
  Future<void> initialize({void Function(String? route)? onTap}) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Presence extends ChatPresenceService {
  _Presence() : super(ApiClient());
  int opens = 0, closes = 0;
  @override
  Future<void> openChat(ChatType type, {int? conversationId}) async {
    opens++;
  }

  @override
  Future<void> closeChat(ChatType type) async {
    closes++;
  }

  @override
  Future<void> onAppPaused() async {}
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
  @override
  Future<void> markTypesRead(Set<NotificationType> types) async {}
}

void main() {
  setUpAll(() async {
    if (!kIsWeb) await loadKeyboardAcceptanceFonts();
    await initializeDateFormatting('ru');
    await initializeDateFormatting('zh');
  });

  testWidgets('payment chat pauses when hidden and preserves the draft', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'tutorial_payment_chat': true});
    final prefs = await SharedPreferences.getInstance();
    final payment = _Payment();
    final presence = _Presence();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          paymentChatControllerProvider.overrideWith(() => payment),
          chatPresenceServiceProvider.overrideWithValue(presence),
          pushNotificationServiceProvider.overrideWithValue(_Push()),
          notificationsControllerProvider.overrideWith(_Notifications.new),
        ],
        child: const MaterialApp(home: PaymentChatScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'draft');
    final lifecycle = tester.binding.handleAppLifecycleStateChanged;
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.paused);
    await tester.pump();
    expect(payment.activity, [true, false]);
    expect(presence.opens, 1);
    lifecycle(AppLifecycleState.hidden);
    lifecycle(AppLifecycleState.inactive);
    lifecycle(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(payment.activity, [true, false, true]);
    expect(presence.opens, 2);
    expect(find.text('draft'), findsOneWidget);
  });

  testWidgets(
    'POST manager chat shows only the matching invoice and keeps the input above the keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'tutorial_payment_chat': true});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            paymentChatControllerProvider.overrideWith(
              () => _PaymentWithHistory(post: true),
            ),
            invoiceByIdProvider.overrideWith((_, id) async => null),
            chatPresenceServiceProvider.overrideWithValue(_Presence()),
            pushNotificationServiceProvider.overrideWithValue(_Push()),
            notificationsControllerProvider.overrideWith(_Notifications.new),
          ],
          child: const MaterialApp(
            locale: Locale('ru'),
            supportedLocales: [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: PostPage(
              child: PaymentChatScreen(postDelivery: true, invoiceId: '44'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Чат по оплате'), findsOneWidget);
      expect(find.text('Счёт № POST-0248'), findsOneWidget);
      expect(find.textContaining(RegExp(r'1\s490 ₽')), findsOneWidget);
      final input = find.byType(EditableText);
      await tester.enterText(input, 'Уточните, пожалуйста');
      tester.view.viewInsets = const FakeViewPadding(bottom: 310);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(input).dy, lessThanOrEqualTo(534));
      expect(tester.takeException(), isNull);
    },
  );

  for (final (size, dark, locale) in [
    (const Size(440, 956), false, const Locale('ru')),
    (const Size(320, 690), true, const Locale('zh')),
  ]) {
    for (final isSupport in [false, true]) {
      final chat = isSupport ? 'support' : 'payment';
      testWidgets(
        '$chat chat attachment and message actions at ${size.width}',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = size;
          addTearDown(tester.view.reset);
          SharedPreferences.setMockInitialValues({
            'tutorial_payment_chat': true,
            'tutorial_support': true,
          });
          final prefs = await SharedPreferences.getInstance();
          final payment = _PaymentWithHistory(withReceipt: dark);
          final support = _SupportWithHistory(withAttachment: dark);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                paymentChatControllerProvider.overrideWith(() => payment),
                chatControllerProvider.overrideWith(() => support),
                chatPresenceServiceProvider.overrideWithValue(_Presence()),
                pushNotificationServiceProvider.overrideWithValue(_Push()),
                notificationsControllerProvider.overrideWith(
                  _Notifications.new,
                ),
              ],
              child: MaterialApp(
                theme: ThemeData(
                  brightness: dark ? Brightness.dark : Brightness.light,
                ),
                locale: locale,
                supportedLocales: const [Locale('ru'), Locale('zh')],
                localizationsDelegates: GlobalMaterialLocalizations.delegates,
                home: isSupport
                    ? const SupportChatScreen()
                    : const PaymentChatScreen(),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          Finder label(String ru, String zh) => find.text(dark ? zh : ru);
          Finder bubble(String data) => find.byWidgetPredicate(
            (widget) => widget is MarkdownBody && widget.data == data,
          );
          expect(label('Как отправить чек', '如何发送凭证'), findsNothing);

          if (dark) {
            expect(find.text('Чек СЧ-403.pdf'), findsOneWidget);
            await tester.tap(find.byTooltip('移除附件'));
            await tester.pumpAndSettle();
            expect(find.text('Чек СЧ-403.pdf'), findsNothing);
          }
          await tester.tap(find.byTooltip(dark ? '附加' : 'Прикрепить'));
          await tester.pumpAndSettle();
          final pickerTitle = isSupport
              ? label('Прикрепить файл', '附加文件')
              : label('Прикрепить чек', '附加凭证');
          expect(pickerTitle, findsOneWidget);
          expect(label('Галерея', '相册'), findsOneWidget);
          await tester.tapAt(const Offset(8, 200));
          await tester.pumpAndSettle();
          expect(pickerTitle, findsNothing);

          final managerMessage = find.byKey(ValueKey('$chat.chat.message.1'));
          final copy = find.byTooltip(dark ? '复制文本' : 'Скопировать текст');
          final edit = find.byTooltip(dark ? '编辑' : 'Изменить');
          final delete = find.byTooltip(dark ? '删除消息' : 'Удалить сообщение');
          final oldMenu = label('Действия с сообщением', '消息操作');
          await tester.longPress(managerMessage);
          await tester.pumpAndSettle();
          expect(copy.hitTestable(), findsOneWidget);
          expect(edit, findsNothing);
          expect(delete, findsNothing);
          expect(oldMenu, findsNothing);
          await tester.tap(find.byType(TextField));
          await tester.pumpAndSettle();
          expect(copy, findsNothing);
          await tester.drag(managerMessage, const Offset(-140, 0));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Ответ с цитатой');
          await tester.pump();
          await tester.tap(find.byTooltip(dark ? '发送' : 'Отправить'));
          await tester.pumpAndSettle();
          expect(isSupport ? support.quotedId : payment.quotedId, 1);

          final ownMessage = find.byKey(ValueKey('$chat.chat.message.2'));
          await tester.ensureVisible(ownMessage);
          await tester.drag(ownMessage, const Offset(-140, 0));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), 'Ответ себе');
          await tester.pump();
          await tester.tap(find.byTooltip(dark ? '发送' : 'Отправить'));
          await tester.pumpAndSettle();
          expect(isSupport ? support.quotedId : payment.quotedId, 2);
          expect(bubble('Ответ себе'), findsOneWidget);

          await tester.enterText(
            find.byType(TextField),
            'Несохранённый черновик',
          );
          await tester.ensureVisible(ownMessage);
          await tester.drag(ownMessage, const Offset(140, 0));
          await tester.pumpAndSettle();
          expect(oldMenu, findsNothing);
          expect(copy.hitTestable(), findsOneWidget);
          expect(edit.hitTestable(), findsOneWidget);
          expect(delete.hitTestable(), findsOneWidget);
          expect(
            tester.getTopRight(delete).dx,
            lessThan(tester.getTopLeft(ownMessage).dx),
          );
          await tester.tap(edit);
          await tester.pumpAndSettle();
          final field = find.byType(TextField);
          expect(
            tester.widget<TextField>(field).controller!.text,
            'Спасибо, буду ждать.',
          );
          await tester.enterText(field, 'Уточняю сообщение');
          await tester.pump();
          payment.failEdit = true;
          support.failEdit = true;
          final save = find.byTooltip(dark ? '保存修改' : 'Сохранить изменения');
          await tester.tap(save);
          await tester.pumpAndSettle();
          expect(
            tester.widget<TextField>(field).controller!.text,
            'Уточняю сообщение',
          );
          expect(
            label(
              'Не удалось сохранить изменение. Текст остался в поле.',
              '无法保存修改，文本仍在输入框中。',
            ),
            findsOneWidget,
          );
          await tester.pump(const Duration(seconds: 4));
          await tester.pumpAndSettle();
          payment.failEdit = false;
          support.failEdit = false;
          await tester.tap(save);
          await tester.pumpAndSettle();
          expect(isSupport ? support.editedId : payment.editedId, 2);
          expect(label('Изменено', '已编辑'), findsOneWidget);
          expect(
            tester.widget<TextField>(field).controller!.text,
            'Несохранённый черновик',
          );

          await tester.longPress(find.byKey(ValueKey('$chat.chat.message.2')));
          await tester.pumpAndSettle();
          await tester.tap(delete);
          await tester.pumpAndSettle();
          expect(label('Удалить сообщение?', '删除消息？'), findsOneWidget);
          expect(isSupport ? support.deletedId : payment.deletedId, isNull);
          await tester.tap(label('Удалить', '删除'));
          await tester.pumpAndSettle();
          expect(isSupport ? support.deletedId : payment.deletedId, 2);
          expect(bubble('Уточняю сообщение'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
          await tester.pumpAndSettle();
        },
      );
    }
  }
  testWidgets(
    'store support retains menu and only activates the foreground current route',
    (tester) async {
      await tester.runAsync(loadPixsoFonts);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'tutorial_support': true});
      final prefs = await SharedPreferences.getInstance();
      final loadPending = Completer<void>();
      final support = _Support(loadPending: loadPending);
      final presence = _Presence();
      final boundary = GlobalKey();
      final router = GoRouter(
        initialLocation: '/shop/support',
        routes: [
          GoRoute(
            path: '/shop/support',
            builder: (_, _) => const AppScaffold(
              title: 'Поддержка магазина',
              child: OtcommerceSupportScreen(),
            ),
          ),
          GoRoute(
            path: '/shop',
            builder: (_, _) =>
                const AppScaffold(title: 'Магазин', child: SizedBox()),
          ),
          GoRoute(
            path: '/above',
            builder: (_, _) => const Scaffold(body: Text('Above chat')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            clientCodesControllerProvider.overrideWith(_Codes.new),
            chatControllerProvider.overrideWith(() => support),
            chatPresenceServiceProvider.overrideWithValue(presence),
            pushNotificationServiceProvider.overrideWithValue(_Push()),
            notificationsControllerProvider.overrideWith(_Notifications.new),
            otcommerceIdentityProvider.overrideWithValue('test:1'),
            otcommerceFavoritesProvider.overrideWithBuild((_, _) async => []),
            otcommerceCartProvider.overrideWith((ref) async => []),
            currentCnyRateProvider.overrideWith((ref) async => null),
            otcommercePricingProvider.overrideWith(
              (ref) async => OtcommercePricingMetadata.fromJson({
                'currency': 'RUB',
                'rate': {'date': '2026-11-20', 'cnyRub': '12.950000'},
                'policy': {'version': 1, 'mode': 'flat', 'percent': '5.00'},
                'includesDelivery': false,
              }),
            ),
          ],
          child: RepaintBoundary(
            key: boundary,
            child: MaterialApp.router(
              debugShowCheckedModeBanner: false,
              theme: ThemeData(
                fontFamily: 'Gilroy',
                colorScheme: ColorScheme.fromSeed(
                  seedColor: const Color(0xFFFA7139),
                ).copyWith(primary: const Color(0xFFFA7139)),
              ),
              routerConfig: router,
              builder: (_, child) => AppKeyboardDismissRegion(child: child!),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AppSkeleton), findsOneWidget);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(OtcommerceSupportScreen)),
      );
      expect(
        container.read(activeShellBranchIndexProvider),
        ShellBranchIndex.home,
      );
      expect(
        find.byKey(const ValueKey('store-bottom-navigation')),
        findsOneWidget,
      );
      final topBar = find.byType(AppFloatingTopBar);
      expect(topBar, findsOneWidget);
      expect(tester.widget<AppFloatingTopBar>(topBar).cargo, isTrue);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('store-section-back'))).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(topBar).dy - 3),
      );
      expect(support.activity.last, isTrue);
      expect(presence.opens, greaterThan(0));
      router.push('/above');
      await tester.pumpAndSettle();
      expect(support.activity.last, isFalse);
      expect(presence.closes, greaterThan(0));
      final opensWhileCovered = presence.opens;
      loadPending.complete();
      await tester.pumpAndSettle();
      expect(
        presence.opens,
        opensWhileCovered,
        reason: 'late conversation load must not reopen a covered chat',
      );
      for (final lifecycle in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(lifecycle);
        await tester.pumpAndSettle();
      }
      router.pop();
      await tester.pumpAndSettle();
      expect(support.activity.last, isFalse);
      expect(find.byType(AppSkeleton), findsNothing);
      for (final lifecycle in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(lifecycle);
        await tester.pumpAndSettle();
      }
      expect(support.activity.last, isTrue);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(support.activity.last, isFalse);
      expect(container.read(isChatScreenOpenProvider), isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(support.activity.last, isTrue);
      for (final width in [1512.0, 768.0]) {
        if (width == 768) {
          container
              .read(sideNavigationExpandedProvider.notifier)
              .setExpanded(true);
        }
        tester.view.physicalSize = Size(width, 815);
        await tester.pumpAndSettle();
        final header = find.byType(WideNavigationHeader);
        final help = find.byKey(const ValueKey('store-nav-4'));
        expect(find.text('Поддержка магазина'), findsOneWidget);
        expect(find.byKey(const ValueKey('store-nav-0')), findsNothing);
        expect(find.descendant(of: header, matching: help), findsOneWidget);
        expect(tester.widget<IconButton>(help).isSelected, isTrue);
        expect(
          tester.getTopLeft(find.byType(SupportChatScreen)).dy,
          lessThan(110),
        );
        await savePixsoRender(tester, boundary, 'support-${width.toInt()}');
      }
      await tester.tap(find.byKey(const ValueKey('store-section-back')));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/shop');
      expect(
        find.byKey(const ValueKey('store-bottom-navigation')),
        findsOneWidget,
      );
      expect(support.activity.last, isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    for (final payment in [false, true]) {
      for (final shellResize in [false, true]) {
        testWidgets(
          '$platform ${payment ? 'payment' : 'support'} ${shellResize ? 'consumed shell' : 'standalone'} keyboard',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = const Size(390, 844);
            tester.view.viewPadding = const FakeViewPadding(bottom: 34);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetViewInsets);
            addTearDown(tester.view.resetViewPadding);
            SharedPreferences.setMockInitialValues({
              'tutorial_support': true,
              'tutorial_payment_chat': true,
            });
            final prefs = await SharedPreferences.getInstance();
            final router = GoRouter(
              initialLocation: '/support',
              routes: [
                StatefulShellRoute.indexedStack(
                  builder: (_, state, shell) =>
                      AppShell(navigationShell: shell),
                  branches: [
                    for (final path in [
                      '/',
                      '/photos',
                      '/tracks',
                      '/invoices',
                      '/support',
                    ])
                      StatefulShellBranch(
                        routes: [
                          GoRoute(
                            path: path,
                            builder: (_, state) => path == '/support'
                                ? const SupportChatScreen()
                                : const SizedBox(),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            );
            addTearDown(router.dispose);
            final application = shellResize && !payment
                ? MaterialApp.router(
                    theme: ThemeData(platform: platform),
                    routerConfig: router,
                    builder: (_, child) =>
                        AppKeyboardDismissRegion(child: child!),
                  )
                : MaterialApp(
                    theme: ThemeData(platform: platform),
                    builder: (_, child) =>
                        AppKeyboardDismissRegion(child: child!),
                    home: shellResize
                        ? const AppScaffold(
                            title: 'Чат по оплате',
                            child: PaymentChatScreen(),
                          )
                        : (payment
                              ? const PaymentChatScreen()
                              : const SupportChatScreen()),
                  );
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  sharedPreferencesProvider.overrideWithValue(prefs),
                  clientCodesControllerProvider.overrideWith(_Codes.new),
                  tracksSimpleListProvider.overrideWith(
                    (ref, code) async => [],
                  ),
                  invoicesListProvider.overrideWith((ref, code) async => []),
                  chatControllerProvider.overrideWith(_Support.new),
                  paymentChatControllerProvider.overrideWith(_Payment.new),
                  chatPresenceServiceProvider.overrideWithValue(_Presence()),
                  pushNotificationServiceProvider.overrideWithValue(_Push()),
                  notificationsControllerProvider.overrideWith(
                    _Notifications.new,
                  ),
                ],
                child: application,
              ),
            );
            await tester.pumpAndSettle();
            final editor = find.byType(TextField).first;
            await tester.tap(editor);
            await tester.pump();
            tester.view.viewInsets = const FakeViewPadding(bottom: 300);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expectFocusedCaretAboveIme(
              tester,
              find.byType(EditableText).first,
              keyboardTop:
                  tester.view.physicalSize.height /
                      tester.view.devicePixelRatio -
                  tester.view.viewInsets.bottom / tester.view.devicePixelRatio,
            );
            final inputBottom = tester.getBottomLeft(editor).dy;
            expect(inputBottom, lessThan(544));
            expect(
              inputBottom,
              greaterThan(490),
              reason:
                  'composer should sit near IME without stale home/nav padding',
            );
            final animation = find
                .ancestor(of: editor, matching: find.byType(AnimatedPadding))
                .first;
            expect(
              tester
                  .widget<AnimatedPadding>(animation)
                  .padding
                  .resolve(TextDirection.ltr)
                  .bottom,
              shellResize ? 10 : 310,
            );
            await tester.tapAt(const Offset(195, 250));
            await tester.pump();
            expect(
              tester
                  .widget<EditableText>(find.byType(EditableText).first)
                  .focusNode
                  .hasFocus,
              isFalse,
            );
            if (payment && shellResize) {
              tester.view.viewInsets = const FakeViewPadding();
              await tester.pumpAndSettle();
              await tester.longPress(find.byTooltip('Прикрепить'));
              await tester.pumpAndSettle();
              final search = find.widgetWithText(
                TextField,
                'Поиск по номеру...',
              );
              await tester.tap(search);
              await tester.pump();
              tester.view.viewInsets = const FakeViewPadding(bottom: 300);
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              expect(tester.getRect(search).bottom, lessThanOrEqualTo(544));
              expectFocusedCaretAboveIme(
                tester,
                find.byType(EditableText).last,
                keyboardTop:
                    tester.view.physicalSize.height /
                        tester.view.devicePixelRatio -
                    tester.view.viewInsets.bottom /
                        tester.view.devicePixelRatio,
              );
              await tester.tap(find.text('Быстрая отправка'));
              await tester.pump();
              expect(
                tester
                    .widget<EditableText>(find.byType(EditableText).last)
                    .focusNode
                    .hasFocus,
                isFalse,
              );
            }
            await tester.pumpWidget(const SizedBox());
            await tester.pumpAndSettle();
          },
        );
      }
    }
  }
}
