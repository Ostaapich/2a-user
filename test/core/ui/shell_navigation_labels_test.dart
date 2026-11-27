import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/app_shell.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/desktop_side_nav.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_models.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['TEST'], activeCode: 'TEST');
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => const [];
}

class _ShellAuth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    clientId: 41,
    userDomain: 'fixture.test',
  );
}

void main() {
  void viewport(WidgetTester tester, Size size) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
  }

  testWidgets('wide navigation adapts by width and keeps the active route', (
    tester,
  ) async {
    viewport(tester, const Size(834, 1112));
    addTearDown(tester.view.reset);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/profile',
          builder: (_, _) =>
              const AppScaffold(title: 'Профиль', child: Text('Profile page')),
        ),
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(navigationShell: shell),
          branches: [
            for (final route in [
              '/',
              '/photos',
              '/tracks',
              '/invoices',
              '/support',
            ])
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: route,
                    builder: (context, state) =>
                        Center(child: Text('Page $route')),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(_ShellAuth.new),
          clientCodesControllerProvider.overrideWith(_Codes.new),
          notificationsControllerProvider.overrideWith(_Notifications.new),
          shopAvailabilityProvider.overrideWith(
            (_) async => const MarketplaceAvailability(
              available: false,
              reason: 'disabled',
              platforms: [],
            ),
          ),
          selfBuyoutAvailabilityProvider.overrideWith(
            (_) async => const SelfBuyoutAvailability(available: false),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: ThemeData.dark(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final side = find.byType(DesktopSideNav);
    final header = find.byType(WideNavigationHeader);
    final client = find.byTooltip('Код клиента · TEST');
    final notifications = find.byTooltip('Уведомления');
    final tracks = find.byTooltip('Треки и сборки');
    expect(tester.getSize(side).width, 68);
    expect(tester.getRect(header), const Rect.fromLTWH(68, 0, 766, 79));
    expect(tester.getSize(client), const Size(194, 37));
    expect(tester.getSize(client).height, tester.getSize(notifications).height);
    expect(
      find.descendant(of: client, matching: find.text('Код клиента')),
      findsNothing,
    );
    expect(
      tester.getRect(client).right + 8,
      tester.getRect(notifications).left,
    );
    expect(tester.getCenter(client).dy, tester.getCenter(notifications).dy);
    expect(find.text('Кабинет'), findsNothing);
    await tester.tap(tracks);
    await tester.pumpAndSettle();
    expect(find.text('Page /tracks'), findsOneWidget);
    expect(
      tester
          .widget<Semantics>(
            find.ancestor(of: tracks, matching: find.byType(Semantics)).first,
          )
          .properties
          .selected,
      true,
    );

    viewport(tester, const Size(1440, 900));
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 220);
    expect(tester.getRect(header), const Rect.fromLTWH(220, 0, 1220, 79));
    expect(tester.getSize(client), const Size(194, 37));
    expect(tester.getSize(client).height, tester.getSize(notifications).height);
    expect(
      tester.getRect(client).right + 8,
      tester.getRect(notifications).left,
    );
    expect(find.text('Кабинет'), findsOneWidget);
    expect(find.text('Page /tracks'), findsOneWidget);
    await tester.tap(find.byTooltip('Магазин'));
    await tester.pump();
    expect(find.text('Магазин временно недоступен'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/tracks');
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    viewport(tester, const Size(1120, 470));
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 220);
    final clientPosition = tester.getRect(client);
    await tester.drag(
      find.byKey(const PageStorageKey<String>('desktop-side-nav-scroll')),
      const Offset(0, -360),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Справка и сервисы'), findsNothing);
    expect(find.byTooltip('Тарифы').hitTestable(), findsOneWidget);
    expect(tester.getRect(client), clientPosition);
    final menuScroll = find.descendant(
      of: find.byKey(const PageStorageKey<String>('desktop-side-nav-scroll')),
      matching: find.byType(Scrollable),
    );
    double menuOffset() =>
        tester.state<ScrollableState>(menuScroll).position.pixels;
    final offset = menuOffset();
    expect(offset, greaterThan(0));
    router.go('/profile');
    await tester.pumpAndSettle();
    expect(find.text('Profile page'), findsOneWidget);
    expect(menuOffset(), offset);
    router.go('/tracks');
    await tester.pumpAndSettle();
    expect(menuOffset(), offset);

    viewport(tester, const Size(1119, 700));
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 68);
    viewport(tester, const Size(767, 700));
    await tester.pumpAndSettle();
    expect(side, findsNothing);
    expect(header, findsNothing);
    expect(find.text('Треки'), findsOneWidget);
    expect(find.text('Page /tracks'), findsOneWidget);

    final toggle = find.byKey(const ValueKey('side-navigation-toggle'));
    viewport(tester, const Size(834, 1112));
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 68);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 220);
    expect(tester.getRect(header).left, 220);
    expect(find.text('Page /tracks'), findsOneWidget);

    router.go('/profile');
    await tester.pumpAndSettle();
    expect(find.text('Profile page'), findsOneWidget);
    expect(tester.getSize(side).width, 220);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 68);
    expect(tester.getRect(header).left, 68);

    viewport(tester, const Size(1440, 900));
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 68);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 220);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.getSize(side).width, 68);
    expect(tester.takeException(), isNull);
  });

  for (final width in [320.0, 390.0]) {
    testWidgets('mobile navigation labels and header 44dp targets fit $width', (
      tester,
    ) async {
      viewport(tester, Size(width, 844));
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) =>
                AppShell(navigationShell: shell),
            branches: [
              for (final route in [
                '/',
                '/photos',
                '/tracks',
                '/invoices',
                '/support',
              ])
                StatefulShellBranch(
                  routes: [
                    GoRoute(
                      path: route,
                      builder: (context, state) =>
                          const Center(child: Text('Business page')),
                    ),
                  ],
                ),
            ],
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clientCodesControllerProvider.overrideWith(_Codes.new),
            notificationsControllerProvider.overrideWith(_Notifications.new),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final semantics = tester.ensureSemantics();
      await tester.pump();
      expect(find.bySemanticsLabel('Треки'), findsOneWidget);
      expect(find.bySemanticsLabel('Треки Треки'), findsNothing);
      semantics.dispose();
      for (final label in [
        'Главная',
        'Фото',
        'Треки',
        'Счета',
        'Помощь',
        'Ещё',
      ]) {
        expect(find.text(label), findsOneWidget);
        final target = find
            .ancestor(of: find.text(label), matching: find.byType(InkWell))
            .first;
        final frame = find.descendant(
          of: target,
          matching: find.byType(CargoIcon),
        );
        expect(
          tester.getRect(find.text(label)).top,
          greaterThan(tester.getRect(frame).bottom),
        );
      }
      for (final tooltip in ['Уведомления', 'Чат поддержки']) {
        final size = tester.getSize(find.byTooltip(tooltip).first);
        expect(size.width, greaterThanOrEqualTo(44));
        expect(size.height, greaterThanOrEqualTo(44));
      }
      expect(find.byTooltip('Главная'), findsOneWidget); // bottom shortcut only
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Счета'));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/invoices');
    });
  }
}
