import 'package:flutter/material.dart';

import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/profile_provider.dart';
import 'cargo_profile_ui.dart';

typedef TerminalSelection = ({ClientTerminal? legacy, int? marketId});

const _none = (legacy: null, marketId: null);

TerminalSelection savedTerminal(ClientProfile profile) =>
    profile.terminalMarkets == null
    ? (legacy: profile.terminal, marketId: null)
    : (legacy: null, marketId: profile.terminalMarketId);

String _legacyLabel(BuildContext context, ClientTerminal? terminal) =>
    switch (terminal) {
      ClientTerminal.lyublino => tr(context, ru: 'Люблино', zh: '柳布利诺'),
      ClientTerminal.km19 => tr(context, ru: '19 километр', zh: '19 公里'),
      null => tr(context, ru: 'Не выбрано', zh: '未选择'),
    };

String _marketLabel(BuildContext context, TerminalMarket market) =>
    tr(context, ru: market.name, zh: market.nameZh ?? market.name);

String profileTerminalLabel(BuildContext context, ClientProfile profile) =>
    switch (profile.terminalMarket) {
      final market? => _marketLabel(context, market),
      null => _legacyLabel(context, profile.terminal),
    };

class ProfileTerminalSelector extends StatelessWidget {
  const ProfileTerminalSelector({
    super.key,
    required this.profile,
    required this.selected,
    required this.onChanged,
    required this.unavailableId,
  });

  final ClientProfile profile;
  final TerminalSelection selected;
  final ValueChanged<TerminalSelection>? onChanged;
  final int? unavailableId;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final markets = profile.terminalMarkets
        ?.where((market) => market.id != unavailableId)
        .toList();
    final current = profile.terminalMarket;
    final hidden =
        current != null &&
        markets != null &&
        !markets.any((market) => market.id == current.id);
    final empty = markets != null && markets.isEmpty;
    final options = <TerminalSelection, String>{
      if (!empty || current != null) _none: _legacyLabel(context, null),
      if (markets == null)
        for (final terminal in ClientTerminal.values)
          (legacy: terminal, marketId: null): _legacyLabel(context, terminal)
      else
        for (final market in markets)
          (legacy: null, marketId: market.id): _marketLabel(context, market),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          tr(context, ru: 'Терминал получения груза', zh: '货物提货站'),
          style: design.text(14, FontWeight.w700, lineHeight: 19),
        ),
        if (unavailableId != null && selected == savedTerminal(profile))
          Semantics(
            liveRegion: true,
            child: CargoProfileNotice(
              title: tr(
                context,
                ru: 'Этот терминал больше недоступен',
                zh: '此提货站已不可用',
              ),
              message: empty
                  ? tr(
                      context,
                      ru: 'Вы можете сохранить остальные изменения.',
                      zh: '您可以保留其他更改并保存。',
                    )
                  : tr(
                      context,
                      ru: 'Выберите другой терминал или сохраните остальные изменения.',
                      zh: '请选择其他提货站，或仅保存其他更改。',
                    ),
            ),
          ),
        if (empty && !hidden)
          Text(
            tr(context, ru: 'Доступных терминалов пока нет.', zh: '暂无可选提货站。'),
            style: design.text(14, FontWeight.w600, color: design.secondary),
          ),
        if (options.isNotEmpty)
          CargoProfileCard(
            children: [
              if (hidden)
                _TerminalRow(
                  label: _marketLabel(context, current),
                  selected: selected.marketId == current.id,
                  hint: tr(
                    context,
                    ru: 'Этот терминал можно оставить, но выбрать заново нельзя.',
                    zh: '可保留此提货站，更改后无法重新选择。',
                  ),
                ),
              for (final entry in options.entries) ...[
                if (hidden || entry.key != _none) const CargoProfileDivider(),
                _TerminalRow(
                  label: entry.value,
                  selected: selected == entry.key,
                  onTap: onChanged == null
                      ? null
                      : () {
                          FocusScope.of(context).unfocus();
                          onChanged!(entry.key);
                        },
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _TerminalRow extends StatelessWidget {
  const _TerminalRow({
    required this.label,
    required this.selected,
    this.hint,
    this.onTap,
  });

  final String label;
  final bool selected;
  final String? hint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      selected: selected,
      button: onTap != null,
      enabled: onTap != null,
      child: Ink(
        color: selected ? design.inset : design.surface,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: [
                      Text(
                        label,
                        style: design.text(
                          14,
                          selected ? FontWeight.w800 : FontWeight.w600,
                          lineHeight: 19,
                        ),
                      ),
                      if (hint != null)
                        Text(
                          hint!,
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected)
                  CargoIcon(
                    'profileCheck',
                    width: 20,
                    height: 20,
                    color: design.ink,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
