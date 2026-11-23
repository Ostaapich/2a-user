import 'package:flutter_test/flutter_test.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:twoalogisticcabineuser/main.dart';

void main() {
  test('removes track numbers from Sentry interaction metadata', () {
    const target = 'client-track-card-YT123456789';
    final event = SentryEvent(
      culprit: target,
      transaction: 'open $target',
      contexts: Contexts()
        ..['http_failure'] = {'route': target, 'request_id': 'req_test_123'},
      breadcrumbs: [
        Breadcrumb(message: 'Tapped $target', data: {'view.id': target}),
      ],
      request: SentryRequest(
        headers: {
          'AUTHORIZATION': 'token',
          'Cookie': 'session=test',
          'X-Request-ID': 'req_test_123',
        },
      ),
    );

    final filtered = filterSentryEvent(event, Hint())!;
    expect(filtered.culprit, 'client-track-card-:id');
    expect(filtered.transaction, 'open client-track-card-:id');
    expect(filtered.contexts['http_failure'], {
      'route': 'client-track-card-:id',
      'request_id': 'req_test_123',
    });
    expect(
      filtered.breadcrumbs!.single.message,
      'Tapped client-track-card-:id',
    );
    expect(filtered.breadcrumbs!.single.data, {
      'view.id': 'client-track-card-:id',
    });
    expect(filtered.request!.headers, {'X-Request-ID': 'req_test_123'});
    expect(filtered.request!.cookies, isNull);
  });

  test('keeps storage permission errors and ignores stale cached images', () {
    final permissionError = SentryEvent(
      exceptions: [
        SentryException(
          type: 'FileSystemException',
          value: 'Permission denied',
        ),
      ],
    );
    final staleImage = SentryEvent(
      exceptions: [
        SentryException(
          type: 'PathNotFoundException',
          value: 'No such file or directory',
          stackTrace: SentryStackTrace(
            frames: [SentryStackFrame(function: 'FileImage._loadAsync')],
          ),
        ),
      ],
    );

    expect(filterSentryEvent(permissionError, Hint()), isNotNull);
    expect(filterSentryEvent(staleImage, Hint()), isNull);
  });

  test('keeps explicitly captured server errors and drops offline noise', () {
    final event = SentryEvent(
      exceptions: [SentryException(type: 'DioException', value: 'HTTP error')],
    );

    expect(filterSentryEvent(event, Hint()), isNull);
    expect(
      filterSentryEvent(event, Hint.withMap({'keep_http_error': true})),
      isNotNull,
    );
  });
}
