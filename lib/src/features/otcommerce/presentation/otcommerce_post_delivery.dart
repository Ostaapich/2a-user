import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../post/data/post_api.dart';
import '../data/otcommerce_store_api.dart';

// Browsing is independent of whether the active cart can be sent to Post.
final otcommercePostDeliveryProvider = Provider.autoDispose<bool>((ref) {
  final overview = ref.watch(postOverviewProvider);
  final codeId = ref.watch(otcommerceCartScopeProvider)?.codeId;
  final data = overview.value;
  if (codeId == null ||
      overview.isLoading ||
      overview.hasError ||
      data == null ||
      !postEnabled(data)) {
    return false;
  }
  // Older servers enabled the service for all codes without listing them.
  if (!data.containsKey('codes') && !data.containsKey('clientCodes')) {
    return true;
  }
  return postClientCodes(data).any((code) => code['id'] == codeId);
});
