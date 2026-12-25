part of 'visits.dart';

class _HallPage extends StatefulWidget {
  const _HallPage({
    required this.hall,
    required this.api,
    required this.current,
    required this.helped,
  });
  final GuestHall hall;
  final VisitsApi api;
  final bool Function() current;
  final ValueChanged<GuestHall> helped;

  @override
  State<_HallPage> createState() => _HallPageState();
}

class _HallPageState extends State<_HallPage> with WidgetsBindingObserver {
  late GuestHall _hall = widget.hall;
  Timer? _timer;
  bool _busy = false, _dock = false, _background = false, _suspended = false;
  // Resume revalidates access independently of the original unload.
  bool _unloading = false;
  bool _sorting = false, _sorted = false;
  late final int _variant =
      int.parse(_hall.day.substring(8)) + int.parse(_hall.alias, radix: 16);
  String? _error;
  int _greetings = 0, _generation = 0;
  bool get _current =>
      mounted && widget.current() && ModalRoute.of(context)?.isCurrent == true;
  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _schedule();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_background) return;
      setState(() => _background = false);
      unawaited(_verify());
    } else if (!_background) {
      _timer?.cancel();
      // Discard stale replies. Revalidate before revealing the hall on resume.
      _generation++;
      setState(() {
        _background = true;
        _suspended = true;
        _busy = false;
      });
    }
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 25), _verify);
  }

  Future<void> _verify({bool unload = false}) async {
    if (!mounted || !_current || _busy || _background) return;
    if (unload && (_hall.helped || _unloading)) return;
    _timer?.cancel();
    setState(() {
      _busy = true;
      if (unload) _unloading = true;
    });
    final generation = ++_generation;
    final visit = widget;
    final hall = _hall;
    try {
      GuestHall result;
      try {
        result = await (unload
            ? visit.api.help(hall, sorted: _sorted)
            : visit.api.check(hall));
      } catch (error) {
        if (!visit.current()) return;
        final status = error is DioException
            ? error.response?.statusCode
            : null;
        if (!unload || (status != null && status < 500)) rethrow;
        // Acknowledgement lost. Ask for status, don't post help twice.
        result = await visit.api.check(hall);
      }
      // A confirmed delivery belongs to the player even after this route closes.
      visit.helped(result);
      if (!mounted || !_current) return;
      if (generation != _generation) {
        // A resume check can read the hall before the unload commits. Keep
        // the receipt without revealing the hall or overriding access errors.
        if (unload && result.helped && !_hall.helped) {
          setState(() => _hall = result);
        }
        return;
      }
      setState(() {
        if (!_hall.helped || result.helped) _hall = result;
        _suspended = false;
        _error = null;
        _busy = false;
      });
      if (unload && !_hall.helped) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'Открытка не отправлена. Попробуйте разгрузить ещё раз.',
                '明信片尚未送达，请再次尝试卸货。',
              ),
            ),
          ),
        );
      }
      _schedule();
    } catch (error) {
      if (!mounted || !_current || generation != _generation) return;
      final message = _failure(context, error);
      final status = error is DioException ? error.response?.statusCode : null;
      if (const {400, 401, 403, 404, 409, 410}.contains(status)) {
        Navigator.pop(context, message);
        return;
      }
      setState(() {
        _error = message;
        _suspended = false;
        _busy = false;
      });
    } finally {
      if (unload && mounted) setState(() => _unloading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _nickname(context, _hall.alias);
    return Scaffold(
      appBar: _VisitHeader(title: title, busy: _busy),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 32),
              children: [
                if (_suspended)
                  const SizedBox.shrink()
                else if (_error case final message?)
                  _Panel(
                    children: [
                      Text(message, style: _copy),
                      FilledButton(
                        onPressed: _busy ? null : _verify,
                        child: Text(t('Проверить доступ', '重新检查访问权限')),
                      ),
                    ],
                  )
                else ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: CustomPaint(
                      painter: const StageLight(),
                      child: AspectRatio(
                        aspectRatio: 1800 / 1320,
                        child: Semantics(
                          label: t('Поприветствовать дракона', '和小龙打招呼'),
                          button: true,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: _greet,
                            child: IgnorePointer(child: _scene()),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Panel(
                    children: [
                      Text(
                        _dock
                            ? t('У фургона', '货车旁')
                            : t('Гостевой зал', '会客厅'),
                        style: _title,
                      ),
                      const SizedBox(height: 6),
                      if (_hall.helped) ...[
                        if (_dock) const _PaperPlane(),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _hall.reward > 0
                                ? tr(
                                    context,
                                    ru: 'Открытка доставлена! За разгрузку +${_hall.reward} ${_hall.reward == 1 ? 'монета' : 'монеты'}.',
                                    en: 'Postcard delivered! Unloading reward: +${_hall.reward} ${_hall.reward == 1 ? 'монета' : 'монеты'}.',
                                    be: 'Паштоўка дастаўлена! За разгрузку +${_hall.reward} ${_hall.reward == 1 ? 'монета' : 'монеты'}.',
                                    zh: '明信片已送达！卸货获得 ${_hall.reward} 枚金币。',
                                  )
                                : t(
                                    'Открытка доставлена! Сегодня вы уже помогли с разгрузкой.',
                                    '明信片已送达！今天你已经帮忙卸货了。',
                                  ),
                            style: _copy,
                          ),
                        ),
                      ] else if (_dock && _sorted)
                        Text(
                          t(
                            'Все три на месте! Отправим другу особую открытку?',
                            '三个包裹都就位了！要给朋友寄一张特别的明信片吗？',
                          ),
                          style: _copy,
                        )
                      else if (!_dock || !_sorting)
                        Text(
                          t(
                            _dock
                                ? 'Оставьте открытку другу. Если ваши ворота открыты, по ней можно будет прийти в ответ.'
                                : 'Вместе разгрузите фургон и оставьте другу открытку. Все посылки здесь игровые.',
                            _dock
                                ? '给朋友留一张明信片。如果你的大门已开启，朋友可以通过明信片回访。'
                                : '一起卸货，给朋友留张明信片。这里都是游戏包裹。',
                          ),
                          style: _copy,
                        ),
                      const SizedBox(height: 12),
                      if (!_dock)
                        _TravelButton(
                          id: 'visit-dock',
                          onPressed: () => setState(() => _dock = true),
                          label: t('К фургону', '去货车旁'),
                        )
                      else if (!_hall.helped) ...[
                        if (_sorting && !_sorted)
                          NeighbourSorting(
                            variant: _variant,
                            onDone: () {
                              if (mounted && _current) {
                                setState(() => _sorted = true);
                              }
                            },
                          )
                        else
                          FilledButton.icon(
                            key: const ValueKey('visit-help'),
                            onPressed: _busy || _unloading
                                ? null
                                : () => _verify(unload: true),
                            icon: Icon(
                              _sorted
                                  ? Icons.outgoing_mail
                                  : Icons.unarchive_outlined,
                            ),
                            label: Text(
                              _sorted
                                  ? t(
                                      'Разгрузить и отправить открытку',
                                      '卸货并发送明信片',
                                    )
                                  : t('Помочь с разгрузкой', '帮忙卸货'),
                            ),
                          ),
                        if (!_sorted && widget.api.supportsSorting)
                          TextButton.icon(
                            key: const ValueKey('visit-sort'),
                            icon: Icon(
                              _sorting
                                  ? Icons.undo_rounded
                                  : Icons.inventory_2_outlined,
                            ),
                            label: Text(
                              _sorting
                                  ? t('К быстрой разгрузке', '返回快速卸货')
                                  : t('Рассортировать 3 коробки', '分拣三个包裹'),
                            ),
                            onPressed: _busy || _unloading
                                ? null
                                : () => setState(() => _sorting = !_sorting),
                          ),
                      ],
                      if (_dock)
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _dock = false),
                          child: Text(t('Осмотреть зал', '查看大厅')),
                        )
                      else
                        TextButton.icon(
                          onPressed: _greet,
                          icon: const Icon(Icons.waving_hand_outlined),
                          label: Text(
                            _greetings > 0
                                ? t('Помахать ещё раз', '再挥一次手')
                                : t('Поздороваться', '打招呼'),
                          ),
                        ),
                    ],
                  ),
                ],
                OutlinedButton(
                  onPressed: () => Navigator.pop(context, ''),
                  child: Text(t('Вернуться к себе', '回到我的仓库')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _greet() => setState(() => _greetings++);

  Widget _scene() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final asset = _dock ? (_hall.helped ? 'helped' : 'visit') : 'warehouse';
    return LiveScene(
      key: ValueKey(_dock),
      guest: _dock,
      gateOpen: true,
      onHit: (_) {},
      motionDisabled: reduced,
      helped: _dock && _hall.helped,
      greetings: _greetings,
      zone: 'gate',
      action: 0,
      paused: reduced || !TickerMode.valuesOf(context).enabled,
      game: _hall.appearance,
      still: Image(image: modelPreview(asset), fit: BoxFit.contain),
    );
  }
}

/// The two stamps arrive with the postcard, only after server confirmation.
class _PaperPlane extends StatelessWidget {
  const _PaperPlane();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 48,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 900),
        builder: (context, progress, _) {
          final flight = Curves.easeOutCubic.transform(progress);
          return Stack(
            alignment: Alignment.center,
            children: [
              const Divider(color: _mint, thickness: 2),
              Align(
                alignment: Alignment(
                  -1 + 1.56 * flight,
                  1 - 6 * flight * (1 - flight),
                ),
                child: Transform.rotate(
                  angle: flight - .9,
                  child: const Icon(
                    Icons.send_rounded,
                    size: 28,
                    color: _forest,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Transform.scale(
                  scale: Curves.easeOutBack.transform(
                    ((progress - .58) / .42).clamp(0, 1),
                  ),
                  child: const CircleAvatar(
                    backgroundColor: Color(0xffffcd86),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.pets, size: 15, color: _ink),
                        Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Icon(Icons.pets, size: 15, color: _ink),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
