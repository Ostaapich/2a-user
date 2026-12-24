import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/core/ui/freight/freight_scene.dart';
import 'package:twoalogisticcabineuser/src/features/assemblies/data/assemblies_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/clients/presentation/client_switcher_button.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/current_cny_rate_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/data/home_counts_provider.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/cargo_home_widgets.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/korobysh_window.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/home_screen.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/more/domain/menu_search.dart';
import 'package:twoalogisticcabineuser/src/features/more/presentation/more_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/presentation/notifications_bell_button.dart';
import 'package:twoalogisticcabineuser/src/features/partner_program/data/client_partner_program_provider.dart';
import 'package:twoalogisticcabineuser/src/features/photos/data/photos_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_recent_events.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_forms.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/cargo_post_entry.dart';
import 'package:twoalogisticcabineuser/src/features/profile/data/profile_provider.dart';
import 'package:twoalogisticcabineuser/src/features/self_buyout/data/self_buyout_service.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/app_shell.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/cargo_navigation_icons.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/desktop_side_nav.dart';
import 'package:twoalogisticcabineuser/src/features/shell/presentation/wide_navigation_icon.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_availability_provider.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';
import '../../helpers/pixso_render.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientName: 'Петрова Анна Сергеевна',
    clientData: {'agentId': 1},
  );
}

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['2A-DEMO'], activeCode: '2A-DEMO');
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => const [];
}

List<String> _iconNames(WidgetTester tester, Finder parent) => tester
    .widgetList<CargoIcon>(
      find.descendant(of: parent, matching: find.byType(CargoIcon)),
    )
    .map((icon) => icon.name)
    .toList();

void _expectCargoNavigation(WidgetTester tester, int width) {
  if (width < 768) {
    final bar = find.byKey(const ValueKey('cargo-bottom-nav-surface'));
    expect(tester.getSize(bar), Size(width - 32, 62));
    expect(tester.getTopLeft(bar).dx, 16);
    expect(_iconNames(tester, bar), [
      CargoNavigationIcons.home,
      CargoNavigationIcons.photos,
      CargoNavigationIcons.tracks,
      CargoNavigationIcons.invoices,
      CargoNavigationIcons.support,
      CargoNavigationIcons.more,
    ]);
    return;
  }
  final rail = find.byKey(const PageStorageKey('desktop-side-nav-scroll'));
  final names = _iconNames(tester, rail);
  expect(
    names,
    containsAll([
      CargoNavigationIcons.home,
      CargoNavigationIcons.photos,
      CargoNavigationIcons.tracks,
      CargoNavigationIcons.invoices,
      for (final entry in MenuSearchEntry.values)
        if (entry != MenuSearchEntry.sentry &&
            entry != MenuSearchEntry.updates &&
            (entry != MenuSearchEntry.translator || !kIsWeb))
          CargoNavigationIcons.menu(entry),
    ]),
  );
  expect(names.toSet(), hasLength(names.length));
}

void main() {
  if (!kIsWeb) setUpAll(loadPixsoFonts);

  test(
    'Cargo shows Post for service, history or setup, never just for a code',
    () {
      for (final key in [
        'enabled',
        'setupRequired',
        'hasHistory',
        'unrelated',
      ]) {
        final container = ProviderContainer.test(
          overrides: [
            postOverviewProvider.overrideWithValue(AsyncData({key: true})),
          ],
        );
        expect(container.read(cargoPostVisibleProvider), key != 'unrelated');
      }
    },
  );

  testWidgets(
    'banner drives once, replays on hover and respects reduced motion',
    (tester) async {
      var taps = 0;
      Future<void> show({bool reduced = false, double scale = 1}) =>
          tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  disableAnimations: reduced,
                  textScaler: TextScaler.linear(scale),
                ),
                child: Center(
                  child: SizedBox(
                    width: 288,
                    child: PostModeBanner(toPost: true, onTap: () => taps++),
                  ),
                ),
              ),
            ),
          );
      await show();
      final surface = find.byType(PostModeBanner);
      final scene = tester
          .widgetList<CustomPaint>(
            find.descendant(of: surface, matching: find.byType(CustomPaint)),
          )
          .map((paint) => paint.painter)
          .whereType<FreightBanner>()
          .single;
      final progress = scene.progress;
      expect(
        find.bySemanticsLabel('Post, Почтовая доставка до адреса'),
        findsOneWidget,
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(progress.value, inExclusiveRange(0, 1));
      await tester.tap(surface);
      expect(taps, 1);
      await tester.pumpAndSettle();
      expect(progress.value, 1);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer();
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(surface));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(progress.value, inExclusiveRange(1, 2));
      await show(reduced: true, scale: 2);
      expect(progress.value, 2);
      await mouse.moveTo(Offset.zero);
      await mouse.moveTo(tester.getCenter(surface));
      await tester.pumpAndSettle();
      expect(progress.value, 2);
      expect(tester.takeException(), isNull);
    },
  );

  for (final style in AppInterfaceStyle.values) {
    for (final width in [390, 320, 834, 1120, 1440]) {
      testWidgets('${style.name} at $width opens Post and returns to Cargo', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width.toDouble(), 844);
        tester.view.padding = const FakeViewPadding(top: 24);
        addTearDown(tester.view.reset);
        final boundary = GlobalKey();
        final zh = width == 320 || width == 1120;
        final desktop = width >= 1120;
        var enabled = true;
        final router = GoRouter(
          routes: [
            StatefulShellRoute.indexedStack(
              builder: (_, _, shell) => AppShell(navigationShell: shell),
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
                        builder: (_, _) =>
                            path == '/' ? const HomeScreen() : Text(path),
                      ),
                    ],
                  ),
              ],
            ),
            GoRoute(path: '/post', builder: (_, _) => const PostScreen()),
            GoRoute(
              path: '/post/passport',
              builder: (_, _) => const PostPassportScreen(),
            ),
            GoRoute(
              path: '/profile',
              builder: (_, _) =>
                  const AppScaffold(title: 'Профиль', child: Text('Profile')),
            ),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authProvider.overrideWith(_Auth.new),
              clientCodesControllerProvider.overrideWith(_Codes.new),
              activeClientCodeProvider.overrideWithValue('2A-DEMO'),
              notificationsControllerProvider.overrideWith(_Notifications.new),
              postRecentEventsProvider.overrideWith((_) async => []),
              postOverviewProvider.overrideWith(
                (_) async => {'enabled': false, 'setupRequired': enabled},
              ),
              clientProfileProvider.overrideWithValue(const AsyncData(null)),
              homeTracksCountProvider.overrideWith((_, _) async => 5),
              homePendingTracksCountProvider.overrideWith((_, _) async => 3),
              homeAssemblyStageCountProvider.overrideWith(
                (_, key) async => key.$2 == HomeAssemblyStage.shipped ? 2 : 1,
              ),
              tracksDigestProvider.overrideWith((_, _) async => []),
              assembliesDigestProvider.overrideWith((_, _) async => []),
              invoicesDigestProvider.overrideWith((_, _) async => []),
              photosRecentProvider.overrideWith((_, _) async => []),
              currentCnyRateProvider.overrideWithValue(
                AsyncData(
                  CurrentCnyRate(
                    date: DateTime(2026),
                    rubPerCny: 12.4,
                    rubPerUsd: 92.4,
                  ),
                ),
              ),
              shopAvailabilityProvider.overrideWithValue(const AsyncLoading()),
              selfBuyoutAvailabilityProvider.overrideWithValue(
                const AsyncLoading(),
              ),
              clientPartnerProgramProvider.overrideWithValue(
                const AsyncData(null),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.lightWithColors(
                BrandColors.fromHex(null, null, themePreset: 4),
                style: style,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(zh ? 1.25 : 1)),
                child: RepaintBoundary(key: boundary, child: child),
              ),
              locale: Locale(zh ? 'zh' : 'ru'),
              supportedLocales: const [Locale('ru'), Locale('zh')],
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final entry = find.byType(CargoPostEntry);
        final mode = find.byType(CargoPostSwitch);
        final side = find.byType(DesktopSideNav);
        final header = find.byType(WideNavigationHeader);
        final toggle = find.byKey(const ValueKey('side-navigation-toggle'));
        final rail = find.byKey(const ValueKey('post.rail'));
        expect(entry, findsOneWidget);
        expect(mode, findsOneWidget);
        expect(
          find.descendant(of: entry, matching: find.text('Post')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: mode, matching: find.text(zh ? '货运' : 'Карго')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(
            zh ? '货运，切换到Post' : 'Карго, переключиться на Post',
          ),
          findsOneWidget,
        );
        _expectCargoNavigation(tester, width);
        // Adding a delivery option must not switch the Cargo dashboard.
        final window = find.byType(KorobyshWindow);
        final rates = find.byType(CargoHomeRates);
        final stages = find.byType(CargoHomeStages).first;
        final windowBox = tester.getRect(window);
        final rateBox = tester.getRect(rates);
        final stagesSize = tester.getSize(stages);
        expect(windowBox.height, greaterThanOrEqualTo(90));
        void expectHomeMargins() {
          final inset = desktop ? 28.0 : 22.0;
          for (final block in [
            find.byType(KorobyshWindow),
            find.byType(CargoHomeRates),
            entry,
          ]) {
            final bounds = tester.getRect(block);
            expect(bounds.left, tester.getRect(side).right + inset);
            expect(bounds.right, width - inset);
          }
        }

        if (width >= 768) {
          expectHomeMargins();
          expect(
            find.descendant(of: desktop ? side : header, matching: mode),
            findsOneWidget,
          );
        }
        if (desktop) {
          expect(
            find.descendant(
              of: mode,
              matching: find.byType(WideNavigationLogo),
            ),
            findsOneWidget,
          );
          expect(
            tester.getRect(mode).right,
            lessThan(tester.getRect(toggle).left),
          );
        }
        if (width < 768) {
          final code = find.byType(ClientSwitcherButton);
          final bell = find.byType(NotificationsBellButton);
          expect(tester.widget<ClientSwitcherButton>(code).cargo, isTrue);
          expect(tester.widget<NotificationsBellButton>(bell).cargo, isTrue);
          expect(_iconNames(tester, code), contains('chevronDown'));
          expect(_iconNames(tester, bell), contains('bell'));
          expect(
            tester.getRect(mode).right,
            lessThan(tester.getRect(code).left),
          );
          expect(tester.getRect(code).right, tester.getRect(bell).left - 8);
          expect(tester.getRect(bell).right, width - 16);
          expect(tester.getCenter(code).dy, tester.getCenter(mode).dy);
          expect(tester.getCenter(bell).dy, tester.getCenter(mode).dy);
          final codeSurface = tester.getRect(
            find.descendant(of: code, matching: find.byType(Material)),
          );
          final bellSurface = tester.getRect(
            find.descendant(of: bell, matching: find.byType(Container)).first,
          );
          expect(bellSurface.height, 42);
          expect(codeSurface.top, bellSurface.top);
          expect(codeSurface.bottom, bellSurface.bottom);
        }
        if (width == 390) {
          final rect = tester.getRect(entry);
          // The web test font can wrap the entry subtitle.
          expect(rect.width, 358);
          expect(rect.height, greaterThanOrEqualTo(72));
          expect(
            rect.top - tester.getRect(find.byType(CargoHomeRates)).bottom,
            13,
          );
          expect(
            tester.getRect(find.byType(CargoHomeStages).first).top -
                rect.bottom,
            15,
          );
          if (!kIsWeb) {
            expect(rect.height, 72);
          }
          expect(tester.getRect(mode), const Rect.fromLTWH(16, 36, 148, 44));
        }
        if (!kIsWeb) {
          await tester.runAsync(
            () => precacheImage(KorobyshWindow.atlas, boundary.currentContext!),
          );
          await tester.pumpAndSettle();
          await savePixsoRender(tester, boundary, 'cargo-${style.name}-$width');
        }
        Future<void> checkRoute(Finder target, {bool compact = false}) async {
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(find.byType(PostScreen), findsOneWidget);
          expect(
            find.descendant(
              of: find.byType(PostModeSwitch),
              matching: find.text('Post'),
            ),
            compact ? findsNothing : findsOneWidget,
          );
          expect(
            find.bySemanticsLabel(
              zh ? 'Post，切换到货运' : 'Post, переключиться на Карго',
            ),
            findsOneWidget,
          );
          if (target == mode && !compact) {
            final back = find.byType(PostModeBanner);
            await tester.scrollUntilVisible(
              back,
              150,
              scrollable: find
                  .descendant(
                    of: find.byKey(const PageStorageKey('post.home')),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await tester.pumpAndSettle();
            expect(
              find.descendant(
                of: back,
                matching: find.text(zh ? '货运' : 'Карго'),
              ),
              findsOneWidget,
            );
            await tester.tap(back);
            await tester.pumpAndSettle();
            expect(target, findsOneWidget);
            expect(find.byType(PostScreen), findsNothing);
            return;
          }
          if (width >= 760) {
            expect(tester.getSize(rail).width, desktop && !compact ? 220 : 68);
            expect(
              find.descendant(
                of: desktop ? rail : find.byType(PostHeader),
                matching: find.byType(PostModeSwitch),
              ),
              findsOneWidget,
            );
            expect(find.byKey(const ValueKey('post.nav.more')), findsNothing);
            expect(find.byTooltip(zh ? '个人资料' : 'Профиль'), findsOneWidget);
            if (target == entry) {
              await tester.tap(find.byKey(const ValueKey('post.nav.profile')));
              await tester.pumpAndSettle();
              expect(find.byType(PostPassportScreen), findsOneWidget);
              router.pop();
              await tester.pumpAndSettle();
            }
            await tester.tap(find.byKey(const ValueKey('post.nav.events')));
            await tester.pumpAndSettle();
            expect(
              find.byKey(const PageStorageKey('post.events')),
              findsOneWidget,
            );
          } else if (target == entry) {
            final more = find.text(zh ? '更多' : 'Ещё');
            await tester.tap(more);
            await tester.pumpAndSettle();
            await tester.tap(find.text(zh ? '个人资料' : 'Профиль'));
            await tester.pumpAndSettle();
            expect(find.byType(PostPassportScreen), findsOneWidget);
            router.pop();
            await tester.pumpAndSettle();
            expect(
              find.byKey(const ValueKey('post.more.sections')),
              findsNothing,
            );
            await tester.tap(more);
            await tester.pumpAndSettle();
            await tester.tap(find.text(zh ? '货运' : 'Карго'));
            await tester.pumpAndSettle();
            expect(target, findsOneWidget);
            return;
          }
          await tester.tap(find.byType(PostModeSwitch));
          await tester.pumpAndSettle();
          expect(target, findsOneWidget);
        }

        await checkRoute(entry);
        await checkRoute(mode);
        if (desktop) {
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(tester.getSize(side).width, 68);
          expectHomeMargins();
          expect(
            tester.getRect(mode).overlaps(tester.getRect(toggle)),
            isFalse,
          );
          expect(find.descendant(of: side, matching: mode), findsOneWidget);
          if (!kIsWeb) {
            await savePixsoRender(
              tester,
              boundary,
              'compact-${style.name}-$width',
            );
          }
          await checkRoute(mode, compact: true);
          expect(tester.getSize(side).width, 68);
          await tester.tap(mode);
          await tester.pumpAndSettle();
          expect(tester.getSize(rail).width, 68);
          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(tester.getSize(rail).width, 220);
          await tester.tap(find.byType(PostModeSwitch));
          await tester.pumpAndSettle();
          expect(tester.getSize(side).width, 220);
          tester.view.physicalSize = const Size(1119, 844);
          await tester.pumpAndSettle();
          expect(find.descendant(of: header, matching: mode), findsOneWidget);
          expect(find.descendant(of: side, matching: mode), findsNothing);
          tester.view.physicalSize = Size(width.toDouble(), 844);
          router.go('/profile');
          await tester.pumpAndSettle();
          expect(find.descendant(of: side, matching: mode), findsOneWidget);
          await checkRoute(mode);
          expect(find.text('Profile'), findsOneWidget);
          router.go('/');
          await tester.pumpAndSettle();
        }
        if (width < 768) {
          await tester.tap(find.text(zh ? '更多' : 'Ещё'));
          await tester.pumpAndSettle();
          expect(find.text(zh ? '切换模式' : 'Переключить режим'), findsOneWidget);
          expect(
            find.descendant(of: entry, matching: find.text('Post')),
            findsOneWidget,
          );
          expect(find.text(zh ? '个人资料' : 'Профиль'), findsOneWidget);
          expect(find.text(zh ? '商城订单' : 'Заказы магазина'), findsNothing);
          final searchField = find.byKey(const ValueKey('more-menu-search'));
          final searchRect = tester.getRect(searchField);
          expect(searchRect.bottom, lessThan(tester.getTopLeft(entry).dy));
          final lens = find.descendant(
            of: searchField,
            matching: find.byType(CargoIcon),
          );
          expect(tester.getCenter(lens).dy, closeTo(searchRect.center.dy, 1));
          final hint = find.text(zh ? '查找页面或服务' : 'Найти раздел или услугу');
          expect(tester.getCenter(hint).dy, closeTo(searchRect.center.dy, 1));
          final rows = [
            for (final title
                in (zh
                    ? ['个人资料', '客服', '付款咨询']
                    : ['Профиль', 'Поддержка', 'Чат по оплатам']))
              find.descendant(
                of: find.byType(MoreSheet),
                matching: find.text(title),
              ),
          ];
          for (final row in rows) {
            expect(row, findsOneWidget);
            expect(tester.getTopLeft(row).dx, tester.getTopLeft(rows.last).dx);
            final tap = find
                .ancestor(of: row, matching: find.byType(InkWell))
                .first;
            expect(_iconNames(tester, tap), contains('helpNext'));
          }
          expect(
            _iconNames(tester, find.byType(MoreSheet)),
            containsAll([
              for (final key in [
                MenuSearchEntry.support,
                MenuSearchEntry.paymentChat,
                MenuSearchEntry.profile,
                MenuSearchEntry.calculator,
              ])
                CargoNavigationIcons.menu(key),
            ]),
          );
          if (width == 390) {
            expect(
              tester.getRect(entry),
              Rect.fromLTWH(16, searchRect.bottom + 12, 358, 62),
            );
          }
          if (!kIsWeb) {
            await savePixsoRender(
              tester,
              boundary,
              'more-${style.name}-$width',
            );
          }
          await checkRoute(entry);
          await tester.enterText(searchField, zh ? '订单' : 'заказы');
          await tester.pumpAndSettle();
          expect(tester.getRect(searchField), searchRect);
          expect(
            find.descendant(
              of: find.byType(MoreSheet),
              matching: find.text(zh ? '商城' : 'Магазин'),
            ),
            findsOneWidget,
          );
          expect(find.text(zh ? '商城订单' : 'Заказы магазина'), findsNothing);
          await tester.enterText(searchField, 'post');
          await tester.pumpAndSettle();
          expect(entry, findsOneWidget);
          await tester.tap(find.text(zh ? '首页' : 'Главная'));
          await tester.pumpAndSettle();
          expect(find.byType(HomeScreen), findsOneWidget);
        }
        enabled = false;
        ProviderScope.containerOf(
          tester.element(mode),
          listen: false,
        ).invalidate(postOverviewProvider);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(mode, findsNothing);
        expect(entry, findsNothing);
        _expectCargoNavigation(tester, width);
        expect(tester.getRect(window), windowBox);
        expect(tester.getRect(rates), rateBox);
        expect(tester.getSize(stages), stagesSize);
        if (desktop) {
          expect(find.byType(WideNavigationLogo), findsOneWidget);
          expect(
            find.descendant(of: side, matching: find.text(zh ? '货运' : 'Карго')),
            findsOneWidget,
          );
          router.go('/post');
          await tester.pumpAndSettle();
          expect(rail, findsNothing);
          await tester.tap(find.byType(PostModeSwitch));
          await tester.pumpAndSettle();
          expect(find.byType(HomeScreen), findsOneWidget);
        }
        if (width < 768) {
          await tester.tap(find.text(zh ? '更多' : 'Ещё'));
          await tester.pumpAndSettle();
          final sheet = find.byType(MoreSheet);
          final entries = _iconNames(tester, sheet);
          expect(
            entries,
            containsAll([
              for (final key in MenuSearchEntry.values)
                if (key != MenuSearchEntry.sentry &&
                    key != MenuSearchEntry.updates &&
                    (key != MenuSearchEntry.translator || !kIsWeb))
                  CargoNavigationIcons.menu(key),
            ]),
          );
          final search = find.descendant(
            of: sheet,
            matching: find.byType(TextField),
          );
          await tester.enterText(search, zh ? '计算器' : 'Калькулятор');
          await tester.pumpAndSettle();
          expect(
            _iconNames(tester, sheet),
            contains(CargoNavigationIcons.menu(MenuSearchEntry.calculator)),
          );
        }
        expect(tester.takeException(), isNull);
      });
    }
  }
}
