import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/persistence/shared_preferences_provider.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import '../data/post_recent_events.dart';
import 'post_city.dart';
import 'post_design.dart';
import 'post_pickup_map.dart';
import 'post_widgets.dart';

part 'post_checkout_form.dart';
part 'post_checkout_items.dart';
part 'post_passport.dart';
part 'post_declaration.dart';

Future<bool?> showPostTrackForm(
  BuildContext context,
  PostRecord config, {
  PostRecord? track,
}) => Navigator.of(context).push<bool>(
  MaterialPageRoute(
    builder: (_) => _TrackForm(config: config, track: track),
  ),
);

Future<String?> showPostShipmentForm(
  BuildContext context,
  PostRecord config, {
  PostRecord? photoTrack,
}) => Navigator.of(context).push<String>(
  MaterialPageRoute(
    builder: (_) => _ShipmentForm(config: config, photoTrack: photoTrack),
  ),
);

String? _required(BuildContext context, String? value) =>
    value == null || value.trim().isEmpty
    ? tr(context, ru: 'Заполните поле', zh: '请填写此项')
    : null;

InputDecoration _fieldDecoration(BuildContext context, {String? hint}) {
  final d = PostDesign(context);
  OutlineInputBorder border(Color color) => OutlineInputBorder(
    gapPadding: 0,
    borderRadius: BorderRadius.circular(d.bubble ? 18 : 8),
    borderSide: BorderSide(color: color),
  );
  final errorColor = !d.bubble
      ? const Color(0xffffc8c0)
      : const Color(0xffa23227);
  return InputDecoration(
    isDense: true,
    filled: true,
    fillColor: d.bubble ? d.inset : d.surface,
    hintText: hint,
    hintStyle: d.text(14.5, FontWeight.w500, color: d.secondary),
    contentPadding: const EdgeInsets.symmetric(horizontal: 11, vertical: 13.5),
    border: border(d.border),
    enabledBorder: border(d.border),
    disabledBorder: border(d.border),
    focusedBorder: border(d.accent),
    focusedErrorBorder: border(errorColor),
    errorBorder: border(errorColor),
    errorStyle: d.text(12, FontWeight.w700, color: errorColor),
    errorMaxLines: 3,
    counterText: '',
  );
}

Widget _text(
  BuildContext context,
  String label,
  TextEditingController controller, {
  Key? key,
  bool required = true,
  bool enabled = true,
  TextInputType? keyboard,
  String? Function(String?)? validator,
  int? maxLength,
  String? hint,
  bool sensitive = false,
  ValueChanged<String>? onChanged,
  String? externalError,
}) {
  final d = PostDesign(context);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: d.text(12, FontWeight.w700, height: 14 / 12, color: d.secondary),
      ),
      const SizedBox(height: 5),
      Semantics(
        label: label,
        child: TextFormField(
          key: key,
          controller: controller,
          forceErrorText: externalError,
          onChanged: onChanged,
          enabled: enabled,
          keyboardType: keyboard,
          textInputAction: TextInputAction.next,
          maxLength: maxLength,
          enableSuggestions: !sensitive,
          autocorrect: !sensitive,
          inputFormatters: keyboard == TextInputType.number
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          style: d.text(14.5, FontWeight.w700, height: 17 / 14.5),
          cursorColor: d.accent,
          decoration: _fieldDecoration(context, hint: hint),
          validator:
              validator ??
              (required ? (value) => _required(context, value) : null),
        ),
      ),
      const SizedBox(height: 5),
    ],
  );
}

class _TrackForm extends ConsumerStatefulWidget {
  const _TrackForm({required this.config, this.track, this.onSaved});
  final ValueChanged<List<PostRecord>>? onSaved;
  final PostRecord config;
  final PostRecord? track;

  @override
  ConsumerState<_TrackForm> createState() => _TrackFormState();
}

class _TrackFormState extends ConsumerState<_TrackForm> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(
    text: widget.track?['trackNumber'] as String?,
  );
  late final _items = _initialItems(widget.track);
  String? _draftMessage;
  String? _loadedDraft;
  String? _draftKey(int code) {
    final account = ref.read(postAccountProvider);
    if (account == null) return null;
    return 'post.declaration.v1.${account.$2}.${account.$1}.$code.${widget.track?['id'] ?? 'new'}';
  }

  Future<void> _saveDraft(String key) async {
    if (_busy) return;
    final value = jsonEncode({
      'number': _number.text,
      'items': [
        for (final item in _items)
          item.fields.map(
            (field, controller) => MapEntry(field, controller.text),
          ),
      ],
    });
    setState(() => _busy = true);
    var saved = false;
    try {
      saved = await ref.read(sharedPreferencesProvider).setString(key, value);
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved) _loadedDraft = key;
      _draftMessage = saved
          ? tr(
              context,
              ru: 'Черновик сохранён на этом устройстве',
              zh: '草稿已保存在此设备上',
            )
          : tr(
              context,
              ru: 'Не удалось сохранить черновик. Повторите попытку.',
              zh: '保存草稿失败，请重试。',
            );
    });
  }

  void _restore(String key, String value) {
    try {
      final draft = postRecord(jsonDecode(value));
      final rows = postRows(draft['items']);
      if (rows.isEmpty || rows.length > 50) throw const FormatException();
      final previous = _items.toList();
      setState(() {
        if (widget.track == null) _number.text = draft['number'] as String;
        _items
          ..clear()
          ..addAll(rows.map(_DeclarationFields.new));
        _loadedDraft = key;
        _draftMessage = null;
        _numberConflict = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final item in previous) {
          item.dispose();
        }
      });
    } catch (_) {
      setState(
        () => _draftMessage = tr(
          context,
          ru: 'Не удалось прочитать черновик. Заполните данные заново.',
          zh: '无法读取草稿，请重新填写。',
        ),
      );
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  int? _code;
  bool _busy = false;
  Object? _error;

  @override
  void dispose() {
    _number.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  PostRecord? _existing;
  bool _numberConflict = false;

  Future<void> _save(int? code) async {
    if (_busy || code == null || _form.currentState?.validate() != true) return;
    final api = ref.read(postApiProvider);
    final number = _number.text.trim().toUpperCase();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Updating an existing number overwrites its declaration. Confirm the
      // user wants to edit that track before sending an add request.
      if (widget.track == null) {
        final matches = await api.page('tracks', search: number);
        if (!mounted) return;
        final existing = postRows(
          matches['items'],
        ).where((row) => row['trackNumber'] == number).firstOrNull;
        if (existing != null) {
          setState(() {
            _numberConflict = true;
            _existing = existing;
          });
          return;
        }
      }
      await Future.wait([
        for (final item in _items)
          if (item.translating || item.scheduled) item.translate(api, _refresh),
      ]);
      if (!mounted) return;
      final declaration = _items.map((item) => item.toJson()).toList();
      await _storeDeclaration(api, code, number, declaration);
      if (!mounted) return;
      final key = _draftKey(code);
      if (key != null && _loadedDraft == key) {
        try {
          await ref.read(sharedPreferencesProvider).remove(key);
        } catch (_) {
          // A cache failure does not undo the saved declaration.
        }
        if (!mounted) return;
      }
      widget.onSaved?.call(declaration);
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openExisting() async {
    final saved = await showPostTrackForm(
      context,
      widget.config,
      track: _existing,
    );
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final codes = postClientCodes(widget.config);
    final code =
        _code ??
        widget.track?['clientCodeId'] as int? ??
        codes.firstOrNull?['id'] as int?;
    final adding = widget.track == null;
    final editable =
        widget.track?['shipmentId'] == null &&
        postEnabled(widget.config) &&
        codes.any((row) => row['id'] == code);
    final existing =
        _numberConflict &&
        _number.text.trim().toUpperCase() == _existing?['trackNumber'];
    final title = adding
        ? tr(context, ru: 'Добавить трек', zh: '添加运单')
        : tr(context, ru: 'Товар в треке', zh: '运单商品');
    final number = _text(
      context,
      tr(context, ru: 'Трек-номер', zh: '国内快递单号'),
      _number,
      key: const ValueKey('post.track.number'),
      enabled: adding && !_busy,
      maxLength: 80,
      onChanged: (_) {
        if (_numberConflict) {
          setState(() => _numberConflict = false);
        }
      },
      externalError: existing
          ? tr(context, ru: 'Этот трек уже добавлен', zh: '该运单已添加')
          : null,
      validator: (v) =>
          RegExp(r'^[A-Za-z0-9][A-Za-z0-9-]{2,79}$').hasMatch(v?.trim() ?? '')
          ? null
          : tr(context, ru: 'Проверьте трек-номер', zh: '请核对快递单号'),
    );
    final plus = editable && _items.length < 50
        ? TextButton.icon(
            icon: PostIcon('plus', color: d.accent),
            onPressed: _busy
                ? null
                : () => setState(() => _items.add(_DeclarationFields({}))),
            label: Text(
              tr(context, ru: 'Ещё товар в этом треке', zh: '此运单还有商品'),
            ),
          )
        : null;
    final submitLabel = _busy
        ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
        : existing
        ? tr(context, ru: 'Открыть существующий трек', zh: '打开已有运单')
        : adding
        ? title
        : tr(context, ru: 'Сохранить', zh: '保存');
    final VoidCallback? submit = _busy
        ? null
        : existing
        ? _openExisting
        : () => _save(code);
    const submitKey = ValueKey('post.track.submit');
    void back() {
      if (!_busy) Navigator.of(context).pop();
    }

    final account = ref.watch(postAccountProvider);
    final key = account == null || code == null || !editable
        ? null
        : _draftKey(code);
    final draft = key == null
        ? null
        : ref.watch(sharedPreferencesProvider).getString(key);
    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (adding && codes.length > 1)
          _CodePicker(
            codes: codes,
            selected: code,
            onChanged: (value) {
              if (_busy) return;
              setState(() {
                _code = value;
                _draftMessage = null;
                _loadedDraft = null;
              });
            },
          ),

        if (draft != null && key != null && _loadedDraft != key)
          TextButton(
            onPressed: _busy ? null : () => _restore(key, draft),
            child: Text(tr(context, ru: 'Восстановить черновик', zh: '恢复草稿')),
          ),
        if (postRows(widget.track?['declaration']).isEmpty &&
            postRows(widget.track?['suggestedDeclaration']).isNotEmpty)
          Text(
            tr(
              context,
              ru: 'Данные из Store. Проверьте состав, количество, цену и страну производства перед сохранением.',
              zh: '已从商城填入，请核对商品、数量、价格和原产国后保存。',
            ),
            style: d.text(14, FontWeight.w600, color: d.secondary),
          ),
        if (!d.wide) ...[number, if (!existing) const SizedBox(height: 13)],
        for (final (i, item) in _items.indexed)
          KeyedSubtree(
            key: ObjectKey(item),
            child: _declaration(
              context,
              item,
              i,
              editable && !_busy,
              number: d.wide && i == 0 ? number : null,
            ),
          ),
        if (plus != null && !d.wide) plus,
        if (key != null)
          TextButton(
            onPressed: _busy ? null : () => _saveDraft(key),
            child: Text(
              draft != null && _loadedDraft != key
                  ? tr(context, ru: 'Заменить черновик', zh: '覆盖草稿')
                  : tr(context, ru: 'Сохранить черновик', zh: '保存草稿'),
            ),
          ),
        if (_draftMessage != null)
          Semantics(
            liveRegion: true,
            child: Text(_draftMessage!, style: d.text(13, FontWeight.w600)),
          ),
        if (_error != null)
          Text(
            postErrorText(context, _error!),
            style: d.text(14, FontWeight.w700, color: d.warning),
          ),
        if (code == null)
          Text(
            tr(
              context,
              ru: 'Нет доступных кодов клиента. Обновите список или обратитесь в поддержку.',
              zh: '没有可用客户编号，请刷新列表或联系客服。',
            ),
            style: d.text(14, FontWeight.w700, color: d.warning),
          ),

        if (editable && d.wide) ...[
          const SizedBox(height: 24),
          Row(
            spacing: 20,
            children: [
              Expanded(
                child: Align(alignment: Alignment.centerLeft, child: plus),
              ),
              Flexible(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: PostWideButton(
                    submitLabel,
                    key: submitKey,
                    width: existing ? 270 : 156,
                    onPressed: submit,
                  ),
                ),
              ),
            ],
          ),
        ] else if (editable) ...[
          const SizedBox(height: 12),
          PostFormButton(submitLabel, key: submitKey, onPressed: submit),
        ],
      ],
    );
    return PopScope(
      canPop: !_busy,
      child: PostPage(
        tab: PostTab.tracks,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: d.wide
                ? EdgeInsets.zero
                : const EdgeInsets.fromLTRB(16, 0, 16, 24),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (d.wide) ...[
                  PostWideTitle(
                    title,
                    onBack: back,
                    subtitle: tr(
                      context,
                      ru: 'Данные товара для склада 2A Post',
                      zh: '2A Post 仓库的商品资料',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 850),
                      child: PostCard(
                        padding: const EdgeInsets.fromLTRB(17, 20, 17, 22),
                        child: fields,
                      ),
                    ),
                  ),
                ] else ...[
                  PostSectionTitle(
                    title,
                    onBack: back,
                    subtitle: adding
                        ? tr(
                            context,
                            ru: 'Укажите товар, который едет на склад 2A Post.',
                            zh: '请填写寄往 2A Post 仓库的商品资料。',
                          )
                        : null,
                  ),
                  const SizedBox(height: 17),
                  fields,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _trackPair(Widget left, Widget right) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 18,
    children: [
      Expanded(child: left),
      Expanded(child: right),
    ],
  );

  Widget _declaration(
    BuildContext context,
    _DeclarationFields item,
    int index,
    bool enabled, {
    Widget? number,
  }) {
    final d = PostDesign(context);
    final name = _text(
      context,
      tr(context, ru: 'Название товара по-русски', zh: '俄语商品名'),
      item.fields['name']!,
      key: ValueKey('post.track.name.$index'),
      onChanged: (_) {
        item.schedule(ref.read(postApiProvider), _refresh);
        _refresh();
      },
      maxLength: 150,
      enabled: enabled,
    );
    final native = _text(
      context,
      tr(context, ru: 'Название по-китайски', zh: '中文商品名'),
      item.fields['nativeName']!,
      key: ValueKey('post.track.native.$index'),
      onChanged: (_) {
        item.manualChange();
        _refresh();
      },
      maxLength: 150,
      enabled: enabled,
      required: false,
    );
    final country = _text(
      context,
      tr(
        context,
        ru: 'Страна производства (код, например CN)',
        zh: '原产国代码（例如 CN）',
      ),
      item.fields['originCountry']!,
      maxLength: 2,
      enabled: enabled,
      validator: (v) => RegExp(r'^[A-Za-z]{2}$').hasMatch(v ?? '')
          ? null
          : tr(context, ru: 'Введите две латинские буквы', zh: '请输入两个英文字母'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (index > 0) Divider(height: 24, color: d.border),
        if (number != null) _trackPair(number, name) else name,
        if (d.wide) const SizedBox(height: 6),
        _text(
          context,
          tr(context, ru: 'Ссылка на товар', zh: '商品链接'),
          item.fields['productUrl']!,
          key: ValueKey('post.track.url.$index'),
          enabled: enabled,
          required: false,
          maxLength: 512,
          keyboard: TextInputType.url,
          validator: (value) {
            final link = value?.trim() ?? '';
            if (link.isEmpty) return null;
            return _validProductUrl(link)
                ? null
                : tr(
                    context,
                    ru: 'Введите ссылку с https:// или http://',
                    zh: '请填写以 https:// 或 http:// 开头的链接',
                  );
          },
        ),
        if (d.wide) const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: d.wide ? 12 : 8,
          children: [
            Expanded(
              flex: d.wide ? 410 : 179,
              child: _text(
                context,
                tr(context, ru: 'Цена за единицу', zh: '单价'),
                item.fields['unitValueCny']!,
                key: ValueKey('post.track.price.$index'),
                enabled: enabled,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                validator: (value) {
                  final amount = double.tryParse(
                    (value ?? '').trim().replaceAll(',', '.'),
                  );
                  return amount != null &&
                          amount >= 0.01 &&
                          amount <= 1000000 &&
                          RegExp(
                            r'^\d+(?:[.,]\d{1,2})?$',
                          ).hasMatch(value!.trim())
                      ? null
                      : tr(
                          context,
                          ru: 'От 0,01 до 1 000 000, до двух знаков после запятой',
                          zh: '价格应为 0.01 至 1,000,000，最多两位小数',
                        );
                },
              ),
            ),
            Flexible(
              fit: FlexFit.tight,
              flex: d.wide ? 221 : 79,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr(context, ru: 'Валюта', zh: '币种'),
                    style: d.text(
                      12,
                      FontWeight.w700,
                      height: 14 / 12,
                      color: d.secondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Container(
                    alignment: d.wide ? Alignment.centerLeft : Alignment.center,
                    padding: d.wide ? const EdgeInsets.only(left: 10) : null,
                    constraints: const BoxConstraints(minHeight: 44),
                    decoration: d.card(
                      color: d.bubble ? d.inset : d.surface,
                      radius: d.bubble ? 18 : 8,
                      shadow: false,
                    ),
                    child: Text(
                      'CNY · ¥',
                      style: d.text(14.5, FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: d.wide ? 158 : 84,
              child: _text(
                context,
                tr(context, ru: d.wide ? 'Количество' : 'Кол-во', zh: '数量'),
                item.fields['quantity']!,
                enabled: enabled,
                keyboard: TextInputType.number,
                maxLength: 4,
                validator: (value) {
                  final count = int.tryParse(value ?? '') ?? 0;
                  return count > 0 && count <= 1000
                      ? null
                      : tr(context, ru: 'От 1 до 1000', zh: '1 至 1000');
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (d.wide) _trackPair(native, country) else ...[native, country],
        if (item.translating) const LinearProgressIndicator(),
        if (item.failed)
          Text(
            tr(
              context,
              ru: 'Перевод недоступен. Введите название по-китайски вручную или заполните позже.',
              zh: '翻译暂不可用，请手动填写中文名称或稍后补充。',
            ),
            style: d.text(13, FontWeight.w500, color: d.warning),
          ),
        if (enabled &&
            item._canTranslate &&
            !item.translating &&
            !item.scheduled)
          TextButton(
            onPressed: () {
              item.failed = false;
              unawaited(item.translate(ref.read(postApiProvider), _refresh));
              _refresh();
            },
            child: Text(tr(context, ru: 'Перевести на китайский', zh: '翻译成中文')),
          ),
        if (enabled && _items.length > 1)
          TextButton(
            onPressed: () {
              setState(() => _items.removeAt(index));
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => item.dispose(),
              );
            },
            child: Text(tr(context, ru: 'Удалить позицию', zh: '删除此商品')),
          ),
      ],
    );
  }
}

class _CodePicker extends StatelessWidget {
  const _CodePicker({
    required this.codes,
    required this.selected,
    required this.onChanged,
  });
  final List<PostRecord> codes;
  final int? selected;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: DropdownButtonFormField<int>(
      isExpanded: true,
      initialValue: selected,
      items: [
        for (final code in codes)
          DropdownMenuItem(
            value: code['id'] as int,
            child: Text(code['code'] as String),
          ),
      ],
      decoration: _fieldDecoration(context).copyWith(
        labelText: tr(context, ru: 'Код клиента', zh: '客户编号'),
      ),
      onChanged: onChanged,
    ),
  );
}
