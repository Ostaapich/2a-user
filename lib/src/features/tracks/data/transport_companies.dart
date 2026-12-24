import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/services/demo_mode_provider.dart';
import '../../auth/data/auth_provider.dart';

/// Suggestions only. Delivery still saves the exact name entered by the client.
final transportCompaniesProvider = FutureProvider.autoDispose<List<String>>((
  ref,
) async {
  final clientId = ref.watch(
    authProvider.select(
      (session) => session.isLoggedIn ? session.clientId : null,
    ),
  );
  if (clientId == null || ref.watch(demoModeProvider)) return const [];
  final response = await ref
      .watch(apiClientProvider)
      .get('/transport-companies');
  final body = response.data;
  if (body is! Map || body['data'] is! List) {
    throw const FormatException('Invalid transport companies');
  }
  return (body['data'] as List)
      .whereType<Map>()
      .where((row) => row['isActive'] == true)
      .map((row) => row['name'])
      .whereType<String>()
      .map((name) => name.trim())
      .where((name) => name.isNotEmpty)
      .toSet()
      .toList(growable: false);
}, retry: (_, _) => null);
