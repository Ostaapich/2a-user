import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../data/sp_organizer_provider.dart';
import 'sp_finance_ui.dart';
import 'sp_organizer_navigation.dart';
import 'sp_v2_help_sheet.dart';
import 'sp_workflow_ui.dart';

class SpOrganizerShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const SpOrganizerShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref
        .watch(spOrganizerCapabilitiesProvider)
        .asData
        ?.value;
    final selected = SpOrganizerSection.values[navigationShell.currentIndex];
    final topPadding = cargoProfilePagePadding(context).top;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(16, topPadding, 16, 0),
          child: Column(
            children: [
              SpPageHeader(
                title: tr(context, ru: 'Совместные покупки', zh: '共同采购'),
                trailing: SpFinanceHeaderActionButton(
                  tooltip: tr(context, ru: 'Ещё', zh: '更多'),
                  onTap: () =>
                      _showActions(context, capabilities?.analytics == true),
                  child: CargoIcon(
                    'sp22More',
                    width: 18,
                    color: CargoDesign(context).ink,
                  ),
                ),
              ),
              if (capabilities?.hasOrganizerTools == true) ...[
                const SizedBox(height: 13),
                SpOrganizerNavigation(
                  capabilities: capabilities!,
                  selected: selected,
                  onSelected: _selectSection,
                ),
              ],
            ],
          ),
        ),
        Expanded(child: navigationShell),
      ],
    );
  }

  Future<void> _showActions(BuildContext context, bool analytics) =>
      showSpFinanceModalSheet<void>(
        context: context,
        builder: (sheetContext) => CargoProfileSheet(
          title: tr(context, ru: 'Покупки', zh: '采购'),
          child: CargoProfileCard(
            children: [
              SpWorkflowRow(
                title: tr(context, ru: 'Настройки по умолчанию', zh: '默认设置'),
                subtitle: tr(
                  context,
                  ru: 'Валюта товаров и заработок',
                  zh: '商品货币与收益',
                ),
                icon: 'procurementFilter',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.push('/sp-finance/defaults');
                },
              ),
              const CargoProfileDivider(),
              if (analytics) ...[
                SpWorkflowRow(
                  title: tr(context, ru: 'Аналитика', zh: '分析'),
                  subtitle: tr(
                    context,
                    ru: 'Закупки, расходы и прибыль',
                    zh: '采购、支出和利润',
                  ),
                  icon: 'procurementFilter',
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    _selectSection(SpOrganizerSection.analytics);
                  },
                ),
                const CargoProfileDivider(),
              ],
              SpWorkflowRow(
                title: tr(context, ru: 'Как работать с СП', zh: '如何使用共同采购'),
                subtitle: tr(
                  context,
                  ru: 'Заказы, чистый вес и оплаты',
                  zh: '订单、净重和付款',
                ),
                icon: 'helpBox',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showSpV2HelpSheet(context);
                },
              ),
            ],
          ),
        ),
      );

  void _selectSection(SpOrganizerSection section) {
    final index = section.index;
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }
}
