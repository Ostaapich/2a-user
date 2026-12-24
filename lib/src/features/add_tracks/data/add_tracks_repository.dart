import '../../../core/services/analytics_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../tracks/domain/photo_report_options.dart';
import '../domain/add_tracks_result.dart';

abstract class AddTracksRepository {
  Future<AddTracksResult> addTracks({
    required String clientCode,
    required List<String> trackCodes,
  });
}

abstract interface class AddTracksWithPhotosRepository
    implements AddTracksRepository {
  Future<PhotoReportOptions> loadPhotoOptions(String clientCode);
  Future<AddTracksResult> addWithPhotos({
    required String clientCode,
    required List<String> trackCodes,
    required String requestId,
    required Map<String, PhotoReportSelection> reports,
  });
}

final addTracksRepositoryProvider = Provider<AddTracksRepository>((ref) {
  return RealAddTracksRepository(ref);
});

class RealAddTracksRepository implements AddTracksWithPhotosRepository {
  final Ref _ref;

  RealAddTracksRepository(this._ref);

  ApiClient get _api => _ref.read(apiClientProvider);

  @override
  Future<AddTracksResult> addTracks({
    required String clientCode,
    required List<String> trackCodes,
  }) => _submit({'clientCode': clientCode, 'trackNumbers': trackCodes});

  @override
  Future<PhotoReportOptions> loadPhotoOptions(String clientCode) async {
    final response = await _api.get(
      '/client/photo-report-options',
      queryParameters: {'clientCode': clientCode},
    );
    final body = response.data;
    if (response.statusCode != 200 || body is! Map || body['data'] is! Map) {
      throw const FormatException('Invalid track photo options');
    }
    return PhotoReportOptions.fromJson(
      Map<String, dynamic>.from(body['data'] as Map),
    );
  }

  @override
  Future<AddTracksResult> addWithPhotos({
    required String clientCode,
    required List<String> trackCodes,
    required String requestId,
    required Map<String, PhotoReportSelection> reports,
  }) => _submit({
    'clientCode': clientCode,
    'trackNumbers': trackCodes,
    'batch': {
      'requestId': requestId,
      'reports': [
        for (final entry in reports.entries)
          {
            'trackNumber': entry.key,
            'reportType': entry.value.reportType,
            'expectedPriceUsd': entry.value.expectedPriceUsd,
            if (entry.value.wish case final wish?) 'wish': wish,
          },
      ],
    },
  }, requestedReports: reports.keys.toSet());

  Future<AddTracksResult> _submit(
    Map<String, dynamic> payload, {
    Set<String>? requestedReports,
  }) {
    return AnalyticsService.traceOperation(
      WorkflowAction.trackAdd,
      () async {
        final response = await _api.post('/client/tracks', data: payload);

        if (response.statusCode == 200 || response.statusCode == 201) {
          final data = response.data as Map<String, dynamic>;
          final added = data['added'] as int? ?? 0;
          final skippedList = data['skipped'] as List<dynamic>? ?? [];

          final skipped = skippedList.map((s) {
            if (s is Map<String, dynamic>) {
              return SkippedTrack(
                code: s['code'] as String? ?? '',
                reason: s['reason'] as String? ?? '',
                reasonCode: s['reasonCode'] as String?,
              );
            }
            return SkippedTrack(
              code: s.toString(),
              reason: 'Уже существует в базе',
            );
          }).toList();

          final photoReportsCreated = data['photoReportsCreated'];
          final photoReportsSkipped = data['photoReportsSkipped'];
          if (requestedReports != null) {
            final expected = requestedReports
                .map((n) => n.trim().toUpperCase())
                .toSet();
            if (photoReportsCreated is! int ||
                photoReportsCreated < 0 ||
                photoReportsSkipped is! List ||
                photoReportsSkipped.any(
                  (n) => n is! String || !expected.contains(n),
                ) ||
                photoReportsSkipped.toSet().length !=
                    photoReportsSkipped.length ||
                photoReportsCreated + photoReportsSkipped.length !=
                    expected.length) {
              throw const FormatException('Incomplete track batch receipt');
            }
          }
          return AddTracksResult(
            added: added,
            skipped: skipped,
            photoReportsCreated: photoReportsCreated is int
                ? photoReportsCreated
                : 0,
            photoReportsSkipped: photoReportsSkipped is List
                ? photoReportsSkipped.whereType<String>().toList(
                    growable: false,
                  )
                : const [],
          );
        }

        throw const FormatException('Invalid track submission response');
      },
      outcome: (result) =>
          result.added > 0 ? WorkflowStage.succeeded : WorkflowStage.noChange,
    );
  }
}
