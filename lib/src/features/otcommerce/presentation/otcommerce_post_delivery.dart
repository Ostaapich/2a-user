import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/locale_text.dart';
import '../../post/data/post_api.dart';
import '../data/otcommerce_store_api.dart';
import 'otcommerce_store_widgets.dart';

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

class PostDeliveryUnavailableNotice extends ConsumerWidget {
  const PostDeliveryUnavailableNotice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(otcommercePostDeliveryProvider)) {
      return const SizedBox.shrink();
    }
    return OtcommerceStoreNotice(
      title: tr(
        context,
        ru: 'Доставка Post пока недоступна',
        zh: 'Post 配送暂不可用',
      ),
      message: tr(
        context,
        ru: 'Можно выбирать товары и добавлять их в корзину.',
        zh: '您仍可选购商品并加入购物车。',
      ),
    );
  }
}
