import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import 'post_city.dart';
import 'post_design.dart';
import 'post_payment.dart';
import 'post_widgets.dart';

class PostCalculator extends ConsumerStatefulWidget {
  const PostCalculator({super.key, required this.data});
  final PostRecord data;
  @override
  ConsumerState<PostCalculator> createState() => _PostCalculatorState();
}

class _PostCalculatorState extends ConsumerState<PostCalculator> {
  final _fields = List.generate(4, (_) => TextEditingController());
  PostRecord? _city;
  double? _total;
  bool get _result => _total != null;
  bool _loading = false;
  int _revision = 0;
  Object? _error;
  String _mode = 'pickup';

  void _invalidate() {
    _revision++;
    _loading = false;
    _total = null;
    _error = null;
  }

  Future<void> _calculate() async {
    if (_loading) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final revision = ++_revision;
    setState(() {
      _loading = true;
      _error = null;
      _total = null;
    });
    try {
      final total = await ref
          .read(postApiProvider)
          .estimate(
            cityCode: _city!['code'] as int,
            mode: _mode,
            weightGrams: (_weight! * 1000).round(),
            lengthCm: int.parse(_fields[1].text),
            widthCm: int.parse(_fields[2].text),
            heightCm: int.parse(_fields[3].text),
          );
      if (!mounted || revision != _revision) return;
      setState(() {
        _total = total;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || revision != _revision) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  String _method(String mode) => mode == 'door'
      ? tr(context, ru: 'До двери', zh: '送货上门')
      : tr(context, ru: 'До ПВЗ', zh: '送至自提点');

  Widget _methods(PostDesign d) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final mode in ['pickup', 'door'])
            ChoiceChip(
              label: Text(_method(mode)),
              selected: mode == _mode,
              onSelected: (select) {
                if (!select) return;
                setState(() {
                  _mode = mode;
                  _invalidate();
                });
              },
            ),
        ],
      ),
      if (_loading) const LinearProgressIndicator(),
      if (_error != null)
        Text(
          _error is FormatException
              ? tr(
                  context,
                  ru: 'Стоимость до города пока недоступна. Повторите расчёт позже.',
                  zh: '暂时无法计算到该城市的运费，请稍后重试。',
                )
              : postErrorText(context, _error!),
          style: d.text(14, FontWeight.w600, color: d.warning),
        ),
    ],
  );

  double? get _weight => double.tryParse(_fields[0].text.replaceAll(',', '.'));
  bool get _validWeight =>
      _weight != null &&
      _weight! > 0 &&
      _weight! <= 250 &&
      RegExp(r'^\d+(?:[,.]\d{1,3})?$').hasMatch(_fields[0].text);
  bool get _validSize => _fields.skip(1).every((field) {
    final value = int.tryParse(field.text) ?? 0;
    return value >= 1 && value <= 300;
  });
  @override
  void dispose() {
    for (final field in _fields) {
      field.dispose();
    }
    super.dispose();
  }

  void _back() {
    if (_result) {
      setState(_invalidate);
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final valid =
        _validWeight && _validSize && _city != null && postEnabled(widget.data);
    final labels = [
      tr(context, ru: 'Вес, кг', zh: '重量（公斤）'),
      tr(context, ru: 'Длина', zh: '长'),
      tr(context, ru: 'Ширина', zh: '宽'),
      tr(context, ru: 'Высота', zh: '高'),
    ];
    final inputSize = d.wide ? 15.0 : 14.5;
    final inputHeight = d.wide ? 18 / 15 : 17 / 14.5;
    Widget field(int index) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          labels[index],
          style: d.text(
            d.wide ? 13 : 12,
            FontWeight.w700,
            color: d.secondary,
            height: d.wide ? 15 / 13 : 14 / 12,
          ),
        ),
        SizedBox(height: d.wide ? 8 : 5),
        Semantics(
          label: labels[index],
          child: TextField(
            key: ValueKey('post.measure.$index'),
            controller: _fields[index],
            onChanged: (_) => setState(_invalidate),
            keyboardType: TextInputType.numberWithOptions(decimal: index == 0),
            textInputAction: index == 3
                ? TextInputAction.done
                : TextInputAction.next,
            inputFormatters: [
              index == 0
                  ? FilteringTextInputFormatter.allow(RegExp(r'[0-9,.]'))
                  : FilteringTextInputFormatter.digitsOnly,
            ],
            maxLength: index == 0 ? 8 : 3,
            style: d.text(inputSize, FontWeight.w700, height: inputHeight),
            decoration: InputDecoration(
              counterText: '',
              fillColor: d.wide || d.bubble ? d.inset : d.surface,
              contentPadding: EdgeInsets.symmetric(
                horizontal: d.wide ? 8 : 7,
                vertical: d.wide ? 14 : 13.5,
              ),
              hintStyle: d.text(
                inputSize,
                FontWeight.w500,
                height: inputHeight,
                color: d.secondary,
              ),
              hintText: index == 0
                  ? tr(context, ru: 'Например, 1,20', zh: '例如 1.20')
                  : '—',
            ),
          ),
        ),
      ],
    );
    final invalidSize = _fields
        .skip(1)
        .any(
          (f) =>
              f.text.isNotEmpty &&
              ((int.tryParse(f.text) ?? 0) < 1 ||
                  (int.tryParse(f.text) ?? 0) > 300),
        );
    final hint = _fields.first.text.isNotEmpty && !_validWeight
        ? tr(
            context,
            ru: 'Укажите вес до 250 кг с точностью до грамма.',
            zh: '重量上限为 250 公斤，最多三位小数。',
          )
        : invalidSize
        ? tr(
            context,
            ru: 'Каждый размер должен быть от 1 до 300 см.',
            zh: '每个尺寸应为 1 至 300 厘米。',
          )
        : tr(
            context,
            ru: 'Укажите вес, размеры и город для расчёта.',
            zh: '请填写重量、尺寸并选择城市。',
          );
    if (d.wide) return _wide(d, field, valid, hint);
    return PopScope(
      canPop: !_result,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _result) _back();
      },
      child: PostPage(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                key: ValueKey(_result),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: [
                  PostSectionTitle(
                    _result
                        ? tr(context, ru: 'Стоимость доставки', zh: '配送费用')
                        : tr(context, ru: 'Калькулятор\nдоставки', zh: '运费计算器'),
                    onBack: _back,
                    subtitle: _result
                        ? null
                        : tr(
                            context,
                            ru: 'Для отправки из Китая в Россию.',
                            zh: '从中国寄往俄罗斯。',
                          ),
                  ),
                  if (_result)
                    ..._summary(d)
                  else ...[
                    const SizedBox(height: 20),
                    field(0),
                    const SizedBox(height: 22),
                    Text(
                      tr(context, ru: 'Габариты, см', zh: '尺寸（厘米）'),
                      style: d.text(17, FontWeight.w800, height: 20 / 17),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tr(context, ru: 'Внешние размеры упаковки', zh: '包裹外部尺寸'),
                      style: d.text(
                        13,
                        FontWeight.w500,
                        color: d.secondary,
                        height: 15 / 13,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      spacing: 8,
                      children: [
                        for (int i = 1; i <= 3; i++) Expanded(child: field(i)),
                      ],
                    ),
                    const SizedBox(height: 26),
                    Text(
                      tr(context, ru: 'Город получения', zh: '收货城市'),
                      style: d.text(16, FontWeight.w800, height: 19 / 16),
                    ),
                    const SizedBox(height: 11),
                    _cityButton(d),
                    _methods(d),
                    const SizedBox(height: 18),
                    if (!valid)
                      Text(
                        hint,
                        style: d.text(13, FontWeight.w500, color: d.secondary),
                      ),
                  ],
                  const SizedBox(height: 20),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, _result ? 13 : 15),
              child: Column(
                spacing: 8,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_result) ...[
                    PostFormButton(
                      tr(context, ru: 'Изменить параметры', zh: '修改参数'),
                      onPressed: _back,
                    ),
                    PostFormButton(
                      tr(context, ru: 'На главную', zh: '返回首页'),
                      onPressed: () => Navigator.pop(context),
                      outlined: true,
                    ),
                  ] else
                    PostFormButton(
                      tr(context, ru: 'Рассчитать', zh: '计算'),
                      onPressed: valid && !_loading ? _calculate : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cityButton(PostDesign d) {
    final region = _city?['region']?.toString();
    final name = _city?['city']?.toString();
    final radius = BorderRadius.circular(d.wide ? d.controlRadius : d.radius);
    return DecoratedBox(
      decoration: d.card(
        radius: d.wide ? d.controlRadius : d.radius,
        color: d.wide ? d.inset : d.surface,
        shadow: d.bubble && !d.wide,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const ValueKey('post.calc.city'),
          borderRadius: radius,
          onTap: () async {
            FocusManager.instance.primaryFocus?.unfocus();
            final selection = await pickPostCity(context);
            if (!mounted || selection == null) return;
            setState(() {
              _city = selection;
              _invalidate();
            });
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: d.wide ? 48 : 61),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 6, 10, 8),
              child: Row(
                spacing: 10,
                children: [
                  PostIcon('pin', size: d.wide ? 19 : 21, color: d.accent),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 5,
                      children: [
                        Text(
                          name ??
                              tr(context, ru: 'Выберите город', zh: '请选择城市'),
                          style: d.text(
                            15,
                            d.wide
                                ? name == null
                                      ? FontWeight.w500
                                      : FontWeight.w700
                                : FontWeight.w800,
                            height: 18 / 15,
                            color: name == null ? d.secondary : d.ink,
                          ),
                        ),
                        if (!d.wide &&
                            region != null &&
                            region.isNotEmpty &&
                            region != name)
                          Text(
                            region,
                            style: d.text(
                              12,
                              FontWeight.w500,
                              height: 14 / 12,
                              color: d.secondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PostIcon('chevron', size: 17, color: d.secondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _price() => postRub(context, _total);

  String get _included => tr(
    context,
    ru: 'В сумму входят доставка до города, оформление и упаковка. Цена предварительная. Пошлину и дополнительные услуги учтём при выставлении счёта.',
    zh: '预估费用含送至目的城市的运费、手续及包装费。关税和附加服务费将在出账时计算。',
  );

  Widget _wide(
    PostDesign d,
    Widget Function(int) field,
    bool valid,
    String hint,
  ) {
    final parameters = PostCard(
      padding: const EdgeInsets.fromLTRB(21, 21, 21, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr(context, ru: 'Параметры посылки', zh: '包裹信息'),
            style: d.text(19, FontWeight.w800, height: 23 / 19),
          ),
          const SizedBox(height: 22),
          field(0),
          const SizedBox(height: 24),
          Text(
            tr(context, ru: 'Габариты упаковки, см', zh: '包装尺寸（厘米）'),
            style: d.text(16, FontWeight.w800, height: 19 / 16),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [for (int i = 1; i <= 3; i++) Expanded(child: field(i))],
          ),
          const SizedBox(height: 24),
          Text(
            tr(context, ru: 'Город получения', zh: '收货城市'),
            style: d.text(
              14,
              FontWeight.w700,
              color: d.secondary,
              height: 17 / 14,
            ),
          ),
          const SizedBox(height: 9),
          _cityButton(d),
          _methods(d),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: PostWideButton(
              tr(context, ru: 'Рассчитать', zh: '计算'),
              width: 172,
              onPressed: valid && !_loading ? _calculate : null,
            ),
          ),
        ],
      ),
    );
    final show = valid && _result;
    final estimate = Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: show ? 206 : 136),
      decoration: d.card(color: show ? d.success : d.surface),
      padding: const EdgeInsets.fromLTRB(19, 19, 19, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tr(context, ru: 'Стоимость до города', zh: '到达目的城市的费用'),
            style: d.text(
              18,
              FontWeight.w800,
              color: show ? d.accent : d.ink,
              height: 21 / 18,
            ),
          ),
          if (!show) ...[
            const SizedBox(height: 18),
            Text(
              valid
                  ? tr(
                      context,
                      ru: 'Нажмите «Рассчитать», чтобы узнать стоимость доставки до выбранного города.',
                      zh: '点击计算，预估送至所选城市的费用。',
                    )
                  : hint,
              style: d.text(
                14,
                FontWeight.w500,
                color: d.secondary,
                height: 19 / 14,
              ),
            ),
          ] else ...[
            const SizedBox(height: 11),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _price(),
                style: d.text(40, FontWeight.w800, height: 46 / 40),
              ),
            ),
            const SizedBox(height: 11),
            Text(
              [
                _city!['city'],
                '${_fields.first.text} ${tr(context, ru: "кг", zh: "公斤")}',
                '${_fields.skip(1).map((f) => f.text).join(' × ')} ${tr(context, ru: "см", zh: "厘米")}',
              ].join('   ·   '),
              style: d.text(14, FontWeight.w700),
            ),
            const SizedBox(height: 15),
            Text(
              _method(_mode),
              style: d.text(13, FontWeight.w700, color: d.secondary),
            ),
            const SizedBox(height: 10),
            Text(
              _included,
              style: d.text(13, FontWeight.w500, color: d.secondary),
            ),
          ],
        ],
      ),
    );
    return PostPage(
      child: ListView(
        padding: EdgeInsets.zero,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          PostWideTitle(
            tr(context, ru: 'Калькулятор доставки', zh: '运费计算器'),
            subtitle: tr(
              context,
              ru: 'Для отправки из Китая в Россию.',
              zh: '从中国寄往俄罗斯。',
            ),
          ),
          const SizedBox(height: 24),
          if (d.desktop)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 20,
              children: [
                Expanded(flex: 670, child: parameters),
                Expanded(flex: 466, child: estimate),
              ],
            )
          else ...[
            parameters,
            const SizedBox(height: 20),
            estimate,
          ],
        ],
      ),
    );
  }

  List<Widget> _summary(PostDesign d) {
    final kg = NumberFormat(
      '0.00#',
      AppCopy.languageOf(context),
    ).format(_weight);
    final values = [
      (
        tr(context, ru: 'Город получения', zh: '收货城市'),
        _city!['city'].toString(),
      ),
      (
        tr(context, ru: 'Вес', zh: '重量'),
        tr(context, ru: '$kg кг', be: '$kg кг', en: '$kg kg', zh: '$kg 公斤'),
      ),
      (
        tr(context, ru: 'Габариты', zh: '尺寸'),
        _fields.skip(1).map((e) => e.text).join(' × ') +
            tr(context, ru: ' см', zh: ' 厘米'),
      ),
    ];
    return [
      SizedBox(height: MediaQuery.sizeOf(context).width <= 320 ? 15 : 12),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 15, 14, 22),
        decoration: BoxDecoration(
          color: d.success,
          borderRadius: BorderRadius.circular(d.radius),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(context, ru: 'Стоимость до города', zh: '到达目的城市的费用'),
              style: d.text(
                14,
                FontWeight.w700,
                color: d.accent,
                height: 17 / 14,
              ),
            ),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _price(),
                style: d.text(38, FontWeight.w800, height: 45 / 38),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _method(_mode),
              style: d.text(
                12,
                FontWeight.w700,
                color: d.secondary,
                height: 14 / 12,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 27),
      Text(
        tr(context, ru: 'Параметры посылки', zh: '包裹信息'),
        style: d.text(18, FontWeight.w800, height: 21 / 18),
      ),
      const SizedBox(height: 11),
      PostCard(
        padding: const EdgeInsets.fromLTRB(13, 0, 13, 8),
        child: Column(
          children: [
            for (final (i, value) in values.indexed) ...[
              if (i > 0) Divider(color: d.border, height: 3, thickness: 1),
              Padding(
                padding: const EdgeInsets.only(top: 13, bottom: 15),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        value.$1,
                        style: d.text(
                          14,
                          FontWeight.w500,
                          color: d.secondary,
                          height: 17 / 14,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        value.$2,
                        style: d.text(14, FontWeight.w800, height: 17 / 14),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 17),
      Text(
        _included,
        style: d.text(14, FontWeight.w500, height: 1.45, color: d.secondary),
      ),
    ];
  }
}
