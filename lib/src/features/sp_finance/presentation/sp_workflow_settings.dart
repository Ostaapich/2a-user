import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/sp_workflow_repository.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

class SpWorkflowDefaultsScreen extends ConsumerWidget {
  const SpWorkflowDefaultsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _WorkflowSettings(ref.watch(spWorkflowRepositoryProvider));
  }
}

Future<void> showSpWorkflowSettings(
  BuildContext context,
  SpWorkflowRepository repository, {
  required SpWorkflow purchase,
  required int purchaseId,
}) => showSpFinanceModalSheet<void>(
  context: context,
  builder: (_) =>
      _WorkflowSettings(repository, purchase: purchase, purchaseId: purchaseId),
);

enum _Setting { currency, goodsMarkup, deliveryRule, workMode }

class _WorkflowSettings extends StatefulWidget {
  const _WorkflowSettings(this.repository, {this.purchase, this.purchaseId});
  final SpWorkflowRepository repository;
  final SpWorkflow? purchase;
  final int? purchaseId;

  @override
  State<_WorkflowSettings> createState() => _WorkflowSettingsState();
}

class _WorkflowSettingsState extends State<_WorkflowSettings> {
  late SpWorkflow? _purchase = widget.purchase;
  Map<String, dynamic>? _defaults;
  String? _error;

  bool get _isDefault => widget.purchaseId == null;
  Map<String, dynamic>? get _data => _purchase?.json ?? _defaults;
  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  @override
  void initState() {
    super.initState();
    if (_isDefault) _load();
  }

  Future<void> _load() async {
    final data = _data;
    if (_error != null) setState(() => _error = null);
    try {
      final values = await widget.repository.loadDefaults();
      if (mounted) setState(() => _defaults = values);
    } catch (error) {
      if (mounted) {
        setState(() {
          _defaults = data;
          _error = ErrorUtils.getErrorInfo(error).getMessage(context);
        });
      }
    }
  }

  String _title(_Setting field) => switch (field) {
    _Setting.currency => _t('Валюта товаров', '商品货币'),
    _Setting.goodsMarkup => _t('Наценка на товары', '商品加价'),
    _Setting.deliveryRule => _t('Цена доставки', '运费'),
    _Setting.workMode => _t('Оплата работы', '服务费'),
  };

  List<(String, String)> _options(_Setting field) => switch (field) {
    _Setting.currency => [
      ('RUB', _t('Рубли ₽', '卢布 ₽')),
      ('CNY', _t('Юани ¥', '人民币 ¥')),
    ],
    _Setting.goodsMarkup => [
      ('none', _t('Без наценки', '不加价')),
      ('percent', _t('Процент', '百分比')),
      ('fixed', _t('Сумма в ₽', '卢布金额')),
    ],
    _Setting.deliveryRule => [
      ('cost', _t('По себестоимости', '按成本')),
      ('percent', _t('Себестоимость + %', '成本加百分比')),
      ('assembly', _t('Надбавка на сборку', '按包裹加价')),
      ('customer', _t('Надбавка на клиента', '按客户加价')),
      ('per_kg', _t('Свой тариф', '自定费率')),
    ],
    _Setting.workMode => [
      ('goods', _t('Включена в цену товаров', '包含在商品价格中')),
      ('delivery', _t('Включена в цену доставки', '包含在运费中')),
      ('separate', _t('Отдельной строкой', '单独收费')),
    ],
  };

  Object? _value(_Setting field) {
    final key = field == _Setting.deliveryRule && !_isDefault
        ? 'rule'
        : field.name;
    return _data?[key];
  }

  String _mode(_Setting field) {
    final value = _value(field);
    return (value is Map ? value['mode'] : value) as String? ??
        _options(field).first.$1;
  }

  int _amount(_Setting field) {
    final value = _value(field);
    return value is Map<String, dynamic> ? spWorkflowInt(value, 'value') : 0;
  }

  String _format(int value) => value % 100 == 0
      ? '${value ~/ 100}'
      : (value / 100).toStringAsFixed(2).replaceAll('.', ',');

  String? _valueLabel(_Setting field) {
    final mode = _mode(field);
    final value = _amount(field);
    if (value == 0) return null;
    return switch (mode) {
      'percent' => '+${_format(value)}%',
      'per_kg' => '${_format(value)} ₽/кг',
      _ => '${_format(value)} ₽',
    };
  }

  Widget _row(_Setting field, String icon) {
    final mode = _mode(field);
    final subtitle = field == _Setting.goodsMarkup && mode == 'percent'
        ? _t('Процент от себестоимости', '按成本百分比加价')
        : _options(field).where((item) => item.$1 == mode).firstOrNull?.$2;
    final value = _valueLabel(field);
    return SpWorkflowRow(
      title: _title(field),
      subtitle: subtitle,
      icon: icon,
      trailing: value == null
          ? null
          : Text(
              value,
              style: CargoDesign(
                context,
              ).text(14, FontWeight.w800, lineHeight: 18),
            ),
      onTap: () async {
        await showSpFinanceModalSheet<void>(
          context: context,
          builder: (_) => _SettingEditor(
            title: _title(field),
            field: field,
            options: _options(field),
            mode: _mode(field),
            amount: _amount(field),
            isDefault: _isDefault,
            onSave: (value) => _save(field, value),
          ),
        );
      },
    );
  }

  Future<void> _save(_Setting field, Object value) async {
    final purchase = _purchase;
    if (purchase == null) {
      final updated = {..._defaults!, field.name: value};
      await widget.repository.saveDefaults(updated);
      if (mounted) setState(() => _defaults = updated);
    } else {
      final update = field == _Setting.deliveryRule
          ? <String, dynamic>{'action': 'rule', 'rule': value}
          : <String, dynamic>{
              'action': 'earning_rules',
              'goodsMarkup': field == _Setting.goodsMarkup
                  ? value
                  : purchase.json['goodsMarkup'],
              'workMode': field == _Setting.workMode
                  ? value
                  : purchase.json['workMode'],
            };
      final updated = await widget.repository.update(widget.purchaseId!, {
        'version': purchase.version,
        ...update,
      });
      if (mounted) setState(() => _purchase = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    Widget heading(String label) =>
        Text(label, style: design.text(17, FontWeight.w800, lineHeight: 22));
    if (!_isDefault) {
      return SpFinanceModalSurface(
        title: _t('Правила заработка', '盈利规则'),
        icon: Icons.tune,
        showCloseButton: false,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: design.inset,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: SpWorkflowRow(
                  title: tr(
                    context,
                    ru: 'Только для СП №${widget.purchaseId}',
                    en: 'For group buy only №${widget.purchaseId}',
                    be: 'Толькі для СП №${widget.purchaseId}',
                    zh: '仅用于采购 №${widget.purchaseId}',
                  ),
                  subtitle: _t(
                    'Можно заменить правила по умолчанию.',
                    '可以覆盖默认规则。',
                  ),
                  icon: 'sp22Wallet',
                ),
              ),
              CargoProfileCard(
                children: [
                  _row(_Setting.goodsMarkup, 'helpBox'),
                  const CargoProfileDivider(),
                  _row(_Setting.deliveryRule, 'procurementDelivery'),
                  const CargoProfileDivider(),
                  _row(_Setting.workMode, 'sp22Wallet'),
                ],
              ),
              Text(
                _t(
                  'Проведённые оплаты остаются в истории.',
                  '已记录的付款会保留在历史记录中。',
                ),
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
        footer: SpWorkflowButton(
          _t('Готово', '完成'),
          outline: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      );
    }
    return ListView(
      padding: cargoProfilePagePadding(context),
      children: [
        SpPageHeader(
          title: _t('Настройки по умолчанию', '默认设置'),
          fallbackRoute: '/sp-finance',
        ),
        const SizedBox(height: 16),
        Text(
          _t(
            'Эти правила подставляются при создании новой СП.',
            '创建采购时将套用这些规则。',
          ),
          style: design.text(
            14,
            FontWeight.w600,
            lineHeight: 19,
            color: design.secondary,
          ),
        ),
        const SizedBox(height: 17),
        if (_error case final error?)
          CargoProfileCard(
            children: [
              SpWorkflowRow(
                title: error,
                subtitle: _t('Повторить', '重试'),
                onTap: _load,
              ),
            ],
          )
        else if (_defaults == null)
          const AppSkeleton(kind: SkeletonKind.row, count: 4)
        else ...[
          heading(_t('Товары', '商品')),
          const SizedBox(height: 17),
          CargoProfileCard(
            children: [
              _row(_Setting.currency, 'sp22Exchange'),
              const CargoProfileDivider(),
              _row(_Setting.goodsMarkup, 'sp22Wallet'),
            ],
          ),
          const SizedBox(height: 17),
          heading(_t('Доставка и работа', '配送和服务')),
          const SizedBox(height: 17),
          CargoProfileCard(
            children: [
              _row(_Setting.deliveryRule, 'procurementDelivery'),
              const CargoProfileDivider(),
              _row(_Setting.workMode, 'sp22Wallet'),
            ],
          ),
        ],
      ],
    );
  }
}

class _SettingEditor extends StatefulWidget {
  const _SettingEditor({
    required this.title,
    required this.field,
    required this.options,
    required this.mode,
    required this.amount,
    required this.isDefault,
    required this.onSave,
  });

  final String title;
  final _Setting field;
  final List<(String, String)> options;
  final String mode;
  final int amount;
  final bool isDefault;
  final Future<void> Function(Object value) onSave;

  @override
  State<_SettingEditor> createState() => _SettingEditorState();
}

class _SettingEditorState extends State<_SettingEditor> {
  late String _mode = widget.mode;
  late final _number = TextEditingController(
    text: widget.amount == 0
        ? ''
        : widget.amount % 100 == 0
        ? '${widget.amount ~/ 100}'
        : (widget.amount / 100).toStringAsFixed(2),
  );
  String? _error;
  bool _saving = false;

  bool get _hasNumber =>
      (_isAmountSetting && _mode != 'cost' && _mode != 'none');
  bool get _isAmountSetting =>
      widget.field == _Setting.goodsMarkup ||
      widget.field == _Setting.deliveryRule;

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  void _select(String value) {
    if (value == _mode || _saving) return;
    setState(() {
      _mode = value;
      _number.clear();
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final value = _hasNumber
        ? double.tryParse(_number.text.trim().replaceAll(',', '.'))
        : 0.0;
    final limit = _mode == 'percent' ? 10000 : 10000000000;
    if (value == null || !value.isFinite || value < 0 || value > limit) {
      setState(
        () => _error = tr(context, ru: 'Проверьте значение', zh: '请检查数值'),
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        _isAmountSetting
            ? {'mode': _mode, 'value': (value * 100).round()}
            : _mode,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final design = CargoDesign(context);
    return PopScope(
      canPop: !_saving,
      child: SpFinanceModalSurface(
        title: widget.title,
        icon: Icons.tune,
        showCloseButton: false,
        keyboardAware: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              if (widget.field == _Setting.goodsMarkup ||
                  widget.field == _Setting.currency)
                SpWorkflowSegments(
                  options: widget.options,
                  selected: _mode,
                  onSelected: _select,
                )
              else
                CargoProfileCard(
                  children: [
                    for (final (index, option) in widget.options.indexed) ...[
                      if (index > 0) const CargoProfileDivider(),
                      SpWorkflowRow(
                        title: option.$2,
                        selected: option.$1 == _mode,
                        leading: Icon(
                          option.$1 == _mode
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 18,
                          color: option.$1 == _mode
                              ? design.accent
                              : design.secondary,
                        ),
                        showChevron: false,
                        onTap: () => _select(option.$1),
                      ),
                    ],
                  ],
                ),
              if (_hasNumber)
                AbsorbPointer(
                  absorbing: _saving,
                  child: ProcurementField(
                    controller: _number,
                    label: widget.field == _Setting.goodsMarkup
                        ? (widget.isDefault
                              ? t('Наценка по умолчанию', '默认加价')
                              : t('Наценка для этой СП', '本采购加价'))
                        : t('Величина тарифа', '费率'),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    suffix: Text(
                      _mode == 'percent'
                          ? '%'
                          : _mode == 'per_kg'
                          ? '₽/кг'
                          : '₽',
                    ),
                  ),
                ),
              if (widget.isDefault)
                Text(
                  t(
                    'Значение подставится при создании следующей СП.',
                    '创建下一次采购时会套用该值。',
                  ),
                  style: design.text(
                    14,
                    FontWeight.w600,
                    lineHeight: 19,
                    color: design.secondary,
                  ),
                ),
              if (_error case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
        footer: SpWorkflowButton(
          widget.isDefault
              ? t('Сохранить по умолчанию', '保存默认设置')
              : t('Сохранить для этой СП', '保存到本采购'),
          icon: 'procurementCheck',
          onPressed: _saving ? null : _save,
        ),
      ),
    );
  }
}
