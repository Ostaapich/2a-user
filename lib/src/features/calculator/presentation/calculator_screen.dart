import 'dart:math' as math;

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/models/cargo_market.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/cargo_market_messages.dart';
import '../../profile/data/profile_provider.dart' show clientProfileProvider;
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../training/presentation/training_target.dart';
import '../../../core/network/api_client.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';
import '../domain/assembly_cost_calculation.dart';
import '../domain/calculator_cargo_places.dart';
import 'calculator_cargo_places_editor.dart';

// ─── Providers ───────────────────────────────────────────────────────────────

final _tariffsProvider = FutureProvider.autoDispose<List<CalculatorTariff>>((
  ref,
) async {
  final apiClient = ref.read(apiClientProvider);
  final clientId = ref.watch(authProvider.select((s) => s.clientId));

  final response = await apiClient.get(
    '/tariffs',
    queryParameters: {
      'activeOnly': 'true',
      if (clientId != null) 'clientId': clientId.toString(),
    },
  );

  final data = response.data as Map<String, dynamic>;
  final list = data['tariffs'] as List? ?? [];
  return list
      .map((e) => CalculatorTariff.fromJson(e as Map<String, dynamic>))
      .toList();
});

final _packagingsProvider =
    FutureProvider.autoDispose<List<CalculatorPackaging>>((ref) async {
      final apiClient = ref.read(apiClientProvider);
      ref.watch(authProvider.select((s) => s.clientId));
      final response = await apiClient.get('/packagings');
      final d = response.data;
      final list = d is List ? d : (d['packagings'] ?? d['data'] ?? []);
      return (list as List)
          .map((e) => CalculatorPackaging.fromJson(e as Map<String, dynamic>))
          .where((p) => p.isActive)
          .toList();
    });

final _unloadingQuoteProvider = FutureProvider.autoDispose
    .family<
      double,
      ({
        int tariffId,
        int? arrivalMarketId,
        double weightKg,
        double volumeM3,
        int placesCount,
        String packagingTypeIds,
      })
    >((ref, request) async {
      ref.watch(authProvider.select((s) => s.clientId));
      var disposed = false;
      ref.onDispose(() => disposed = true);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (disposed) throw StateError('quote request cancelled');

      final apiClient = ref.read(apiClientProvider);
      final response = await apiClient.post(
        '/client/unloading-quote',
        data: {
          'tariffId': request.tariffId,
          if (request.arrivalMarketId != null)
            'arrivalMarketId': request.arrivalMarketId,
          'weightKg': request.weightKg,
          'volumeM3': request.volumeM3,
          'placesCount': request.placesCount,
          'packagingTypeIds': request.packagingTypeIds.isEmpty
              ? const <int>[]
              : request.packagingTypeIds.split(',').map(int.parse).toList(),
        },
      );
      final data = response.data as Map<String, dynamic>;
      final quote = data['data'] as Map<String, dynamic>;
      return (quote['clientCostUsd'] as num).toDouble();
    }, retry: (_, _) => null);

// ─── Screen ──────────────────────────────────────────────────────────────────

class CalculatorScreen extends ConsumerStatefulWidget {
  const CalculatorScreen({super.key});

  @override
  ConsumerState<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends ConsumerState<CalculatorScreen> {
  final GlobalKey _calcFormKey = GlobalKey();
  final GlobalKey _tariffKey = GlobalKey();
  final GlobalKey _packagingKey = GlobalKey();
  final GlobalKey _calcButtonKey = GlobalKey();

  final _scrollController = ScrollController();
  final _weightCtrl = TextEditingController();
  final _volumeCtrl = TextEditingController();
  final _placesCtrl = TextEditingController(text: '1');
  final _totalCtrl = TextEditingController(text: '1');
  final _insuranceAmountCtrl = TextEditingController();

  CalculatorTariff? _selectedTariff;
  int? _explicitMarketId;
  CalculatorPackaging? _selectedPrimaryPackaging;
  final Set<int> _selectedAddonPackagingIds = <int>{};
  AssemblyPlacePreference _placePreference =
      AssemblyPlacePreference.singleIfPossible;
  bool _hasFragileGoods = false;
  bool _hasInsurance = false;
  bool _advancedCargoMode = false;
  CargoPlacesTotals? _cargoPlacesTotals;

  double get _cargoWeightKg => _advancedCargoMode
      ? _cargoPlacesTotals?.weightKg ?? 0
      : double.tryParse(_weightCtrl.text.replaceAll(',', '.')) ?? 0;
  double get _cargoVolumeM3 => _advancedCargoMode
      ? _cargoPlacesTotals?.volumeM3 ?? 0
      : double.tryParse(_volumeCtrl.text.replaceAll(',', '.')) ?? 0;
  int get _cargoPlacesCount => _advancedCargoMode
      ? _cargoPlacesTotals?.placesCount ?? 0
      : int.tryParse(_placesCtrl.text) ?? 0;

  @override
  void dispose() {
    _scrollController.dispose();
    _weightCtrl.dispose();
    _volumeCtrl.dispose();
    _placesCtrl.dispose();
    _totalCtrl.dispose();
    _insuranceAmountCtrl.dispose();
    super.dispose();
  }

  // ── Calculation ────────────────────────────────────────────────────────────

  _CalcResult? _calculate(
    List<CalculatorPackaging> packagings,
    double transshipment,
  ) {
    final tariff = _selectedTariff;
    if (tariff == null) return null;

    final weight = _cargoWeightKg;
    final volume = _cargoVolumeM3;
    final places = _cargoPlacesCount;
    final total = int.tryParse(_totalCtrl.text) ?? 0;
    final insuranceAmount = _insuranceAmount;
    final selectedAddonPackagings = packagings
        .where((p) => _selectedAddonPackagingIds.contains(p.id))
        .toList();
    final selectedPackagings = [
      if (_selectedPrimaryPackaging != null) _selectedPrimaryPackaging!,
      ...selectedAddonPackagings,
    ];
    final calculation = calculateAssemblyCost(
      AssemblyCostInput(
        tariff: tariff,
        photoCoefficients: const [],
        selectedPackagings: selectedPackagings,
        weightKg: weight,
        volumeM3: volume,
        places: places,
        tracksTotal: total,
        tracksWithPhoto: 0,
        unloadingCostUsd: transshipment,
        packagingRemoval: PackagingRemovalOption.none,
        hasInsurance: _hasInsurance,
        insuranceAmountCny: insuranceAmount,
        hasFragileGoods: _hasFragileGoods,
        placePreference: _placePreference,
      ),
    );
    if (calculation == null) return null;

    return _CalcResult(
      tariffName: tariff.name,
      pricePerKg: calculation.clientPrice,
      weight: weight,
      volume: volume,
      places: places,
      tracksTotal: total,
      shipping: calculation.shippingCost,
      transshipment: transshipment,
      packagingCost: calculation.packagingCost,
      packagingNames: selectedPackagings.map((p) => p.name).toList(),
      packagingBaseCost: calculation.packagingBaseCost,
      packagingTariffSurcharge: calculation.packagingTariffSurcharge,
      hasSeparateDensitySurcharge: tariff.isDensity,
      insuranceAmountCny: insuranceAmount,
      insuranceBaseUsd: calculation.insuranceBaseUsd,
      insuranceCost: calculation.insuranceCost,
      hasInsurance: _hasInsurance,
      hasFragileGoods: _hasFragileGoods,
      placePreference: _placePreference,
      packagingRemoval: PackagingRemovalOption.none,
      removalPriceApplied: calculation.removalPriceApplied,
      total: calculation.total,
      priceUnit: calculation.priceUnit,
    );
  }

  bool _resultVisible = false;
  bool _editAfterError = false;
  bool _formHasFocus = false;
  final _viewportKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_measureResult);
  }

  void _measureResult() {
    if (!mounted) return;
    final viewport = _viewportKey.currentContext?.findRenderObject();
    final card = _calcButtonKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox ||
        card is! RenderBox ||
        !viewport.hasSize ||
        !card.hasSize) {
      return;
    }
    final rect =
        card.localToGlobal(Offset.zero, ancestor: viewport) & card.size;
    final headerCenter = rect.top + 39;
    final visible =
        headerCenter > 0 && headerCenter < viewport.size.height - 16;
    if (visible != _resultVisible) setState(() => _resultVisible = visible);
  }

  Future<void> _showTariff(List<CalculatorTariff> tariffs) async {
    final id = await showCargoProfileSheet<int>(
      context,
      (context) => CargoProfileSheet(
        title: tr(context, ru: 'Тариф доставки', zh: '运输运价'),
        child: CargoProfileCard(
          children: [
            for (final (index, tariff) in tariffs.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              _ChoiceRow(
                title: tariff.name,
                detail: _tariffDescription(context, tariff),
                selected: tariff.id == _selectedTariff?.id,
                onTap: () => Navigator.of(context).pop(tariff.id),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted || id == null) return;
    setState(
      () => _selectedTariff = tariffs.firstWhere((tariff) => tariff.id == id),
    );
  }

  CargoMarket? _arrivalMarket(CalculatorTariff? tariff) {
    final options = tariff?.arrivalMarkets;
    if (options == null || options.isEmpty) return null;
    if (options.length == 1) return options.single;
    final manual = options.where((m) => m.id == _explicitMarketId).firstOrNull;
    if (manual != null) return manual;
    final clientId = ref.watch(authProvider.select((s) => s.clientId));
    final profile = ref.watch(clientProfileProvider).value;
    if (profile == null || profile.id != clientId) return null;
    return profile.preferredArrivalMarket(
      options,
      tariff?.defaultArrivalMarketId,
    );
  }

  Widget _marketRow(List<CargoMarket> options, CargoMarket? market) {
    String name(CargoMarket m) =>
        tr(context, ru: m.name, zh: m.nameZh ?? m.name);
    final label = tr(context, ru: 'Рынок прибытия', zh: '到货市场');
    if (options.isEmpty) {
      return HelpStateCard(
        title: tr(context, ru: 'Нет доступных рынков прибытия', zh: '暂无可选到货市场'),
        message: tr(
          context,
          ru: 'Выберите другой тариф или обновите список.',
          zh: '请选择其他运价或刷新列表。',
        ),
        onRetry: () => ref.invalidate(_tariffsProvider),
      );
    }
    return CargoProfileRow(
      key: const ValueKey('calculator.market'),
      icon: 'trackFilterWarehouse',
      title: market == null
          ? tr(context, ru: 'Выберите рынок прибытия', zh: '请选择到货市场')
          : name(market),
      subtitle: market == null ? null : label,
      onTap: options.length == 1
          ? null
          : () async {
              final id = await showCargoProfileSheet<int>(
                context,
                (sheetContext) => CargoProfileSheet(
                  title: label,
                  child: CargoProfileCard(
                    children: [
                      for (final (index, option) in options.indexed) ...[
                        if (index > 0) const CargoProfileDivider(),
                        _ChoiceRow(
                          title: name(option),
                          selected: option.id == market?.id,
                          onTap: () =>
                              Navigator.of(sheetContext).pop(option.id),
                        ),
                      ],
                    ],
                  ),
                ),
              );
              if (!mounted || id == null) return;
              setState(() => _explicitMarketId = id);
            },
    );
  }

  Future<void> _showPrimary(List<CalculatorPackaging> options) async {
    final id = await showCargoProfileSheet<int>(
      context,
      (context) => CargoProfileSheet(
        title: tr(context, ru: 'Основная упаковка', zh: '主要包装'),
        child: CargoProfileCard(
          children: [
            for (final (index, item) in options.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              _ChoiceRow(
                title: item.name,
                detail: _packagingDescription(context, item),
                selected: _selectedPrimaryPackaging?.id == item.id,
                onTap: () => Navigator.of(context).pop(item.id),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted || id == null) return;
    setState(
      () => _selectedPrimaryPackaging = options.firstWhere(
        (item) => item.id == id,
      ),
    );
  }

  Future<void> _showAddons(List<CalculatorPackaging> options) async {
    final selected = {..._selectedAddonPackagingIds};
    final ids = await showCargoProfileSheet<Set<int>>(
      context,
      (context) => StatefulBuilder(
        builder: (context, setSheetState) {
          final design = CargoDesign(context);
          return CargoProfileSheet(
            title: tr(context, ru: 'Дополнительная защита', zh: '额外防护'),
            footer: FilledButton(
              style: design.filled(height: 52),
              onPressed: () => Navigator.of(context).pop(Set<int>.of(selected)),
              child: Text(tr(context, ru: 'Применить', zh: '应用')),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Можно выбрать несколько вариантов.',
                    zh: '可以选择多个选项。',
                  ),
                  style: design.text(
                    14,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 19,
                  ),
                ),
                CargoProfileCard(
                  children: [
                    _ChoiceRow(
                      title: tr(
                        context,
                        ru: 'Без дополнительной защиты',
                        zh: '无需额外防护',
                      ),
                      selected: selected.isEmpty,
                      clearsSelection: true,
                      onTap: () => setSheetState(selected.clear),
                    ),
                    for (final item in options) ...[
                      const CargoProfileDivider(),
                      _ChoiceRow(
                        title: item.name,
                        detail: _packagingDescription(context, item),
                        selected: selected.contains(item.id),
                        multiple: true,
                        onTap: () => setSheetState(() {
                          if (!selected.add(item.id)) selected.remove(item.id);
                        }),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || ids == null) return;
    setState(
      () => _selectedAddonPackagingIds
        ..clear()
        ..addAll(ids),
    );
  }

  Widget _cargoFields() {
    String text(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final weight = TrainingTarget(
      id: 'calculator.weight',
      child: TrainingTarget(
        id: _cargoWeightKg > 0
            ? 'calculator.valid.weight'
            : 'calculator.missing.weight',
        child: _NumberField(
          controller: _weightCtrl,
          label: text('Вес, кг', '重量，公斤'),
          decimal: true,
          onChanged: () => setState(() {}),
        ),
      ),
    );
    final volume = TrainingTarget(
      id: 'calculator.volume',
      child: TrainingTarget(
        id: _cargoVolumeM3 > 0
            ? 'calculator.valid.volume'
            : 'calculator.missing.volume',
        child: _NumberField(
          controller: _volumeCtrl,
          label: text('Объём, м³', '体积，m³'),
          decimal: true,
          onChanged: () => setState(() {}),
        ),
      ),
    );
    final places = TrainingTarget(
      id: _cargoPlacesCount > 0
          ? 'calculator.valid.places'
          : 'calculator.missing.places',
      child: _NumberField(
        controller: _placesCtrl,
        label: text('Мест для расчёта', '计算件数'),
        onChanged: () => setState(() {}),
      ),
    );
    final tracks = TrainingTarget(
      id: _totalCtrl.text.isEmpty
          ? 'calculator.missing.tracks'
          : 'calculator.tracks',
      child: _NumberField(
        controller: _totalCtrl,
        label: _advancedCargoMode
            ? text('Треков всего', '运单总数')
            : text('Треков', '运单数'),
        onChanged: () => setState(() {}),
      ),
    );
    final toggle = _CalculatorSwitch(
      key: const ValueKey('calculator.advanced-mode'),
      title: text('Расчёт по каждому месту', '按件计算'),
      subtitle: _advancedCargoMode
          ? text('Вес и размеры каждой коробки', '每个箱子的重量与尺寸')
          : text('Введите вес и размеры каждой коробки', '输入每个箱子的重量与尺寸'),
      value: _advancedCargoMode,
      onChanged: (value) {
        FocusManager.instance.primaryFocus?.unfocus();
        setState(() => _advancedCargoMode = value);
      },
    );
    return Column(
      key: _calcFormKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 13,
      children: [
        _SectionTitle(text('Груз', '货物')),
        if (_advancedCargoMode)
          CargoProfileCard(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: toggle,
              ),
            ],
          ),
        Stack(
          key: const ValueKey('calculator.cargo-modes'),
          fit: StackFit.passthrough,
          children: [
            Offstage(
              key: const ValueKey('calculator.standard-fields'),
              offstage: _advancedCargoMode,
              child: CargoProfileCard(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      spacing: 11,
                      children: [
                        _FieldPair(weight, volume),
                        _FieldPair(places, tracks),
                        const CargoProfileDivider(),
                        if (!_advancedCargoMode) toggle,
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Offstage(
              key: const ValueKey('calculator.place-fields'),
              offstage: !_advancedCargoMode,
              child: CalculatorCargoPlacesEditor(
                onChanged: (totals) =>
                    setState(() => _cargoPlacesTotals = totals),
              ),
            ),
          ],
        ),
        if (_advancedCargoMode) ...[
          CargoProfileCard(
            children: [
              KeyedSubtree(
                key: const ValueKey('calculator.cargo-totals'),
                child: Column(
                  children: [
                    _CalculatorDatum(
                      text('Количество мест', '件数'),
                      '$_cargoPlacesCount',
                    ),
                    const CargoProfileDivider(),
                    _CalculatorDatum(
                      text('Общий вес', '总重量'),
                      '${_number(context, _cargoWeightKg)} ${text('кг', 'kg')}',
                    ),
                    const CargoProfileDivider(),
                    _CalculatorDatum(
                      text('Общий объём', '总体积'),
                      '${_number(context, _cargoVolumeM3, 4)} ${text('м³', 'm³')}',
                    ),
                  ],
                ),
              ),
            ],
          ),
          CargoProfileCard(
            children: [
              Padding(padding: const EdgeInsets.all(12), child: tracks),
            ],
          ),
        ],
      ],
    );
  }

  Widget _placePreferenceCard() {
    final design = CargoDesign(context);
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Text(
            tr(context, ru: 'Пожелание по местам', zh: '包装件数偏好'),
            style: design.text(16, FontWeight.w800, lineHeight: 21),
          ),
        ),
        for (final option in AssemblyPlacePreference.values) ...[
          const CargoProfileDivider(),
          _ChoiceRow(
            title: option == AssemblyPlacePreference.singleIfPossible
                ? tr(context, ru: 'По возможности в одно место', zh: '尽可能合为一件')
                : tr(
                    context,
                    ru: 'Можно разделить на несколько мест',
                    zh: '可分为多件',
                  ),
            selected: _placePreference == option,
            onTap: () => setState(() => _placePreference = option),
          ),
        ],
      ],
    );
  }

  Widget _packagingCard(AsyncValue<List<CalculatorPackaging>> state) {
    String text(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final options = state.hasError ? null : state.value;
    if (options == null) {
      return HelpStateCard(
        title: state.hasError
            ? text('Не удалось загрузить упаковку', '无法加载包装选项')
            : text('Загружаем упаковку', '正在加载包装选项'),
        loading: !state.hasError,
        onRetry: state.hasError
            ? () => ref.invalidate(_packagingsProvider)
            : null,
      );
    }
    final primary = options.where((item) => item.isPrimary).toList();
    final addons = options.where((item) => item.isAddon).toList();
    final selected = _selectedPrimaryPackaging;
    final addonNames = addons
        .where((item) => _selectedAddonPackagingIds.contains(item.id))
        .map((item) => item.name)
        .join(', ');
    return CargoProfileCard(
      children: [
        if (_selectedTariff != null) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _CalculatorSwitch(
              title: text('Хрупкий груз', '易碎货物'),
              subtitle: text('Учитывается при подборе упаковки.', '选择包装时会考虑。'),
              value: _hasFragileGoods,
              onChanged: (value) => setState(() => _hasFragileGoods = value),
            ),
          ),
          const CargoProfileDivider(),
        ],
        TrainingTarget(
          id: selected == null && primary.isNotEmpty
              ? 'calculator.missing.packaging'
              : 'calculator.packaging',
          child: CargoProfileRow(
            icon: 'helpBox',
            title: selected?.name ?? text('Основная упаковка', '主要包装'),
            subtitle: selected != null
                ? '${text('Основная упаковка', '主要包装')} · ${_packagingDescription(context, selected)}'
                : primary.isEmpty
                ? text('Нет доступных вариантов', '暂无可用选项')
                : text('Выбрать вариант', '选择包装'),
            onTap: primary.isEmpty ? null : () => _showPrimary(primary),
          ),
        ),
        const CargoProfileDivider(),
        CargoProfileRow(
          icon: 'helpLayers',
          title: text('Дополнительная защита', '额外防护'),
          subtitle: addonNames.isNotEmpty
              ? addonNames
              : selected != null
              ? text('Без дополнительной защиты', '无需额外防护')
              : text('По необходимости', '可按需选择'),
          onTap: addons.isEmpty ? null : () => _showAddons(addons),
        ),
      ],
    );
  }

  Widget _insuranceCard() {
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: _CalculatorSwitch(
            key: const ValueKey('calculator.insurance-switch'),
            title: tr(context, ru: 'Застраховать груз', zh: '为货物投保'),
            subtitle: tr(
              context,
              ru: '${_number(context, defaultClientInsurancePercent)}% от стоимости товаров',
              en: '${_number(context, defaultClientInsurancePercent)}% value of goods',
              be: '${_number(context, defaultClientInsurancePercent)}% ад кошту тавараў',
              zh: '按商品价值的 ${_number(context, defaultClientInsurancePercent)}% 计算',
            ),
            value: _hasInsurance,
            onChanged: (value) => setState(() => _hasInsurance = value),
          ),
        ),
        if (_hasInsurance) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: TrainingTarget(
              id: _insuranceAmount > 0 && _insuranceAmount.isFinite
                  ? 'calculator.insurance'
                  : 'calculator.missing.insurance',
              child: _NumberField(
                controller: _insuranceAmountCtrl,
                label: tr(
                  context,
                  ru: 'Стоимость товаров, CNY',
                  zh: '商品价值，人民币',
                ),
                decimal: true,
                onChanged: () => setState(() {}),
              ),
            ),
          ),
        ],
      ],
    );
  }

  double get _insuranceAmount =>
      double.tryParse(_insuranceAmountCtrl.text.replaceAll(',', '.')) ?? 0;

  @override
  Widget build(BuildContext context) {
    final rates = ref.watch(_tariffsProvider);
    final packaging = ref.watch(_packagingsProvider);
    final options = rates.hasError
        ? const <CalculatorTariff>[]
        : rates.value ?? const <CalculatorTariff>[];
    if (rates.hasValue && !rates.isLoading && !rates.hasError) {
      _selectedTariff =
          options.where((t) => t.id == _selectedTariff?.id).firstOrNull ??
          options.singleOrNull;
      if (_selectedTariff?.arrivalMarkets?.any(
            (m) => m.id == _explicitMarketId,
          ) !=
          true) {
        _explicitMarketId = null;
      }
    }
    final tariff = _selectedTariff;
    final market = _arrivalMarket(tariff);
    final marketReady = tariff?.arrivalMarkets == null || market != null;
    final disabled =
        tariff?.disabledPackagingByMarket[market?.id] ?? const <int>{};
    final allowed = packaging.whenData(
      (items) => items.where((item) => !disabled.contains(item.id)).toList(),
    );
    final materials = allowed.value ?? const <CalculatorPackaging>[];
    final primary = materials.where((item) => item.isPrimary).toList();
    if (allowed.hasValue && !allowed.isLoading && !allowed.hasError) {
      _selectedPrimaryPackaging =
          primary
              .where((p) => p.id == _selectedPrimaryPackaging?.id)
              .firstOrNull ??
          primary.singleOrNull;
      _selectedAddonPackagingIds.retainAll(
        materials.where((p) => p.isAddon).map((p) => p.id),
      );
    }

    final weight = _cargoWeightKg;
    final volume = _cargoVolumeM3;
    final places = _cargoPlacesCount;
    final ids = <int>{
      if (_selectedPrimaryPackaging case final item?) item.id,
      ..._selectedAddonPackagingIds,
    }.toList()..sort();
    final canQuote =
        weight > 0 &&
        places > 0 &&
        marketReady &&
        !rates.hasError &&
        !rates.isLoading &&
        !allowed.hasError &&
        !allowed.isLoading &&
        (_selectedPrimaryPackaging != null ||
            (tariff?.arrivalMarkets == null && primary.isEmpty));
    final request = tariff == null || !canQuote
        ? null
        : _unloadingQuoteProvider((
            tariffId: tariff.id,
            arrivalMarketId: market?.id,
            weightKg: weight,
            volumeM3: volume,
            placesCount: places,
            packagingTypeIds: ids.join(','),
          ));
    final quote = request == null ? null : ref.watch(request);
    final result =
        quote != null && quote.hasValue && !quote.hasError && !quote.isLoading
        ? _calculate(materials, quote.requireValue)
        : null;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final errorBody = switch (quote?.error) {
      DioException(:final response) => response?.data,
      _ => null,
    };
    final marketError = errorBody is Map
        ? cargoMarketMessage(context, errorBody['code']?.toString())
        : null;
    final error =
        quote?.hasError == true && (volume > 0 || marketError != null);
    final errorMessage =
        marketError ??
        (error
            ? ErrorUtils.getErrorInfo(quote?.error).getMessage(context)
            : null);
    final showSummaryError =
        error &&
        marketError == null &&
        !_editAfterError &&
        !_formHasFocus &&
        keyboard == 0;
    void retryQuote() {
      if (marketError != null) {
        ref.invalidate(_tariffsProvider);
        ref.invalidate(_packagingsProvider);
      }
      if (request != null) ref.invalidate(request);
    }

    String text(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final design = CargoDesign(context);
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 13,
      children: [
        if (!_advancedCargoMode) _SectionTitle(text('Тариф', '运价')),
        KeyedSubtree(
          key: _tariffKey,
          child: options.isEmpty
              ? HelpStateCard(
                  title: rates.hasError
                      ? text('Не удалось загрузить тарифы', '无法加载运价')
                      : rates.isLoading
                      ? text('Загружаем тарифы', '正在加载运价')
                      : text('Тарифы не настроены', '尚未设置运价'),
                  loading: rates.isLoading && !rates.hasError,
                  onRetry: rates.hasError
                      ? () => ref.invalidate(_tariffsProvider)
                      : null,
                )
              : CargoProfileCard(
                  children: [
                    TrainingTarget(
                      id: 'calculator.tariff',
                      child: CargoProfileRow(
                        icon: 'profileDelivery',
                        title: tariff?.name ?? text('Выбрать тариф', '选择运价'),
                        subtitle: tariff == null
                            ? null
                            : result == null
                            ? _tariffDescription(context, tariff)
                            : result.priceUnit == 'м³'
                            ? '${_usd(context, result.pricePerKg)} / ${text('м³', 'm³')}'
                            : tr(
                                context,
                                ru: '${_usd(context, result.pricePerKg)} за кг для этого веса',
                                en: '${_usd(context, result.pricePerKg)} per kg for this weight',
                                be: '${_usd(context, result.pricePerKg)} за кг для гэтай вагі',
                                zh: '当前重量 ${_usd(context, result.pricePerKg)} / kg',
                              ),
                        onTap: () => _showTariff(options),
                      ),
                    ),
                    if (tariff?.arrivalMarkets case final markets?) ...[
                      const CargoProfileDivider(),
                      _marketRow(markets, market),
                    ],
                  ],
                ),
        ),
        _cargoFields(),
        if (tariff != null) _placePreferenceCard(),
        _SectionTitle(text('Упаковка', '包装')),
        KeyedSubtree(key: _packagingKey, child: _packagingCard(allowed)),
        if (tariff != null) ...[
          _SectionTitle(text('Страховка', '保险')),
          _insuranceCard(),
        ],
      ],
    );
    final form = Focus(
      canRequestFocus: false,
      onFocusChange: (focused) {
        if (mounted) setState(() => _formHasFocus = focused);
      },
      child: fields,
    );
    final resultContent = KeyedSubtree(
      key: _calcButtonKey,
      child: result == null
          ? HelpStateCard(
              icon: 'helpStateCalculator',
              title: error
                  ? text('Не удалось рассчитать разгрузку', '无法计算卸货费用')
                  : quote?.isLoading == true
                  ? text('Считаем разгрузку', '正在计算卸货费用')
                  : text('Соберём расчёт здесь', '费用将在此显示'),
              message:
                  errorMessage ??
                  (!marketReady
                      ? text(
                          'Выберите рынок прибытия для расчёта разгрузки.',
                          '请选择到货市场以计算卸货费用。',
                        )
                      : market != null && primary.isEmpty && allowed.hasValue
                      ? text(
                          'Для этого рынка нет доступной упаковки. Выберите другой рынок или тариф.',
                          '此市场暂无可用包装，请选择其他市场或运价。',
                        )
                      : quote?.isLoading == true
                      ? null
                      : text(
                          'Укажите тариф, основную упаковку, вес, объём и число треков.',
                          '请选择运价和主要包装，并输入重量、体积和运单数量。',
                        )),
              loading: quote?.isLoading == true && !error,
              onRetry: error ? retryQuote : null,
            )
          : _ResultCard(result: result),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureResult());
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 932;
        final sticky =
            !wide && result != null && !_resultVisible && keyboard == 0;
        final pagePadding = cargoProfilePagePadding(context);
        return Stack(
          key: _viewportKey,
          children: [
            ListView(
              controller: _scrollController,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: pagePadding.copyWith(
                bottom: pagePadding.bottom + (sticky ? 72 : 0),
              ),
              children: [
                HelpPageHeader(text('Калькулятор доставки', '运费计算器')),
                const SizedBox(height: 13),
                Offstage(
                  offstage: showSummaryError,
                  child: wide
                      ? Row(
                          spacing: 16,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 11, child: form),
                            Expanded(flex: 9, child: resultContent),
                          ],
                        )
                      : Column(
                          spacing: 13,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [form, resultContent],
                        ),
                ),
                if (showSummaryError) ...[
                  const SizedBox(height: 4),
                  CargoProfileCard(
                    children: [
                      InkWell(
                        onTap: () => setState(() => _editAfterError = true),
                        child: _CalculatorDatum(
                          text('Тариф', '运价'),
                          tariff?.name ?? '',
                        ),
                      ),
                      const CargoProfileDivider(),
                      _CalculatorDatum(
                        text('Вес', '重量'),
                        '${_number(context, weight)} ${text('кг', 'kg')}',
                      ),
                      const CargoProfileDivider(),
                      _CalculatorDatum(text('Мест', '件数'), '$places'),
                      const CargoProfileDivider(),
                      _CalculatorDatum(
                        text('Объём', '体积'),
                        '${_number(context, volume, 4)} ${text('м³', 'm³')}',
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  HelpStateCard(
                    title: text('Не удалось рассчитать разгрузку', '无法计算卸货费用'),
                    message: errorMessage,
                    onRetry: retryQuote,
                  ),
                ] else ...[
                  const SizedBox(height: 13),
                  Text(
                    text(
                      'Фотоотчёты оплачиваются отдельно по цене, подтверждённой при запросе.',
                      '拍照报告按申请时确认的价格另行收费。',
                    ),
                    style: design.text(
                      13,
                      FontWeight.w600,
                      color: design.secondary,
                      lineHeight: 18,
                    ),
                  ),
                ],
              ],
            ),
            if (sticky)
              Positioned(
                left: 16,
                right: 16,
                bottom: math.max(15, MediaQuery.paddingOf(context).bottom),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1C000000),
                        blurRadius: 10,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: CargoProfileCard(
                    children: [
                      ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 64),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 11,
                          ),
                          child: Row(
                            spacing: 10,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 2,
                                  children: [
                                    Text(
                                      text('Предварительно', '预估金额'),
                                      style: design.text(
                                        12,
                                        FontWeight.w700,
                                        color: design.secondary,
                                        lineHeight: 16,
                                      ),
                                    ),
                                    Text(
                                      _usd(context, result.total),
                                      style: design.text(
                                        20,
                                        FontWeight.w800,
                                        lineHeight: 24,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton(
                                style: design
                                    .filled(radius: 10, height: 42)
                                    .copyWith(
                                      minimumSize: const WidgetStatePropertyAll(
                                        Size(84, 42),
                                      ),
                                      padding: const WidgetStatePropertyAll(
                                        EdgeInsets.symmetric(
                                          horizontal: 11,
                                          vertical: 6,
                                        ),
                                      ),
                                      textStyle: WidgetStatePropertyAll(
                                        design.text(
                                          13,
                                          FontWeight.w800,
                                          lineHeight: 18,
                                        ),
                                      ),
                                    ),
                                onPressed: () async {
                                  if (_calcButtonKey.currentContext
                                      case final target?) {
                                    await Scrollable.ensureVisible(
                                      target,
                                      alignment: .14,
                                      duration: const Duration(
                                        milliseconds: 260,
                                      ),
                                    );
                                    if (mounted) _measureResult();
                                  }
                                },
                                child: Text(text('К расчёту', '查看明细')),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (result == null)
              ScrollToTopButton(controller: _scrollController),
          ],
        );
      },
    );
  }
}

class _CalcResult {
  final String tariffName;
  final double pricePerKg;
  final double weight;
  final double volume;
  final int places;
  final int tracksTotal;
  final double shipping;
  final double transshipment;
  final double packagingCost;
  final List<String> packagingNames;
  final double packagingBaseCost;
  final double packagingTariffSurcharge;
  final bool hasSeparateDensitySurcharge;
  final double insuranceAmountCny;
  final double insuranceBaseUsd;
  final double insuranceCost;
  final bool hasInsurance;
  final bool hasFragileGoods;
  final AssemblyPlacePreference placePreference;
  final PackagingRemovalOption packagingRemoval;
  final bool removalPriceApplied;
  final double total;
  final String priceUnit;

  const _CalcResult({
    required this.tariffName,
    required this.pricePerKg,
    required this.weight,
    required this.volume,
    required this.places,
    required this.tracksTotal,
    required this.shipping,
    required this.transshipment,
    required this.packagingCost,
    required this.packagingNames,
    required this.packagingBaseCost,
    required this.packagingTariffSurcharge,
    required this.hasSeparateDensitySurcharge,
    required this.insuranceAmountCny,
    required this.insuranceBaseUsd,
    required this.insuranceCost,
    required this.hasInsurance,
    required this.hasFragileGoods,
    required this.placePreference,
    required this.packagingRemoval,
    required this.removalPriceApplied,
    required this.total,
    this.priceUnit = 'кг',
  });
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});
  final _CalcResult result;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String text(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final weight = '${_number(context, result.weight)} ${text('кг', 'kg')}';
    final unit = result.priceUnit == 'м³' ? text('м³', 'm³') : text('кг', 'kg');
    final basis = result.priceUnit == 'м³'
        ? '${_number(context, result.volume, 4)} $unit'
        : weight;
    final placeLabel = text(_placeLabel(result.places), '${result.places} 件');
    final basisPrice = '${_usd(context, result.pricePerKg)} / $unit';
    final separateSurcharge =
        result.hasSeparateDensitySurcharge &&
        result.packagingTariffSurcharge > 0;
    final rows = [
      (
        text('Доставка', '运输费'),
        result.shipping -
            (separateSurcharge
                ? result.weight * result.packagingTariffSurcharge
                : 0),
        '$basis × $basisPrice',
      ),
      if (separateSurcharge)
        (
          text('Надбавка за упаковку к доставке', '包装运费附加费'),
          result.weight * result.packagingTariffSurcharge,
          '$weight × ${_usd(context, result.packagingTariffSurcharge)} / ${text('кг', 'kg')}',
        ),
      (text('Разгрузка', '卸货费'), result.transshipment, ''),
      if (result.packagingCost > 0)
        (
          text('Упаковка', '包装'),
          result.packagingCost,
          '$placeLabel × ${_usd(context, result.packagingBaseCost)} · ${result.packagingNames.join(', ')}',
        ),
      if (result.hasInsurance)
        (
          text('Страховка', '保险'),
          result.insuranceCost,
          '${_usd(context, result.insuranceBaseUsd)} × ${_number(context, defaultClientInsurancePercent)}%',
        ),
    ];
    return Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: design.border),
      ),
      borderOnForeground: false,
      clipBehavior: Clip.none,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: ColoredBox(
              color: helpInset(design),
              child: IntrinsicHeight(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 78),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        flex: 275,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 3,
                            children: [
                              Text(
                                text('Предварительный расчёт', '费用预估'),
                                style: design.text(
                                  15,
                                  FontWeight.w800,
                                  lineHeight: 21,
                                ),
                              ),
                              Text(
                                '$weight · $placeLabel',
                                style: design.text(
                                  13,
                                  FontWeight.w600,
                                  lineHeight: 18,
                                  color: design.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 133,
                        child: Container(
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: design.accent,
                            borderRadius: const BorderRadius.only(
                              bottomLeft: Radius.circular(16),
                            ),
                          ),
                          child: TrainingTarget(
                            id: 'calculator.result',
                            child: Text(
                              _usd(context, result.total),
                              textAlign: TextAlign.center,
                              style: design.text(
                                24,
                                FontWeight.w800,
                                color: design.onAccent,
                                lineHeight: 31,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          CargoPerforation(
            background: design.background,
            height: 10,
            lineInset: 12,
            strokeWidth: 1,
          ),
          for (final (index, (label, amount, detail)) in rows.indexed) ...[
            if (index > 0) const CargoProfileDivider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          label,
                          style: design.text(
                            14,
                            FontWeight.w700,
                            lineHeight: 19,
                          ),
                        ),
                        if (detail.isNotEmpty)
                          Text(
                            detail,
                            style: design.text(
                              13,
                              FontWeight.w600,
                              color: design.secondary,
                              lineHeight: 18,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    _usd(context, amount),
                    style: design.text(14, FontWeight.w800, lineHeight: 19),
                  ),
                ],
              ),
            ),
          ],
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(16),
            ),
            child: ColoredBox(
              color: helpInset(design),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  text(
                    'Склад уточнит сумму после взвешивания и измерения груза.',
                    '仓库称重和测量货物后将确认金额。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalculatorDatum extends StatelessWidget {
  const _CalculatorDatum(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      child: Row(
        spacing: 9,
        children: [
          Expanded(
            child: Text(
              label,
              style: design.text(14, FontWeight.w700, lineHeight: 19),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: design.text(14, FontWeight.w800, lineHeight: 19),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: CargoDesign(context).text(19, FontWeight.w800, lineHeight: 24),
  );
}

class _CalculatorSwitch extends StatelessWidget {
  const _CalculatorSwitch({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Semantics(
      label: title,
      enabled: true,
      toggled: value,
      onTap: () => onChanged(!value),
      child: ExcludeSemantics(
        child: InkWell(
          onTap: () => onChanged(!value),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 61),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                spacing: 9,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [
                        Text(
                          title,
                          style: design.text(
                            14,
                            FontWeight.w700,
                            lineHeight: 19,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: design.text(
                            12,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 17,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 42,
                    height: 25,
                    padding: const EdgeInsets.all(2),
                    alignment: value
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: value ? design.accent : design.muted,
                      border: Border.all(
                        color: value ? Colors.transparent : design.border,
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Container(
                      width: 19,
                      height: 19,
                      decoration: BoxDecoration(
                        color: value ? Colors.white : design.surface,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.selected,
    required this.onTap,
    this.detail,
    this.multiple = false,
    this.clearsSelection = false,
  });

  final String title;
  final String? detail;
  final bool selected;
  final bool multiple;
  final bool clearsSelection;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final highlight = selected && !multiple && !clearsSelection;
    final rowHeight = clearsSelection
        ? 45.0
        : detail == null
        ? 44.0
        : multiple
        ? 60.0
        : 61.0;
    final size = multiple ? 19.0 : 20.0;
    return Semantics(
      selected: selected,
      button: true,
      child: Ink(
        color: highlight ? helpInset(design) : null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: rowHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: multiple ? 2 : 3,
                      children: [
                        Text(
                          title,
                          style: design.text(
                            multiple ? 15 : 14,
                            multiple || clearsSelection
                                ? FontWeight.w800
                                : FontWeight.w700,
                            lineHeight: 19,
                          ),
                        ),
                        if (detail != null)
                          Text(
                            detail!,
                            style: design.text(
                              multiple ? 13 : 12,
                              FontWeight.w600,
                              lineHeight: 17,
                              color: design.secondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (clearsSelection)
                    CargoIcon('helpMinus', width: 17, color: design.ink)
                  else
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        color: selected ? design.accent : design.surface,
                        border: Border.all(
                          color: selected ? design.accent : design.border,
                        ),
                        borderRadius: BorderRadius.circular(multiple ? 5 : 10),
                      ),
                      child: selected
                          ? Center(
                              child: CargoIcon(
                                'helpChoiceCheck',
                                width: multiple ? 14 : 15,
                                color: design.onAccent,
                              ),
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldPair extends StatelessWidget {
  const _FieldPair(this.first, this.second);
  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Expanded(child: first),
      Expanded(child: second),
    ],
  );
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.onChanged,
    this.decimal = false,
  });
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  final bool decimal;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 5,
      children: [
        Text(label, style: design.text(13, FontWeight.w700, lineHeight: 17)),
        AppOutlinedInputFrame(
          radius: 11,
          height: MediaQuery.textScalerOf(context).scale(15) <= 18 ? 48 : null,
          compact: false,
          fillColor: design.surface,
          borderColor: design.border,
          focusedBorderColor: design.accent,
          builder: (context, focusNode) => Semantics(
            label: label,
            child: TextFormField(
              focusNode: focusNode,
              controller: controller,
              keyboardType: decimal
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  decimal ? RegExp(r'[\d.,]') : RegExp(r'\d'),
                ),
              ],
              onChanged: (_) => onChanged(),
              style: design.text(15, FontWeight.w700, lineHeight: 20),
              decoration: InputDecoration(
                filled: false,
                hintText: '0',
                hintStyle: design.text(
                  15,
                  FontWeight.w600,
                  color: design.secondary,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 13,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _tariffDescription(BuildContext context, CalculatorTariff tariff) {
  if (tariff.isDensity) {
    return tr(context, ru: 'Ставка за кг или м³', zh: '按公斤或立方米计费');
  }
  final rates = [
    tariff.baseCost,
    ...tariff.weightTiers.map((tier) => tier.pricePerKg),
  ].where((rate) => rate > 0).toList()..sort();
  final rate = _usd(context, rates.firstOrNull ?? tariff.baseCost);
  return tr(
    context,
    ru: 'По весу · от $rate за кг',
    en: 'by weight · $rate per kg',
    be: 'Па вазе · ад $rate за кг',
    zh: '按重量 · $rate / kg 起',
  );
}

String _packagingDescription(BuildContext context, CalculatorPackaging item) {
  final unit = item.unitLabel == 'место'
      ? tr(context, ru: 'за место', zh: '每件')
      : '/ ${item.unitLabel}';
  final price = '${_usd(context, item.baseCost)} $unit';
  return item.suitableForFragileGoods
      ? '$price · ${tr(context, ru: 'для хрупких товаров', zh: '适合易碎品')}'
      : price;
}

String _usd(BuildContext context, double amount) =>
    '\$${NumberFormat.decimalPatternDigits(locale: AppCopy.languageOf(context), decimalDigits: 2).format(amount)}';

String _number(BuildContext context, double amount, [int maxDigits = 2]) =>
    NumberFormat(
      '0.${'#' * maxDigits}',
      AppCopy.languageOf(context),
    ).format(amount);

String _placeLabel(int count) {
  if (count % 100 >= 11 && count % 100 <= 14) return '$count мест';
  return switch (count % 10) {
    1 => '$count место',
    2 || 3 || 4 => '$count места',
    _ => '$count мест',
  };
}
