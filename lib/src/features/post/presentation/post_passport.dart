part of 'post_forms.dart';

String? _issuedOn(String text) {
  final parts = text.trim().split('.');
  final normalized = parts.length == 3 ? parts.reversed.join('-') : text.trim();
  final date = DateTime.tryParse(normalized);
  if (date == null ||
      date.isAfter(DateTime.now()) ||
      date.toIso8601String().split('T').first != normalized) {
    return null;
  }
  return normalized;
}

// Individual taxpayer ID check digits from the POST passport contract.
bool _validInn(String value) {
  if (!RegExp(r'^\d{12}$').hasMatch(value) ||
      value.split('').toSet().length == 1) {
    return false;
  }
  final digits = value.split('').map(int.parse).toList();
  bool check(List<int> weights) {
    var sum = 0;
    for (final (index, weight) in weights.indexed) {
      sum += weight * digits[index];
    }
    return sum % 11 % 10 == digits[weights.length];
  }

  return check(const [7, 2, 4, 10, 3, 5, 9, 4, 6, 8]) &&
      check(const [3, 7, 2, 4, 10, 3, 5, 9, 4, 6, 8]);
}

class PostPassportScreen extends ConsumerStatefulWidget {
  const PostPassportScreen({super.key, this.fromShipment = false});
  final bool fromShipment;

  @override
  ConsumerState<PostPassportScreen> createState() => _PostPassportState();
}

class _PostPassportState extends ConsumerState<PostPassportScreen> {
  final _key = GlobalKey<FormState>();
  final _fields = {
    for (final name in [
      'familyName',
      'givenName',
      'middleName',
      'inn',
      'series',
      'number',
      'issuedOn',
    ])
      name: TextEditingController(),
  };
  late bool _editing = widget.fromShipment;
  bool _consent = false;
  bool _saving = false;
  Object? _error;

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_consent || _key.currentState?.validate() != true) return;
    if (!postEnabled(ref.read(postOverviewProvider).value)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(postApiProvider).create('passport', {
        'passport': {
          for (final field in _fields.entries)
            field.key: field.key == 'issuedOn'
                ? _issuedOn(field.value.text)
                : field.value.text.trim(),
        },
        'consent': true,
      });
      if (!mounted) return;
      for (final field in _fields.values) {
        field.clear();
      }
      ref.invalidate(postOverviewProvider);
      if (widget.fromShipment) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _editing = false;
        _consent = false;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _back() {
    if (_saving) return;
    if (_editing && !widget.fromShipment) {
      setState(() => _editing = false);
    } else if (Navigator.canPop(context)) {
      Navigator.of(context).pop();
    } else {
      GoRouter.maybeOf(context)?.go('/post');
    }
  }

  void _selectTab(PostTab tab) {
    if (tab == PostTab.more) {
      showPostMore(context, onSelect: _selectTab);
    } else if (tab != PostTab.profile) {
      navigatePostTab(context, tab);
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(postOverviewProvider);
    final data = overview.value;
    final d = PostDesign(context);
    final enabled = postEnabled(data);
    final passport = postRecord(data?['passport']);
    final showForm = enabled && _editing;
    final heading = tr(context, ru: 'Паспортные данные', zh: '护照资料');
    Widget panel(Widget child, double width) => d.wide
        ? Align(
            alignment: Alignment.topLeft,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: width),
              child: PostCard(
                padding: EdgeInsets.fromLTRB(
                  17,
                  17,
                  17,
                  showForm || passport.isEmpty ? 19 : 17,
                ),
                child: child,
              ),
            ),
          )
        : child;
    return PopScope(
      canPop: !_saving && (!showForm || widget.fromShipment),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving && showForm) _back();
      },
      child: PostPage(
        tab: widget.fromShipment ? PostTab.shipments : PostTab.profile,
        bottomNavigationBar: !widget.fromShipment && !showForm && enabled
            ? PostNavigationBar(tab: PostTab.more, select: _selectTab)
            : null,
        child: ListView(
          padding: d.wide
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(16, 0, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            if (d.wide)
              PostWideTitle(
                heading,
                subtitle: showForm
                    ? tr(
                        context,
                        ru: 'Данные получателя для оформления отправки',
                        zh: '填写收件人资料以创建包裹',
                      )
                    : tr(
                        context,
                        ru: 'Данные получателя для таможенного оформления',
                        zh: '收件人清关资料',
                      ),
                onBack: showForm ? null : _back,
              )
            else
              PostSectionTitle(
                heading,
                onBack: _back,
                subtitle: showForm
                    ? tr(
                        context,
                        ru: 'Данные получателя для оформления отправки.',
                        zh: '填写收件人资料以创建包裹。',
                      )
                    : null,
              ),
            SizedBox(
              height: d.wide
                  ? 24
                  : showForm
                  ? 17
                  : 21,
            ),
            if (overview.isLoading && data == null)
              panel(
                AppSkeleton(
                  kind: _editing ? SkeletonKind.form : SkeletonKind.detail,
                  post: true,
                  framed: !d.wide,
                ),
                _editing ? 720 : 680,
              ),
            if (overview.hasError)
              TextButton(
                onPressed: () => ref.invalidate(postOverviewProvider),
                child: Text(postErrorText(context, overview.error!)),
              ),
            if (data?['setupRequired'] == true)
              PostSetupNotice(
                onRefresh: overview.isLoading
                    ? null
                    : () => ref.invalidate(postOverviewProvider),
              )
            else if (showForm)
              panel(_editor(context, d), 720)
            else if (passport.isNotEmpty)
              d.wide
                  ? panel(_wideSummary(d, passport, enabled), 680)
                  : _summary(context, passport, enabled)
            else if (enabled)
              d.wide ? panel(_wideEmpty(d), 620) : _empty(context, d)
            else if (data != null)
              Text(
                tr(context, ru: '2A POST пока недоступен', zh: '2A POST 暂未开通'),
                style: d.text(15, FontWeight.w600),
              ),
          ],
        ),
      ),
    );
  }

  Widget _wideEmpty(PostDesign d) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        spacing: 11,
        children: [
          PostIcon('passport', size: 26, color: d.accent),
          Expanded(
            child: Text(
              tr(context, ru: 'Данные получателя', zh: '收件人资料'),
              style: d.text(19, FontWeight.w800, height: 23 / 19),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      PostStateBadge(tr(context, ru: 'Не заполнены', zh: '未填写'), warning: true),
      const SizedBox(height: 17),
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40),
        child: Text(
          tr(
            context,
            ru: 'Заполните паспортные данные, чтобы оформить отправку из Китая в Россию.',
            zh: '请填写护照资料，以便从中国寄往俄罗斯。',
          ),
          style: d.text(
            14,
            FontWeight.w500,
            height: 20 / 14,
            color: d.secondary,
          ),
        ),
      ),
      const SizedBox(height: 23),
      PostWideButton(
        tr(context, ru: 'Заполнить данные', zh: '填写资料'),
        width: 220,
        onPressed: () => setState(() => _editing = true),
      ),
    ],
  );

  Widget _wideSummary(PostDesign d, PostRecord passport, bool enabled) {
    final status = passport['status'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PostStateBadge(
          postState(context, status),
          warning: status != 'approved',
        ),
        const SizedBox(height: 9),
        for (final (label, key) in [
          (tr(context, ru: 'ИНН', zh: '纳税人识别号'), 'maskedInn'),
          (tr(context, ru: 'Паспорт', zh: '护照'), 'maskedNumber'),
        ]) ...[
          if (key == 'maskedNumber') Divider(height: 1, color: d.border),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 17),
            child: Row(
              spacing: 10,
              children: [
                SizedBox(
                  width: 142,
                  child: Text(
                    label,
                    style: d.text(
                      14,
                      FontWeight.w500,
                      height: 20 / 14,
                      color: d.secondary,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    passport[key]?.toString() ?? '—',
                    style: d.text(15, FontWeight.w700, height: 18 / 15),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (enabled) ...[
          const SizedBox(height: 15),
          PostWideButton(
            tr(context, ru: 'Изменить данные', zh: '修改资料'),
            width: 190,
            outlined: true,
            onPressed: () => setState(() => _editing = true),
          ),
        ],
      ],
    );
  }

  Widget _empty(BuildContext context, PostDesign d) => PostCard(
    padding: const EdgeInsets.fromLTRB(14, 16, 14, 17),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 14,
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: d.inset,
                borderRadius: BorderRadius.circular(d.bubble ? 21 : 12),
              ),
              child: PostIcon('passport', color: d.ink),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    tr(context, ru: 'Данные получателя', zh: '收件人资料'),
                    style: d.text(18, FontWeight.w800, height: 21 / 18),
                  ),
                  Text(
                    tr(context, ru: 'Для таможенного оформления', zh: '用于清关'),
                    style: d.text(
                      13,
                      FontWeight.w700,
                      height: 15 / 13,
                      color: d.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        PostStateBadge(
          tr(context, ru: 'Не заполнены', zh: '未填写'),
          warning: true,
        ),
        const SizedBox(height: 15),
        Text(
          tr(
            context,
            ru: 'Заполните паспортные данные, чтобы оформить отправку из Китая в Россию.',
            zh: '请填写护照资料，以便从中国寄往俄罗斯。',
          ),
          style: d.text(
            15,
            FontWeight.w700,
            height: 21 / 15,
            color: d.secondary,
          ),
        ),
        const SizedBox(height: 17),
        PostFormButton(
          tr(context, ru: 'Заполнить данные', zh: '填写资料'),
          onPressed: () => setState(() => _editing = true),
        ),
      ],
    ),
  );

  Widget _summary(BuildContext context, PostRecord passport, bool enabled) {
    final status = passport['status'] as String?;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PostCard(
          padding: const EdgeInsets.fromLTRB(13, 16, 13, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PostStateBadge(
                postState(context, status),
                warning: status != 'approved',
              ),
              const SizedBox(height: 9),
              PostInfoRow(
                icon: 'passport',
                title: tr(context, ru: 'ИНН', zh: '纳税人识别号'),
                value: passport['maskedInn']?.toString() ?? '—',
              ),
              Divider(height: 8, color: PostDesign(context).border),
              PostInfoRow(
                icon: 'passport',
                title: tr(context, ru: 'Паспорт', zh: '护照'),
                value: passport['maskedNumber']?.toString() ?? '—',
              ),
            ],
          ),
        ),
        if (enabled) ...[
          const SizedBox(height: 19),
          PostFormButton(
            tr(context, ru: 'Изменить данные', zh: '修改资料'),
            outlined: true,
            onPressed: () => setState(() => _editing = true),
          ),
        ],
      ],
    );
  }

  Widget _editor(BuildContext context, PostDesign d) {
    Widget field(
      String id,
      String label, {
      bool optional = false,
      int? digits,
      bool date = false,
    }) => _text(
      context,
      label,
      _fields[id]!,
      key: ValueKey('post.passport.$id'),
      enabled: !_saving,
      required: !optional,
      sensitive: true,
      maxLength: date ? 10 : digits ?? 50,
      keyboard: date
          ? TextInputType.datetime
          : digits == null
          ? TextInputType.name
          : TextInputType.number,
      hint: date ? tr(context, ru: 'ДД.ММ.ГГГГ', zh: '日.月.年') : null,
      validator: date
          ? (value) => _issuedOn(value ?? '') != null
                ? null
                : tr(context, ru: 'Проверьте дату выдачи', zh: '请核对签发日期')
          : digits == null
          ? null
          : (value) {
              if (id == 'inn') {
                if (value?.length != digits) {
                  return tr(
                    context,
                    ru: 'Проверьте количество цифр в ИНН',
                    zh: '请核对纳税人识别号位数',
                  );
                }
                return _validInn(value!)
                    ? null
                    : tr(context, ru: 'Проверьте ИНН', zh: '请核对纳税人识别号');
              }
              return value?.length == digits
                  ? null
                  : tr(
                      context,
                      ru: 'Введите $digits цифр',
                      en: 'Enter $digits digits',
                      be: 'Увядзіце $digits лічбаў',
                      zh: '请输入 $digits 位数字',
                    );
            },
    );
    Widget pair(Widget a, Widget b) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: d.wide ? 16 : 10,
      children: [
        Expanded(child: a),
        Expanded(child: b),
      ],
    );
    final middle = field(
      'middleName',
      tr(context, ru: 'Отчество, если есть', zh: '父称（如有）'),
      optional: true,
    );
    final inn = field('inn', tr(context, ru: 'ИНН', zh: '纳税人识别号'), digits: 12);
    final date = field(
      'issuedOn',
      tr(context, ru: 'Дата выдачи паспорта', zh: '护照签发日期'),
      date: true,
    );
    final submitLabel = _saving
        ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
        : widget.fromShipment
        ? tr(context, ru: 'Сохранить и вернуться к отправке', zh: '保存并返回包裹')
        : tr(context, ru: 'Сохранить данные', zh: '保存资料');
    final VoidCallback? submit = _saving || !_consent ? null : _save;
    return Form(
      key: _key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          pair(
            field('familyName', tr(context, ru: 'Фамилия', zh: '姓氏')),
            field('givenName', tr(context, ru: 'Имя', zh: '名字')),
          ),
          if (d.wide) ...[
            const SizedBox(height: 8),
            pair(middle, inn),
          ] else ...[
            middle,
            inn,
          ],
          SizedBox(height: d.wide ? 8 : 15),
          pair(
            field(
              'series',
              tr(context, ru: 'Серия паспорта', zh: '护照系列号'),
              digits: 4,
            ),
            field(
              'number',
              tr(context, ru: 'Номер паспорта', zh: '护照号码'),
              digits: 6,
            ),
          ),
          if (d.wide) ...[
            const SizedBox(height: 8),
            pair(date, const SizedBox.shrink()),
          ] else
            date,
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _consent,
            activeColor: d.mint,
            checkColor: d.deep,
            side: BorderSide(color: d.secondary),
            onChanged: _saving
                ? null
                : (value) => setState(() => _consent = value ?? false),
            title: Text(
              tr(
                context,
                ru: 'Согласен на обработку данных для таможенного оформления и доставки 2A POST.',
                zh: '同意为 2A POST 清关和配送处理资料。',
              ),
              style: d.text(
                13,
                FontWeight.w500,
                height: 18 / 13,
                color: d.secondary,
              ),
            ),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
          ),
          if (_error != null)
            Text(
              postErrorText(context, _error!),
              style: d.text(14, FontWeight.w700, color: d.warning),
            ),
          SizedBox(height: d.wide ? 8 : 12),
          if (d.wide)
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                PostWideButton(
                  tr(context, ru: 'Отмена', zh: '取消'),
                  width: 132,
                  outlined: true,
                  onPressed: _saving ? null : _back,
                ),
                PostWideButton(
                  submitLabel,
                  width: widget.fromShipment ? 328 : 206,
                  onPressed: submit,
                ),
              ],
            )
          else
            PostFormButton(submitLabel, onPressed: submit),
        ],
      ),
    );
  }
}
