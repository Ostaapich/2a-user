import 'package:twoalogisticcabineuser/src/features/training/presentation/training_target.dart';
import 'package:flutter/material.dart';

import '../../../../core/ui/app_colors.dart';
import '../../domain/marketplace.dart';

class MarketplaceSelector extends StatelessWidget {
  final List<Marketplace> marketplaces;
  final Marketplace selected;
  final ValueChanged<Marketplace> onChanged;

  const MarketplaceSelector({
    super.key,
    required this.marketplaces,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: marketplaces.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final mp = marketplaces[index];
          final isSelected = mp == selected;
          final chip = ChoiceChip(
            label: Text(mp.displayName),
            selected: isSelected,
            onSelected: (_) => onChanged(mp),
            selectedColor: context.brandPrimary,
            backgroundColor: context.appSurface(Colors.white),
            labelStyle: TextStyle(
              color: isSelected ? context.onBrandPrimary : context.appInk,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              fontSize: 14,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isSelected
                    ? Colors.transparent
                    : context.appBorder(Colors.grey.shade300),
              ),
            ),
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 12),
          );

          return index == 0
              ? TrainingTarget(id: 'shop.marketplace', child: chip)
              : chip;
        },
      ),
    );
  }
}
