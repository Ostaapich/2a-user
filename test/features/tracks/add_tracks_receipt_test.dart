import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/add_tracks/data/add_tracks_repository.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/photo_report_options.dart';

class _Api extends Fake implements ApiClient {
  Map<String, dynamic> receipt = {};
  final requests = <Map<String, dynamic>>[];

  @override
  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    expect(path, '/client/tracks');
    requests.add(data as Map<String, dynamic>);
    return Response<T>(
      statusCode: 201,
      requestOptions: RequestOptions(path: path),
      data: receipt as T,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'a successful track response must also account for each selected report',
    () async {
      final api = _Api();
      final container = ProviderContainer(
        overrides: [apiClientProvider.overrideWithValue(api)],
      );
      addTearDown(container.dispose);
      final repo =
          container.read(addTracksRepositoryProvider)
              as AddTracksWithPhotosRepository;
      const requestId = 'b27463f5-e183-44f5-b027-1267fa98b05e';
      submit() => repo.addWithPhotos(
        clientCode: 'TEST',
        trackCodes: ['FIRST', 'NEXT', 'NO-PHOTO'],
        requestId: requestId,
        reports: const {
          'FIRST': PhotoReportSelection('standard', null, '0.00'),
          'NEXT': PhotoReportSelection('custom', 'Бирка', '3.25'),
        },
      );
      for (final receipt in <Map<String, dynamic>>[
        {},
        {'photoReportsCreated': 0, 'photoReportsSkipped': []},
        {
          'photoReportsCreated': 1,
          'photoReportsSkipped': ['NO-PHOTO'],
        },
        {
          'photoReportsCreated': 0,
          'photoReportsSkipped': ['FIRST', 'FIRST'],
        },
      ]) {
        api.receipt = {'added': 3, ...receipt};
        await expectLater(submit(), throwsFormatException);
      }
      api.receipt = {
        'added': 2,
        'photoReportsCreated': 1,
        'photoReportsSkipped': ['NEXT'],
      };
      final result = await submit();
      expect(result.photoReportsCreated, 1);
      expect(result.photoReportsSkipped, ['NEXT']);
      for (final request in api.requests) {
        expect(request['batch'], {
          'requestId': requestId,
          'reports': [
            {
              'trackNumber': 'FIRST',
              'reportType': 'standard',
              'expectedPriceUsd': '0.00',
            },
            {
              'trackNumber': 'NEXT',
              'reportType': 'custom',
              'expectedPriceUsd': '3.25',
              'wish': 'Бирка',
            },
          ],
        });
      }
      api.receipt = {'added': 1};
      final plain = await repo.addTracks(
        clientCode: 'TEST',
        trackCodes: ['PLAIN'],
      );
      expect(plain.added, 1);
      expect(api.requests.last.containsKey('batch'), isFalse);
    },
  );
}
