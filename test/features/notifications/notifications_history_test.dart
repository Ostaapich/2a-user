import 'dart:io';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_language_service.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import '../../helpers/pixso_render.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import '../../helpers/keyboard_acceptance.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/presentation/notifications_sheet.dart';
import '../../helpers/pump_app.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/data/notifications_repository.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';

class _Repo implements NotificationsRepository {
  _Repo({this.total = 90, this.unread = 90, this.notifications});
  final List<NotificationItem>? notifications;
  final int total;
  final int unread;
  final pageGates = <int, Completer<void>>{};
  Object? failure;
  bool loadedRead = false;
  int markAllCalls = 0;
  final pages = <int>[];
  @override
  Future<NotificationsPage> fetchPage({
    required String clientCode,
    int page = 1,
    int limit = 50,
  }) async {
    pages.add(page);
    await pageGates[page]?.future;
    if (failure case final error?) throw error;
    return NotificationsPage(
      items:
          notifications ??
          [
            if (total != 0)
              NotificationItem(
                id: '$page',
                type: NotificationType.news,
                title: page == 1 ? 'News' : 'Older news',
                message: 'Body',
                createdAt: DateTime.utc(2026),
                isRead: loadedRead,
              ),
          ],
      total: total,
      unreadCount: unread,
      page: page,
      limit: limit,
    );
  }

  @override
  Future<List<NotificationItem>> fetchNotifications({
    required String clientCode,
  }) async => (await fetchPage(clientCode: clientCode)).items;
  @override
  Future<void> markAllAsRead() async {
    markAllCalls++;
  }

  Completer<void>? readGate;
  @override
  Future<void> markAsRead(List<int> ids) async {
    await readGate?.future;
  }

  @override
  Future<void> markTypesAsRead(List<String> types) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await initializeDateFormatting();
    final path = kIsWeb ? null : Platform.environment['PROFILE_TEST_ZH_FONT'];
    if (path != null) {
      final font = FontLoader('ProfileCJK');
      font.addFont(File(path).readAsBytes().then(ByteData.sublistView));
      await font.load();
    }

    await loadKeyboardAcceptanceFonts();
  });
  for (final (lang, heading, read, status) in const [
    ('en', 'Notifications', 'Mark all as read', 'At warehouse'),
    ('ru', 'Уведомления', 'Прочитать всё', 'На складе'),
    ('be', 'Апавяшчэнні', 'Прачытаць усё', 'На складзе'),
    ('zh', '通知', '全部已读', '已到仓'),
  ]) {
    testWidgets('localized inbox and statuses at 320px in $lang', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Repo(
        total: 1,
        unread: 1,
        notifications: [
          NotificationItem(
            id: '42',
            type: NotificationType.news,
            isRead: false,
            title: status,
            message: '2A-42',
            createdAt: DateTime.utc(2026),
          ),
        ],
      );
      final theme = AppTheme.lightWithColors(BrandColors.defaultColors);
      final key = GlobalKey();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeClientCodeProvider.overrideWith((ref) => '2A-01'),
            notificationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: RepaintBoundary(
            key: key,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: Locale(lang),
              supportedLocales: AppLanguage.supportedLocales,
              localizationsDelegates: const [
                AppCopy.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              theme: theme.copyWith(
                textTheme: theme.textTheme.apply(
                  fontFamilyFallback: const ['ProfileCJK'],
                ),
              ),
              home: Scaffold(
                body: NotificationsSheet(
                  clientCode: '2A-01',
                  onNavigate: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(heading), findsOneWidget);
      expect(find.text(status), findsOneWidget);
      final context = tester.element(find.text(heading));
      expect(localizedStatusName(context, 'На складе'), status);
      expect(localizedStatusName(context, '2A-42'), '2A-42');
      expect(
        localizedStatusName(context, 'На складе', chinese: '仓库'),
        lang == 'zh' ? '仓库' : status,
      );
      expect(tester.takeException(), isNull);
      await savePixsoRender(tester, key, 'inbox-$lang');
      await tester.tap(find.text(read));
      await tester.pumpAndSettle();
      expect(repo.markAllCalls, 1);
      expect(tester.takeException(), isNull);
    });
  }
  for (final width in [320.0, 390.0, 440.0, 768.0]) {
    testWidgets('notification header has clear mark-all action at $width px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final repo = _Repo(total: 750, unread: 343);
      await tester.pumpApp(
        Scaffold(
          body: NotificationsSheet(clientCode: '2A-01', onNavigate: (_) {}),
        ),
        overrides: [
          activeClientCodeProvider.overrideWith((ref) => '2A-01'),
          notificationsRepositoryProvider.overrideWithValue(repo),
        ],
      );
      await tester.pumpAndSettle();
      expect(find.text('Прочитать всё'), findsOneWidget);
      final heading = find.text('Уведомления');
      final subtitle = find.text('343 непрочитанных');
      expect(subtitle, findsOneWidget);
      final action = find.widgetWithText(OutlinedButton, 'Прочитать всё');
      final headingGroup = find
          .ancestor(of: heading, matching: find.byType(Column))
          .first;
      final groupRect = tester.getRect(headingGroup);
      final actionRect = tester.getRect(action);
      expect(actionRect.center.dy, closeTo(groupRect.center.dy, .1));
      expect(actionRect.left, greaterThanOrEqualTo(groupRect.right));
      expect(actionRect.height, closeTo(42, .1));
      await tester.tap(action);
      await tester.pumpAndSettle();
      expect(repo.markAllCalls, 1);
      expect(find.text('Все уведомления прочитаны'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('store order updates open the matching order from the inbox', (
    tester,
  ) async {
    final repo = _Repo(
      total: 2,
      unread: 2,
      notifications: [
        for (final (id, type) in [
          (47, 'store_order_status_changed'),
          (84, 'store_order_tracks_updated'),
        ])
          NotificationItem.fromJson({
            'id': id,
            'type': type,
            'title': 'Заказ IM-$id',
            'body': id == 47
                ? 'Теперь заказ можно оплатить.'
                : 'Обновлены трек-номера товаров.',
            'createdAt': '2026-12-10T12:00:00Z',
            'data': {'shopOrderId': '$id', 'route': '/shop/orders/$id'},
          }),
      ],
    );
    final routes = <String>[];
    await tester.pumpApp(
      Scaffold(
        body: NotificationsSheet(clientCode: '2A-01', onNavigate: routes.add),
      ),
      overrides: [
        activeClientCodeProvider.overrideWithValue('2A-01'),
        notificationsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Заказ IM-47'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Заказ IM-84'));
    await tester.pumpAndSettle();
    expect(routes, ['/shop/orders/47', '/shop/orders/84']);
  });

  testWidgets('self-buyout events show their titles and open the service', (
    tester,
  ) async {
    final now = DateTime(2026, 11, 26, 12);
    final repo = _Repo(
      total: 2,
      unread: 1,
      notifications: [
        NotificationItem(
          id: '1',
          type: NotificationType.selfBuyout,
          title: 'Чек отклонён',
          message: 'Загрузите читаемый чек.',
          createdAt: now,
          isRead: false,
          route: '/self-buyout',
        ),
        NotificationItem(
          id: '2',
          type: NotificationType.selfBuyout,
          title: 'Оплата подтверждена',
          message: 'Заявка в работе.',
          createdAt: now.subtract(const Duration(minutes: 20)),
          isRead: true,
          route: '/self-buyout',
        ),
      ],
    );
    String? route;
    await tester.pumpApp(
      Scaffold(
        body: NotificationsSheet(
          clientCode: '2A-01',
          onNavigate: (value) => route = value,
        ),
      ),
      overrides: [
        activeClientCodeProvider.overrideWithValue('2A-01'),
        notificationsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    await tester.pumpAndSettle();
    expect(find.text('1 непрочитанное'), findsOneWidget);
    expect(find.text('Загрузите читаемый чек.'), findsOneWidget);
    expect(find.text('11:40'), findsOneWidget);
    await tester.tap(find.text('Чек отклонён'));
    await tester.pumpAndSettle();
    expect(route, '/self-buyout');
  });

  Future<void> pumpSheet(WidgetTester tester, _Repo repo) => tester.pumpApp(
    Scaffold(
      body: NotificationsSheet(clientCode: '2A-01', onNavigate: (_) {}),
    ),
    overrides: [
      activeClientCodeProvider.overrideWithValue('2A-01'),
      notificationsRepositoryProvider.overrideWithValue(repo),
    ],
  );

  for (final (type, title) in [
    (DioExceptionType.connectionError, 'Нет подключения к интернету'),
    (DioExceptionType.receiveTimeout, 'Сервер не ответил вовремя'),
    (DioExceptionType.badResponse, 'Не удалось загрузить уведомления'),
  ]) {
    testWidgets('shows and recovers from $type in the notification center', (
      tester,
    ) async {
      final request = RequestOptions(path: '/notifications');
      final repo = _Repo(total: 0, unread: 0)
        ..failure = DioException(
          type: type,
          requestOptions: request,
          response: Response<void>(requestOptions: request, statusCode: 500),
        );
      await pumpSheet(tester, repo);
      await tester.pump();
      expect(find.text(title), findsOneWidget);
      repo.failure = null;
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text('Пока нет уведомлений'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets(
    'notification history retains visible items during loading, failure and retry',
    (tester) async {
      final gate = Completer<void>();
      final repo = _Repo()..pageGates[2] = gate;
      await pumpSheet(tester, repo);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Загрузить ещё'));
      await tester.pump();
      expect(find.text('Загружаем историю…'), findsOneWidget);
      expect(find.text('News'), findsOneWidget);
      gate.completeError(StateError('synthetic history failure'));
      await tester.pumpAndSettle();
      expect(find.text('Не удалось загрузить историю'), findsOneWidget);
      expect(find.text('News'), findsOneWidget);
      repo.pageGates.remove(2);
      await tester.tap(find.text('Повторить'));
      await tester.pumpAndSettle();
      expect(find.text('Older news'), findsOneWidget);
      expect(find.text('Загрузить ещё'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('late markRead does not refresh a different client', (
    tester,
  ) async {
    final repo = _Repo()..readGate = Completer<void>();
    var code = '2A-01';
    final container = ProviderContainer(
      overrides: [
        activeClientCodeProvider.overrideWith((ref) => code),
        notificationsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    container.listen(notificationsControllerProvider, (_, _) {});
    await container.read(notificationsControllerProvider.future);
    final pending = container
        .read(notificationsControllerProvider.notifier)
        .markRead('999');
    await tester.pump();
    code = '2A-02';
    container.invalidate(activeClientCodeProvider);
    await container.read(notificationsControllerProvider.future);
    repo.readGate!.complete();
    await pending;
    await tester.pump(const Duration(seconds: 1));
    expect(repo.pages, [1, 1]);
  });

  testWidgets('immediate inbox refresh absorbs a pending resume request', (
    tester,
  ) async {
    final repo = _Repo();
    final container = ProviderContainer(
      overrides: [
        activeClientCodeProvider.overrideWithValue('TEST'),
        notificationsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    container.listen(notificationsControllerProvider, (_, _) {});
    await container.read(notificationsControllerProvider.future);
    final controller = container.read(notificationsControllerProvider.notifier);
    controller.refreshDebounced();
    await controller.refresh();
    await tester.pump(const Duration(seconds: 1));
    expect(repo.pages, [1, 1]);
    controller.refreshDebounced();
    await tester.pump(const Duration(seconds: 1));
    expect(repo.pages, [1, 1, 1]);
  });

  test('history loads older rows and polling keeps all loaded pages', () async {
    final repo = _Repo();
    final container = ProviderContainer(
      overrides: [
        activeClientCodeProvider.overrideWith((ref) => '2A-01'),
        notificationsRepositoryProvider.overrideWithValue(repo),
      ],
    );
    addTearDown(container.dispose);
    final sub = container.listen(notificationsControllerProvider, (_, _) {});
    addTearDown(sub.close);
    await container.read(notificationsControllerProvider.future);
    final controller = container.read(notificationsControllerProvider.notifier);
    await controller.loadMore();
    expect(
      container.read(notificationsControllerProvider).value!.map((n) => n.id),
      ['1', '2'],
    );
    await controller.markRead('2');
    expect(container.read(unreadNotificationsCountProvider), 89);
    await controller.refresh();
    expect(container.read(notificationsControllerProvider).value!.length, 2);
    expect(repo.pages, [1, 2, 1, 2]);
  });
  for (final loadedRead in [false, true]) {
    test(
      loadedRead
          ? 'mark all includes unread notifications beyond the loaded page'
          : 'reading one item decrements the server-wide count only once',
      () async {
        final repo = _Repo()..loadedRead = loadedRead;
        final container = ProviderContainer(
          overrides: [
            activeClientCodeProvider.overrideWith((ref) => '2A-01'),
            notificationsRepositoryProvider.overrideWithValue(repo),
          ],
        );
        addTearDown(container.dispose);
        final sub = container.listen(
          notificationsControllerProvider,
          (_, _) {},
        );
        addTearDown(sub.close);
        await container.read(notificationsControllerProvider.future);
        final notifier = container.read(
          notificationsControllerProvider.notifier,
        );
        if (loadedRead) {
          await notifier.markAllRead();
          expect(repo.markAllCalls, 1);
        } else {
          await notifier.markRead('1');
          expect(container.read(unreadNotificationsCountProvider), 89);
          await notifier.markRead('1');
          expect(container.read(unreadNotificationsCountProvider), 89);
        }
      },
    );
  }
}
