import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../training/presentation/training_target.dart';
import '../data/tariffs_provider.dart';
import '../../tracks/presentation/product_requirement_text.dart';
import '../../tracks/presentation/forwarding_text.dart';

class TariffsScreen extends ConsumerStatefulWidget {
  const TariffsScreen({super.key});

  @override
  ConsumerState<TariffsScreen> createState() => _TariffsScreenState();
}

class _TariffsScreenState extends ConsumerState<TariffsScreen> {
  final _scroll = ScrollController();
  final _deliveryKey = GlobalKey();
  final _rangesKey = GlobalKey();
  final _packagingKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(userTariffsProvider);
    final data = state.value;
    final design = CargoDesign(context);
    final delivery = data?.deliveryTariffs ?? const <UserDeliveryTariff>[];
    final packaging = data?.packagingTypes ?? const <UserPackagingType>[];
    final photos = data?.photoReportOptions;
    final hasDensity = delivery.any((tariff) => tariff.isDensityBased);
    final empty = delivery.isEmpty && packaging.isEmpty && photos == null;

    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final cta = FilledButton(
      onPressed: () => context.push('/calculator'),
      style: design
          .filled(height: 52)
          .copyWith(
            textStyle: WidgetStatePropertyAll(
              design.text(15, FontWeight.w800, lineHeight: 20),
            ),
          ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          CargoIcon('helpStateCalculator', width: 18, color: design.onAccent),
          Flexible(
            child: Text(
              label('Рассчитать доставку', '计算运费'),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );

    final list = HelpPageList(
      controller: _scroll,
      onRefresh: () async {
        ref.invalidate(userTariffsProvider);
        await ref.read(userTariffsProvider.future);
      },
      children: [
        HelpPageHeader(label('Тарифы', '运费')),
        SizedBox(height: data == null || empty ? 17 : 13),
        if (data == null || empty)
          HelpStateCard(
            icon: 'helpStateTariffs',
            title: state.hasError
                ? label('Не удалось загрузить тарифы', '无法加载运费')
                : data == null
                ? label('Загружаем тарифы', '正在加载运费')
                : label('Тарифы не настроены', '尚未设置运费'),
            message: state.hasError
                ? label('Проверьте интернет и попробуйте ещё раз.', '请检查网络后重试。')
                : data == null
                ? null
                : label(
                    'Когда агент добавит цены, они появятся здесь.',
                    '代理添加价格后会显示在这里。',
                  ),
            loadingKind: SkeletonKind.detail,
            loading: data == null && !state.hasError,
            onRetry: state.hasError
                ? () => ref.invalidate(userTariffsProvider)
                : null,
          )
        else ...[
          if (delivery.isNotEmpty) ...[
            if (!hasDensity) ...[cta, const SizedBox(height: 13)],
            KeyedSubtree(
              key: _deliveryKey,
              child: _Label(label('Доставка', '运输')),
            ),
            if (hasDensity) ...[
              const SizedBox(height: 2),
              Text(
                label(
                  'Плотность груза рассчитывается как вес, делённый на объём.',
                  '货物密度等于重量除以体积。',
                ),
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                  lineHeight: 18,
                ),
              ),
            ],
            for (final (index, tariff) in delivery.indexed) ...[
              const SizedBox(height: 13),
              _DeliveryCard(
                key: ValueKey(tariff.id),
                tariff: tariff,
                first: index == 0,
                rangesKey: index == 0 ? _rangesKey : null,
              ),
            ],
            if (hasDensity) ...[const SizedBox(height: 13), cta],
          ],
          if (packaging.isNotEmpty) ...[
            const SizedBox(height: 13),
            TrainingTarget(
              key: _packagingKey,
              id: 'tariffs.packaging',
              child: _Label(label('Упаковка', '包装')),
            ),
            const SizedBox(height: 13),
            _Prices(
              rows: [
                for (final item in packaging)
                  (item.name, _price(context, item.baseCost)),
              ],
            ),
          ],
          if (photos != null) ...[
            const SizedBox(height: 13),
            _Label(label('Фотоотчёты', '拍照报告')),
            const SizedBox(height: 13),
            if (!photos.standard.enabled && !photos.custom.enabled)
              Text(
                label('Фотоотчёты сейчас недоступны', '目前无法申请拍照报告'),
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                ),
              )
            else
              _Prices(
                rows: [
                  for (final type in ['standard', 'custom'])
                    if (photos.option(type).enabled)
                      (
                        type == 'standard'
                            ? label('Стандартный фотоотчёт', '标准拍照报告')
                            : label('Проверка по заданию', '按要求检查'),
                        photos.option(type).price == 0
                            ? label('Бесплатно', '免费')
                            : _price(context, photos.option(type).price),
                      ),
                ],
              ),
          ],
          if (!hasDensity || packaging.isNotEmpty || photos != null) ...[
            const SizedBox(height: 13),
            Text(
              label(
                'Склад учтёт фактический вес, объём и расход упаковки.',
                '仓库将按实际重量、体积和包装用量核算。',
              ),
              style: design.text(
                13,
                FontWeight.w600,
                lineHeight: 18,
                color: design.secondary,
              ),
            ),
          ],
        ],
      ],
    );
    if (data == null || empty) return list;
    return TutorialScreenWrapper(
      screenKey: 'tariffs',
      steps: [
        if (delivery.isNotEmpty) ...[
          TutorialStep(
            icon: Icons.local_shipping_rounded,
            title: label('Тарифы доставки', '运费'),
            description: hasDensity
                ? label(
                    'Ставка указана за 1 кг или 1 м³. Тариф назначает менеджер.',
                    '费率按每千克或每立方米显示，由经理分配运价。',
                  )
                : label(
                    'Цена указана за 1 кг. Тариф назначает менеджер.',
                    '价格按每千克显示，由经理分配运价。',
                  ),
            targetKey: _deliveryKey,
          ),
          TutorialStep(
            icon: Icons.scale_rounded,
            title: label('Диапазоны тарифов', '运价区间'),
            description: hasDensity
                ? label(
                    'Диапазон зависит от веса или плотности (вес ÷ объём). В каждой строке указана единица тарифа.',
                    '区间取决于重量或密度（重量 ÷ 体积），每行注明计费单位。',
                  )
                : label(
                    'Чем тяжелее партия — тем ниже цена за кг. При выставлении счёта диапазон выбирается автоматически.',
                    '批次越重，公斤单价越低。开具账单时自动选择范围。',
                  ),
            targetKey: _rangesKey,
          ),
        ],
        if (packaging.isNotEmpty)
          TutorialStep(
            icon: Icons.inventory_rounded,
            title: label('Упаковка', '包装'),
            description: label(
              'Упаковка защищает товар в пути. Её стоимость включается в счёт.',
              '包装在运输中保护商品，其费用计入账单。',
            ),
            targetKey: _packagingKey,
          ),
      ],
      child: list,
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: CargoDesign(context).text(19, FontWeight.w800, lineHeight: 24),
  );
}

class _DeliveryCard extends StatefulWidget {
  const _DeliveryCard({
    super.key,
    required this.tariff,
    required this.first,
    this.rangesKey,
  });
  final UserDeliveryTariff tariff;
  final bool first;
  final GlobalKey? rangesKey;

  @override
  State<_DeliveryCard> createState() => _DeliveryCardState();
}

class _DeliveryCardState extends State<_DeliveryCard> {
  late bool _expanded = widget.first;

  @override
  Widget build(BuildContext context) {
    final tariff = widget.tariff;
    final design = CargoDesign(context);
    final density = tariff.isDensityBased;
    final kg = tr(context, ru: 'кг', zh: 'kg');
    final m3 = tr(context, ru: 'м³', zh: 'm³');
    final densityUnit = '$kg/$m3';
    final prices = [
      if (tariff.baseCost > 0) tariff.baseCost,
      for (final tier in tariff.weightTiers)
        if (tier.pricePerKg > 0) tier.pricePerKg,
    ];
    prices.sort();
    final minimumPerKg = density
        ? tariff.minimumDensityPricePerKg
        : prices.firstOrNull ?? tariff.baseCost;
    final ranges = density
        ? [
            for (final tier in tariff.densityTiers)
              (
                _range(context, tier.minDensity, tier.maxDensity, densityUnit),
                tier.price == null
                    ? tr(context, ru: 'Цена не указана', zh: '价格未设置')
                    : '${_price(context, tier.price!)} / ${tier.isVolumetric ? m3 : kg}',
              ),
          ]
        : [
            for (final tier in tariff.weightTiers)
              (
                _range(context, tier.minWeight, tier.maxWeight, kg),
                '${_price(context, tier.pricePerKg)} / $kg',
              ),
          ];
    final allowed = tariff.allowedItems?.trim() ?? '';
    final prohibited = tariff.prohibitedItems?.trim() ?? '';
    final hasDetails =
        density ||
        ranges.isNotEmpty ||
        allowed.isNotEmpty ||
        prohibited.isNotEmpty ||
        tariff.requiresProductInfo;
    final showDetails = _expanded && hasDetails;
    final bubbleRadius = showDetails ? 24.0 : 16.9;

    return CargoProfileCard(
      radius: showDetails && ranges.isNotEmpty ? 16 : 15,
      bubbleRadius: bubbleRadius,
      hasEdgeCutouts: showDetails && ranges.isNotEmpty,
      children: [
        Material(
          color: showDetails ? helpInset(design) : Colors.transparent,
          borderRadius: BorderRadius.vertical(
            top: design.corners(16, bubbleRadius).topLeft,
          ),
          child: InkWell(
            onTap: hasDetails
                ? () => setState(() => _expanded = !_expanded)
                : null,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: density && showDetails ? 66 : 65,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 4,
                        children: [
                          TrainingTarget(
                            id: widget.first
                                ? 'tariffs.name'
                                : 'tariffs.name.${tariff.id}',
                            child: Text(
                              tariff.name,
                              style: design.text(
                                17,
                                FontWeight.w800,
                                lineHeight: 22,
                              ),
                            ),
                          ),
                          Text(
                            density && ranges.isEmpty
                                ? tr(
                                    context,
                                    ru: 'Цена не указана',
                                    zh: '价格未设置',
                                  )
                                : density
                                ? tr(
                                    context,
                                    ru: 'Ставка за кг или м³',
                                    zh: '按 kg 或 m³ 计费',
                                  )
                                : tr(context, ru: 'По весу', zh: '按重量计费'),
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
                    if (minimumPerKg != null)
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              tr(
                                context,
                                ru: 'от ${_price(context, minimumPerKg)}',
                                en: 'from ${_price(context, minimumPerKg)}',
                                be: 'ад ${_price(context, minimumPerKg)}',
                                zh: '${_price(context, minimumPerKg)} 起',
                              ),
                              textAlign: TextAlign.end,
                              style: design.text(
                                20,
                                FontWeight.w800,
                                lineHeight: 25,
                              ),
                            ),
                            Text(
                              tr(context, ru: 'за кг', zh: '每千克'),
                              textAlign: TextAlign.end,
                              style: design.text(
                                12,
                                FontWeight.w600,
                                color: design.secondary,
                                lineHeight: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (hasDetails)
                      Icon(
                        showDetails
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        size: 19,
                        color: design.secondary,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (showDetails) ...[
          if (ranges.isNotEmpty)
            CargoPerforation(
              background: design.background,
              height: 10,
              lineInset: 12,
              strokeWidth: 1,
            ),
          TrainingTarget(
            key: widget.rangesKey,
            id: widget.first ? 'tariffs.tiers' : 'tariffs.tiers.${tariff.id}',
            child: _Prices(
              rows: ranges,
              inset: 12,
              rowHeight: density ? 38 : 37,
            ),
          ),
          if (density && ranges.isEmpty)
            Padding(
              padding: const EdgeInsets.all(13),
              child: Text(
                tr(context, ru: 'Диапазоны не настроены', zh: '未设置密度区间'),
                style: design.text(13, FontWeight.w600),
              ),
            ),
          for (final (title, text) in [
            if (tariff.forwardingPolicy case final policy?)
              (
                tr(context, ru: 'Получение', zh: '收货方式'),
                forwardingText(context, policy),
              ),
            (tr(context, ru: 'Разрешено', zh: '允许运输'), allowed),
            (tr(context, ru: 'Запрещено', zh: '禁止运输'), prohibited),
            (
              tr(context, ru: 'Данные о товаре', zh: '商品资料'),
              tariff.productRules?.legacy == false
                  ? productRequirementText(context, tariff.productRules!)
                  : tariff.requiresProductInfo
                  ? tr(
                      context,
                      ru: 'Для тарифа нужны данные о товарах.',
                      zh: '此运价需要商品资料。',
                    )
                  : '',
            ),
          ])
            if (text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 3, 13, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(title, style: design.text(13, FontWeight.w800)),
                    Text(
                      text,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                      ),
                    ),
                  ],
                ),
              ),
        ],
      ],
    );
  }
}

class _Prices extends StatelessWidget {
  const _Prices({required this.rows, this.inset = 0, this.rowHeight = 37});
  final List<(String, String)> rows;
  final double inset;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Column(
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (index > 0)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              child: const CargoProfileDivider(),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: rowHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: inset == 0 ? 12 : inset,
                vertical: 7,
              ),
              child: Row(
                spacing: 10,
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      row.$1,
                      style: design.text(14, FontWeight.w600, lineHeight: 19),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      row.$2,
                      textAlign: TextAlign.end,
                      style: design.text(14, FontWeight.w800, lineHeight: 19),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

String _price(BuildContext context, double amount) {
  final format = NumberFormat.decimalPatternDigits(
    locale: AppCopy.languageOf(context),
    decimalDigits: 2,
  );
  return '\$${format.format(amount)}';
}

String _range(BuildContext context, double min, double? max, String unit) {
  final format = NumberFormat('0.##', AppCopy.languageOf(context));
  if (max == null) {
    return tr(
      context,
      ru: 'От ${format.format(min)} $unit',
      en: 'From ${format.format(min)} $unit',
      be: 'Ад ${format.format(min)} $unit',
      zh: '${format.format(min)} $unit 起',
    );
  }
  if (min == 0 && max > 0) {
    return tr(
      context,
      ru: 'До ${format.format(max)} $unit',
      en: 'Up to ${format.format(max)} $unit',
      be: 'Да ${format.format(max)} $unit',
      zh: '不超过 ${format.format(max)} $unit',
    );
  }
  return '${format.format(min)}–${format.format(max)} $unit';
}
