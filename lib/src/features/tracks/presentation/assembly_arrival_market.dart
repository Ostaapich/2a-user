part of 'tracks_screen.dart';

String _forwardingChanged(BuildContext context) => tr(
  context,
  ru: 'Условия доставки изменились. Проверьте тариф.',
  zh: '配送条件已更改，请核对运价。',
);

String _arrivalLabel(BuildContext context) =>
    tr(context, ru: 'Рынок прибытия', zh: '到货市场');

String _marketName(BuildContext context, CargoMarket market) =>
    tr(context, ru: market.name, zh: market.nameZh ?? market.name);

/// A manual choice always wins over a delayed profile read. A tariff with a
/// single destination doesn't need a profile and doesn't imply a manual choice.
class _AssemblyDestination {
  _AssemblyDestination(this.tariffs, AssemblyFormDraft? draft) {
    select(
      _find(draft?.tariffId),
      keepId: draft?.explicitArrivalMarket == true
          ? draft?.arrivalMarketId
          : null,
    );
    if (draft?.arrivalMarketId != null &&
        markets?.any((m) => m.id == draft?.arrivalMarketId) != true) {
      problem = 'ARRIVAL_MARKET_UNAVAILABLE';
    }
  }

  List<Tariff> tariffs;
  Tariff? tariff;
  CargoMarket? market;
  String? problem;
  bool expanded = false;
  bool refreshing = false;
  bool failed = false;
  int? _explicitId;
  int? get explicitId => _explicitId;

  ({int carrierId, int marketId})? _rejectedMarket;

  Tariff? _find(int? id) =>
      tariffs.where((row) => row.id == id).firstOrNull ??
      (tariffs.length == 1 ? tariffs.first : null);

  List<CargoMarket>? get markets {
    final chosen = tariff;
    if (chosen == null) return null;
    final options = chosen.arrivalMarkets;
    final rejected = _rejectedMarket;
    if (rejected == null || rejected.carrierId != chosen.cargoCarrierId) {
      return options;
    }
    return options?.where((m) => m.id != rejected.marketId).toList();
  }

  Set<int> get disabledPackagingIds =>
      tariff?.disabledPackagingByMarket[market?.id] ?? const {};

  bool get forwardingUnavailable =>
      tariff?.forwardingPolicy?.available == false;

  bool get ready =>
      tariff != null &&
      !forwardingUnavailable &&
      !refreshing &&
      !failed &&
      (markets == null || market != null);

  void select(Tariff? next, {int? keepId}) {
    tariff = next;
    expanded = false;
    problem = null;
    final options = markets;
    market = options?.length == 1
        ? options!.first
        : options?.where((row) => row.id == keepId).firstOrNull;
    _explicitId = options?.length == 1 ? null : market?.id;
  }

  void choose(CargoMarket selected) {
    market = selected;
    _explicitId = selected.id;
    problem = null;
  }

  bool get needsPreference =>
      !refreshing &&
      !failed &&
      _explicitId == null &&
      (markets?.length ?? 0) > 1;

  void applyPreference(int? clientId, ClientProfile? profile) {
    if (!needsPreference) return;
    final options = markets!;
    // A late, failed or out-of-scope read is not an empty preference.
    if (profile == null || profile.id != clientId) {
      market = null;
      return;
    }
    market = profile.preferredArrivalMarket(
      options,
      tariff?.defaultArrivalMarketId,
    );
  }

  void startRefresh(String? code) {
    refreshing = true;
    expanded = false;
    problem = code;
    if (code == null || cargoPackagingErrors.contains(code)) return;
    // A carrier can recover or be unlinked before the fresh tariff read.
    // Exclude only a specifically rejected market on that same carrier.
    _rejectedMarket = switch ((code, tariff?.cargoCarrierId, market?.id)) {
      (
        'ARRIVAL_MARKET_INVALID' || 'ARRIVAL_MARKET_UNAVAILABLE',
        int carrierId,
        int marketId,
      ) =>
        (carrierId: carrierId, marketId: marketId),
      _ => null,
    };
    market = null;
    _explicitId = null;
  }

  void finishRefresh(List<Tariff>? rows) {
    refreshing = false;
    failed = rows == null;
    if (rows == null) return;
    final code = problem;
    if (code == null) _rejectedMarket = null;
    tariffs = rows;
    select(_find(tariff?.id), keepId: explicitId);
    problem = code;
  }
}

/// Keep draft and live selections on the same rules. A rejection for one
/// combination must not disable a valid combination on another market.
class _AssemblyPacking {
  _AssemblyPacking(this.destination, this.catalog, this.ids);

  final _AssemblyDestination destination;
  final List<PackagingType> catalog;
  final Set<int> ids;
  String? _reviewReason;
  ({int? tariff, int? market, Set<int> ids, String code})? _rejected;

  Iterable<PackagingType> get _allowed {
    final disabled = destination.disabledPackagingIds;
    return catalog.where((item) => !disabled.contains(item.id));
  }

  List<PackagingType> get primary =>
      _allowed.where((p) => p.isPrimary).toList();
  List<PackagingType> get addons => _allowed.where((p) => p.isAddon).toList();
  Iterable<PackagingType> get _selected =>
      _allowed.where((p) => ids.contains(p.id));
  bool get hasPrimary => _selected.any((p) => p.isPrimary);
  bool get fragileRisk => _selected.any((p) => !p.suitableForFragileGoods);
  bool get recommendAddon =>
      addons.isNotEmpty &&
      !_selected.any((p) => p.isAddon && p.suitableForFragileGoods);

  String names(bool chinese) => [...primary, ...addons]
      .where((p) => ids.contains(p.id))
      .map((p) => p.localizedName(chinese))
      .join(', ');

  void reconcile() {
    if (!destination.ready) return;
    final before = ids.length;
    ids.retainAll(_allowed.map((p) => p.id));
    if (before != ids.length) _reviewReason = 'MARKET_PACKAGING_UNAVAILABLE';
  }

  void reject(String? code) {
    if (code == null || !cargoPackagingErrors.contains(code)) return;
    _reviewReason = code;
    _rejected = (
      tariff: destination.tariff?.id,
      market: destination.market?.id,
      ids: {...ids},
      code: code,
    );
  }

  String? get _rejection {
    final previous = _rejected;
    if (previous == null ||
        previous.tariff != destination.tariff?.id ||
        previous.market != destination.market?.id ||
        !setEquals(previous.ids, ids)) {
      return null;
    }
    return previous.code;
  }

  String? get reviewReason => _rejection ?? _reviewReason;
  bool get canContinue => hasPrimary && _rejection == null;
  bool get canSubmit =>
      canContinue &&
      reviewReason == null &&
      !ids.any(destination.disabledPackagingIds.contains);

  void confirm() {
    if (canContinue) _reviewReason = null;
  }

  void toggle(PackagingType item) {
    if (destination.disabledPackagingIds.contains(item.id)) return;
    if (item.isPrimary) {
      ids.removeAll(primary.map((p) => p.id));
      ids.add(item.id);
    } else if (!ids.add(item.id)) {
      ids.remove(item.id);
    }
    _reviewReason = null;
  }
}

// Rebuild the entire step, including its navigation buttons, when a profile
// arrives. A manual choice and subsequent steps must never change on refresh.
Widget _assemblyWizardBuilder({
  required _AssemblyDestination destination,
  required bool Function() onTariffStep,
  required StatefulWidgetBuilder builder,
}) => StatefulBuilder(
  builder: (context, setSheetState) => Consumer(
    builder: (context, ref, _) {
      if (onTariffStep() && destination.needsPreference) {
        final clientId = ref.watch(authProvider.select((s) => s.clientId));
        destination.applyPreference(
          clientId,
          clientId == null ? null : ref.watch(clientProfileProvider).value,
        );
      }
      return builder(context, setSheetState);
    },
  ),
);

class _AssemblyMarketPicker extends StatelessWidget {
  const _AssemblyMarketPicker({
    required this.destination,
    required this.onChoose,
    required this.onRefresh,
  });

  final _AssemblyDestination destination;
  final ValueChanged<CargoMarket> onChoose;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final d = CargoDesign(context);
    final markets = destination.markets;
    final single = markets?.length == 1;
    final empty = markets?.isEmpty == true || destination.tariffs.isEmpty;
    final problem = switch (destination.problem) {
      null => null,
      final code when cargoPackagingErrors.contains(code) => cargoMarketMessage(
        context,
        code,
      ),
      _ when destination.tariff != null && markets == null => tr(
        context,
        ru: 'Тариф изменился. Выбирать рынок больше не нужно.',
        zh: '运价已更改，无需再选择到货市场。',
      ),
      'CARRIER_UNAVAILABLE' when markets?.isNotEmpty == true => tr(
        context,
        ru: 'Список рынков обновился. Проверьте место прибытия.',
        zh: '市场列表已更新，请核对到货市场。',
      ),
      _ => cargoMarketMessage(context, destination.problem),
    };
    if (destination.refreshing) {
      return _CargoModalRow(
        title: tr(context, ru: 'Обновляем тарифы и рынки…', zh: '正在更新运价与市场…'),
        trailing: const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return _CargoPanel(
      inset: true,
      children: [
        if (problem != null || destination.failed)
          Semantics(
            liveRegion: true,
            child: _CargoModalRow(
              danger: true,
              title: destination.failed
                  ? tr(
                      context,
                      ru: 'Не удалось обновить тарифы и рынки. Проверьте соединение и повторите.',
                      zh: '无法更新运价和市场，请检查网络后重试。',
                    )
                  : problem!,
            ),
          ),
        if (destination.failed ||
            empty ||
            destination.forwardingUnavailable) ...[
          if (!destination.failed && markets?.isEmpty == true)
            _CargoModalRow(
              title: tr(
                context,
                ru: 'Нет доступных рынков прибытия',
                zh: '暂无可选到货市场',
              ),
              description: destination.tariffs.length > 1
                  ? tr(
                      context,
                      ru: 'Выберите другой тариф или обновите список.',
                      zh: '请选择其他运价或刷新列表。',
                    )
                  : null,
            ),
          _CargoModalRow(
            key: const ValueKey('assembly-market-refresh'),
            title: tr(context, ru: 'Обновить список', zh: '刷新列表'),
            trailing: Icon(Icons.refresh_rounded, color: d.ink, size: 20),
            onTap: onRefresh,
          ),
        ] else if (markets != null) ...[
          if (single)
            _CargoModalRow(
              title: _marketName(context, markets.single),
              description: _arrivalLabel(context),
            )
          else ...[
            _CargoModalRow(
              title: destination.market == null
                  ? tr(context, ru: 'Выберите рынок прибытия', zh: '请选择到货市场')
                  : _arrivalLabel(context),
            ),
            CargoPerforation(background: d.surface, height: 10, lineInset: 12),
            for (final market in markets) ...[
              if (market != markets.first) const _CargoDivider(),
              Semantics(
                key: ValueKey('assembly-market-${market.id}'),
                checked: destination.market?.id == market.id,
                inMutuallyExclusiveGroup: true,
                child: _CargoModalRow(
                  title: _marketName(context, market),
                  selected: destination.market?.id == market.id,
                  trailing: Icon(
                    destination.market?.id == market.id
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: destination.market?.id == market.id
                        ? d.ink
                        : d.secondary,
                  ),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    onChoose(market);
                  },
                ),
              ),
            ],
          ],
        ],
      ],
    );
  }
}

class _AssemblyTariffPanel extends StatelessWidget {
  const _AssemblyTariffPanel({
    required this.destination,
    required this.products,
    required this.onToggle,
    required this.onSelect,
  });

  final _AssemblyDestination destination;
  final AssemblyProductCheck products;
  final VoidCallback onToggle;
  final ValueChanged<Tariff> onSelect;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final tariff = destination.tariff;
    final tariffs = destination.tariffs;
    String tariffCost(Tariff tariff) => tr(
      context,
      ru: 'от \$${tariff.baseCost.toStringAsFixed(2)} / кг',
      en: 'US\$ ${tariff.baseCost.toStringAsFixed(2)}/kg',
      be: 'ад \$${tariff.baseCost.toStringAsFixed(2)} / кг',
      zh: '\$${tariff.baseCost.toStringAsFixed(2)} / 公斤起',
    );

    final rules = products.rules;
    final requirement = products.needsDescription && rules.legacy
        ? _assemblyDescriptionHint(context, products.tracks)
        : productRequirementText(context, rules);
    return TrainingTarget(
      id: 'assembly.tariff.section',
      child: _CargoPanel(
        inset: true,
        children: [
          TrainingTarget(
            id: 'assembly.tariff',
            child: _CargoModalRow(
              title:
                  tariff?.localizedName(isZh(context)) ??
                  (tariffs.isEmpty
                      ? tr(context, ru: 'Нет доступных тарифов', zh: '暂无可用运价')
                      : tr(context, ru: 'Выбрать тариф', zh: '选择运价')),
              height: 42,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  if (tariff != null && tariff.baseCost > 0)
                    Text(
                      tariffCost(tariff),
                      style: design.text(
                        13,
                        FontWeight.w700,
                        color: design.secondary,
                      ),
                    ),
                  if (tariffs.length > 1)
                    Icon(
                      destination.expanded
                          ? Icons.expand_less
                          : Icons.expand_more,
                      size: 17,
                      color: design.ink,
                    ),
                ],
              ),
              onTap: tariffs.length > 1 && !destination.refreshing
                  ? onToggle
                  : null,
            ),
          ),
          if (tariff?.forwardingPolicy case final policy?) ...[
            const _CargoDivider(),
            _CargoModalRow(
              title: tr(context, ru: 'Получение', zh: '收货方式'),
              description: forwardingText(context, policy),
              danger: !policy.available,
              leading: Icon(
                Icons.local_shipping_outlined,
                color: design.accent,
                size: 20,
              ),
            ),
          ],
          if (requirement.isNotEmpty &&
              (rules.any || products.needsDescription)) ...[
            CargoPerforation(
              background: design.surface,
              height: 10,
              lineInset: 12,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: Text(
                requirement,
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: design.secondary,
                  lineHeight: 17,
                ),
              ),
            ),
          ],
          if (destination.expanded)
            for (final option in tariffs) ...[
              const _CargoDivider(),
              TrainingTarget(
                id: 'assembly.tariff.${option.id}',
                child: _CargoModalRow(
                  title: option.localizedName(isZh(context)),
                  description: [
                    if (option.baseCost > 0) tariffCost(option),
                    if (option.forwardingPolicy case final policy?)
                      forwardingText(context, policy),
                    if (option.productRules.any)
                      productRequirementText(context, option.productRules),
                  ].join(' · '),
                  trailing: Icon(
                    option.id == tariff?.id
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 20,
                    color: option.id == tariff?.id ? design.ink : design.border,
                  ),
                  selected: option.id == tariff?.id,
                  onTap: () => onSelect(option),
                ),
              ),
            ],
        ],
      ),
    );
  }
}
