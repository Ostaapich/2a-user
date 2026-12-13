import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ApiClient - Sentry HTTP context', () {
    test('favorites only report known catalog and storage reasons', () {
      const path = '/shop/otcommerce/favorites';
      for (final reason in [
        'store_schema_not_ready',
        'store_storage_unavailable',
        'network_error',
      ]) {
        for (final route in [path, '/api$path']) {
          expect(
            catalogFailureContext(route, {
              'reason': reason,
              'itemId': 'private',
              'error': 'private',
            }),
            {'catalog_reason': reason},
          );
        }
      }
      expect(catalogFailureContext(path, {'reason': 'private'}), isEmpty);
      expect(catalogFailureContext(path, '<html>503</html>'), isEmpty);
      expect(
        catalogFailureContext('/shop/otcommerce', {
          'reason': 'store_storage_unavailable',
        }),
        isEmpty,
      );
    });

    test(
      'catalog telemetry rejects unknown routes, proxy pages and private values',
      () {
        const path = '/api/shop/otcommerce';
        const payload = {
          'reason': 'invalid_response',
          'error': 'private',
          'itemId': '123',
        };
        for (final route in [
          path,
          '$path/product-content',
          '/shop/otcommerce',
        ]) {
          expect(catalogFailureContext(route, payload), {
            'catalog_reason': 'invalid_response',
          });
        }
        expect(catalogFailureContext('$path/cart', payload), isEmpty);
        expect(
          catalogFailureContext(path, {'reason': 'private data'}),
          isEmpty,
        );
        expect(
          catalogFailureContext(path, {
            'reason': ['timeout'],
          }),
          isEmpty,
        );
        expect(catalogFailureContext(path, '<html>502</html>'), isEmpty);
      },
    );

    test('media failures use a stable route without file names', () {
      for (final variant in ['thumb', 'preview']) {
        for (final name in [
          'desk-report-123-a1b2.jpg',
          'фото.png',
          'item%20name.png',
        ]) {
          expect(
            safeSentryPath(
              '/api/uploads/$variant/240/photo-requests/98/$name?token=private',
            ),
            '/api/uploads/$variant/:id/photo-requests/:id/:file',
          );
        }
      }
    });

    test(
      'accepts bounded opaque request ids and rejects PII-shaped values',
      () {
        expect(safeSentryRequestId(' backend-req_42 '), 'backend-req_42');
        expect(safeSentryRequestId('client@example.test'), isNull);
        expect(safeSentryRequestId('has spaces'), isNull);
        expect(safeSentryRequestId('x' * 129), isNull);
        expect(
          resolveSentryRequestId(
            responseValue: 'backend-42',
            clientValue: 'client-17',
          ),
          'backend-42',
        );
        expect(
          resolveSentryRequestId(
            responseValue: 'unsafe id',
            clientValue: 'client-17',
          ),
          'client-17',
        );
      },
    );

    test('normalizes dynamic path segments and removes query values', () {
      expect(
        safeSentryPath(
          '/api/client/self-buyout/requests/293/bank-qr/start?token=secret',
        ),
        '/api/client/self-buyout/requests/:id/bank-qr/start',
      );
      expect(
        safeSentryPath(
          '/api/files/550e8400-e29b-41d4-a716-446655440000/download',
        ),
        '/api/files/:id/download',
      );
    });

    test('normalizes route ids and bounds route context', () {
      expect(safeSentryRoute('/payments/123?receipt=secret'), '/payments/:id');
      expect(safeSentryRoute(''), isNull);
      expect(safeSentryRoute('route name ' * 30), hasLength(160));
    });
  });

  group('ApiClient - Token Management', () {
    late ApiClient apiClient;

    setUp(() {
      apiClient = ApiClient();
    });

    test('should start without token', () {
      expect(apiClient.hasToken, false);
    });

    test('should set and retrieve token', () async {
      const testToken = 'test_token_123';

      await apiClient.setToken(testToken);

      expect(apiClient.hasToken, true);
      final retrieved = await apiClient.getToken();
      expect(retrieved, testToken);
    });

    test('should clear token', () async {
      const testToken = 'test_token_123';

      await apiClient.setToken(testToken);
      expect(apiClient.hasToken, true);

      await apiClient.clearToken();

      expect(apiClient.hasToken, false);
      final retrieved = await apiClient.getToken();
      expect(retrieved, null);
    });

    test('should handle multiple token updates', () async {
      await apiClient.setToken('token_1');
      expect(await apiClient.getToken(), 'token_1');

      await apiClient.setToken('token_2');
      expect(await apiClient.getToken(), 'token_2');

      await apiClient.setToken('token_3');
      expect(await apiClient.getToken(), 'token_3');
    });

    test('should handle empty token', () async {
      await apiClient.setToken('');

      expect(apiClient.hasToken, false);
      final retrieved = await apiClient.getToken();
      expect(retrieved, '');
    });

    test('should handle very long token', () async {
      final longToken = 'a' * 1000;

      await apiClient.setToken(longToken);

      expect(apiClient.hasToken, true);
      final retrieved = await apiClient.getToken();
      expect(retrieved, longToken);
    });

    test('should handle special characters in token', () async {
      const specialToken = 'token!@#\$%^&*()_+-={}[]|:";,.<>?/~`';

      await apiClient.setToken(specialToken);

      final retrieved = await apiClient.getToken();
      expect(retrieved, specialToken);
    });

    test('should handle token with spaces', () async {
      const tokenWithSpaces = 'token with spaces';

      await apiClient.setToken(tokenWithSpaces);

      final retrieved = await apiClient.getToken();
      expect(retrieved, tokenWithSpaces);
    });

    test('should handle token replacement', () async {
      await apiClient.setToken('old_token');
      await apiClient.setToken('new_token');

      final retrieved = await apiClient.getToken();
      expect(retrieved, 'new_token');
    });

    test('should handle clear without set', () async {
      await apiClient.clearToken();

      expect(apiClient.hasToken, false);
      expect(await apiClient.getToken(), null);
    });
  });

  group('ApiClient - Unauthorized Callback', () {
    late ApiClient apiClient;
    bool callbackCalled = false;

    setUp(() {
      apiClient = ApiClient();
      callbackCalled = false;
    });

    test('should allow setting unauthorized callback', () {
      expect(
        () => apiClient.setOnUnauthorizedCallback(() {
          callbackCalled = true;
        }),
        returnsNormally,
      );
    });

    test('should not call callback initially', () {
      apiClient.setOnUnauthorizedCallback(() {
        callbackCalled = true;
      });

      expect(callbackCalled, false);
    });

    test('should allow replacing callback', () {
      var callback1Called = false;
      var callback2Called = false;

      apiClient.setOnUnauthorizedCallback(() {
        callback1Called = true;
      });

      apiClient.setOnUnauthorizedCallback(() {
        callback2Called = true;
      });

      // Only second callback should be set
      expect(callback1Called, false);
      expect(callback2Called, false);
    });
  });

  group('ApiClient - Required Update Callback', () {
    test(
      'should allow setting required update callback without calling it',
      () {
        final apiClient = ApiClient();
        var callbackCalled = false;

        expect(
          () => apiClient.setOnAppUpdateRequiredCallback((payload) {
            callbackCalled = true;
          }),
          returnsNormally,
        );
        expect(callbackCalled, false);
      },
    );
  });

  group('ApiClient - Platform Detection', () {
    test('should work on current platform', () {
      final apiClient = ApiClient();

      // Should not throw
      expect(() => apiClient.hasToken, returnsNormally);
    });

    test('should handle token operations on web platform', () async {
      // This test runs on VM, but we test that the code handles both cases
      final apiClient = ApiClient();

      await apiClient.setToken('test_token');
      expect(apiClient.hasToken, true);

      final retrieved = await apiClient.getToken();
      expect(retrieved, 'test_token');
    });
  });

  group('ApiClient - Configuration', () {
    test('should be created successfully', () {
      expect(() => ApiClient(), returnsNormally);
    });

    test('should create multiple instances', () {
      final client1 = ApiClient();
      final client2 = ApiClient();

      expect(client1, isNotNull);
      expect(client2, isNotNull);
      expect(client1, isNot(same(client2)));
    });

    test('should share static in-memory token storage', () async {
      final client1 = ApiClient();
      final client2 = ApiClient();

      await client1.setToken('token_1');

      // Both clients share the same static _inMemoryToken
      expect(await client1.getToken(), 'token_1');
      expect(await client2.getToken(), 'token_1');

      await client2.setToken('token_2');

      // Both see the updated token
      expect(await client1.getToken(), 'token_2');
      expect(await client2.getToken(), 'token_2');
    });
  });

  group('ApiClient - Edge Cases', () {
    test('should handle rapid token changes', () async {
      final apiClient = ApiClient();

      for (var i = 0; i < 100; i++) {
        await apiClient.setToken('token_$i');
      }

      final finalToken = await apiClient.getToken();
      expect(finalToken, 'token_99');
    });

    test('should handle alternating set and clear', () async {
      final apiClient = ApiClient();

      for (var i = 0; i < 10; i++) {
        await apiClient.setToken('token_$i');
        expect(apiClient.hasToken, true);

        await apiClient.clearToken();
        expect(apiClient.hasToken, false);
      }
    });

    test('should handle token with newlines', () async {
      final apiClient = ApiClient();
      const tokenWithNewlines = 'token\nwith\nnewlines';

      await apiClient.setToken(tokenWithNewlines);

      final retrieved = await apiClient.getToken();
      expect(retrieved, tokenWithNewlines);
    });

    test('should handle unicode token', () async {
      final apiClient = ApiClient();
      const unicodeToken = 'токен_令牌_🔑';

      await apiClient.setToken(unicodeToken);

      final retrieved = await apiClient.getToken();
      expect(retrieved, unicodeToken);
    });

    test('should handle null after set', () async {
      final apiClient = ApiClient();

      await apiClient.setToken('test_token');
      await apiClient.clearToken();

      expect(apiClient.hasToken, false);
      expect(await apiClient.getToken(), null);
    });
  });

  group('ApiClient - Real-world Scenarios', () {
    test('should simulate login flow', () async {
      final apiClient = ApiClient();

      // Initially no token
      expect(apiClient.hasToken, false);

      // Login succeeds, set token
      await apiClient.setToken('user_session_token_abc123');
      expect(apiClient.hasToken, true);

      // Verify token persists
      final token = await apiClient.getToken();
      expect(token, 'user_session_token_abc123');
    });

    test('should simulate logout flow', () async {
      final apiClient = ApiClient();

      // User is logged in
      await apiClient.setToken('user_session_token');
      expect(apiClient.hasToken, true);

      // User logs out
      await apiClient.clearToken();
      expect(apiClient.hasToken, false);
      expect(await apiClient.getToken(), null);
    });

    test('should simulate token refresh flow', () async {
      final apiClient = ApiClient();

      // Initial token
      await apiClient.setToken('old_access_token');
      expect(await apiClient.getToken(), 'old_access_token');

      // Token refreshed
      await apiClient.setToken('new_access_token');
      expect(await apiClient.getToken(), 'new_access_token');
    });

    test('should simulate session expired flow', () async {
      final apiClient = ApiClient();

      // User logged in
      await apiClient.setToken('expired_token');
      apiClient.setOnUnauthorizedCallback(() {
        // Callback would trigger logout in real app
      });

      // Session expires, clear token
      await apiClient.clearToken();

      expect(apiClient.hasToken, false);
      expect(await apiClient.getToken(), null);
    });

    test('should handle multiple clients in same app', () async {
      // Multiple instances share the same secure storage on mobile,
      // but each has independent in-memory token
      final client1 = ApiClient();
      final client2 = ApiClient();

      await client1.setToken('token_1');

      // client2 gets the latest token from storage (both write to same storage)
      await client2.setToken('token_2');

      // Last write wins in shared storage
      final token2 = await client2.getToken();

      // client2 should have its own token
      expect(token2, 'token_2');
    });
  });
}
