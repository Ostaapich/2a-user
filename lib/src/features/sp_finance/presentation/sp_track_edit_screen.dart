// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../data/sp_models.dart';
import '../data/sp_provider.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import 'sp_finance_ui.dart';
import 'sp_procurement_widgets.dart';
import 'sp_status_text.dart';
import '../../../core/ui/cargo_design.dart';
import '../../help/presentation/help_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';

/// Показывает стилизованный SnackBar в едином дизайне приложения
void _showStyledSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  AppToast.showFromSnackBar(
    context,
    SnackBar(
      content: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: AppToast.hide,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: context.appSurface(Colors.white).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
      behavior: SnackBarBehavior.floating,
      backgroundColor: isError ? const Color(0xFFE53935) : context.brandPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppLayout.bottomBarObstruction(context) + 12,
      ),
      duration: const Duration(seconds: 3),
    ),
  );
}

class SpTrackEditScreen extends ConsumerStatefulWidget {
  final int trackId;
  final int? assemblyId;

  const SpTrackEditScreen({
    super.key,
    required this.trackId,
    required this.assemblyId,
  });

  @override
  ConsumerState<SpTrackEditScreen> createState() => _SpTrackEditScreenState();
}

class _SpTrackEditScreenState extends ConsumerState<SpTrackEditScreen> {
  late TextEditingController _participantController;
  late TextEditingController _supplierPriceController;
  late TextEditingController _purchasePriceController;
  late TextEditingController _purchaseRateController;
  late TextEditingController _clientPriceController;
  late TextEditingController _netWeightController;
  late TextEditingController _additionalExpensesController;
  late TextEditingController _noteController;

  SpTrack? _track;
  bool _loadScheduled = true;
  SpAssembly? _assembly;
  bool _isLoading = false;
  final _unlinkedScroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _participantController = TextEditingController();
    _supplierPriceController = TextEditingController();
    _purchasePriceController = TextEditingController();
    _purchaseRateController = TextEditingController();
    _clientPriceController = TextEditingController();
    _netWeightController = TextEditingController();
    _additionalExpensesController = TextEditingController();
    _noteController = TextEditingController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.assemblyId != null) {
        setState(() => _loadScheduled = false);
        ref.read(spAssembliesControllerProvider.notifier).loadAssemblies();
      }
    });
  }

  @override
  void dispose() {
    _unlinkedScroll.dispose();
    _participantController.dispose();
    _supplierPriceController.dispose();
    _purchasePriceController.dispose();
    _purchaseRateController.dispose();
    _clientPriceController.dispose();
    _netWeightController.dispose();
    _additionalExpensesController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _loadTrack() {
    final state = ref.read(spAssembliesControllerProvider);
    final assembly = _firstWhereOrNull<SpAssembly>(
      state.assemblies,
      (a) => a.id == widget.assemblyId,
    );
    if (assembly == null) {
      return;
    }

    final track = _firstWhereOrNull<SpTrack>(
      assembly.tracks,
      (t) => t.id == widget.trackId,
    );
    if (track == null) {
      return;
    }

    _track = track;
    _assembly = assembly;
    _participantController.text = track.spParticipantName ?? '';
    _supplierPriceController.text =
        track.supplierPriceYuan?.toStringAsFixed(2) ?? '';
    _purchasePriceController.text =
        track.purchasePriceYuan?.toStringAsFixed(2) ?? '';
    _purchaseRateController.text = track.purchaseRate?.toStringAsFixed(4) ?? '';
    _clientPriceController.text =
        track.clientPriceYuan?.toStringAsFixed(2) ?? '';
    _netWeightController.text = track.netWeightKg?.toStringAsFixed(3) ?? '';
    _additionalExpensesController.text =
        track.additionalExpensesRub?.toStringAsFixed(2) ?? '';
    _noteController.text = track.note ?? '';
  }

  /// Рассчитывает стоимость доставки для трека автоматически
  /// Формула: netWeight × (totalDeliveryCost / totalNetWeight)
  double? _calculateShippingCost() {
    if (_assembly == null) return null;

    // Текущий вес трека (из поля ввода)
    final currentNetWeight = double.tryParse(
      _netWeightController.text.replaceAll(',', '.'),
    );
    if (currentNetWeight == null || currentNetWeight <= 0) return null;

    // Проверяем, что у всех треков заполнен чистый вес
    bool allTracksHaveWeight = true;
    double totalNetWeight = 0;

    for (final track in _assembly!.tracks) {
      double? trackWeight;
      if (track.id == widget.trackId) {
        // Для текущего трека берём значение из поля ввода
        trackWeight = currentNetWeight;
      } else {
        trackWeight = track.netWeightKg;
      }

      if (trackWeight == null || trackWeight <= 0) {
        allTracksHaveWeight = false;
        break;
      }
      totalNetWeight += trackWeight;
    }

    if (!allTracksHaveWeight || totalNetWeight <= 0) return null;

    // Общая стоимость доставки сборки
    // Сначала берём totalShippingCostRub, если нет - считаем из счетов
    double totalDeliveryCost = _assembly!.totalShippingCostRub ?? 0;
    if (totalDeliveryCost == 0 && _assembly!.invoices.isNotEmpty) {
      for (final invoice in _assembly!.invoices) {
        totalDeliveryCost += invoice.deliveryCostRub;
      }
    }

    if (totalDeliveryCost <= 0) return null;

    // Стоимость за кг
    final costPerKg = totalDeliveryCost / totalNetWeight;

    // Стоимость доставки для данного трека
    return currentNetWeight * costPerKg;
  }

  // Цена поставщика (руб) = цена поставщика (юань) × курс
  double? _calculateSupplierPriceRub() {
    final supplierPriceYuan = double.tryParse(
      _supplierPriceController.text.replaceAll(',', '.'),
    );
    final rate = double.tryParse(
      _purchaseRateController.text.replaceAll(',', '.'),
    );

    if (supplierPriceYuan != null && rate != null) {
      return supplierPriceYuan * rate;
    }
    return null;
  }

  // Себестоимость = цена выкупа × курс
  double? _calculateCostPrice() {
    final purchasePrice = double.tryParse(
      _purchasePriceController.text.replaceAll(',', '.'),
    );
    final rate = double.tryParse(
      _purchaseRateController.text.replaceAll(',', '.'),
    );

    if (purchasePrice != null && rate != null) {
      return purchasePrice * rate;
    }
    return null;
  }

  // Цена для участника (руб) = цена участника (юань) × курс
  double? _calculateClientPriceRub() {
    final clientPriceYuan = double.tryParse(
      _clientPriceController.text.replaceAll(',', '.'),
    );
    final rate = double.tryParse(
      _purchaseRateController.text.replaceAll(',', '.'),
    );

    if (clientPriceYuan != null && rate != null) {
      return clientPriceYuan * rate;
    }
    return null;
  }

  // Итого к оплате = цена участника (руб) + доставка + дополнительные расходы
  double? _calculateTotalRub() {
    final clientPriceRub = _calculateClientPriceRub();
    // Используем авто-расчёт доставки если доступен
    final shippingCostRub =
        _calculateShippingCost() ?? _track?.shippingCostRub ?? 0;
    // Дополнительные расходы
    final additionalExpenses =
        double.tryParse(
          _additionalExpensesController.text.replaceAll(',', '.'),
        ) ??
        0;

    if (clientPriceRub != null) {
      return clientPriceRub + shippingCostRub + additionalExpenses;
    }
    return null;
  }

  // Получить текущую стоимость доставки (авто или сохранённую)
  double? _getShippingCost() {
    return _calculateShippingCost() ?? _track?.shippingCostRub;
  }

  // Прибыль = цена участника (руб) - себестоимость
  double? _calculateProfit() {
    final clientPriceRub = _calculateClientPriceRub();
    final costPrice = _calculateCostPrice();

    if (clientPriceRub != null && costPrice != null) {
      return clientPriceRub - costPrice;
    }
    return null;
  }

  Future<void> _saveTrack() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final update = SpTrackUpdate(
        spParticipantName: _participantController.text.isNotEmpty
            ? _participantController.text
            : null,
        supplierPriceYuan: double.tryParse(
          _supplierPriceController.text.replaceAll(',', '.'),
        ),
        purchasePriceYuan: double.tryParse(
          _purchasePriceController.text.replaceAll(',', '.'),
        ),
        purchaseRate: double.tryParse(
          _purchaseRateController.text.replaceAll(',', '.'),
        ),
        clientPriceYuan: double.tryParse(
          _clientPriceController.text.replaceAll(',', '.'),
        ),
        netWeightKg: double.tryParse(
          _netWeightController.text.replaceAll(',', '.'),
        ),
        additionalExpensesRub: double.tryParse(
          _additionalExpensesController.text.replaceAll(',', '.'),
        ),
        note: _noteController.text.isNotEmpty ? _noteController.text : null,
      );

      final success = await ref
          .read(spTrackEditControllerProvider.notifier)
          .updateTrack(widget.trackId, update);

      if (!mounted) return;

      if (success) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Трек сохранён',
            en: 'Track Saved',
            be: 'Трэк захаваны',
            zh: '音轨已保存',
          ),
        );
        context.pop();
      } else {
        final error = ref.read(spTrackEditControllerProvider).error;
        _showStyledSnackBar(
          context,
          error ?? 'Ошибка сохранения',
          isError: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _openPhotoViewer(int index) {
    if (_track?.photos == null || _track!.photos!.isEmpty) return;

    // Конвертируем SpPhoto в PhotoItem
    final photoItems = _track!.photos!.map((photo) {
      return PhotoItem(
        id: photo.id,
        url: photo.url,
        date: photo.createdAt,
        trackingNumber: _track!.trackNumber,
      );
    }).toList();

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PhotoViewerScreen(
          item: photoItems[index],
          allPhotos: photoItems,
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.assemblyId == null) {
      final router = GoRouter.maybeOf(context);
      return HelpPageList(
        controller: _unlinkedScroll,
        children: [
          SpPageHeader(
            title: tr(context, ru: 'Трек закупки', zh: '采购运单'),
            fallbackRoute: '/sp-finance',
          ),
          const SizedBox(height: 17),
          HelpStateCard(
            icon: 'procurementDelivery',
            title: tr(context, ru: 'Не удалось открыть трек', zh: '无法打开运单'),
            message: tr(
              context,
              ru: 'Откройте его из карточки сборки.',
              zh: '请从集运详情打开运单。',
            ),
          ),
          const SizedBox(height: 17),
          OutlinedButton(
            style: procurementOutline(context),
            onPressed: router == null
                ? () => Navigator.of(context).maybePop()
                : () => router.go('/sp-finance'),
            child: Text(tr(context, ru: 'К закупкам', zh: '返回采购')),
          ),
        ],
      );
    }
    final assembliesState = ref.watch(spAssembliesControllerProvider);
    final bottomPad = cargoProfilePagePadding(context).bottom;

    if (_track == null) {
      _loadTrack();
    }
    if (_track == null && (_loadScheduled || assembliesState.isLoading)) {
      return _buildMissingTrackState(context, bottomPad, loading: true);
    }

    final costPrice = _calculateCostPrice();
    final clientPriceRub = _calculateClientPriceRub();
    final totalRub = _calculateTotalRub();
    final profit = _calculateProfit();

    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return TutorialScreenWrapper(
      screenKey: 'sp_track_edit',
      steps: [
        TutorialStep(
          icon: Icons.person_pin_rounded,
          title: tr(
            context,
            ru: 'Участник СП',
            en: 'Member of group buy',
            be: 'Удзельнік СП',
            zh: '集体购买成员',
          ),
          description: tr(
            context,
            ru: 'Укажите имя участника, которому принадлежит этот трек. Имя отображается в расчётах сборки.',
            en: 'Please specify the name of the participant to whom the track belongs. The name is displayed in the shipment calculations.',
            be: 'Пакажыце імя ўдзельніка, якому належыць гэты трэк. Імя адлюстроўваецца ў разліках зборкі.',
            zh: '请指定音轨所属参与者的名称。 此名称在运货计算中显示 。',
          ),
        ),
        TutorialStep(
          icon: Icons.currency_yuan_rounded,
          title: tr(
            context,
            ru: 'Цена и вес',
            en: 'Price and weight',
            be: 'Кошт і вага',
            zh: '价格和权重',
          ),
          description: tr(
            context,
            ru: 'Введите стоимость товара в юанях и чистый вес. По этим данным считается доля в сборке.',
            en: 'Enter the value of the product in the Yuan and the net weight, which means that it is considered to be the share of the shipment.',
            be: 'Увядзіце кошт тавару ў юанях і чысты вага. Па гэтых дадзеных лічыцца доля ў зборцы.',
            zh: '输入产品在元值和净重量中的值,这意味着产品被视为装运份额。',
          ),
        ),
        TutorialStep(
          icon: Icons.save_rounded,
          title: tr(
            context,
            ru: 'Сохранить',
            en: 'Save',
            be: 'Захаваць',
            zh: '保存',
          ),
          description: tr(
            context,
            ru: 'Нажмите «Сохранить» внизу страницы — данные обновятся в сборке для всех участников.',
            en: 'Press "Save" at the bottom of the page; the data will be updated in the shipment for all participants.',
            be: 'Націсніце "Захаваць" унізе старонкі - дадзеныя абнаўляюцца ў зборцы для ўсіх удзельнікаў.',
            zh: '按页面底部的“保存”键;所有参与者的货运中将更新数据。',
          ),
        ),
      ],
      child: _track == null
          ? _buildMissingTrackState(context, bottomPad)
          : ListView(
              padding: EdgeInsets.fromLTRB(
                16,
                cargoProfilePagePadding(context).top,
                16,
                bottomPad,
              ),
              children: [
                SpPageHeader(title: label('Трек закупки', '采购运单')),
                const SizedBox(height: 17),
                ProcurementTicket(
                  title: _track!.trackNumber,
                  subtitle: _assembly?.displayName,
                  status: _track!.status == null
                      ? null
                      : Text(
                          spStatusText(context, _track!.status!),
                          style: design.text(
                            13,
                            FontWeight.w700,
                            color: design.statusInk(_track!.status!),
                            lineHeight: 17,
                          ),
                        ),
                ),
                const SizedBox(height: 17),
                _buildCard(
                  title: label('О товаре', '商品信息'),
                  child: Column(
                    spacing: 10,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ProcurementField(
                        label: label('Название', '名称'),
                        initialValue:
                            _track!.productInfo?.title ??
                            _track!.productTitle ??
                            '—',
                        readOnly: true,
                      ),
                      ProcurementField(
                        label: label('Количество', '数量'),
                        initialValue:
                            _track!.productInfo?.quantity.toString() ?? '—',
                        readOnly: true,
                      ),
                      ProcurementField(
                        label: label('Участник', '参与者'),
                        hint: label('Имя участника', '参与者姓名'),
                        controller: _participantController,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 17),
                _buildWeightSection(),
                const SizedBox(height: 17),
                CargoProfileCard(
                  children: [
                    for (final (index, (title, value)) in [
                      (label('Себестоимость', '成本'), costPrice),
                      (label('Цена участнику', '参与者价格'), clientPriceRub),
                      (label('Доставка', '运费'), _getShippingCost()),
                      (label('Итого к оплате', '应付总额'), totalRub),
                      (label('Прибыль', '利润'), profit),
                    ].indexed) ...[
                      if (index > 0) const CargoProfileDivider(),
                      CargoProfileDatum(
                        title,
                        value == null ? '—' : procurementRubles(context, value),
                      ),
                    ],
                  ],
                ),
                if (_track!.photos?.isNotEmpty == true ||
                    _track!.productInfo?.imageUrl?.isNotEmpty == true) ...[
                  const SizedBox(height: 17),
                  Text(
                    label('Фотоотчёт', '照片报告'),
                    style: design.text(19, FontWeight.w800, lineHeight: 24),
                  ),
                  const SizedBox(height: 17),
                  CargoProfileCard(
                    children: [
                      if (_track!.photos?.isNotEmpty == true)
                        SpSettingRow(
                          title: label('Фотографии товара', '商品照片'),
                          value: tr(
                            context,
                            ru: '${_track!.photos!.length} фото',
                            en: '${_track!.photos!.length} Photos',
                            be: '${_track!.photos!.length} фота',
                            zh: '${_track!.photos!.length} 张照片',
                          ),
                          icon: 'procurementPhoto',
                          onTap: () => _openPhotoViewer(0),
                        ),
                      if (_track!.productInfo?.imageUrl?.isNotEmpty ==
                          true) ...[
                        if (_track!.photos?.isNotEmpty == true)
                          const CargoProfileDivider(),
                        SpSettingRow(
                          title: label('Фото из карточки товара', '商品详情图片'),
                          icon: 'procurementPhoto',
                          onTap: _openProductPhotoViewer,
                        ),
                      ],
                    ],
                  ),
                ],
                const SizedBox(height: 17),
                _buildCard(
                  title: label('Комментарий', '备注'),
                  child: TextField(
                    controller: _noteController,
                    maxLines: 3,
                    style: SpFinanceUi.bodyStyle(context),
                    decoration: SpFinanceUi.inputDecoration(
                      context,
                      hintText: label('Введите комментарий к треку', '输入运单备注'),
                    ),
                  ),
                ),
                const SizedBox(height: 17),
                // 5-8. Цены в юанях и курс
                Builder(
                  builder: (_) {
                    final w = _buildCard(
                      title: tr(
                        context,
                        ru: 'Цены в юанях',
                        en: 'Yuan prices',
                        be: 'Кошты ў юанях',
                        zh: '圆价格',
                      ),
                      child: Column(
                        children: [
                          // 5. Цена поставщика
                          TextField(
                            controller: _supplierPriceController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: SpFinanceUi.bodyStyle(context),
                            decoration: SpFinanceUi.inputDecoration(
                              context,
                              labelText: tr(
                                context,
                                ru: 'Цена поставщика',
                                en: 'Supplier price',
                                be: 'Кошт пастаўшчыка',
                                zh: '供应商价格',
                              ),
                              hintText: '0.00',
                              suffixText: '¥',
                              prefixIcon: Icons.store_rounded,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d+[.,]?\d{0,2}'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 16),

                          // 6. Цена выкупа
                          TextField(
                            controller: _purchasePriceController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: SpFinanceUi.bodyStyle(context),
                            decoration: SpFinanceUi.inputDecoration(
                              context,
                              labelText: tr(
                                context,
                                ru: 'Цена выкупа (со скидкой)',
                                en: 'Price of purchase (at discount)',
                                be: 'Кошт выкупу (са зніжкай)',
                                zh: '购买价格(贴现)',
                              ),
                              hintText: '0.00',
                              suffixText: '¥',
                              prefixIcon: Icons.shopping_cart_rounded,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d+[.,]?\d{0,2}'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 16),

                          // 7. Цена участника
                          TextField(
                            controller: _clientPriceController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: SpFinanceUi.bodyStyle(context),
                            decoration: SpFinanceUi.inputDecoration(
                              context,
                              labelText: tr(
                                context,
                                ru: 'Цена для участника',
                                en: 'Price for the participant',
                                be: 'Кошт для ўдзельніка',
                                zh: '参与人价格',
                              ),
                              hintText: '0.00',
                              suffixText: '¥',
                              prefixIcon: Icons.account_balance_wallet_rounded,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d+[.,]?\d{0,2}'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 16),

                          // 8. Курс юаня
                          TextField(
                            controller: _purchaseRateController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: SpFinanceUi.bodyStyle(context),
                            decoration: SpFinanceUi.inputDecoration(
                              context,
                              labelText: tr(
                                context,
                                ru: 'Курс юаня (¥→₽)',
                                en: 'Yuan exchange rate (¥→₽)',
                                be: 'Курс юаня (¥→₽)',
                                zh: '人民币汇率（¥→₽）',
                              ),
                              hintText: '0.0000',
                              prefixIcon: Icons.currency_exchange_rounded,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d+[.,]?\d{0,4}'),
                              ),
                            ],
                            onChanged: (_) => setState(() {}),
                          ),
                        ],
                      ),
                    );
                    return w;
                  },
                ),
                const SizedBox(height: 15),

                if (_calculateSupplierPriceRub() case final supplierPrice?) ...[
                  CargoProfileCard(
                    children: [
                      CargoProfileDatum(
                        label('Цена поставщика в рублях', '供应商价格（卢布）'),
                        procurementRubles(context, supplierPrice),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                ],
                FilledButton.icon(
                  style: procurementFilled(context),
                  onPressed: _isLoading ? null : _saveTrack,
                  icon: _isLoading
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : CargoIcon(
                          'procurementCheck',
                          color: design.onAccent,
                          width: 18,
                          height: 18,
                        ),
                  label: Text(
                    _isLoading
                        ? label('Сохраняем…', '正在保存…')
                        : label('Сохранить изменения', '保存修改'),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
    );
  }

  T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T item) test) {
    for (final item in items) {
      if (test(item)) return item;
    }
    return null;
  }

  Widget _buildMissingTrackState(
    BuildContext context,
    double bottomPad, {
    bool loading = false,
  }) {
    final failed = ref.watch(spAssembliesControllerProvider).error != null;
    return ListView(
      padding: EdgeInsets.fromLTRB(
        16,
        cargoProfilePagePadding(context).top,
        16,
        bottomPad,
      ),
      children: [
        SpPageHeader(
          title: tr(context, ru: 'Трек закупки', zh: '采购运单'),
        ),
        const SizedBox(height: 17),
        if (loading)
          const AppSkeleton(kind: SkeletonKind.form)
        else
          HelpStateCard(
            icon: 'procurementBlank',
            title: failed
                ? tr(context, ru: 'Не удалось загрузить трек', zh: '无法加载运单')
                : tr(context, ru: 'Трек закупки не найден', zh: '未找到采购运单'),
            message: tr(
              context,
              ru: 'Обновите сборку или вернитесь к закупкам.',
              zh: '刷新集运或返回采购。',
            ),
            onRetry: () => ref
                .read(spAssembliesControllerProvider.notifier)
                .loadAssemblies(),
          ),
      ],
    );
  }

  Widget _buildCard({required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Text(
          title,
          style: CargoDesign(context).text(19, FontWeight.w800, lineHeight: 24),
        ),
        CargoProfileCard(
          children: [Padding(padding: const EdgeInsets.all(12), child: child)],
        ),
      ],
    );
  }

  Widget _buildWeightSection() {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final netWeight = double.tryParse(
      _netWeightController.text.replaceAll(',', '.'),
    );
    final canCalculateShipping = _getShippingCost() != null;
    final missingWeights = _assembly!.tracks.where((track) {
      final weight = track.id == widget.trackId ? netWeight : track.netWeightKg;
      return weight == null || weight <= 0;
    }).length;
    return _buildCard(
      title: label('Вес и доставка', '重量与运费'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          ProcurementField(
            controller: _netWeightController,
            label: label('Чистый вес, кг', '净重（千克）'),
            hint: '0,000',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d+[.,]?\d{0,3}')),
            ],
            onChanged: (_) => setState(() {}),
          ),
          ProcurementField(
            controller: _additionalExpensesController,
            label: label('Дополнительные расходы, ₽', '额外费用（₽）'),
            hint: '0',
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d+[.,]?\d{0,2}')),
            ],
            onChanged: (_) => setState(() {}),
          ),
          if (!canCalculateShipping && missingWeights > 0)
            Text(
              tr(
                context,
                ru: 'Для расчёта доставки укажите вес всех треков. Осталось $missingWeights.',
                en: 'To calculate delivery, indicate the weight of all parcels. $missingWeights remain.',
                be: 'Для разліку дастаўкі ўкажыце вагу ўсіх трэкаў. Засталося $missingWeights.',
                zh: '计算运费需要填写所有运单的重量。还有 $missingWeights 个未填写。',
              ),
              style: SpFinanceUi.labelStyle(context),
            ),
        ],
      ),
    );
  }

  void _openProductPhotoViewer() {
    if (_track?.productInfo?.imageUrl == null) return;

    final photoItem = PhotoItem(
      url: _track!.productInfo!.imageUrl!,
      date: DateTime.now(),
      trackingNumber: _track!.trackNumber,
    );

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PhotoViewerScreen(item: photoItem),
      ),
    );
  }
}
