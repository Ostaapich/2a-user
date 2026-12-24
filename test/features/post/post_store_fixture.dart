import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/app/widgets/app_scaffold.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_layout.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/clients/application/client_codes_controller.dart';
import 'package:twoalogisticcabineuser/src/features/clients/domain/client_codes_state.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/application/notifications_controller.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/domain/notification_item.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_pricing_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_store_api.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_access_gate.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_bottom_navigation.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_shop_screen.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_screen.dart';
import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import '../../helpers/pixso_render.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientData: {'agentId': 1},
  );
}

class _Codes extends ClientCodesController {
  @override
  Future<ClientCodesState> build() async =>
      const ClientCodesState(codes: ['2A-01'], activeCode: '2A-01');
}

class _Notifications extends NotificationsController {
  @override
  Future<List<NotificationItem>> build() async => const [];
}

// Keep the real navigation and access checks, without loading the user's
// notifications, cart, favourites or exchange rates.
final postStoreOverrides = [
  authProvider.overrideWith(_Auth.new),
  clientCodesControllerProvider.overrideWith(_Codes.new),
  notificationsControllerProvider.overrideWith(_Notifications.new),
  otcommerceIdentityProvider.overrideWithValue(null),
  otcommercePricingProvider.overrideWithValue(const AsyncLoading()),
];

GoRoute postStoreRoute() => GoRoute(
  name: 'shop',
  path: '/shop',
  builder: (_, state) => PostStorePage(
    child: OtcommerceAccessGate(
      child: OtcommerceShopScreen(
        postDelivery: state.uri.queryParameters['delivery'] == 'post',
      ),
    ),
  ),
  routes: [
    GoRoute(
      name: 'otcommerce-orders',
      path: 'orders',
      builder: (_, state) => PostStorePage(
        orders: true,
        child: Center(
          child: Text('Orders ${state.uri.queryParameters["delivery"]}'),
        ),
      ),
    ),
  ],
);

Future<void> returnToPost(WidgetTester tester, {GlobalKey? capture}) async {
  final store = find.byType(PostStorePage);
  expect(
    GoRouterState.of(tester.element(store)).uri.toString(),
    '/shop?delivery=post',
  );
  expect(find.byType(AppScaffold), findsOneWidget);
  expect(find.byType(OtcommerceBottomNavigation), findsOneWidget);
  expect(find.byType(PostNavigationBar), findsNothing);
  expect(find.text('Ещё'), findsNothing);
  expect(find.text('更多'), findsNothing);
  final wide = AppLayout.useSideNavigation(tester.element(store));
  final home = wide
      ? find.byWidgetPredicate(
          (widget) => widget is TrainingTarget && widget.id == 'nav.home',
        )
      : find.byKey(const ValueKey('store-nav-5'));
  if (!wide) {
    expect(
      find.descendant(of: home, matching: find.text('Post')),
      findsOneWidget,
    );
  }
  await tester.tap(home);
  await tester.pump();
  final scene = find.byKey(const ValueKey('post.mode.transition'));
  expect(scene, findsOneWidget);
  expect(find.bySemanticsLabel('POST'), findsOneWidget);
  expect(store, findsOneWidget);
  if (capture != null) {
    final width = MediaQuery.sizeOf(tester.element(store)).width.toInt();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump();
    await savePixsoRender(tester, capture, 'shop-to-post-$width');
  }
  await tester.pumpAndSettle();
  expect(scene, findsNothing);
  expect(store, findsNothing);
  expect(find.byType(PostScreen), findsOneWidget);
  final context = tester.element(find.byType(PostScreen));
  expect(GoRouterState.of(context).uri.path, '/post');
  if (!PostDesign(context).wide) {
    final zh = Localizations.localeOf(context).languageCode == 'zh';
    expect(find.text(zh ? '更多' : 'Ещё'), findsOneWidget);
  }
  expect(tester.takeException(), isNull);
}
