import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_language_service.dart';
import 'package:mocktail/mocktail.dart';
import 'package:twoalogisticcabineuser/src/core/branding/company_branding_provider.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';

class _PushService extends Mock implements PushNotificationService {}

class _Name extends Notifier<String> {
  @override
  String build() => 'TeamTime';
  void change(String name) => state = name;
}

final _nameProvider = NotifierProvider<_Name, String>(_Name.new);

void main() {
  test(
    'language changes preserve both Android channel IDs, brands and sound',
    () {
      for (final (lang, title) in const [
        ('ru', 'Основные уведомления'),
        ('be', 'Асноўныя апавяшчэнні'),
        ('zh', '常规通知'),
        ('en', 'General notifications'),
      ]) {
        final channels = companyNotificationChannels('2A', language: lang);
        expect(channels.first.name, title);
        expect(channels.map((c) => c.id), [
          'fcm_channel',
          'fcm_channel_silent',
        ]);
        expect(channels.map((c) => c.playSound), [true, false]);
        expect(
          channels.map((c) => c.description),
          everyElement(contains('2A')),
        );
      }
    },
  );
  test('channel descriptions use agent name and preserve channel settings', () {
    final channels = companyNotificationChannels('IOP Cargo');
    expect(channels.map((c) => c.id), ['fcm_channel', 'fcm_channel_silent']);
    expect(channels.map((c) => c.description), [
      'Важные уведомления IOP Cargo',
      'Уведомления IOP Cargo без звука',
    ]);
    expect(channels.map((c) => c.playSound), [true, false]);
  });

  test(
    'push branding follows company provider when the agent changes',
    () async {
      final service = _PushService();
      when(
        () =>
            service.updateCompanyName(any(), language: any(named: 'language')),
      ).thenAnswer((_) async {});
      final container = ProviderContainer(
        overrides: [
          effectiveLanguageProvider.overrideWithValue('ru'),
          pushNotificationServiceProvider.overrideWithValue(service),
          companyNameProvider.overrideWith((ref) => ref.watch(_nameProvider)),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        pushNotificationBrandingProvider,
        (_, _) {},
        fireImmediately: true,
      );
      addTearDown(subscription.close);
      verify(
        () => service.updateCompanyName('TeamTime', language: 'ru'),
      ).called(1);
      container.read(_nameProvider.notifier).change('IOP Cargo');
      await container.pump();
      verify(
        () => service.updateCompanyName('IOP Cargo', language: 'ru'),
      ).called(1);
      container.read(_nameProvider.notifier).change(fallbackCompanyName);
      await container.pump();
      verify(
        () => service.updateCompanyName(fallbackCompanyName, language: 'ru'),
      ).called(1);
    },
  );
}
