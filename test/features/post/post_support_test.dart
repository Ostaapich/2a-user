import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/chat_presence_service.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/chat/presentation/cargo_chat_design.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/support/data/chat_provider.dart';

import '../../helpers/pixso_render.dart';

class _Chat extends ChatController {
  final sent = <(String, int?)>[];

  @override
  ChatState build() {
    ChatMessage message(int id, String text, {bool client = false}) {
      final date = DateTime(2026, 12, 11, 16, client ? 21 : 23);
      return ChatMessage(
        id: id,
        conversationId: 42,
        senderType: client ? 'client' : 'employee',
        senderId: client ? 1 : 2,
        senderName: client ? 'Анна' : 'Менеджер',
        contentType: 'text',
        content: text,
        channel: 'app',
        isRead: true,
        isEdited: false,
        createdAt: date,
        updatedAt: date,
      );
    }

    return ChatState(
      messages: [
        message(1, 'Где посмотреть трек доставки моей отправки?', client: true),
        message(
          2,
          'Откройте отправку в разделе «Отправки». Трек доставки появится в карточке, когда его присвоит перевозчик.',
        ),
      ],
    );
  }

  @override
  Future<void> loadConversation() async {}
  @override
  void setRealtimeActive(bool active) {}
  @override
  Future<void> pollNewMessages() async {}
  @override
  Future<bool> sendMessage(
    String content, {
    List<int>? attachmentIds,
    int? replyToMessageId,
  }) async {
    sent.add((content, replyToMessageId));
    return true;
  }
}

class _Presence extends ChatPresenceService {
  _Presence() : super(ApiClient());
  @override
  Future<void> openChat(ChatType type, {int? conversationId}) async {}
  @override
  Future<void> closeChat(ChatType type) async {}
}

class _Push extends Fake implements PushNotificationService {
  @override
  Future<void> initialize({void Function(String? route)? onTap}) async {}
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => [];
  @override
  Future<void> markTypesRead(Set<NotificationType> types) async {}
}

Future<_Chat> _openSupport(
  WidgetTester tester,
  AppInterfaceStyle style,
  GlobalKey key, {
  bool chinese = false,
  Size? size,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size ?? Size(chinese ? 320 : 390, 844);
  final wide = tester.view.physicalSize.width >= 760;
  if (size == null) {
    tester.view.padding = const FakeViewPadding(top: 26, bottom: 9);
  }
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({'tutorial_support': true});
  final prefs = await SharedPreferences.getInstance();
  final chat = _Chat();
  final profile = ClientProfile(
    id: 1,
    fullName: 'User',
    email: 'user@example.com',
    balance: 0,
    isActive: true,
    codes: const [],
    agent: AgentInfo(
      id: 2,
      name: 'Company',
      email: chinese || size != null ? ' ' : 'company@example.com',
    ),
    createdAt: DateTime(2026),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clientProfileProvider.overrideWith((_) async => profile),
        postOverviewProvider.overrideWith((_) async => {'enabled': true}),
        postAccountProvider.overrideWithValue(null),
        sharedPreferencesProvider.overrideWithValue(prefs),
        chatControllerProvider.overrideWith(() => chat),
        chatPresenceServiceProvider.overrideWithValue(_Presence()),
        pushNotificationServiceProvider.overrideWithValue(_Push()),
        notificationsControllerProvider.overrideWith(_Notifications.new),
      ],
      child: MaterialApp(
        theme: ThemeData(
          extensions: [AppInterfaceTheme(style)],
          fontFamily: 'Gilroy',
        ),
        locale: Locale(chinese ? 'zh' : 'ru'),
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (_, child) => RepaintBoundary(key: key, child: child!),
        home: PostScreen(initialTab: wide ? 'home' : 'more'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final support = find.byKey(const ValueKey('post.nav.support'));
  if (wide) {
    expect(find.byKey(const ValueKey('post.nav.more')), findsNothing);
    expect(find.byTooltip(chinese ? '客服' : 'Поддержка'), findsOneWidget);
    await tester.tap(support);
  } else {
    await tester.tap(find.text(chinese ? '客服' : 'Помощь').last);
  }
  await tester.pumpAndSettle();
  if (wide) {
    expect(
      find.ancestor(
        of: support,
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.selected == true,
        ),
        matchRoot: true,
      ),
      findsOneWidget,
    );
  }
  expect(tester.takeException(), isNull);
  return chat;
}

void main() {
  setUpAll(loadPixsoFonts);
  testWidgets('POST opens Chinese support directly from the tablet rail', (
    tester,
  ) async {
    await _openSupport(
      tester,
      AppInterfaceStyle.strict,
      GlobalKey(),
      chinese: true,
      size: const Size(834, 1112),
    );
    expect(find.text('客服聊天'), findsOneWidget);
    expect(find.byType(CargoChatComposer), findsOneWidget);
  });
  for (final style in AppInterfaceStyle.values) {
    for (final desktop in [true, false]) {
      final bubble = style == AppInterfaceStyle.bubble;
      final frame = desktop
          ? (bubble ? '213811' : '206575')
          : (bubble ? '217371' : '210135');
      testWidgets('POST support keeps a draft on resize $frame', (
        tester,
      ) async {
        final key = GlobalKey();
        final chat = await _openSupport(
          tester,
          style,
          key,
          size: desktop ? const Size(1440, 900) : const Size(834, 1112),
        );
        expect(
          find.text('Мои отправки'),
          desktop ? findsOneWidget : findsNothing,
        );
        expect(
          tester
              .getSize(find.byKey(const ValueKey('support.chat.message.1')))
              .width,
          360,
        );
        expect(
          tester
              .getSize(find.byKey(const ValueKey('support.chat.message.2')))
              .width,
          424,
        );
        await savePixsoRender(
          tester,
          key,
          frame,
          environmentKey: 'POST_WIDE_RENDER_DIR',
        );
        await tester.enterText(find.byType(EditableText), 'Нужна помощь');
        await tester.tap(find.byKey(const ValueKey('side-navigation-toggle')));
        await tester.pumpAndSettle();
        expect(find.text('Нужна помощь'), findsOneWidget);
        tester.view.physicalSize = const Size(390, 844);
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(find.text('Нужна помощь'), findsOneWidget);
        expect(
          tester.getBottomLeft(find.byType(EditableText)).dy,
          lessThanOrEqualTo(544),
        );
        expect(chat.sent, isEmpty);
        expect(tester.takeException(), isNull);
      });
    }
    testWidgets(
      'Post $style support uses real chat actions and company contacts',
      (tester) async {
        final key = GlobalKey();
        final chat = await _openSupport(tester, style, key);
        expect(find.text('Чат поддержки'), findsOneWidget);
        expect(find.text('Менеджер'), findsOneWidget);
        expect(find.text('11 декабря 2026'), findsOneWidget);
        final client = find.byKey(const ValueKey('support.chat.message.1'));
        final manager = find.byKey(const ValueKey('support.chat.message.2'));
        await savePixsoRender(
          tester,
          key,
          style == AppInterfaceStyle.bubble ? '34:221585' : '34:209565',
          environmentKey: 'POST_HOME_RENDER_DIR',
        );
        expect(tester.getSize(client).width, 314);
        expect(tester.getSize(manager).width, 312);
        expect(
          tester.getSize(find.byType(CargoChatComposer)).height,
          closeTo(54, 1),
        );
        await tester.tap(find.text('Контакты'));
        await tester.pumpAndSettle();
        expect(find.text('company@example.com'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Прикрепить'));
        await tester.pumpAndSettle();
        expect(find.text('Прикрепить файл'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.drag(manager, const Offset(-140, 0));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Спасибо');
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Отправить'));
        await tester.pumpAndSettle();
        expect(chat.sent, [('Спасибо', 2)]);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'Post support at 320px keeps the Chinese composer accessible without unpublished contacts',
    (tester) async {
      await _openSupport(
        tester,
        AppInterfaceStyle.bubble,
        GlobalKey(),
        chinese: true,
      );
      expect(find.text('客服聊天'), findsOneWidget);
      expect(find.text('联系方式'), findsNothing);
      await tester.enterText(find.byType(TextField), '配送状态\n请查询');
      tester.view.viewInsets = const FakeViewPadding(bottom: 280);
      await tester.pumpAndSettle();
      expect(find.byTooltip('发送').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomRight(find.byType(TextField)).dy,
        lessThan(844 - 280),
      );
      expect(tester.takeException(), isNull);
    },
  );
}
