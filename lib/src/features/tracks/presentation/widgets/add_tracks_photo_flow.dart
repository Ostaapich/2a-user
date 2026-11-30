import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/ui/cargo_design.dart';
import '../../../../core/utils/error_utils.dart';
import '../../../../core/utils/locale_text.dart';
import '../../domain/photo_report_options.dart';
import 'track_sheet_surface.dart';

class AddTracksStepHeader extends StatelessWidget {
  const AddTracksStepHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = 'trackAdd',
  });

  final String title;
  final String subtitle;
  final String icon;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 49),
      child: Row(
        spacing: 8,
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: design.muted,
              borderRadius: BorderRadius.circular(11),
            ),
            child: CargoIcon(icon, width: 21, height: 21, color: design.ink),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: design.text(
                      MediaQuery.sizeOf(context).width <= 360 ? 21 : 23,
                      FontWeight.w800,
                      lineHeight: 27,
                    ),
                  ),
                ),
                Text(
                  subtitle,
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
        ],
      ),
    );
  }
}

enum _ReportChoice { none, standard, custom }

typedef AddTracksWithReports =
    Future<void> Function(
      String requestId,
      Map<String, PhotoReportSelection> reports,
    );

class AddTracksPhotoFlow extends StatefulWidget {
  const AddTracksPhotoFlow({
    super.key,
    required this.trackNumbers,
    required this.loadOptions,
    required this.onSubmit,
    required this.onBack,
    required this.onAddWithoutPhotos,
  });

  final List<String> trackNumbers;
  final Future<PhotoReportOptions> Function() loadOptions;
  final AddTracksWithReports onSubmit;
  final VoidCallback onBack;
  final VoidCallback onAddWithoutPhotos;

  @override
  State<AddTracksPhotoFlow> createState() => _AddTracksPhotoFlowState();
}

class _AddTracksPhotoFlowState extends State<AddTracksPhotoFlow> {
  final _choices = <String, _ReportChoice>{};
  final _wishes = <String, String>{};
  PhotoReportOptions? _options;
  late Future<PhotoReportOptions> _loadingOptions;
  bool _sending = false;
  bool _reviewing = false;
  bool _quoteChanged = false;
  bool _needsSameBatch = false;
  String? _requestId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadingOptions = widget.loadOptions();
  }

  bool get _standard =>
      _options?.standard.enabled == true &&
      _priceCents(_options?.standard.priceUsd) == 0;
  bool get _custom =>
      _options?.custom.enabled == true &&
      (_priceCents(_options?.custom.priceUsd) ?? 0) > 0;
  List<String> get _paid => widget.trackNumbers
      .where((number) => _choices[number] == _ReportChoice.custom)
      .toList(growable: false);

  int? _priceCents(String? price) {
    if (price == null || !RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(price)) {
      return null;
    }
    final parts = price.split('.');
    final dollars = int.tryParse(parts.first);
    if (dollars == null || dollars > 1000000) return null;
    return dollars * 100 +
        (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
  }

  String _usd(int cents) {
    final amount = NumberFormat.decimalPatternDigits(
      locale: isZh(context) ? 'zh' : 'ru',
      decimalDigits: 2,
    ).format(cents / 100);
    return '\$$amount';
  }

  int get _customPrice => _priceCents(_options?.custom.priceUsd) ?? 0;

  void _reload() => setState(() {
    _choices.clear();
    _options = null;
    _error = null;
    _quoteChanged = false;
    _needsSameBatch = false;
    _requestId = null;
    _reviewing = false;
    _loadingOptions = widget.loadOptions();
  });

  Future<void> _choose(String number) async {
    var choice = _choices[number] ?? _ReportChoice.none;
    var wish = _wishes[number] ?? '';
    final selected = await showCargoTrackSheet<_ReportChoice>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final design = CargoDesign(context);
          final taskLabel = tr(
            context,
            ru: 'Что нужно проверить? *',
            zh: '需要检查什么？*',
          );
          Widget option(_ReportChoice value, String detail) => _PhotoOptionRow(
            title: _choiceTitle(context, value),
            subtitle: detail,
            selected: choice == value,
            onTap: () => update(() => choice = value),
          );
          return TrackSheetSurface(
            cargo: true,
            icon: Icons.photo_camera_outlined,
            title: tr(context, ru: 'Выберите фотоотчёт', zh: '选择拍照报告'),
            subtitle: number,
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                FilledButton(
                  onPressed:
                      choice == _ReportChoice.custom && wish.trim().isEmpty
                      ? null
                      : () => Navigator.of(context).pop(choice),
                  style: design.filled(height: 46),
                  child: Text(tr(context, ru: 'Выбрать', zh: '选择')),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    tr(context, ru: 'Назад', zh: '返回'),
                    style: design.text(14, FontWeight.w800),
                  ),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                option(
                  _ReportChoice.none,
                  tr(context, ru: 'Только добавить трек', zh: '仅添加运单'),
                ),
                if (_standard)
                  option(
                    _ReportChoice.standard,
                    tr(context, ru: 'Бесплатно', zh: '免费'),
                  ),
                if (_custom) option(_ReportChoice.custom, _usd(_customPrice)),
                if (choice == _ReportChoice.custom)
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: design.box(color: design.inset),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 8,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            taskLabel,
                            style: design.text(16, FontWeight.w800),
                          ),
                        ),
                        Semantics(
                          label: taskLabel,
                          child: TextFormField(
                            key: ValueKey('add-tracks-wish-$number'),
                            initialValue: wish,
                            minLines: 3,
                            maxLines: 6,
                            maxLength: 10000,
                            keyboardType: TextInputType.multiline,
                            textCapitalization: TextCapitalization.sentences,
                            onChanged: (value) => update(() => wish = value),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: design.surface,
                              hintText: tr(
                                context,
                                ru: 'Например, сфотографируйте размер на бирке',
                                zh: '例如，请拍摄标签上的尺码',
                              ),
                              counterText: '',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
    if (!mounted || selected == null) return;
    setState(() {
      if (selected == _ReportChoice.none) {
        _choices.remove(number);
      } else {
        _choices[number] = selected;
      }
      if (selected == _ReportChoice.custom) {
        _wishes[number] = wish.trim();
      }
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_sending) return;
    final options = _options!;
    final reports = {
      for (final entry in _choices.entries)
        entry.key: switch (entry.value) {
          _ReportChoice.standard => PhotoReportSelection(
            'standard',
            null,
            options.standard.priceUsd,
          ),
          _ => PhotoReportSelection(
            'custom',
            _wishes[entry.key],
            options.custom.priceUsd,
          ),
        },
    };
    final requestId = _requestId ??= const Uuid().v4();
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.onSubmit(requestId, reports);
    } catch (error) {
      if (!mounted) return;
      final response = error is DioException ? error.response : null;
      final data = response?.data;
      final code = data is Map ? data['code'] : null;
      final priceChanged =
          code == 'photo_report_price_changed' ||
          code == 'photo_report_type_disabled';
      final status = response?.statusCode;
      final unknown = (status == null || status >= 500) && error is! StateError;
      setState(() {
        _quoteChanged = priceChanged;
        _needsSameBatch = unknown;
        _error = priceChanged
            ? tr(
                context,
                ru: 'Стоимость или доступность фотоотчёта изменилась. Обновите варианты и подтвердите выбор.',
                zh: '报告的价格或可用性已更改，请更新选项后确认。',
              )
            : unknown
            ? tr(
                context,
                ru: 'Сервер не подтвердил результат. Повторите тот же запрос для проверки.',
                zh: '服务器未确认结果，请重试同一请求以核实。',
              )
            : (error is StateError)
            ? tr(
                context,
                ru: 'Код клиента изменился. Откройте форму заново для нужного кода.',
                zh: '客户代码已变更，请重新打开表单。',
              )
            : ErrorUtils.getErrorInfo(error).getMessage(context);
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PhotoReportOptions>(
    future: _loadingOptions,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _section(
          title: tr(context, ru: 'Фотоотчёты для треков', zh: '运单拍照报告'),
          subtitle: tr(context, ru: 'Загружаем варианты', zh: '正在加载可用选项'),
          children: [
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
          ],
        );
      }
      _options = snapshot.data;
      if (snapshot.hasError ||
          _options?.supportsTrackBatch != true ||
          (!_standard && !_custom)) {
        return _section(
          title: tr(context, ru: 'Фотоотчёты для треков', zh: '运单拍照报告'),
          subtitle: tr(context, ru: 'Варианты недоступны', zh: '选项暂不可用'),
          children: [
            _notice(
              snapshot.hasError
                  ? ErrorUtils.getErrorInfo(snapshot.error).getMessage(context)
                  : _options?.supportsTrackBatch != true
                  ? tr(
                      context,
                      ru: 'Сервер пока не поддерживает добавление треков с фотоотчётами. Добавьте треки и проверьте доступность запроса в карточке посылки.',
                      zh: '服务器暂不支持在添加运单时请求拍照报告。添加运单后，可在包裹详情中查看是否支持拍照报告。',
                    )
                  : tr(
                      context,
                      ru: 'Для этого кода сейчас нет доступных фотоотчётов.',
                      zh: '该客户代码暂时没有可用的拍照报告。',
                    ),
            ),
            if (snapshot.hasError)
              _outline(tr(context, ru: 'Повторить', zh: '重试'), _reload),
            _primary(
              tr(context, ru: 'Просто добавить', zh: '仅添加运单'),
              widget.onAddWithoutPhotos,
            ),
            _back(widget.onBack),
          ],
        );
      }
      return _reviewing || _sending || _needsSameBatch || _quoteChanged
          ? _review()
          : _selection();
    },
  );

  Widget _selection() {
    final design = CargoDesign(context);
    final paid = _paid.length;
    return _section(
      title: tr(context, ru: 'Фотоотчёты для треков', zh: '运单拍照报告'),
      subtitle: tr(
        context,
        ru: 'Выберите вариант для каждой посылки',
        zh: '为每个包裹选择报告类型',
      ),
      children: [
        if (_standard && widget.trackNumbers.length > 1)
          _outline(
            tr(context, ru: 'Бесплатный для всех', zh: '全部选择免费报告'),
            () => setState(() {
              for (final number in widget.trackNumbers) {
                _choices[number] = _ReportChoice.standard;
              }
            }),
          ),
        for (final number in widget.trackNumbers)
          _PhotoOptionRow(
            title: number,
            subtitle: _choiceDescription(number),
            onTap: () => _choose(number),
          ),
        Text(
          _summary(),
          style: design.text(13, FontWeight.w600, color: design.secondary),
        ),
        _primary(
          paid != 0
              ? tr(context, ru: 'Проверить стоимость', zh: '核对总费用')
              : tr(context, ru: 'Добавить треки', zh: '添加运单'),
          paid != 0 ? () => setState(() => _reviewing = true) : _submit,
        ),
        _back(widget.onBack),
      ],
    );
  }

  Widget _review() {
    final design = CargoDesign(context);
    final total = _usd(_paid.length * _customPrice);
    return _section(
      title: _sending
          ? tr(context, ru: 'Отправляем запросы', zh: '正在提交请求')
          : tr(context, ru: 'Подтверждение фотоотчётов', zh: '确认拍照报告'),
      subtitle: _summary(),
      children: [
        for (final number in _paid)
          _PhotoOptionRow(title: number, subtitle: _wishes[number] ?? ''),
        Text(
          tr(context, ru: 'Общая стоимость · $total', zh: '总费用 · $total'),
          style: design.text(16, FontWeight.w800),
        ),
        if (_error case final message?) _notice(message),
        if (_sending) const LinearProgressIndicator(),
        _primary(
          _quoteChanged
              ? tr(context, ru: 'Обновить варианты', zh: '更新选项')
              : _needsSameBatch
              ? tr(context, ru: 'Повторить запрос', zh: '重试请求')
              : tr(context, ru: 'Добавить треки и запросы', zh: '添加运单并提交报告请求'),
          _sending
              ? null
              : _quoteChanged
              ? _reload
              : _submit,
        ),
        if (!_sending && !_needsSameBatch)
          _back(
            () => setState(() {
              _reviewing = false;
              _error = null;
            }),
          ),
      ],
    );
  }

  String _summary() {
    final standard = _choices.values
        .where((choice) => choice == _ReportChoice.standard)
        .length;
    final paid = _paid.length;
    if (standard == 0 && paid == 0) {
      return tr(context, ru: 'Фотоотчёты не выбраны', zh: '尚未选择报告');
    }
    final cost = _usd(paid * _customPrice);
    return tr(
      context,
      ru: '$standard бесплатно, $paid по заданию · $cost',
      zh: '$standard 份免费，$paid 份定制 · $cost',
    );
  }

  String _choiceDescription(String number) => switch (_choices[number]) {
    _ReportChoice.standard => tr(
      context,
      ru: 'Стандартный · Бесплатно',
      zh: '标准报告 · 免费',
    ),
    _ReportChoice.custom => tr(
      context,
      ru: 'По заданию · ${_usd(_customPrice)}',
      zh: '定制检查 · ${_usd(_customPrice)}',
    ),
    _ => _choiceTitle(context, _ReportChoice.none),
  };

  String _choiceTitle(BuildContext context, _ReportChoice choice) =>
      switch (choice) {
        _ReportChoice.none => tr(context, ru: 'Без фото', zh: '无需照片'),
        _ReportChoice.standard => tr(
          context,
          ru: 'Стандартный фотоотчёт',
          zh: '标准拍照报告',
        ),
        _ReportChoice.custom => tr(
          context,
          ru: 'Проверка по заданию',
          zh: '定制检查',
        ),
      };

  Widget _section({
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      AddTracksStepHeader(title: title, subtitle: subtitle, icon: 'trackPhoto'),
      const SizedBox(height: 3),
      ...children,
    ],
  );

  Widget _primary(String label, VoidCallback? action) => FilledButton(
    onPressed: action,
    style: CargoDesign(context).filled(height: 46),
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _outline(String label, VoidCallback action) => OutlinedButton(
    onPressed: action,
    style: CargoDesign(context).outline(radius: 12, height: 42),
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _back(VoidCallback action) => TextButton(
    onPressed: action,
    child: Text(
      tr(context, ru: 'Назад', zh: '返回'),
      style: CargoDesign(context).text(14, FontWeight.w800),
    ),
  );

  Widget _notice(String label) {
    final design = CargoDesign(context);
    return Container(
      decoration: BoxDecoration(
        color: design.dangerFill,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(11),
      child: Text(
        label,
        style: design.text(13, FontWeight.w700, color: design.dangerInk),
      ),
    );
  }
}

class _PhotoOptionRow extends StatelessWidget {
  const _PhotoOptionRow({
    required this.title,
    required this.subtitle,
    this.selected,
    this.onTap,
  });

  final String title;
  final String subtitle;
  final bool? selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: selected == true ? design.muted : design.inset,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: design.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(13),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 61),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: design.text(15, FontWeight.w800, lineHeight: 19),
                      ),
                      Text(
                        subtitle,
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
                if (selected case final checked?)
                  Icon(
                    checked
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked,
                    size: 21,
                    color: checked ? design.ink : design.border,
                  )
                else if (onTap != null)
                  CargoIcon(
                    'trackActionNext',
                    width: 16,
                    height: 16,
                    color: design.secondary,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
