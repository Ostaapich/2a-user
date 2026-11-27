import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/utils/locale_text.dart';
import '../../chat/presentation/cargo_chat_design.dart';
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
        padding: EdgeInsets.fromLTRB(
          16,
          AppLayout.useSideNavigation(context)
              ? 8
              : AppLayout.topBarTotalHeight(context) - 3,
          16,
          13,
        ),
        child: CargoChatPageHeader(
          backButtonKey: const ValueKey('store-section-back'),
          title: tr(context, ru: 'Чат поддержки', zh: '客服聊天'),
          spacing: 8,
          onBack: () {
            if (context.canPop()) {
              context.pop();
              return;
            }
            ref
                .read(otcommerceStoreTabProvider.notifier)
                .select(OtcommerceStoreTab.home);
            context.go('/shop');
          },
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
