import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/branding/company_branding_provider.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../data/sp_organizer_provider.dart';
import 'sp_organizer_calculation_panel.dart';
import 'sp_organizer_fulfillment_panel.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

class SpOrganizerWorkspacePanel extends ConsumerWidget {
  final int purchaseId;
  final bool showCalculation;
  final bool showFulfillment;

  const SpOrganizerWorkspacePanel({
    super.key,
    required this.purchaseId,
    this.showCalculation = true,
    this.showFulfillment = true,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref
        .watch(spOrganizerCapabilitiesProvider)
        .asData
        ?.value;
    final canShowCalculation =
        showCalculation && capabilities?.calculationProfiles == true;
    final canShowFulfillment =
        showFulfillment && capabilities?.fulfillmentOverview == true;
    if (!canShowCalculation && !canShowFulfillment) {
      return const SizedBox.shrink();
    }

    final calculation = tr(context, ru: 'Расчёт закупки', zh: '采购结算');
    final logistics = tr(context, ru: 'Связанные отправления', zh: '关联发货');
    final companyName = canShowFulfillment
        ? ref.watch(companyNameProvider)
        : '';

    return CargoProfileCard(
      children: [
        if (canShowCalculation)
          SpWorkflowRow(
            title: calculation,
            icon: 'menuCalculator',
            onTap: () => _open(
              context,
              calculation,
              SpOrganizerCalculationPanel(purchaseId: purchaseId),
            ),
          ),
        if (canShowCalculation && canShowFulfillment)
          const CargoProfileDivider(),
        if (canShowFulfillment)
          SpWorkflowRow(
            title: logistics,
            subtitle: companyName,
            icon: 'procurementDelivery',
            onTap: () => _open(
              context,
              logistics,
              SpOrganizerFulfillmentPanel(purchaseId: purchaseId),
            ),
          ),
      ],
    );
  }

  Future<void> _open(BuildContext context, String title, Widget child) =>
      showSpFinanceModalSheet<void>(
        context: context,
        builder: (_) => CargoProfileSheet(title: title, child: child),
      );
}
