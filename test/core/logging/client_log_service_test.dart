import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/logging/client_log_service.dart';

void main() {
  test('redaction preserves delimiters and embedded alphanumeric codes', () {
    final logs = ClientLogService.instance;
    logs.action('1234567890, +7 (999) 111-22-33;T1234567890A');
    expect(
      logs.lastLogs(limit: 1).single['message'],
      '<phone>, <phone>;T1234567890A',
    );
  });
}
