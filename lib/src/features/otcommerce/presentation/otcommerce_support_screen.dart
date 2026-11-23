import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/utils/locale_text.dart';
import '../../support/presentation/support_chat_screen.dart';
import '../data/otcommerce_store_navigation.dart';
import '../domain/otcommerce_store.dart';

class OtcommerceSupportScreen extends ConsumerWidget {
  const OtcommerceSupportScreen({super.key, this.initialMessage});
  final String? initialMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Row(
          children: [
            TextButton.icon(
              key: const ValueKey('store-section-back'),
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                  return;
                }
                ref
                    .read(otcommerceStoreTabProvider.notifier)
                    .select(OtcommerceStoreTab.home);
                context.go('/shop');
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 20),
              label: Text(tr(context, ru: 'Назад', zh: '返回')),
            ),
            const Spacer(),
            Text(
              tr(context, ru: 'Поддержка', zh: '客服'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
      Expanded(
        child: SupportChatScreen(
          initialMessage: initialMessage,
          standalone: true,
        ),
      ),
    ],
  );
}
