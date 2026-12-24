import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/cargo_post_entry.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_design.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/post_mode_transition.dart';

const _scene = ValueKey('post.mode.transition');
const _store = ValueKey('shop.mode.transition');
const _post = ValueKey('post.switch');

Future<GoRouter> _openCargo(
  WidgetTester tester, {
  bool reduceMotion = false,
}) async {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Center(child: CargoPostSwitch()),
      ),
      GoRoute(
        path: '/post',
        builder: (context, _) => Center(
          child: PostModeSwitch(
            key: _post,
            post: true,
            onTap: () =>
                PostModeTransition.toCargo(context, restorePrevious: true),
          ),
        ),
      ),
      GoRoute(
        path: '/post/support',
        builder: (context, _) => Center(
          child: PostModeSwitch(
            key: _post,
            post: true,
            onTap: () => PostModeTransition.toCargo(context),
          ),
        ),
      ),
      GoRoute(path: '/other', builder: (_, _) => const Text('Other')),
      GoRoute(path: '/shop', builder: (_, _) => const Text('Store')),
      GoRoute(path: '/shop/basket', builder: (_, _) => const Text('Cart')),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MaterialApp.router(
      routerConfig: router,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: child!,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return router;
}

void main() {
  testWidgets('Shop honours reduced motion and does not delay opening', (
    tester,
  ) async {
    final router = await _openCargo(tester, reduceMotion: true);
    final context = tester.element(find.byType(CargoPostSwitch));
    PostModeTransition.toShop(context, () => router.push('/shop'));
    await tester.pump();
    expect(find.byKey(_store), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('Store'), findsOneWidget);
  });

  testWidgets(
    'Leaving during the shop wipe cancels entry, nested links skip it',
    (tester) async {
      final router = await _openCargo(tester);
      final context = tester.element(find.byType(CargoPostSwitch));
      PostModeTransition.toShop(context, () => router.push('/shop'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expect(find.byKey(_store), findsOneWidget);
      expect(find.bySemanticsLabel('МАГАЗИН'), findsOneWidget);
      expect(find.text('Store'), findsNothing);
      router.go('/other');
      await tester.pumpAndSettle();
      expect(find.text('Other'), findsOneWidget);
      expect(find.byKey(_store), findsNothing);
      router.push('/shop/basket?delivery=post');
      await tester.pumpAndSettle();
      navigatePostTab(tester.element(find.text('Cart')), PostTab.shop);
      await tester.pump();
      expect(find.byKey(_store), findsNothing);
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/shop?delivery=post');
      expect(find.text('Store'), findsOneWidget);
    },
  );

  testWidgets('a double tap switches once under the moving scene', (
    tester,
  ) async {
    final router = await _openCargo(tester);
    final cargo = find.byType(CargoPostSwitch);
    await tester.tap(cargo);
    await tester.tap(cargo);
    await tester.pump();
    expect(find.byKey(_scene), findsOneWidget);
    expect(find.bySemanticsLabel('POST'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 150));
    expect(find.byKey(_post), findsNothing);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(find.byKey(_scene), findsOneWidget);
    expect(find.byKey(_post), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(_scene), findsNothing);

    await tester.tap(find.byKey(_post));
    await tester.pump();
    expect(find.byKey(_scene), findsOneWidget);
    expect(find.bySemanticsLabel('КАРГО'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(_scene), findsNothing);
    expect(cargo, findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('reduced motion skips the scene in both directions', (
    tester,
  ) async {
    await _openCargo(tester, reduceMotion: true);
    await tester.tap(find.byType(CargoPostSwitch));
    await tester.pump();
    expect(find.byKey(_scene), findsNothing);
    await tester.pump();
    expect(find.byKey(_post), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(_post));
    await tester.pump();
    expect(find.byKey(_scene), findsNothing);
    await tester.pumpAndSettle();
    expect(find.byType(CargoPostSwitch), findsOneWidget);
  });

  testWidgets('a nested switch returns to the Cargo root even with history', (
    tester,
  ) async {
    final router = await _openCargo(tester);
    router.go('/other');
    await tester.pumpAndSettle();
    router.push('/post/support');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_post));
    await tester.pump();
    expect(find.byKey(_scene), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(CargoPostSwitch), findsOneWidget);
    expect(router.canPop(), isFalse);
  });

  testWidgets('a newer navigation cancels the pending mode switch', (
    tester,
  ) async {
    final router = await _openCargo(tester);
    await tester.tap(find.byType(CargoPostSwitch));
    await tester.pump();
    expect(find.byKey(_scene), findsOneWidget);
    router.push('/other');
    await tester.pumpAndSettle();
    expect(find.text('Other'), findsOneWidget);
    expect(find.byKey(_scene), findsNothing);
    expect(find.byKey(_post, skipOffstage: false), findsNothing);
  });
}
