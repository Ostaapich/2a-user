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
  Widget build(BuildContext context, WidgetRef ref) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 822),
      child: Column(
        children: [
          if (!WidePageHeaderScope.isVisible(context))
            Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                AppLayout.topBarTotalHeight(context) - 3,
                16,
                13,
              ),
              child: CargoChatPageHeader(
                backButtonKey: const ValueKey('store-section-back'),
                title: tr(context, ru: 'Поддержка магазина', zh: '商城客服'),
                spacing: 8,
                onBack: () {
                  if (context.canPop()) {
                    context.pop();
                    return;
                  }
                  final post =
                      GoRouterState.of(
                        context,
                      ).uri.queryParameters['delivery'] ==
                      'post';
                  ref
                      .read(storeTabsFor(post).notifier)
                      .select(OtcommerceStoreTab.home);
                  context.go(storeLocation('/shop', post: post));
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
      ),
    ),
  );
}
