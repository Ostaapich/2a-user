part of 'post_forms.dart';

class _ShipmentForm extends ConsumerStatefulWidget {
  const _ShipmentForm({required this.config, this.photoTrack});
  final PostRecord? photoTrack;

  final PostRecord config;

  @override
  ConsumerState<_ShipmentForm> createState() => _ShipmentFormState();
}

class _ShipmentFormState extends ConsumerState<_ShipmentForm> {
  final _form = GlobalKey<FormState>();
  int _step = 0;
  bool _reloadTracks = false;
  final _unit = TextEditingController();
  final _address = TextEditingController();
  final _postcode = TextEditingController();
  late final _phone = TextEditingController(
    text: (widget.config['phone'] as String?)?.replaceFirstMapped(
      RegExp(r'^\+7(\d{3})(\d{3})(\d{2})(\d{2})$'),
      (match) => '+7 ${match[1]} ${match[2]}-${match[3]}-${match[4]}',
    ),
  );
  late final _email = TextEditingController(
    text: widget.config['email'] as String?,
  );
  late final _codes = postClientCodes(widget.config);
  late int? _code = _codes.firstOrNull?['id'] as int?;
  late Future<PostRecord> _available = _load();
  final Map<int, PostRecord> _selected = {};
  int _page = 1;
  bool _pickup = false;
  bool _insurance = false;
  bool _photo = false;
  bool _sending = false;
  bool _searching = false;
  Object? _error;
  List<PostRecord> _offices = [];
  PostRecord? _city;
  String? _officeCode;
  String? _requestId;
  String? _submitted;

  @override
  void initState() {
    super.initState();
    final track = widget.photoTrack;
    if (track == null ||
        !postEnabled(widget.config) ||
        track['id'] is! int ||
        track['receivedAt'] == null ||
        track['shipmentId'] != null ||
        postRows(track['declaration']).isEmpty ||
        !_codes.any((code) => code['id'] == track['clientCodeId'])) {
      return;
    }
    _code = track['clientCodeId'] as int;
    _selected[track['id'] as int] = track;
    _step = 1;
    _photo = true;
  }

  Future<PostRecord> _load() => _code == null
      ? Future.value({})
      : ref
            .read(postApiProvider)
            .page('tracks', codeId: _code, available: true, page: _page);

  @override
  void dispose() {
    for (final input in [_unit, _address, _postcode, _phone, _email]) {
      input.dispose();
    }
    super.dispose();
  }

  Future<void> _findOffices() async {
    if (_city == null || _searching) return;
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final cityCode = _city!['code'] as int;
      final result = await ref.read(postApiProvider).offices(cityCode);
      if (mounted && _city?['code'] == cityCode) {
        setState(() => _offices = result);
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openMap() async {
    final selected = await selectPostOfficeOnMap(context, _offices);
    if (selected != null && mounted) setState(() => _officeCode = selected);
  }

  Future<void> _submit() async {
    if (_sending ||
        _selected.isEmpty ||
        _code == null ||
        _city == null ||
        (_pickup && _officeCode == null) ||
        !postEnabled(widget.config)) {
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final api = ref.read(postApiProvider);
    try {
      final delivery = {
        'cityCode': _city!['code'],
        'mode': _pickup ? 'pickup' : 'door',
        'phone': _phone.text.trim().replaceAll(RegExp(r'[ ()-]'), ''),
        'email': _email.text.trim(),
        if (_pickup) 'officeCode': _officeCode,
        if (!_pickup) ...{
          'address': _fullAddress,
          'postcode': _postcode.text.trim(),
        },
      };
      final request = {
        'clientCodeId': _code,
        'trackIds': _selected.keys.toList()..sort(),
        'delivery': delivery,
        'insurance': _insurance,
        'photo': _photo,
      };
      final fingerprint = jsonEncode(request);
      if (_submitted != fingerprint) {
        _requestId = const Uuid().v4();
      }
      _submitted = fingerprint;
      final result = await api.create('shipment', {
        'shipment': {...request, 'requestId': _requestId},
      });
      if (mounted) Navigator.pop(context, result['id'] as String?);
    } catch (error) {
      final status = error is DioException ? error.response?.statusCode : null;
      final requestId = _requestId;
      if (requestId != null &&
          (status == null || status == 408 || status >= 500)) {
        try {
          final existing = await api.shipmentByRequest(requestId);
          if (existing != null && mounted) {
            Navigator.pop(context, existing);
            return;
          }
        } catch (_) {
          // The same input can be retried with its original request ID.
        }
      }
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String get _fullAddress => [
    _address.text.trim(),
    _unit.text.trim(),
  ].where((v) => v.isNotEmpty).join(', ');
  String get _cityName => [
    _city?['region'],
    _city?['city'],
  ].whereType<String>().where((n) => n.isNotEmpty).toSet().join(', ');

  void _go(int step) {
    if (_sending) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _error = null;
      _step = step;
      if (step == 0 && _reloadTracks) {
        _reloadTracks = false;
        _available = _load();
      }
    });
  }

  void _back() {
    if (_sending) return;
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      _go(_step - 1);
    }
  }

  Future<void> _pickCity() async {
    final city = await pickPostCity(context);
    if (!mounted || city == null || city['code'] == _city?['code']) return;
    setState(() {
      _city = city;
      _offices = [];
      _officeCode = null;
      _error = null;
    });
    if (_pickup) await _findOffices();
  }

  Future<void> _edit(PostRecord row) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _TrackForm(
          config: widget.config,
          track: row,
          onSaved: (declaration) {
            if (!mounted) return;
            setState(() {
              _selected[row['id'] as int] = {
                ...row,
                'declaration': declaration,
              };
              _reloadTracks = true;
            });
          },
        ),
      ),
    );
  }

  Widget _heading(String text) => Padding(
    padding: _step == 0
        ? const EdgeInsets.only(top: 4, bottom: 13)
        : const EdgeInsets.only(top: 8, bottom: 10),
    child: Text(
      text,
      style: PostDesign(context).text(18, FontWeight.w800, height: 21 / 18),
    ),
  );

  void _changePage(int page) => setState(() {
    _page = page;
    _available = _load();
  });

  List<Widget> _selection() => [
    if (_codes.length > 1)
      _CodePicker(
        codes: _codes,
        selected: _code,
        onChanged: (value) {
          if (_code == value) return;
          _code = value;
          _selected.clear();
          _photo = false;
          _changePage(1);
        },
      ),
    _heading(tr(context, ru: 'На складе', zh: '已入库')),
    FutureBuilder<PostRecord>(
      future: _available,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Column(
            children: [
              Text(postErrorText(context, snapshot.error!)),
              TextButton(
                onPressed: () => _changePage(_page),
                child: Text(tr(context, ru: 'Повторить', zh: '重试')),
              ),
            ],
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const AppSkeleton(post: true, height: 324);
        }
        final rows = postRows(snapshot.data?['items']);
        return _trackOptions(
          context,
          rows,
          hasMore: snapshot.data?['hasMore'] == true,
          page: _page,
          selected: _selected,
          onPage: _changePage,
          onToggle: (row) => setState(() {
            final id = row['id'] as int;
            if (_selected.remove(id) != null) {
              if (widget.photoTrack?['id'] == id || _selected.isEmpty) {
                _photo = false;
              }
            } else if (_selected.length < 30) {
              _selected[id] = row;
            }
          }),
        );
      },
    ),
  ];

  List<Widget> _delivery() {
    final d = PostDesign(context);
    Widget mode(bool pickup, String title) => Expanded(
      child: ChoiceChip(
        selected: _pickup == pickup,
        showCheckmark: false,
        label: Center(
          child: Text(
            title,
            style: d.text(
              14,
              FontWeight.w700,
              color: pickup == _pickup ? d.accent : d.secondary,
            ),
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(d.controlRadius),
        ),
        side: BorderSide(color: pickup == _pickup ? d.accent : d.border),
        selectedColor: d.success,
        backgroundColor: d.surface,
        onSelected: _searching
            ? null
            : (_) {
                setState(() {
                  _pickup = pickup;
                  _error = null;
                });
                if (_pickup && _offices.isEmpty) _findOffices();
              },
      ),
    );
    final modes = Row(
      spacing: 8,
      children: [
        mode(false, tr(context, ru: 'До двери', zh: '送货上门')),
        mode(true, tr(context, ru: 'ПВЗ СДЭК', zh: 'СДЭК 自提点')),
      ],
    );
    final phone = _text(
      context,
      tr(context, ru: 'Телефон', zh: '联系电话'),
      _phone,
      key: const ValueKey('post.checkout.phone'),
      keyboard: TextInputType.phone,
      hint: '+7 900 000-00-00',
      validator: (v) =>
          RegExp(
            r'^\+7\d{10}$',
          ).hasMatch((v ?? '').replaceAll(RegExp(r'[ ()-]'), ''))
          ? null
          : tr(
              context,
              ru: 'Введите +7 и 10 цифр номера',
              zh: '请输入 +7 和 10 位手机号码',
            ),
    );
    final email = _text(
      context,
      tr(context, ru: 'Email получателя', zh: '收件人邮箱'),
      _email,
      key: const ValueKey('post.checkout.email'),
      keyboard: TextInputType.emailAddress,
      maxLength: 120,
      validator: (v) =>
          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '')
          ? null
          : tr(
              context,
              ru: 'Укажите адрес электронной почты',
              zh: '请输入有效的电子邮箱',
            ),
    );
    final postcode = _text(
      context,
      tr(context, ru: 'Индекс', zh: '邮政编码'),
      _postcode,
      key: const ValueKey('post.checkout.postcode'),
      keyboard: TextInputType.number,
      maxLength: 6,
      validator: (v) => v?.length == 6
          ? null
          : tr(context, ru: 'Нужно 6 цифр', zh: '请输入6位数字'),
    );
    final recipient = _deliverySummary(
      d,
      tr(context, ru: 'Получатель', zh: '收件人'),
      tr(context, ru: 'По данным паспорта', zh: '以护照信息为准'),
    );
    // CDEK identifies the region and city by a single code.
    final city = _deliverySummary(
      d,
      tr(context, ru: 'Город', zh: '城市'),
      _city == null
          ? tr(context, ru: 'Выбрать город', zh: '请选择城市')
          : d.wide
          ? _cityName
          : _city?['city']?.toString() ?? '—',
      onTap: _searching ? null : _pickCity,
    );
    final street = _text(
      context,
      tr(context, ru: 'Улица, дом', zh: '街道、门牌'),
      _address,
      key: const ValueKey('post.checkout.address'),
      maxLength: 200,
      validator: (v) => _fullAddress.length > 200
          ? tr(
              context,
              ru: 'Сократите адрес до 200 символов',
              zh: '完整地址不得超过200个字符',
            )
          : _required(context, v),
    );
    final unit = _text(
      context,
      tr(context, ru: 'Квартира или офис', zh: '门牌或办公室'),
      _unit,
      key: const ValueKey('post.checkout.unit'),
      required: false,
      maxLength: 50,
    );
    Widget line(Widget left, Widget right) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: d.wide ? 18 : 10,
      children: [
        Expanded(child: left),
        Expanded(child: right),
      ],
    );
    return [
      if (d.wide) ...[
        Row(
          children: [
            Expanded(
              child: Text(
                tr(context, ru: 'Адрес получателя', zh: '收货地址'),
                style: d.text(18, FontWeight.w800),
              ),
            ),
            SizedBox(width: 264, child: modes),
          ],
        ),
        const SizedBox(height: 4),
        line(recipient, phone),
        const SizedBox(height: 7),
        line(city, _pickup ? email : postcode),
        if (!_pickup) ...[
          const SizedBox(height: 7),
          line(street, unit),
          const SizedBox(height: 7),
          email,
        ],
      ] else ...[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            recipient,
            phone,
            email,
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                Expanded(
                  flex: 245,
                  child: _deliverySummary(
                    d,
                    tr(context, ru: 'Страна доставки', zh: '收货国家'),
                    tr(context, ru: 'Россия', zh: '俄罗斯'),
                  ),
                ),
                if (!_pickup) Expanded(flex: 103, child: postcode),
              ],
            ),
            line(
              _deliverySummary(
                d,
                tr(context, ru: 'Регион', zh: '地区'),
                _city?['region']?.toString() ?? '—',
                onTap: _searching ? null : _pickCity,
              ),
              city,
            ),
            if (!_pickup) ...[street, unit],
          ],
        ),
        const SizedBox(height: 6),
        modes,
        const SizedBox(height: 6),
      ],
      if (_pickup && _city != null) ...[
        if (_searching)
          const AppSkeleton(
            kind: SkeletonKind.row,
            post: true,
            count: 1,
            height: 52,
          )
        else if (_offices.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey(_officeCode),
            isExpanded: true,
            initialValue: _officeCode,
            decoration: _fieldDecoration(
              context,
              hint: tr(context, ru: 'Пункт выдачи СДЭК', zh: 'СДЭК 自提点'),
            ),
            items: [
              for (final office in _offices)
                DropdownMenuItem(
                  value: office['code'] as String,
                  child: Text(
                    _officeAddress(office),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _officeCode = v),
          ),
          TextButton.icon(
            onPressed: _openMap,
            icon: const Icon(Icons.map_outlined),
            label: Text(tr(context, ru: 'ПВЗ на карте', zh: '地图查看自提点')),
          ),
        ] else
          TextButton(
            onPressed: _findOffices,
            child: Text(tr(context, ru: 'Найти пункты выдачи', zh: '查找自提点')),
          ),
      ],
    ];
  }

  String _officeAddress(PostRecord office) =>
      (postRecord(office['location'])['address'] ?? office['code']).toString();

  List<Widget> _review() {
    final d = PostDesign(context);
    final overview = ref.watch(postOverviewProvider).value ?? widget.config;
    final passport = postRecord(overview['passport']);
    final address = _pickup
        ? _officeAddress(_offices.firstWhere((o) => o['code'] == _officeCode))
        : _fullAddress;
    return [
      for (final row in _selected.values) ...[
        _SelectedTrackCard(row, onTap: () => _go(0)),
        const SizedBox(height: 12),
      ],
      _heading(tr(context, ru: 'Доставка', zh: '配送')),
      PostCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: () => _go(1),
          borderRadius: BorderRadius.circular(d.radius),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(13, 11, 13, 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _pickup
                            ? tr(context, ru: 'ПВЗ СДЭК', zh: 'СДЭК 自提点')
                            : tr(context, ru: 'До двери', zh: '送货上门'),
                        style: d.text(15, FontWeight.w700, height: 18 / 15),
                      ),
                    ),
                    Text(
                      tr(context, ru: 'Изменить', zh: '编辑'),
                      style: d.text(
                        13,
                        FontWeight.w700,
                        color: d.accent,
                        height: 15 / 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '$_cityName, $address',
                  style: d.text(
                    14,
                    FontWeight.w700,
                    color: d.secondary,
                    height: 17 / 14,
                  ),
                ),
                const SizedBox(height: 11),
                Text(
                  [if (!_pickup) _postcode.text, _phone.text].join(' · '),
                  style: d.text(
                    13,
                    FontWeight.w700,
                    color: d.secondary,
                    height: 15 / 13,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _email.text,
                  style: d.text(
                    13,
                    FontWeight.w700,
                    color: d.secondary,
                    height: 15 / 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 15),
      _heading(tr(context, ru: 'Таможенные данные', zh: '海关资料')),
      const SizedBox(height: 3),
      PostInfoRow(
        icon: passport['status'] == 'approved' ? 'check' : 'passport',
        title: passport.isEmpty
            ? tr(context, ru: 'Данные получателя', zh: '收件人资料')
            : postState(context, passport['status'] as String?),
        value: tr(context, ru: 'ФИО и паспорт для таможни', zh: '报关姓名和护照'),
        onTap: () => Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => PostPassportScreen(fromShipment: passport.isEmpty),
          ),
        ),
      ),
      const SizedBox(height: 22),
      PostCard(
        color: d.inset,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        child: Column(
          children: [
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _insurance,
              onChanged: (value) => setState(() => _insurance = value),
              title: Text(
                '${tr(context, ru: 'Страховка', zh: '保险')} · ${widget.config['insurancePercent'] ?? 0}%',
                style: d.text(14, FontWeight.w700),
              ),
            ),
            SwitchListTile.adaptive(
              dense: true,
              contentPadding: EdgeInsets.zero,
              key: const ValueKey('post.checkout.photo'),
              value: _photo,
              onChanged: (value) => setState(() => _photo = value),
              title: Text(
                '${tr(context, ru: 'Фотоотчёт', zh: '照片报告')} · \$${widget.config['photoUsd'] ?? 0}',
                style: d.text(14, FontWeight.w700),
              ),
            ),
            Divider(height: 1, color: d.border),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                tr(
                  context,
                  ru: 'Счёт появится после упаковки и взвешивания на складе.',
                  zh: '仓库打包称重后生成账单。',
                ),
                style: d.text(14, FontWeight.w600, color: d.secondary),
              ),
            ),
          ],
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = PostDesign(context);
    final (title, subtitle, action, enabled) = switch (_step) {
      0 => (
        tr(context, ru: 'Выберите товар', zh: '选择商品'),
        tr(
          context,
          ru: 'Доступны товары, которые уже на складе 2A Post.',
          zh: '仅可选择已入库 2A Post 的商品。',
        ),
        tr(context, ru: 'Указать адрес доставки', zh: '填写收货地址'),
        _selected.isNotEmpty,
      ),
      1 => (
        tr(context, ru: 'Куда доставить', zh: '收货地址'),
        tr(context, ru: 'Адрес получателя в России.', zh: '俄罗斯境内收货地址。'),
        tr(context, ru: 'Проверить данные товара', zh: '核对商品信息'),
        _city != null && (!_pickup || _officeCode != null),
      ),
      2 => (
        tr(context, ru: 'Данные товара', zh: '商品信息'),
        tr(
          context,
          ru: 'Проверьте сведения для таможенной декларации.',
          zh: '请核对报关信息。',
        ),
        tr(context, ru: 'Проверить отправку', zh: '确认包裹'),
        _selected.isNotEmpty && _selected.values.every(_validDeclaration),
      ),
      _ => (
        tr(context, ru: 'Проверьте отправку', zh: '确认包裹'),
        null,
        _sending
            ? tr(context, ru: 'Отправляем…', zh: '正在提交…')
            : tr(context, ru: 'На упаковку', zh: '提交打包'),
        !_sending && postEnabled(widget.config),
      ),
    };
    final fields = switch (_step) {
      0 => _selection(),
      1 => _delivery(),
      2 => [
        for (final row in _selected.values)
          _DeclarationDetails(row, () => _edit(row)),
      ],
      _ => _review(),
    };
    void next() {
      if (_step == 1 && _form.currentState?.validate() != true) return;
      if (_step == 3) {
        _submit();
      } else {
        _go(_step + 1);
      }
    }

    final onNext = enabled ? next : null;
    final button = PostFormButton(
      action,
      key: const ValueKey('post.checkout.next'),
      onPressed: onNext,
    );
    final status = _error == null
        ? null
        : Text(
            postErrorText(context, _error!),
            style: d.text(14, FontWeight.w700, color: d.warning),
          );
    return PopScope(
      canPop: _step == 0 && !_sending,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: AbsorbPointer(
        absorbing: _sending,
        child: PostPage(
          tab: PostTab.shipments,
          child: Form(
            key: _form,
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            child: d.wide
                ? _WideCheckout(
                    step: _step,
                    title: title,
                    subtitle: subtitle,
                    fields: fields,
                    selected: _selected.values,
                    config:
                        ref.watch(postOverviewProvider).value ?? widget.config,
                    onBack: _back,
                    action: action,
                    onNext: onNext,
                    status: status,
                  )
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          key: ValueKey(_step),
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          children: [
                            PostSectionTitle(
                              title,
                              subtitle: subtitle,
                              onBack: _back,
                            ),
                            SizedBox(height: subtitle == null ? 16 : 17),
                            if (_step == 1)
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: fields,
                              )
                            else
                              ...fields,
                          ],
                        ),
                      ),
                      if (status != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: status,
                        ),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          8,
                          16,
                          MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 24,
                        ),
                        child: button,
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
