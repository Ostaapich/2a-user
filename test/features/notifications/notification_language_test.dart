import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/core/persistence/shared_preferences_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_language_service.dart';
import 'package:twoalogisticcabineuser/src/features/notifications/data/notifications_repository.dart';

class _InboxApi extends ApiClient {
  final calls = <String>[];

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/notifications');
    final language = queryParameters!['lang'] as String;
    calls.add(language);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data:
          <String, dynamic>{
                'notifications': [
                  {
                    'id': 1,
                    'title': language,
                    'body': '2A-42',
                    'type': 'invoice_paid',
                    'createdAt': '2026-12-12T12:00:00Z',
                    'isRead': false,
                  },
                ],
                'unreadCount': 1,
              }
              as T,
    );
  }
}

void main() {
  testWidgets(
    'inbox follows device preferences, profile and reset without reusing another locale',
    (tester) async {
      tester.platformDispatcher.localesTestValue = const [
        Locale('fr'),
        Locale('be', 'BY'),
      ];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      SharedPreferences.setMockInitialValues({});
      final api = _InboxApi();
      final scope = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(api),
          sharedPreferencesProvider.overrideWithValue(
            await SharedPreferences.getInstance(),
          ),
        ],
      );
      addTearDown(scope.dispose);
      for (final language in [
        AppLanguage.system,
        AppLanguage.ru,
        AppLanguage.zh,
        AppLanguage.en,
        AppLanguage.be,
        AppLanguage.system,
      ]) {
        expect(
          await scope.read(appLanguageProvider.notifier).setLanguage(language),
          isTrue,
        );
        final expected = language.locale?.languageCode ?? 'be';
        expect(scope.read(effectiveLanguageProvider), expected);
        final page = await scope
            .read(notificationsRepositoryProvider)
            .fetchPage(clientCode: 'test-42');
        expect(page.items.single.title, expected);
        expect(page.items.single.message, '2A-42');
        expect(page.unreadCount, 1);
      }
      expect(api.calls, ['be', 'ru', 'zh', 'en', 'be', 'be']);
    },
  );
}
