import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/locale_text.dart';
import '../data/sp_organizer_models.dart';
import 'sp_workflow_ui.dart';

enum SpOrganizerSection { purchases, customers, products, analytics }

class SpOrganizerNavigation extends StatelessWidget {
  final SpOrganizerCapabilities capabilities;
  final SpOrganizerSection selected;
  final ValueChanged<SpOrganizerSection>? onSelected;

  const SpOrganizerNavigation({
    super.key,
    required this.capabilities,
    required this.selected,
    this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (!capabilities.hasOrganizerTools) return const SizedBox.shrink();

    final items = <_OrganizerNavItem>[
      _OrganizerNavItem(
        section: SpOrganizerSection.purchases,
        label: tr(context, ru: 'Покупки', zh: '采购'),
        route: '/sp-finance',
      ),
      if (capabilities.customersDirectory)
        _OrganizerNavItem(
          section: SpOrganizerSection.customers,
          label: tr(context, ru: 'Клиенты', zh: '客户'),
          route: '/sp-finance/customers',
        ),
      if (capabilities.products)
        _OrganizerNavItem(
          section: SpOrganizerSection.products,
          label: tr(context, ru: 'Каталог', zh: '商品目录'),
          route: '/sp-finance/products',
        ),
      if (capabilities.analytics && selected == SpOrganizerSection.analytics)
        _OrganizerNavItem(
          section: SpOrganizerSection.analytics,
          label: tr(context, ru: 'Аналитика', zh: '分析'),
          route: '/sp-finance/analytics',
        ),
    ];

    return SpWorkflowSegments(
      options: [for (final item in items) (item.section, item.label)],
      selected: selected,
      onSelected: (section) =>
          _select(context, items.firstWhere((item) => item.section == section)),
    );
  }

  void _select(BuildContext context, _OrganizerNavItem item) {
    if (selected == item.section) return;
    final callback = onSelected;
    if (callback != null) {
      callback(item.section);
      return;
    }
    context.go(item.route);
  }
}

class _OrganizerNavItem {
  final SpOrganizerSection section;
  final String label;
  final String route;

  const _OrganizerNavItem({
    required this.section,
    required this.label,
    required this.route,
  });
}
