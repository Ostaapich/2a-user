import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/app/router.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/auth/data/auth_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/post/presentation/cargo_post_entry.dart';

class _Auth extends AuthNotifier {
  @override
  AuthState build() => _client(1);

  void changeAgent(int id) => state = _client(id);

  AuthState _client(int id) => AuthState(
    isLoggedIn: true,
    isLoading: false,
    clientId: 100 + id,
    clientData: {
      'agentId': id,
      'codes': [
        {'code': id == 1 ? 'PL-12' : '2A-01'},
      ],
    },
  );
}

class _Api extends Fake implements ApiClient {
  int calls = 0;
  PostRecord overview = {'enabled': false, 'hasHistory': false};

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/post');
    calls++;
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      data: {'data': overview} as T,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test(
    'preview, pilot and general launch are independent of client codes',
    () async {
      final api = _Api();
      final container = ProviderContainer.test(
        overrides: [
          authProvider.overrideWith(_Auth.new),
          apiClientProvider.overrideWithValue(api),
        ],
      );
      container.listen(cargoPostVisibleProvider, (_, _) {});
      final preview = await container.read(postOverviewProvider.future);
      expect(container.read(cargoPostVisibleProvider), isTrue);
      expect(postInDevelopment(preview), isTrue);
      expect(postShopAvailable(preview), isTrue);
      expect(postEnabled(preview), isFalse);

      for (final launched in [false, true]) {
        api.overview = {
          'visible': true,
          'companyEnabled': launched,
          'enabled': true,
        };
        final view = await container.refresh(postOverviewProvider.future);
        expect(postInDevelopment(view), !launched);
        expect(postEnabled(view), isTrue);
      }
      final auth = container.read(authProvider.notifier) as _Auth;
      auth.changeAgent(99);
      expect(container.read(cargoPostVisibleProvider), isFalse);
      expect(await container.read(postOverviewProvider.future), isEmpty);
      expect(api.calls, 3);
      api.overview = {'visible': false, 'enabled': true, 'hasHistory': true};
      auth.changeAgent(1);
      expect(await container.read(postOverviewProvider.future), isEmpty);
      expect(container.read(cargoPostVisibleProvider), isFalse);
    },
  );

  testWidgets(
    'Post links are scoped to the company, Cargo shop remains accessible',
    (tester) async {
      final container = ProviderContainer.test(
        overrides: [authProvider.overrideWith(_Auth.new)],
      );
      final router = container.read(routerProvider);
      addTearDown(router.dispose);
      await tester.pumpWidget(const SizedBox.shrink());
      final context = tester.element(find.byType(SizedBox));
      final auth = container.read(authProvider.notifier) as _Auth;
      for (final agent in [1, 99]) {
        auth.changeAgent(agent);
        for (final (path, fallback) in [
          ('/post', '/'),
          ('/post?tab=shop', '/'),
          ('/post/passport', '/'),
          ('/post/invoices', '/'),
          ('/post/shipments/12', '/'),
          ('/shop?delivery=post', '/shop'),
          ('/shop/basket?delivery=post', '/shop'),
          ('/shop/orders?delivery=post', '/shop'),
          ('/shop/products/1688/123?delivery=post', '/shop'),
          ('/shop/basket', '/shop/basket'),
        ]) {
          final redirects = <RouteMatchList>[];
          final permitted = router.configuration.applyTopLegacyRedirect(
            context,
            router.configuration.findMatch(Uri.parse(path)),
            redirectHistory: redirects,
          );
          final matches = await router.configuration.redirect(
            context,
            permitted,
            redirectHistory: redirects,
          );
          expect(matches.isError, isFalse, reason: path);
          final destination = path == '/post?tab=shop'
              ? '/shop?delivery=post'
              : path;
          expect(
            matches.uri.toString(),
            agent == 1 ? destination : fallback,
            reason: path,
          );
        }
      }
    },
  );
}
