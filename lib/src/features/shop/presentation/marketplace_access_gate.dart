import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/branding/company_branding_provider.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../data/shop_availability_provider.dart';
import 'shop_procurement_ui.dart';

class MarketplaceAccessGate extends ConsumerWidget {
  const MarketplaceAccessGate({
    super.key,
    required this.child,
    this.platformCode,
    this.requirePurchaseList = false,
  });

  final Widget child;
  final String? platformCode;
  final bool requirePurchaseList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final availability = ref.watch(shopAvailabilityProvider);
    if (requirePurchaseList) {
      final value = availability.value;
      final allowed =
          value != null &&
          (platformCode == null
              ? value.platforms.any(
                  (platform) => value.canUsePurchaseList(platform.code),
                )
              : value.canUsePurchaseList(platformCode!));
      if (allowed) return child;
      final checking = availability.isLoading && !availability.hasError;
      return ShopPurchasePage(
        title: tr(context, ru: 'Список выкупа', zh: '代购清单'),
        fallback: '/shop',
        children: [
          if (checking)
            AppSkeleton(
              label: tr(
                context,
                ru: 'Проверяем доступность выкупа',
                zh: '正在检查代购权限',
              ),
            )
          else
            HelpStateCard(
              icon: 'procurementBlank',
              title: tr(
                context,
                ru: 'Не удалось проверить доступность маркетплейсов',
                zh: '无法确认平台是否可用',
              ),
              message: switch (value?.reason) {
                'agent_marketplaces_disabled' ||
                'agent_platform_disabled' => tr(
                  context,
                  ru: 'Ваш агент пока не подключил выкуп из каталога.',
                  zh: '代理暂未开通目录代购。',
                ),
                'client_inactive' => tr(
                  context,
                  ru: 'Выкуп недоступен для неактивного аккаунта.',
                  zh: '未激活的账户无法代购。',
                ),
                _ => tr(
                  context,
                  ru: 'Проверьте подключение к интернету и попробуйте ещё раз.',
                  zh: '请检查网络连接后重试。',
                ),
              },
              onRetry: () => ref.invalidate(shopAvailabilityProvider),
            ),
          const SizedBox(height: 17),
          const PurchaseHistoryButton(),
        ],
      );
    }
    return availability.when(
      loading: () => const Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: AppSkeleton(kind: SkeletonKind.product, height: 510),
        ),
      ),
      error: (_, _) => _UnavailableMarketplace(
        reason: 'availability_unavailable',
        platformCode: platformCode,
        onRetry: () => ref.invalidate(shopAvailabilityProvider),
      ),
      data: (value) {
        final selected = platformCode == null
            ? null
            : value.platform(platformCode!);
        final allowed = platformCode == null
            ? value.hasBrowsablePlatform
            : value.canBrowse(platformCode!);
        if (allowed) return child;
        return _UnavailableMarketplace(
          reason: selected?.reason ?? value.reason,
          platformCode: selected?.code ?? platformCode,
          platformName: selected?.nameRu,
          onRetry: () => ref.invalidate(shopAvailabilityProvider),
        );
      },
    );
  }
}

class _UnavailableMarketplace extends ConsumerWidget {
  const _UnavailableMarketplace({
    required this.reason,
    required this.onRetry,
    this.platformCode,
    this.platformName,
  });

  final String? reason;
  final VoidCallback onRetry;
  final String? platformCode;
  final String? platformName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final companyName = ref.watch(companyNameProvider);
    final marketplace = platformName?.trim().isNotEmpty == true
        ? platformName!
        : platformCode?.toUpperCase() ?? 'маркетплейсы';
    final text = switch (reason) {
      'agent_marketplaces_disabled' || 'agent_platform_disabled' =>
        'Ваш агент пока не подключил каталог $marketplace для клиентов.',
      'client_inactive' =>
        'Каталог $marketplace недоступен для неактивного аккаунта.',
      'platform_disabled_globally' ||
      'integration_unhealthy' ||
      'integration_not_ready' ||
      'system_disabled' => 'Интеграция с $marketplace ещё готовится к запуску.',
      _ => 'Не удалось проверить доступность маркетплейсов.',
    };
    final isJd = platformCode == 'jd';
    final badge = platformCode == null
        ? companyName
        : isJd
        ? 'JD'
        : platformCode!;
    final accent = isJd ? const Color(0xFFE1251B) : const Color(0xFFFF6A00);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.black.withValues(alpha: 0.05)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  constraints: const BoxConstraints(
                    minWidth: 60,
                    minHeight: 60,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    badge,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accent,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  platformCode == null
                      ? 'Каталоги маркетплейсов'
                      : 'Каталог $marketplace',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: context.appInk,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.appSecondaryInk, height: 1.4),
                ),
                const SizedBox(height: 18),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(
                        tr(
                          context,
                          ru: 'Проверить снова',
                          en: 'Check again',
                          be: 'Праверыць зноў',
                          zh: '再次检查',
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => context.push('/shop/purchases'),
                      icon: const Icon(Icons.receipt_long_rounded),
                      label: Text(
                        tr(
                          context,
                          ru: 'История заявок',
                          en: 'History of requests',
                          be: 'Гісторыя заявак',
                          zh: '请求历史',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
