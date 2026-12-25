import '../features/post/data/post_api.dart';
import '../features/post/presentation/post_forms.dart';
import '../features/post/presentation/post_design.dart';
import '../features/post/presentation/post_widgets.dart';
import '../features/post/presentation/post_screen.dart';
import '../features/post/presentation/post_shipment.dart';
import '../features/otcommerce/presentation/otcommerce_access_gate.dart';
import '../features/otcommerce/presentation/otcommerce_orders_screen.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

import '../core/logging/client_log_service.dart';
import '../core/services/analytics_service.dart';
import '../core/ui/app_layout.dart';
import '../core/ui/app_refresh_indicator.dart';
import '../core/ui/cargo_design.dart';
import '../core/utils/locale_text.dart';
import '../features/auth/data/auth_provider.dart';
import '../features/auth/data/auth_input_safety.dart';
import '../features/auth/data/auth_form_exit_guards.dart';
import '../features/auth/data/registration_provider.dart';
import '../features/auth/data/registration_draft.dart';
import '../features/auth/data/partner_link_provider.dart';
import '../features/auth/presentation/client_partner_invite_screen.dart';
import '../features/auth/presentation/forgot_password_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/partner_link_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/help/presentation/help_ui.dart';
import '../features/invoices/presentation/invoices_screen.dart';
import '../features/news/presentation/news_detail_screen.dart';
import '../features/news/presentation/news_list_screen.dart';
import '../features/payment_chat/presentation/payment_chat_screen.dart';
import '../features/photos/presentation/photos_screen.dart';
import '../features/korobysh/warehouse_entry.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/loyalty/presentation/client_loyalty_section.dart';
import '../features/notifications/presentation/client_notification_preferences_section.dart';
import '../features/rules/presentation/rule_detail_screen.dart';
import '../features/rules/presentation/rules_screen.dart';
import '../features/search/presentation/track_search_no_code_screen.dart';
import '../features/shell/presentation/app_shell.dart';
import '../features/calculator/presentation/calculator_screen.dart';
import '../features/shop/domain/marketplace.dart';
import '../features/shop/presentation/marketplace_access_gate.dart';
import '../features/shop/presentation/purchase_list_detail_screen.dart';
import '../features/shop/presentation/purchase_list_screen.dart';
import '../features/shop/presentation/purchase_lists_screen.dart';
import '../features/shop/presentation/shop_item_detail_screen.dart';
import '../features/otcommerce/presentation/otcommerce_shop_screen.dart';
import '../features/otcommerce/presentation/otcommerce_support_screen.dart';
import '../features/otcommerce/presentation/otcommerce_product_page.dart';
import '../features/otcommerce/presentation/otcommerce_seller_screen.dart';
import '../features/otcommerce/domain/otcommerce_product.dart';
import '../features/otcommerce/domain/otcommerce_store.dart';
import '../features/sp_finance/presentation/sp_assembly_detail_screen.dart';
import '../features/sp_finance/presentation/sp_track_edit_screen.dart';
import '../features/sp_finance/presentation/sp_organizer_analytics_screen.dart';
import '../features/sp_finance/presentation/sp_organizer_customer_detail_screen.dart';
import '../features/sp_finance/presentation/sp_organizer_customers_screen.dart';
import '../features/sp_finance/presentation/sp_organizer_product_detail_screen.dart';
import '../features/sp_finance/presentation/sp_organizer_products_screen.dart';
import '../features/sp_finance/presentation/sp_organizer_shell.dart';
import '../features/sp_finance/presentation/sp_workflow_settings.dart';
import '../features/sp_finance/presentation/sp_purchase_workflow.dart';
import '../features/sp_finance/presentation/sp_v2_purchase_detail_screen.dart';
import '../features/sp_finance/presentation/sp_v2_purchases_screen.dart';
import '../features/splash/presentation/splash_screen.dart';
import '../features/referral/presentation/referral_screen.dart';
import '../features/partner_program/presentation/partner_program_screen.dart';
import '../features/tariffs/presentation/tariffs_screen.dart';
import '../features/purchase_blanks/presentation/purchase_blank_detail_screen.dart';
import '../features/purchase_blanks/presentation/purchase_blanks_screen.dart';
import '../features/self_buyout/presentation/self_buyout_screen.dart';
import '../features/support/presentation/support_chat_screen.dart';
import '../features/tracks/presentation/tracks_screen.dart';
import '../features/training/presentation/training_entry_screen.dart';
import '../features/training/presentation/training_modal_ownership.dart';
import '../features/training/presentation/assembly_practice_screen.dart';
import '../features/training/presentation/training_target.dart';
import 'screen_view_tracking.dart';
import 'web_boot_history_stub.dart'
    if (dart.library.js_interop) 'web_boot_history_web.dart';
import 'widgets/app_scaffold.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

int? _parsePositiveRouteId(String? value) {
  if (value == null || !RegExp(r'^[1-9]\d*$').hasMatch(value)) return null;
  return int.tryParse(value);
}

// Capture the hash before the bootstrap widget and browser history can update it.
String? webBootLocation(
  Uri browserUri, {
  void Function(String) replaceAddress = replaceWebBootAddress,
}) {
  final directPost = isPostDestinationPath(browserUri.path);
  // Prefer the active hash even on older URLs with a stale POST prefix.
  var fragment = browserUri.fragment;
  if (fragment.isEmpty && directPost) {
    fragment = browserUri.hasQuery
        ? '${browserUri.path}?${browserUri.query}'
        : browserUri.path;
  }
  if (!fragment.startsWith('/') ||
      fragment.startsWith('//') ||
      fragment.contains('\\')) {
    return null;
  }
  final location = Uri.tryParse(fragment);
  if (location == null ||
      location.hasScheme ||
      location.hasAuthority ||
      location.hasFragment ||
      (location.path.startsWith('/post/') &&
          !isPostDestinationPath(location.path))) {
    return null;
  }
  // Flutter's hash strategy keeps the path and query for every later page.
  // Move both into a single hash before the first frame, without a new entry.
  if (directPost) replaceAddress('/#$location');
  return location.toString();
}

final initialWebLocationProvider = Provider<String?>((ref) => null);

final appRouterConfigProvider = Provider<RouterConfig<RouteMatchList>>((ref) {
  final router = ref.watch(routerProvider);
  return RouterConfig(
    routeInformationProvider: router.routeInformationProvider,
    routeInformationParser: router.routeInformationParser,
    routerDelegate: router.routerDelegate,
    backButtonDispatcher: _AppBackButtonDispatcher(router.routerDelegate),
  );
});

class _AppBackButtonDispatcher extends RootBackButtonDispatcher {
  _AppBackButtonDispatcher(this._delegate);

  final GoRouterDelegate _delegate;

  @override
  Future<bool> didPopRoute() async {
    final configuration = _delegate.currentConfiguration;
    final matches = configuration.matches;
    if (matches.isEmpty) return !configuration.isError;
    var match = matches.last;
    while (match is ShellRouteMatch) {
      // The system back event can arrive before a newly selected branch's
      // Navigator mounts. GoRouter 17.0.1 force-unwraps it when popping.
      if (match.navigatorKey.currentState == null || match.matches.isEmpty) {
        return true;
      }
      match = match.matches.last;
    }
    return super.didPopRoute();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final pendingDestination = PendingAuthDestination();
  final initialWebLocation = ref.read(initialWebLocationProvider);
  if (initialWebLocation != null) {
    pendingDestination.remember(Uri.parse(initialWebLocation));
  }
  // НЕ используем ref.watch здесь — иначе GoRouter пересоздаётся при каждом
  // изменении authState (включая фоновое обновление clientData), что сбрасывает
  // navigation stack в initialLocation '/'. Вместо этого читаем authState прямо
  // внутри redirect через ref.read — он вызывается refreshListenable'ом.
  final router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: initialWebLocation ?? '/',
    overridePlatformDefaultLocation: initialWebLocation != null,
    observers: [
      SentryNavigatorObserver(),
      ClientLogNavigatorObserver(),
      ref.read(trainingModalOwnershipProvider),
    ],
    refreshListenable: _AuthRefreshNotifier(ref),
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isLoading = authState.isLoading;
      final isLoggedIn = authState.isLoggedIn;
      final path = state.uri.path.toLowerCase();
      if (path == '/garage' || path.startsWith('/garage/')) {
        if (isLoading) return '/splash';
        return isLoggedIn ? '/' : '/login';
      }
      final registrationDraft = ref.read(registrationDraftStoreProvider);
      registrationDraft.authenticated = isLoggedIn;
      if (isLoggedIn) registrationDraft.clear();
      final isSplashRoute = state.matchedLocation == '/splash';
      final isPartnerLinkRoute = state.matchedLocation.startsWith(
        '/partner-connect/',
      );
      final isClientPartnerInviteRoute = state.matchedLocation.startsWith(
        '/client-partner/invite/',
      );
      final routePartnerToken = isPartnerLinkRoute
          ? state.pathParameters['token']
          : null;
      final partnerLinkState = ref.read(partnerLinkProvider);
      if (routePartnerToken != null &&
          partnerLinkState.shouldCaptureRouteToken(routePartnerToken)) {
        unawaited(
          Future<void>.microtask(
            () => ref
                .read(partnerLinkProvider.notifier)
                .captureToken(routePartnerToken),
          ),
        );
      }
      final pendingPartnerToken = partnerLinkState.pendingTokenForRoute(
        routePartnerToken,
      );
      final isAuthRoute =
          state.matchedLocation == '/login' ||
          state.matchedLocation == '/register' ||
          state.matchedLocation == '/forgot-password';

      // Still loading auth state - show splash.
      // Исключение: если пользователь уже на экране входа/регистрации — остаёмся там.
      // Иначе нажатие "Войти" перебрасывает на сплэш на время API-запроса.
      if (isLoading) {
        if (isAuthRoute || isClientPartnerInviteRoute) return null;
        if (!isPartnerLinkRoute) pendingDestination.remember(state.uri);
        return isSplashRoute ? null : '/splash';
      }

      // Not logged in and not on auth route - redirect to login
      if (!isLoggedIn && !isAuthRoute && !isClientPartnerInviteRoute) {
        if (!isPartnerLinkRoute) pendingDestination.remember(state.uri);
        return '/login';
      }

      // Токен мог быть восстановлен после cold start уже на домашнем роуте.
      // Завершаем привязку до загрузки бизнес-экранов.
      if (isLoggedIn && pendingPartnerToken != null && !isPartnerLinkRoute) {
        return '/partner-connect/$pendingPartnerToken';
      }

      if (!isLoggedIn) return null;

      // GoRouter runs the top-level redirect only once. Apply company access
      // to the restored target too, before returning from splash or login.
      final resume = isSplashRoute || isAuthRoute;
      final target = resume
          ? Uri.parse(pendingDestination.location ?? '/')
          : state.uri;
      if (!isPostAgent(authState)) {
        final targetPath = target.path.toLowerCase();
        if (targetPath == '/post' || targetPath.startsWith('/post/')) {
          pendingDestination.didNavigate(target);
          return '/';
        }
        if ((targetPath == '/shop' || targetPath.startsWith('/shop/')) &&
            target.queryParameters['delivery'] == 'post') {
          pendingDestination.didNavigate(target);
          return '/shop';
        }
      }
      return resume ? target.toString() : null;
    },
    routes: [
      // Splash screen
      GoRoute(
        name: 'splash',
        path: '/splash',
        pageBuilder: (context, state) => NoTransitionPage<void>(
          key: state.pageKey,
          child: const SplashScreen(),
        ),
      ),

      // Auth routes
      GoRoute(
        name: 'login',
        path: '/login',
        pageBuilder: (context, state) {
          final recovered = state.extra is AuthLoginPrefill
              ? state.extra as AuthLoginPrefill
              : null;
          return NoTransitionPage<void>(
            key: state.pageKey,
            child: LoginScreen(
              recoveredScope: recovered?.scope,
              recoveredPhone: recovered?.phone,
              invitationDomain: recovered?.invitationDomain,
            ),
          );
        },
      ),
      GoRoute(
        name: 'register',
        path: '/register',
        onExit: (context, state) async =>
            ref.read(authProvider).isLoggedIn ||
            (!ref.read(registrationProvider).isLoading &&
                await (ref
                        .read(authFormExitGuardsProvider)
                        .registration
                        ?.call() ??
                    Future.value(true))),
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        name: 'forgot-password',
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        name: 'partner-connect',
        path: '/partner-connect/:token',
        builder: (context, state) =>
            PartnerLinkScreen(token: state.pathParameters['token'] ?? ''),
      ),
      GoRoute(
        name: 'client-partner-invite',
        path: '/client-partner/invite/:token',
        builder: (context, state) {
          final token = state.pathParameters['token'] ?? '';
          return ClientPartnerInviteScreen(key: ValueKey(token), token: token);
        },
      ),

      StatefulShellRoute.indexedStack(
        // Auth can round-trip through splash before an outgoing transition
        // finishes. Never keep two pages with the same navigation shell key.
        pageBuilder: (context, state, navigationShell) =>
            NoTransitionPage<void>(
              key: state.pageKey,
              child: AppShell(navigationShell: navigationShell),
            ),
        branches: [
          StatefulShellBranch(
            observers: [ClientLogNavigatorObserver()],
            routes: [
              GoRoute(
                name: 'home',
                path: '/',
                builder: (context, state) =>
                    const TrainingTarget(id: 'route.home', child: HomeScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [ClientLogNavigatorObserver()],
            routes: [
              GoRoute(
                name: 'photos',
                path: '/photos',
                builder: (context, state) => const TrainingTarget(
                  id: 'route.photos',
                  child: PhotosScreen(),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [ClientLogNavigatorObserver()],
            routes: [
              GoRoute(
                name: 'tracks',
                path: '/tracks',
                builder: (context, state) {
                  final query = state.uri.queryParameters;
                  final filterEntry = state.extra;
                  const pickerPrefix = 'assemblyPicker:';
                  final pickerEntry =
                      filterEntry is String &&
                          filterEntry.startsWith(pickerPrefix)
                      ? int.tryParse(filterEntry.substring(pickerPrefix.length))
                      : null;
                  return TrainingTarget(
                    id: 'route.tracks',
                    child: TracksScreen(
                      key: pickerEntry != null
                          ? ValueKey(pickerEntry)
                          : query['status'] != null && filterEntry is int
                          ? ValueKey(filterEntry)
                          : null,
                      trackUsage: true,
                      openAssemblyPicker: pickerEntry != null,
                      initialViewMode: switch (query['view']) {
                        'groups' => ViewMode.groups,
                        'singles' => ViewMode.singles,
                        _ => null,
                      },
                      initialStatusCode: query['status'],
                      initialTrackId: int.tryParse(query['trackId'] ?? ''),
                      initialTrackCode: query['trackCode'],
                      initialAssemblyId: int.tryParse(
                        query['assemblyId'] ?? '',
                      ),
                      initialClientCode: query['clientCode'],
                    ),
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [ClientLogNavigatorObserver()],
            routes: [
              GoRoute(
                name: 'invoices',
                path: '/invoices',
                builder: (context, state) => TrainingTarget(
                  id: 'route.invoices',
                  child: InvoicesScreen(
                    initialInvoiceId: state.uri.queryParameters['invoiceId'],
                    initialClientCode: state.uri.queryParameters['clientCode'],
                  ),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            observers: [ClientLogNavigatorObserver()],
            routes: [
              GoRoute(
                name: 'support',
                path: '/support',
                builder: (context, state) {
                  final initialMessage = state.extra as String?;
                  return TrainingTarget(
                    id: 'route.support',
                    child: SupportChatScreen(initialMessage: initialMessage),
                  );
                },
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/post',
        parentNavigatorKey: _rootNavigatorKey,
        redirect: (_, state) {
          if (state.uri.path != '/post' ||
              state.uri.queryParameters['tab'] != 'shop') {
            return null;
          }
          const shop = '/shop?delivery=post';
          // The delegate will acknowledge the canonical shop URL.
          if (pendingDestination.location == state.uri.toString()) {
            pendingDestination.remember(Uri.parse(shop));
          }
          return shop;
        },
        builder: (context, state) =>
            PostScreen(initialTab: state.uri.queryParameters['tab']),
        routes: [
          GoRoute(
            path: 'support',
            builder: (context, state) => const PostSupport(),
          ),
          GoRoute(
            path: 'invoices',
            builder: (context, state) => PostPage(
              tab: PostTab.shipments,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: PostSectionTitle(
                      tr(context, ru: 'Оплата отправки', zh: '包裹付款'),
                      onBack: () => context.pop(),
                    ),
                  ),
                  Expanded(
                    child: InvoicesScreen(
                      initialInvoiceId: state.uri.queryParameters['invoiceId'],
                      initialClientCode:
                          state.uri.queryParameters['clientCode'],
                      postDelivery: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          GoRoute(
            path: 'passport',
            builder: (context, state) => const PostPassportScreen(),
          ),
          GoRoute(
            path: 'shipments/:id',
            builder: (context, state) =>
                PostShipmentScreen(shipmentId: state.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(path: '/more', redirect: (context, state) => '/'),
      GoRoute(path: '/help', redirect: (context, state) => '/'),
      GoRoute(
        name: 'training',
        path: '/training',
        redirect: (context, state) =>
            state.uri.queryParameters['practice'] == 'true'
            ? '/training/assembly'
            : null,
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => AppScaffold(
          title: tr(context, ru: 'Обучение', zh: '学习'),
          child: TrainingEntryScreen(
            initialLessonId: state.uri.queryParameters['lesson'],
            initialPractice: state.uri.queryParameters['practice'] == 'true',
          ),
        ),
      ),
      GoRoute(
        name: 'training-assembly',
        path: '/training/assembly',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => AppScaffold(
          title: tr(context, ru: 'Треки · Учебный пример', zh: '运单 · 练习示例'),
          child: const AssemblyPracticeScreen(),
        ),
      ),
      GoRoute(
        name: 'calculator',
        path: '/calculator',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Калькулятор доставки',
              en: 'Shipping calculator',
              be: 'Калькулятар дастаўкі',
              zh: '运费计算器',
            ),
            child: TrainingTarget(
              id: 'route.calculator',
              child: CalculatorScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        name: 'search-nocode',
        path: '/search-nocode',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Поиск по трек-номеру',
              en: 'Search by tracking number',
              be: 'Пошук па трэк-нумары',
              zh: '按运单号搜索',
            ),
            child: TrainingTarget(
              id: 'route.search-nocode',
              child: TrackSearchNoCodeScreen(
                initialQuery: state.uri.queryParameters['query'],
              ),
            ),
          ),
        ),
      ),
      GoRoute(
        name: 'payment-chat',
        path: '/payment-chat',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) {
          bool postDelivery = false;
          String? initialMessage;
          String? invoiceId;
          String? invoiceNumber;
          double? amount;
          double? totalCostCny;
          double? totalCostRub;
          double? clientRubRate;
          double? clientYuanRate;

          if (state.extra is Map<String, dynamic>) {
            final extra = state.extra as Map<String, dynamic>;
            postDelivery =
                extra['postDelivery'] == true &&
                isPostAgent(ref.read(authProvider));
            initialMessage = extra['message'] as String?;
            invoiceId = extra['invoiceId'] as String?;
            invoiceNumber = extra['invoiceNumber'] as String?;
            amount = extra['amount'] as double?;
            totalCostCny = extra['totalCostCny'] as double?;
            totalCostRub = extra['totalCostRub'] as double?;
            clientRubRate = extra['clientRubRate'] as double?;
            clientYuanRate = extra['clientYuanRate'] as double?;
          } else if (state.extra is String) {
            initialMessage = state.extra as String?;
          }

          final chat = TrainingTarget(
            id: 'route.payment-chat',
            child: PaymentChatScreen(
              postDelivery: postDelivery,
              initialMessage: initialMessage,
              invoiceId: invoiceId,
              invoiceNumber: invoiceNumber,
              amount: amount,
              totalCostCny: totalCostCny,
              totalCostRub: totalCostRub,
              clientRubRate: clientRubRate,
              clientYuanRate: clientYuanRate,
            ),
          );
          return _adaptivePage(
            context,
            state,
            postDelivery
                ? PostPage(tab: PostTab.shipments, child: chat)
                : AppScaffold(
                    title: tr(
                      context,
                      ru: 'Чат по оплате',
                      en: 'Payment chat',
                      be: 'Чат пра аплату',
                      zh: '付款聊天',
                    ),
                    child: chat,
                  ),
          );
        },
      ),
      GoRoute(
        name: 'news',
        path: '/news',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Новости',
              en: 'News',
              be: 'Навіны',
              zh: '新闻',
            ),
            child: TrainingTarget(id: 'route.news', child: NewsListScreen()),
          ),
        ),
        routes: [
          GoRoute(
            name: 'news-detail',
            path: ':slug',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final slug = state.pathParameters['slug'] ?? '';
              return _adaptivePage(
                context,
                state,
                AppScaffold(
                  title: tr(
                    context,
                    ru: 'Статья',
                    en: 'Article',
                    be: 'Артыкул',
                    zh: '文章',
                  ),
                  child: NewsDetailScreen(slug: slug),
                ),
              );
            },
          ),
        ],
      ),
      GoRoute(
        name: 'profile',
        path: '/profile',
        onExit: (context, state) async =>
            !ref.read(authProvider).isLoggedIn ||
            await (ref.read(authFormExitGuardsProvider).profile?.call() ??
                Future.value(true)),
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Профиль',
              en: 'Profile',
              be: 'Профіль',
              zh: '个人中心',
            ),
            child: TrainingTarget(id: 'route.profile', child: ProfileScreen()),
          ),
        ),
        routes: [
          GoRoute(
            path: WarehouseEntry.segment,
            pageBuilder: (context, state) =>
                _adaptivePage(context, state, const WarehouseEntry()),
          ),
        ],
      ),
      GoRoute(
        path: '/profile/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Настройки уведомлений',
              en: 'Notification settings',
              be: 'Налады апавяшчэнняў',
              zh: '通知设置',
            ),
            child: ClientNotificationPreferencesSection(),
          ),
        ),
      ),
      GoRoute(
        path: '/profile/loyalty',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Бонусы и уровень',
              en: 'Bonuses and level',
              be: 'Бонусы і ўзровень',
              zh: '奖励和等级',
            ),
            child: ProfileLoyaltyPage(),
          ),
        ),
      ),
      GoRoute(
        name: 'rules',
        path: '/rules',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Правила',
              en: 'Rules',
              be: 'Правілы',
              zh: '规则',
            ),
            child: TrainingTarget(id: 'route.rules', child: RulesScreen()),
          ),
        ),
        routes: [
          GoRoute(
            name: 'rule-detail',
            path: ':slug',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final slug = state.pathParameters['slug'] ?? '';
              return _adaptivePage(
                context,
                state,
                AppScaffold(
                  title: tr(
                    context,
                    ru: 'Правило',
                    en: 'Rule',
                    be: 'Правіла',
                    zh: '规则',
                  ),
                  child: RuleDetailScreen(slug: slug),
                ),
              );
            },
          ),
        ],
      ),
      GoRoute(
        name: 'referral',
        path: '/referral',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Реферальная программа',
              en: 'Referral program',
              be: 'Рэферальная праграма',
              zh: '推荐计划',
            ),
            child: TrainingTarget(
              id: 'route.referral',
              child: ReferralScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        name: 'partner-program',
        path: '/partner-program',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Партнёрская программа',
              en: 'Partner program',
              be: 'Партнёрская праграма',
              zh: '合作伙伴计划',
            ),
            child: TrainingTarget(
              id: 'route.partner-program',
              child: PartnerProgramScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        name: 'tariffs',
        path: '/tariffs',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Тарифы',
              en: 'Rates',
              be: 'Тарыфы',
              zh: '运价',
            ),
            child: TrainingTarget(id: 'route.tariffs', child: TariffsScreen()),
          ),
        ),
      ),
      GoRoute(
        name: 'shop',
        path: '/shop',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          _shopPage(
            state,
            title: tr(context, ru: 'Магазин', zh: '商城'),
            child: TrainingTarget(
              id: 'route.shop',
              child: OtcommerceAccessGate(
                child: OtcommerceShopScreen(
                  collection: state.extra is OtcommerceCollection
                      ? state.extra as OtcommerceCollection
                      : null,
                  postDelivery: state.uri.queryParameters['delivery'] == 'post',
                ),
              ),
            ),
          ),
        ),
        routes: [
          GoRoute(
            name: 'otcommerce-favorites',
            path: 'favorites',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) => _adaptivePage(
              context,
              state,
              _shopPage(
                state,
                title: tr(context, ru: 'Избранное', zh: '收藏'),
                child: OtcommerceAccessGate(
                  child: OtcommerceShopScreen(
                    postDelivery:
                        state.uri.queryParameters['delivery'] == 'post',
                    section: OtcommerceStoreTab.favorites,
                  ),
                ),
              ),
            ),
          ),
          GoRoute(
            name: 'otcommerce-basket',
            path: 'basket',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) => _adaptivePage(
              context,
              state,
              _shopPage(
                state,
                title: tr(context, ru: 'Корзина магазина', zh: '购物车'),
                child: OtcommerceAccessGate(
                  child: OtcommerceShopScreen(
                    section: OtcommerceStoreTab.cart,
                    postDelivery:
                        state.uri.queryParameters['delivery'] == 'post',
                  ),
                ),
              ),
            ),
          ),
          GoRoute(
            name: 'otcommerce-support',
            path: 'support',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) => _adaptivePage(
              context,
              state,
              _shopPage(
                state,
                title: tr(context, ru: 'Поддержка магазина', zh: '商城客服'),
                child: OtcommerceSupportScreen(
                  initialMessage: state.extra as String?,
                ),
              ),
            ),
          ),
          GoRoute(
            name: 'otcommerce-product',
            path: 'products/:provider/:itemId',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final providerCode = state.pathParameters['provider'];
              final itemId = state.pathParameters['itemId'] ?? '';
              final provider = OtcommerceMarketplace.values
                  .where((value) => value.code == providerCode)
                  .firstOrNull;
              if (provider == null ||
                  !RegExp(r'^\d{1,100}$').hasMatch(itemId)) {
                return _adaptivePage(
                  context,
                  state,
                  _InvalidLinkScreen(
                    reason: tr(
                      context,
                      ru: 'Некорректная ссылка на товар',
                      zh: '商品链接无效',
                    ),
                  ),
                );
              }
              return _adaptivePage(
                context,
                state,
                _shopPage(
                  state,
                  title: tr(context, ru: 'Товар магазина', zh: '商城商品'),
                  child: OtcommerceAccessGate(
                    provider: provider.code,
                    child: OtcommerceProductPage.fromRoute(
                      postDelivery:
                          state.uri.queryParameters['delivery'] == 'post',
                      provider: provider,
                      itemId: itemId,
                      extra: state.extra,
                    ),
                  ),
                ),
              );
            },
          ),
          GoRoute(
            name: 'otcommerce-seller',
            path: 'seller/:provider/:itemId',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final providerCode = state.pathParameters['provider'];
              final itemId = state.pathParameters['itemId'] ?? '';
              final provider = OtcommerceMarketplace.values
                  .where((value) => value.code == providerCode)
                  .firstOrNull;
              if (provider == null ||
                  !RegExp(r'^\d{1,100}$').hasMatch(itemId)) {
                return _adaptivePage(
                  context,
                  state,
                  _InvalidLinkScreen(
                    reason: tr(
                      context,
                      ru: 'Некорректная ссылка на магазин продавца',
                      zh: '卖家店铺链接无效',
                    ),
                  ),
                );
              }
              return _adaptivePage(
                context,
                state,
                _shopPage(
                  state,
                  title: tr(context, ru: 'Магазин продавца', zh: '卖家店铺'),
                  child: OtcommerceAccessGate(
                    provider: provider.code,
                    child: OtcommerceSellerScreen(
                      provider: provider,
                      itemId: itemId,
                      postDelivery:
                          state.uri.queryParameters['delivery'] == 'post',
                    ),
                  ),
                ),
              );
            },
          ),
          GoRoute(
            name: 'otcommerce-orders',
            path: 'orders',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) => _adaptivePage(
              context,
              state,
              _shopPage(
                state,
                title: tr(context, ru: 'Заказы магазина', zh: '商城订单'),
                child: OtcommerceOrdersScreen(
                  postDelivery: state.uri.queryParameters['delivery'] == 'post',
                ),
              ),
            ),
            routes: [
              GoRoute(
                name: 'otcommerce-order-detail',
                path: ':id',
                parentNavigatorKey: _rootNavigatorKey,
                pageBuilder: (context, state) {
                  final id = int.tryParse(state.pathParameters['id'] ?? '');
                  return _adaptivePage(
                    context,
                    state,
                    _shopPage(
                      state,
                      title: tr(context, ru: 'Заказы магазина', zh: '商城订单'),
                      child: id == null || id <= 0
                          ? const _InvalidLinkScreen(
                              reason: 'Некорректный номер заказа',
                            )
                          : OtcommerceOrdersScreen(
                              orderId: id,
                              postDelivery:
                                  state.uri.queryParameters['delivery'] ==
                                  'post',
                            ),
                    ),
                  );
                },
              ),
            ],
          ),
          GoRoute(
            name: 'shop-item',
            path: 'item/:itemId',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final marketplace =
                  Marketplace.fromApiKey(
                    state.uri.queryParameters['provider'] ?? '',
                  ) ??
                  Marketplace.alibaba1688;
              return _adaptivePage(
                context,
                state,
                AppScaffold(
                  title: tr(
                    context,
                    ru: 'Товар ${marketplace.displayName}',
                    en: '${marketplace.displayName} item',
                    be: 'Тавар ${marketplace.displayName}',
                    zh: '${marketplace.displayName} 商品',
                  ),
                  child: MarketplaceAccessGate(
                    platformCode: marketplace.apiKey,
                    child: ShopItemDetailScreen(
                      itemId: state.pathParameters['itemId'] ?? '',
                      marketplace: marketplace,
                    ),
                  ),
                ),
              );
            },
          ),
          GoRoute(
            name: 'shop-cart',
            path: 'cart',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) => _adaptivePage(
              context,
              state,
              AppScaffold(
                title: tr(
                  context,
                  ru: 'Список выкупа',
                  en: 'Purchase list',
                  be: 'Спіс для выкупу',
                  zh: '采购清单',
                ),
                child: MarketplaceAccessGate(
                  requirePurchaseList: true,
                  child: PurchaseListScreen(),
                ),
              ),
            ),
          ),
          GoRoute(
            name: 'shop-purchases',
            path: 'purchases',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) => _adaptivePage(
              context,
              state,
              AppScaffold(
                title: tr(
                  context,
                  ru: 'История заявок',
                  en: 'Request history',
                  be: 'Гісторыя заявак',
                  zh: '申请记录',
                ),
                child: PurchaseListsScreen(),
              ),
            ),
          ),
          GoRoute(
            name: 'shop-purchase-detail',
            path: 'purchases/:id',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final id = int.tryParse(state.pathParameters['id'] ?? '');
              if (id == null) {
                return _adaptivePage(
                  context,
                  state,
                  const _InvalidLinkScreen(
                    reason: 'Некорректный ID заявки на выкуп',
                  ),
                );
              }
              return _adaptivePage(
                context,
                state,
                AppScaffold(
                  title: tr(
                    context,
                    ru: 'Заявка на выкуп',
                    en: 'Purchase request',
                    be: 'Заяўка на выкуп',
                    zh: '采购申请',
                  ),
                  child: PurchaseListDetailScreen(listId: id),
                ),
              );
            },
          ),
        ],
      ),
      // SP Finance workspace: the four organizer directories are persistent
      // tabs. Branch switching keeps each tab's scroll/filter state and does
      // not animate as a new page, while the existing URLs remain deep-linkable.
      StatefulShellRoute.indexedStack(
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state, navigationShell) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(context, ru: 'Совместные покупки', zh: '共同采购'),
            child: SpOrganizerShell(navigationShell: navigationShell),
          ),
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: 'sp-finance',
                path: '/sp-finance',
                builder: (context, state) => const TrainingTarget(
                  id: 'route.sp-finance',
                  child: SpV2PurchasesScreen(embedded: true),
                ),
                routes: [
                  GoRoute(
                    path: 'defaults',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) => _adaptivePage(
                      context,
                      state,
                      AppScaffold(
                        title: tr(
                          context,
                          ru: 'Настройки по умолчанию',
                          zh: '默认设置',
                        ),
                        child: const SpWorkflowDefaultsScreen(),
                      ),
                    ),
                  ),
                  GoRoute(
                    name: 'sp-v2-purchase-detail',
                    path: 'purchases/:id',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final id = _parsePositiveRouteId(
                        state.pathParameters['id'],
                      );
                      if (id == null) {
                        return _adaptivePage(
                          context,
                          state,
                          _InvalidLinkScreen(
                            reason: tr(
                              context,
                              ru: 'Некорректный ID совместной покупки',
                              zh: '共同采购ID无效',
                            ),
                          ),
                        );
                      }
                      return _adaptivePage(
                        context,
                        state,
                        AppScaffold(
                          title: tr(
                            context,
                            ru: 'Совместная покупка',
                            zh: '共同采购',
                          ),
                          child: SpV2PurchaseDetailScreen(
                            purchaseId: id,
                            workflow: true,
                            workflowTab:
                                switch (state.uri.queryParameters['tab']) {
                                  'delivery' => SpPurchaseWorkflowTab.delivery,
                                  'payments' => SpPurchaseWorkflowTab.payments,
                                  _ => SpPurchaseWorkflowTab.orders,
                                },
                            workflowCustomer: _parsePositiveRouteId(
                              state.uri.queryParameters['customer'],
                            ),
                            addOrderOnOpen:
                                state.uri.queryParameters['action'] == 'add',
                            weighOnOpen:
                                state.uri.queryParameters['action'] == 'weigh',
                          ),
                        ),
                      );
                    },
                  ),
                  GoRoute(
                    name: 'sp-assembly-detail',
                    path: 'assemblies/:id',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final id = _parsePositiveRouteId(
                        state.pathParameters['id'],
                      );
                      if (id == null) {
                        return _adaptivePage(
                          context,
                          state,
                          _InvalidLinkScreen(
                            reason: tr(
                              context,
                              ru: 'Некорректный ID сборки',
                              zh: '集货单ID无效',
                            ),
                          ),
                        );
                      }
                      return _adaptivePage(
                        context,
                        state,
                        AppScaffold(
                          title: tr(context, ru: 'Детали сборки', zh: '集货单详情'),
                          child: SpAssemblyDetailScreen(assemblyId: id),
                        ),
                      );
                    },
                  ),
                  GoRoute(
                    name: 'sp-track-edit',
                    path: 'tracks/:id',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final id = _parsePositiveRouteId(
                        state.pathParameters['id'],
                      );
                      if (id == null) {
                        return _adaptivePage(
                          context,
                          state,
                          _InvalidLinkScreen(
                            reason: tr(
                              context,
                              ru: 'Некорректный ID трека',
                              zh: '物流单号ID无效',
                            ),
                          ),
                        );
                      }
                      final extra = state.extra as Map<String, dynamic>?;
                      final extraAssemblyId = extra?['assemblyId'];
                      final queryAssemblyId = _parsePositiveRouteId(
                        state.uri.queryParameters['assemblyId'],
                      );
                      final assemblyId =
                          (extraAssemblyId is int && extraAssemblyId > 0)
                          ? extraAssemblyId
                          : queryAssemblyId;
                      return _adaptivePage(
                        context,
                        state,
                        AppScaffold(
                          title: tr(
                            context,
                            ru: 'Редактирование трека',
                            zh: '编辑物流单',
                          ),
                          child: SpTrackEditScreen(
                            trackId: id,
                            assemblyId: assemblyId,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: 'sp-organizer-customers',
                path: '/sp-finance/customers',
                builder: (context, state) =>
                    const SpOrganizerCustomersScreen(embedded: true),
                routes: [
                  GoRoute(
                    name: 'sp-organizer-customer-detail',
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final id = _parsePositiveRouteId(
                        state.pathParameters['id'],
                      );
                      if (id == null) {
                        return _adaptivePage(
                          context,
                          state,
                          _InvalidLinkScreen(
                            reason: tr(
                              context,
                              ru: 'Некорректный ID клиента СП',
                              zh: '共同采购客户ID无效',
                            ),
                          ),
                        );
                      }
                      return _adaptivePage(
                        context,
                        state,
                        AppScaffold(
                          title: tr(
                            context,
                            ru: 'Карточка клиента',
                            zh: '客户详情',
                          ),
                          child: SpOrganizerCustomerDetailScreen(
                            customerId: id,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: 'sp-organizer-products',
                path: '/sp-finance/products',
                builder: (context, state) =>
                    const SpOrganizerProductsScreen(embedded: true),
                routes: [
                  GoRoute(
                    name: 'sp-organizer-product-detail',
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final id = _parsePositiveRouteId(
                        state.pathParameters['id'],
                      );
                      if (id == null) {
                        return _adaptivePage(
                          context,
                          state,
                          _InvalidLinkScreen(
                            reason: tr(
                              context,
                              ru: 'Некорректный ID товара СП',
                              zh: '共同采购商品ID无效',
                            ),
                          ),
                        );
                      }
                      return _adaptivePage(
                        context,
                        state,
                        AppScaffold(
                          title: tr(context, ru: 'Карточка товара', zh: '商品详情'),
                          child: SpOrganizerProductDetailScreen(
                            productId: id,
                            compact: true,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                name: 'sp-organizer-analytics',
                path: '/sp-finance/analytics',
                builder: (context, state) =>
                    const SpOrganizerAnalyticsScreen(embedded: true),
              ),
            ],
          ),
        ],
      ),
      // Purchase Blanks routes
      GoRoute(
        name: 'self-buyout',
        path: '/self-buyout',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Самовыкуп',
              en: 'Self-purchase',
              be: 'Самавыкуп',
              zh: '自助采购',
            ),
            child: TrainingTarget(
              id: 'route.self-buyout',
              child: SelfBuyoutScreen(),
            ),
          ),
        ),
      ),
      GoRoute(
        name: 'purchase-blanks',
        path: '/purchase-blanks',
        parentNavigatorKey: _rootNavigatorKey,
        pageBuilder: (context, state) => _adaptivePage(
          context,
          state,
          AppScaffold(
            title: tr(
              context,
              ru: 'Выкуп по бланку',
              en: 'Purchase by form',
              be: 'Выкуп па бланку',
              zh: '按表采购',
            ),
            child: TrainingTarget(
              id: 'route.purchase-blanks',
              child: PurchaseBlanksScreen(),
            ),
          ),
        ),
        routes: [
          GoRoute(
            name: 'purchase-blank-detail',
            path: ':id',
            parentNavigatorKey: _rootNavigatorKey,
            pageBuilder: (context, state) {
              final id = _parsePositiveRouteId(state.pathParameters['id']);
              if (id == null) {
                return _adaptivePage(
                  context,
                  state,
                  _InvalidLinkScreen(
                    reason: tr(
                      context,
                      ru: 'Некорректный ID бланка выкупа',
                      zh: '采购单ID无效',
                    ),
                  ),
                );
              }
              return _adaptivePage(
                context,
                state,
                AppScaffold(
                  title: tr(
                    context,
                    ru: 'Бланк #$id',
                    en: 'Form #$id',
                    be: 'Бланк #$id',
                    zh: '采购单 #$id',
                  ),
                  child: PurchaseBlankDetailScreen(blankId: id),
                ),
              );
            },
          ),
        ],
      ),
    ],
  );
  // Redirects can run more than once during session hydration. Consume the
  // destination only after the router has applied the authenticated location.
  void confirmDestination() {
    final location = router.routerDelegate.currentConfiguration.uri;
    if (location.toString() != pendingDestination.location) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // GoRouter reports RouteInformation at the end of this frame. Until
      // then an auth refresh can still be parsing the old /splash location.
      scheduleMicrotask(() {
        if (ref.mounted &&
            ref.read(authProvider).isLoggedIn &&
            router.routeInformationProvider.value.uri == location) {
          pendingDestination.didNavigate(location);
        }
      });
    });
  }

  router.routerDelegate.addListener(confirmDestination);
  ref.onDispose(() => router.routerDelegate.removeListener(confirmDestination));
  ref.onDispose(trackScreenViews(router, AnalyticsService.logScreenView));
  return router;
});

Widget _shopPage(
  GoRouterState state, {
  required String title,
  required Widget child,
}) {
  if (state.uri.queryParameters['delivery'] != 'post') {
    return AppScaffold(title: title, child: child);
  }
  return PostStorePage(
    title: title,
    orders:
        state.name == 'otcommerce-orders' ||
        state.name == 'otcommerce-order-detail',
    product: state.name == 'otcommerce-product',
    child: child,
  );
}

Page<void> _adaptivePage(
  BuildContext context,
  GoRouterState state,
  Widget child,
) {
  if (AppLayout.useSideNavigation(context)) {
    return NoTransitionPage<void>(
      key: state.pageKey,
      arguments: (path: state.uri.path),
      child: child,
    );
  }

  return MaterialPage<void>(
    key: state.pageKey,
    arguments: (path: state.uri.path),
    child: child,
  );
}

/// Notifier that triggers router refresh when auth state changes
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(this._ref) {
    _ref.listen(
      authProvider.select(
        (auth) => (auth.isLoading, auth.isLoggedIn, isPostAgent(auth)),
      ),
      (_, _) => notifyListeners(),
    );
    _ref.listen(partnerLinkProvider, (_, _) {
      notifyListeners();
    });
  }

  final Ref _ref;
}

/// PU-S6/H4: показывается когда роут не смог распарсить параметры
/// (некорректный ID, отсутствует обязательный query). Не падаем ассертом,
/// показываем дружелюбный экран с кнопкой возврата.
class _InvalidLinkScreen extends StatelessWidget {
  const _InvalidLinkScreen({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    final title = tr(context, ru: 'Ссылка недействительна', zh: '链接无效');
    final design = CargoDesign(context);
    return AppScaffold(
      title: title,
      child: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            (context
                        .dependOnInheritedWidgetOfExactType<
                          AppRefreshViewport
                        >()
                        ?.top ??
                    0) +
                14,
            16,
            AppLayout.bottomBarObstruction(context) + 16,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 408),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    HelpStateCard(
                      title: title,
                      message: reason,
                      icon: 'helpInfo',
                    ),
                    OutlinedButton(
                      style: design.outline(radius: 12, height: 48),
                      onPressed: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go('/');
                        }
                      },
                      child: Text(tr(context, ru: 'Назад', zh: '返回')),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
