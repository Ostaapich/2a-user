import 'package:dio/dio.dart';
import '../../../core/network/api_client.dart';

/// Include connection, queueing and retries in one budget. Cancel the actual
/// GET so a timed-out read doesn't keep occupying the shared request lane.
Future<Response<dynamic>> otcommerceGet(
  ApiClient api,
  String path, {
  required Map<String, dynamic> queryParameters,
  required Duration deadline,
}) {
  final request = api.get(
    path,
    queryParameters: queryParameters,
    options: Options(receiveTimeout: deadline),
  );
  return request.timeout(
    deadline,
    onTimeout: () {
      ApiClient.cancelSupersededGet(request);
      throw DioException.receiveTimeout(
        timeout: deadline,
        requestOptions: RequestOptions(path: path),
      );
    },
  );
}
