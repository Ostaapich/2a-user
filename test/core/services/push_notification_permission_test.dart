import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/services/push_notification_service.dart';

NotificationsEnabledOptions permissions({
  bool allowed = false,
  bool provisional = false,
}) => NotificationsEnabledOptions(
  isEnabled: allowed,
  isProvisionalEnabled: provisional,
  isSoundEnabled: false,
  isAlertEnabled: false,
  isBadgeEnabled: false,
  isCriticalEnabled: false,
  isProvidesAppNotificationSettingsEnabled: false,
);

void main() {
  test(
    'denied, provisional, authorized and restored permissions are read per notification',
    () async {
      var shown = 0;
      for (final status in [
        permissions(),
        permissions(provisional: true),
        permissions(allowed: true),
        permissions(),
        permissions(allowed: true),
      ]) {
        await presentLocalNotification(
          checkPermissions: () async => status,
          stillEligible: () => true,
          show: () async {
            shown++;
          },
        );
      }
      expect(shown, 3);
    },
  );

  test(
    'client or preference change during permission check prevents delivery',
    () async {
      var active = true;
      await presentLocalNotification(
        checkPermissions: () async {
          active = false;
          return permissions(allowed: true);
        },
        stillEligible: () => active,
        show: () async => fail('recipient changed'),
      );
    },
  );

  test(
    'a confirmed iOS revocation is handled, other platform errors remain visible',
    () async {
      for (final (domain, code, revoked) in [
        ('UNErrorDomain', 'Error 2003', true),
        ('UNErrorDomain', 'Error 2003', false),
        ('UNErrorDomain', 'Error 2004', true),
        ('Other', 'Error 2003', true),
      ]) {
        var calls = 0;
        final error = PlatformException(code: code, details: domain);
        final operation = presentLocalNotification(
          checkPermissions: () async =>
              permissions(allowed: calls == 0 || !revoked),
          stillEligible: () => true,
          show: () async {
            calls++;
            throw error;
          },
        );
        if (revoked && domain == 'UNErrorDomain' && code == 'Error 2003') {
          await operation;
        } else {
          await expectLater(operation, throwsA(same(error)));
        }
        expect(calls, 1);
      }
    },
  );

  test('platforms without the iOS check still deliver exactly once', () async {
    var calls = 0;
    await presentLocalNotification(
      stillEligible: () => true,
      show: () async {
        calls++;
      },
    );
    expect(calls, 1);
  });
}
