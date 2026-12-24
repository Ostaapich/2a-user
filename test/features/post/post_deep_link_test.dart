import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/router.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_input_safety.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/partner_link_provider.dart';

class _Session extends AuthNotifier {
  @override
  AuthState build() => const AuthState();

  void loggedOut() => state = const AuthState(isLoading: false);
  void loggedIn(int agent) => state = AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 101,
    clientData: {'agentId': agent},
  );
}

const _invoice = '/post/invoices?invoiceId=17&clientCode=2A-01';
const _locations = [
  '/post',
  '/post?tab=home',
  '/post?tab=shop',
  '/post/shipments/17',
  '/post/shipments/19c1c192-d1d5-4b44-9810-6f904e73449b',
  _invoice,
  '/post/support',
  '/post/passport',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('Direct POST replaces the path and query with one root hash', () {
    for (final location in _locations) {
      final replacements = <String>[];
      final direct = Uri.parse('https://local.test$location');
      expect(
        webBootLocation(direct, replaceAddress: replacements.add),
        location,
      );
      expect(replacements, ['/#$location']);
      final canonical = direct.resolve(replacements.single);
      expect(canonical.path, '/');
      expect(canonical.hasQuery, isFalse);
      expect(
        webBootLocation(canonical, replaceAddress: replacements.add),
        location,
      );
      expect(replacements, hasLength(1));
      expect(
        canonical.replace(fragment: '/').toString(),
        'https://local.test/#/',
      );
    }
  });

  test('A previously duplicated POST URL keeps the active hash only', () {
    for (final route in ['/', '/tracks', _invoice, '/post?tab=home']) {
      final duplicate = Uri.parse('https://local.test$_invoice#$route');
      final replacements = <String>[];
      expect(
        webBootLocation(duplicate, replaceAddress: replacements.add),
        route,
      );
      expect(replacements, ['/#$route']);
    }
    for (final path in [
      '/post/unknown',
      '/post#//outside.test',
      '/tracks#/post',
      '/?utm=x#/post',
    ]) {
      final replacements = <String>[];
      webBootLocation(
        Uri.parse('https://local.test$path'),
        replaceAddress: replacements.add,
      );
      expect(replacements, isEmpty, reason: path);
    }
  });

  test('POST boot supports a hash or direct path and keeps the query', () {
    for (final location in _locations) {
      for (final base in ['https://local.test/#', 'https://local.test']) {
        expect(webBootLocation(Uri.parse('$base$location')), location);
      }
    }
    expect(
      webBootLocation(Uri.parse('https://local.test/post#/tracks')),
      '/tracks',
    );
    for (final path in [
      '/login',
      '/post-other',
      '/post/unknown',
      '/post//evil.test',
      '/post/shipments/a%2Fb',
    ]) {
      expect(webBootLocation(Uri.parse('https://local.test$path')), isNull);
      if (path.startsWith('/post/')) {
        expect(webBootLocation(Uri.parse('https://local.test/#$path')), isNull);
      }
    }
  });

  test('An unsafe destination cannot replace a pending POST invoice', () {
    final pending = PendingAuthDestination()..remember(Uri.parse(_invoice));
    for (final location in [
      'https://outside.test/post',
      '//outside.test/post',
      '/post#fragment',
      '/login?next=/post',
      '/post-other',
      '/post/unknown',
      '/post/shipments/a%2Fb',
      '/post/shipments/a%5Cb',
    ]) {
      pending.remember(Uri.parse(location));
      expect(pending.location, _invoice, reason: location);
    }
    pending.didNavigate(Uri.parse(_invoice));
    expect(pending.location, isNull);
  });

  for (final location in _locations) {
    testWidgets('Restore POST after splash or login · $location', (
      tester,
    ) async {
      final boot = webBootLocation(Uri.parse('https://local.test/#$location'));
      final container = ProviderContainer.test(
        overrides: [
          authProvider.overrideWith(_Session.new),
          initialWebLocationProvider.overrideWithValue(boot),
        ],
      );
      final auth = container.read(authProvider.notifier) as _Session;
      final router = container.read(routerProvider);
      addTearDown(router.dispose);
      await tester.pumpWidget(const SizedBox.shrink());
      final context = tester.element(find.byType(SizedBox));
      Future<String> resolve(String path) async {
        final history = <RouteMatchList>[];
        final top = router.configuration.applyTopLegacyRedirect(
          context,
          router.configuration.findMatch(Uri.parse(path)),
          redirectHistory: history,
        );
        final match = await router.configuration.redirect(
          context,
          top,
          redirectHistory: history,
        );
        expect(match.isError, isFalse);
        return match.uri.toString();
      }

      expect(router.routeInformationProvider.value.uri.toString(), location);
      expect(await resolve(location), '/splash');
      expect(await resolve('/splash'), '/splash');
      final expected = location == '/post?tab=shop'
          ? '/shop?delivery=post'
          : location;
      auth.loggedIn(1);
      expect(await resolve('/splash'), expected);
      auth.loggedOut();
      expect(await resolve('/splash'), '/login');
      auth.loggedIn(1);
      expect(await resolve('/login'), expected);
      const token =
          'abcdefghijklmnopqrstuvwxyz_ABCDEFGHIJKLMNOPQRSTUVWXYZ-1234';
      await container.read(partnerLinkProvider.notifier).captureToken(token);
      expect(await resolve('/login'), '/partner-connect/$token');
      await container.read(partnerLinkProvider.notifier).clear();

      // A second auth event can fire before GoRouter reports the first frame.
      final applied = router.configuration.findMatch(Uri.parse(expected));
      await router.routerDelegate.setNewRoutePath(applied);
      expect(await resolve('/splash'), expected);
      router.go(expected);
      tester.binding.scheduleFrame();
      await tester.pump();
      expect(await resolve('/login'), '/');

      // A later visit signed out must be verified for the new company.
      auth.loggedOut();
      expect(await resolve(location), '/login');
      auth.loggedIn(99);
      expect(await resolve('/login'), '/');
      auth.loggedIn(1);
      expect(await resolve('/login'), '/');
    });
  }
}
