import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/sp_workflow_repository.dart';
import 'sp_barcode_scanner_sheet.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

Future<void> showSpWorkflowTrackLookup(
  BuildContext context,
  SpWorkflowRepository repository,
) async {
  final scanned = await showSpBarcodeScannerSheet(context, track: true);
  if (!context.mounted || scanned == null) return;
  final order = await showSpFinanceModalSheet<Map<String, dynamic>>(
    context: context,
    builder: (_) => _TrackLookup(repository, scanned),
  );
  if (!context.mounted || order == null) return;
  final purchase = spWorkflowInt(order, 'purchaseId');
  final customer = spWorkflowInt(order, 'customerId');
  if (purchase > 0 && customer > 0) {
    context.push(
      '/sp-finance/purchases/$purchase?tab=orders&customer=$customer',
    );
  }
}

class _TrackLookup extends StatefulWidget {
  const _TrackLookup(this.repository, this.initial);
  final SpWorkflowRepository repository;
  final String initial;

  @override
  State<_TrackLookup> createState() => _TrackLookupState();
}

class _TrackLookupState extends State<_TrackLookup> {
  late final _number = TextEditingController(text: widget.initial);
  Map<String, dynamic>? _result;
  Map<String, dynamic>? _selected;
  int? _purchase;
  bool _working = false;
  bool _link = false;
  bool _failed = false;

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  String _customerName(Map<String, dynamic> order) =>
      order['isOrganizerSelf'] == true
      ? _t('Я', '我')
      : order['customerName'] as String;

  @override
  void initState() {
    super.initState();
    if (widget.initial.isNotEmpty) _find();
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final number = _number.text.trim();
    if (number.isEmpty || number.length > 160 || _working) return;
    setState(() {
      _working = true;
      _failed = false;
    });
    try {
      final result = await widget.repository.lookupTrack(number);
      if (!mounted) return;
      setState(() {
        _result = result;
        _selected = null;
        _purchase = null;
        _link = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _failed = true;
          _result = null;
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _scan() async {
    FocusScope.of(context).unfocus();
    final code = await showSpBarcodeScannerSheet(context, track: true);
    if (!mounted || code == null) return;
    if (code.isEmpty) {
      setState(() {
        _result = null;
        _failed = false;
      });
      return;
    }
    _number.text = code;
    await _find();
  }

  Future<void> _attach() async {
    final order = _selected;
    if (order == null || _working) return;
    setState(() {
      _working = true;
      _failed = false;
    });
    try {
      final result = await widget.repository.attachTrack(
        _number.text.trim(),
        spWorkflowInt(order, 'id'),
      );
      if (mounted) Navigator.of(context).pop(result);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final orders = result == null
        ? <Map<String, dynamic>>[]
        : spWorkflowRows(result, 'orders');
    final purchases = <int, String>{
      for (final order in orders)
        spWorkflowInt(order, 'purchaseId'): order['purchaseTitle'] as String,
    };
    final state = result?['state'];
    final title = switch (state) {
      'linked' when orders.length == 1 => _t('Трек найден', '已找到运单'),
      'linked' => _t('Заказы по треку', '运单关联的订单'),
      'missing' => _t('Трек не найден в СП', '共同采购中找不到运单'),
      'unlinked' =>
        _link
            ? _t('Выберите закупку и заказ', '选择采购和订单')
            : _t('Трек ещё не связан с СП', '运单尚未关联采购'),
      _ when _failed => _t('Не удалось найти трек', '无法查找运单'),
      _ => _t('Найти по треку', '按运单查询'),
    };
    return PopScope(
      canPop: !_working,
      child: SpFinanceModalSurface(
        title: title,
        subtitle: state == null
            ? _t(
                'Отсканируйте этикетку или введите трек-номер, чтобы узнать, чей это товар.',
                '扫描标签或输入运单号，查询商品归属。',
              )
            : null,
        icon: Icons.search,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (state == null || state == 'missing')
                AbsorbPointer(
                  absorbing: _working,
                  child: ProcurementField(
                    controller: _number,
                    label: _t('Трек-номер', '运单号'),
                    suffix: IconButton(
                      tooltip: _t('Сканировать', '扫描'),
                      onPressed: _scan,
                      icon: const Icon(Icons.qr_code_scanner),
                    ),
                  ),
                ),
              if (state == 'missing')
                Text(
                  _t(
                    'Проверьте номер или отсканируйте этикетку ещё раз.',
                    '请核对运单号或重新扫描标签。',
                  ),
                ),
              if (state == 'unlinked' && !_link)
                Text(
                  orders.isEmpty
                      ? _t(
                          'Для кода этого трека пока нет подходящих заказов.',
                          '此运单的客户代码下暂无可关联的订单。',
                        )
                      : _t(
                          'Выберите закупку и заказ, к которому относится посылка.',
                          '请选择包裹所属的采购和订单。',
                        ),
                ),
              if (state == 'linked' || state == 'unlinked')
                CargoProfileCard(
                  children: [
                    SpWorkflowRow(
                      title: result?['track'] as String? ?? _number.text,
                      icon: 'sp22Scanner',
                    ),
                    if (state == 'linked')
                      for (final order in orders) ...[
                        const CargoProfileDivider(),
                        SpWorkflowRow(
                          title: _customerName(order),
                          subtitle:
                              '${order['purchaseTitle']} · ${order['title']}',
                          onTap: () => Navigator.of(context).pop(order),
                        ),
                      ],
                    if (state == 'unlinked' && _link) ...[
                      if (_purchase case final id?) ...[
                        const CargoProfileDivider(),
                        SpWorkflowRow(
                          title: purchases[id]!,
                          subtitle: _t('Изменить закупку', '更换采购'),
                          onTap: () => setState(() {
                            _purchase = null;
                            _selected = null;
                          }),
                        ),
                        for (final order in orders.where(
                          (order) => order['purchaseId'] == id,
                        )) ...[
                          const CargoProfileDivider(),
                          SpWorkflowRow(
                            title: _customerName(order),
                            subtitle: order['title'] as String,
                            selected: identical(_selected, order),
                            onTap: () => setState(() => _selected = order),
                          ),
                        ],
                      ] else
                        for (final entry in purchases.entries) ...[
                          const CargoProfileDivider(),
                          SpWorkflowRow(
                            title: entry.value,
                            onTap: () => setState(() => _purchase = entry.key),
                          ),
                        ],
                    ],
                  ],
                ),
              if (state == 'unlinked' && orders.isEmpty)
                Text(
                  _t(
                    'Добавьте заказ в активную закупку и повторите поиск.',
                    '请先在进行中的采购添加订单，再重新查询。',
                  ),
                ),
              if (_failed)
                Text(
                  _t(
                    'Проверьте подключение и повторите. Номер сохранён.',
                    '请检查连接后重试，运单号已保留。',
                  ),
                ),
              if (_working && _result == null)
                const AppSkeleton(kind: SkeletonKind.row, count: 2)
              else if (_working)
                const Center(child: CircularProgressIndicator()),
            ],
          ),
        ),
        footer: switch (state) {
          'linked' =>
            orders.length != 1
                ? null
                : SpWorkflowButton(
                    tr(
                      context,
                      ru: 'Открыть заказ · ${_customerName(orders.first)}',
                      en: 'Open order · ${_customerName(orders.first)}',
                      be: 'Адкрыць заказ · ${_customerName(orders.first)}',
                      zh: '打开订单 · ${_customerName(orders.first)}',
                    ),
                    onPressed: () => Navigator.of(context).pop(orders.first),
                  ),
          'unlinked' => SpWorkflowButton(
            _link
                ? _t('Привязать к заказу', '关联订单')
                : _t('Выбрать закупку', '选择采购'),
            onPressed: _working || orders.isEmpty
                ? null
                : _link
                ? (_selected == null ? null : _attach)
                : () => setState(() => _link = true),
          ),
          _ => SpWorkflowButton(
            _failed
                ? _t('Повторить поиск', '重新查询')
                : state == 'missing'
                ? _t('Проверить номер', '核对运单号')
                : _t('Найти трек', '查询运单'),
            onPressed: _working ? null : _find,
          ),
        },
      ),
    );
  }
}
