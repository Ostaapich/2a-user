part of 'carrier_game.dart';

const _radioLabel = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w700,
  height: 1.15,
  color: warehouseInk,
);

/// The journey also shows the truck in the warehouse above the radio.
/// Keep the controls in place and swap in the log only when requested.
extension _Radio on _CarrierGameState {
  Widget _radio({
    required String mood,
    required Color color,
    required ValueChanged<int?> showMessage,
  }) {
    final last = _log.lastOrNull;
    final pending = _pending;
    final spoken = pending != null
        ? t('Чэнь печатает…', '陈师傅正在输入…')
        : last != null
        ? _answer(last)
        : t(
            'Ни хао, Сахарок! Успеешь задать три вопроса, пока я пью чай?',
            '你好呀，小方糖！喝完这杯茶前，能问完三个问题吗？',
          );
    final reviewing = _historyAt != null;
    final historyLabel = reviewing ? t('Назад', '返回') : t('Переписка', '聊天记录');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Row(
          spacing: 8,
          children: [
            CarrierAvatar(patience: _patience, size: 44),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    reviewing
                        ? t('Переписка', '聊天记录')
                        : t('Мастер Чэнь', '陈师傅'),
                    style: _radioLabel.copyWith(
                      color: ink,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        mood,
                        style: _radioLabel.copyWith(color: color, fontSize: 13),
                      ),
                      Semantics(
                        label: tr(
                          context,
                          ru: 'Терпение $_patience из 4',
                          en: 'Patience $_patience out of 4',
                          be: 'Цярпенне $_patience з 4',
                          zh: '耐心 $_patience / 4',
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (var i = 0; i < 4; i++)
                              Icon(
                                Icons.favorite_rounded,
                                size: 14,
                                color: i < _patience
                                    ? const Color(0xffff9077)
                                    : Colors.white24,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_log.isNotEmpty)
              IconButton(
                key: const ValueKey('carrier-history'),
                style: IconButton.styleFrom(
                  backgroundColor: reviewing
                      ? warehouseGold
                      : const Color(0xff334548),
                  foregroundColor: reviewing ? warehouseInk : jade,
                  minimumSize: const Size.square(44),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                tooltip: historyLabel,
                onPressed: () => showMessage(reviewing ? null : 0),
                icon: Icon(
                  reviewing ? Icons.close_rounded : Icons.forum_rounded,
                  size: 21,
                ),
              ),
          ],
        ),
        if (_historyAt case final int index) ...[
          GestureDetector(
            key: const ValueKey('carrier-messages'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) => _logSwipe = 0,
            onHorizontalDragUpdate: (gesture) => _logSwipe += gesture.delta.dx,
            onHorizontalDragEnd: (gesture) {
              final speed = gesture.primaryVelocity ?? 0;
              if (_logSwipe.abs() < 28 && speed.abs() < 220) return;
              final direction = _logSwipe.abs() >= 28 ? _logSwipe : speed;
              final next = index + (direction < 0 ? 1 : -1);
              if (next >= 0 && next < _log.length) showMessage(next);
            },
            child: Semantics(
              liveRegion: true,
              child: Column(
                children: [
                  _bubble(_ask(_log[index].topic), mine: true),
                  _bubble(_answer(_log[index])),
                ],
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                key: const ValueKey('carrier-previous'),
                tooltip: t('Предыдущий ответ', '上一条回复'),
                icon: const Icon(Icons.arrow_back_rounded),
                color: jade,
                disabledColor: Colors.white24,
                onPressed: index > 0 ? () => showMessage(index - 1) : null,
              ),
              Text(
                '${index + 1} / ${_log.length}',
                style: _radioLabel.copyWith(color: ink),
              ),
              IconButton(
                key: const ValueKey('carrier-next'),
                tooltip: t('Следующий ответ', '下一条回复'),
                icon: const Icon(Icons.arrow_forward_rounded),
                color: jade,
                disabledColor: Colors.white24,
                onPressed: index + 1 < _log.length
                    ? () => showMessage(index + 1)
                    : null,
              ),
            ],
          ),
        ] else ...[
          Semantics(
            liveRegion: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: const BoxDecoration(
                color: warehousePaper,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(3),
                  topRight: Radius.circular(16),
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Text(spoken, style: _radioLabel),
            ),
          ),
          if (_angry) ...[
            Text(
              t(
                'Чэнь выключил рацию. В следующем рейсе не повторяй вопросы и дай ему передохнуть.',
                '陈师傅关掉了对讲机。下一趟别重复催问，记得让他休息一下。',
              ),
              style: _radioLabel.copyWith(color: ink),
            ),
            _action(
              'retry',
              t('Новый рейс', '换一趟'),
              Icons.refresh_rounded,
              _again,
              color: warehouseGold,
            ),
          ] else if (_brief)
            ..._report()
          else ...[
            if (pending == null)
              _radioClues()
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: LinearProgressIndicator(
                  color: jade,
                  backgroundColor: hairline,
                  borderRadius: BorderRadius.circular(4),
                  value: MediaQuery.disableAnimationsOf(context) ? .5 : null,
                ),
              ),
            _radioPair(_Topic.stop, _Topic.delay),
            _radioPair(_Topic.eta, _Topic.rush),
            if (!_tea && _patience < 4) _radioAsk(_Topic.tea),
          ],
        ],
      ],
    );
  }

  Widget _radioClues() => Row(
    children: [
      Expanded(
        child: Text(
          t('Узнай город, причину и срок', '问出地点、延误原因和到达时间'),
          style: _radioLabel.copyWith(fontSize: 13, color: jade),
        ),
      ),
      const SizedBox(width: 6),
      Text(
        '${_facts.length}/3',
        style: _radioLabel.copyWith(color: warehouseGold),
      ),
    ],
  );

  Widget _radioPair(_Topic a, _Topic b) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Expanded(child: _radioAsk(a)),
        Expanded(child: _radioAsk(b)),
      ],
    ),
  );

  Widget _radioAsk(_Topic topic) {
    final (title, icon) = switch (topic) {
      _Topic.stop => (t('Где вы?', '到哪了？'), Icons.pin_drop_outlined),
      _Topic.delay => (t('Что случилось?', '怎么了？'), Icons.traffic_outlined),
      _Topic.eta => (t('Когда в Москве?', '何时到？'), Icons.schedule_rounded),
      _Topic.rush => (t('Ну где груз?!', '快点啊！'), Icons.campaign_rounded),
      _Topic.tea => (t('Перерыв на чай', '歇会儿，喝口茶'), Icons.local_cafe_outlined),
    };
    return _action(
      topic.name,
      title,
      _facts.contains(topic) ? Icons.check_circle_rounded : icon,
      () => _send(topic),
      disabled: _pending != null,
      color: topic == _Topic.rush
          ? const Color(0xffffd4ba)
          : topic == _Topic.tea
          ? warehouseGold
          : _facts.contains(topic)
          ? const Color(0xff9fd9c0)
          : warehousePaper,
    );
  }
}

class _RadioButton extends StatelessWidget {
  const _RadioButton({
    required this.id,
    required this.title,
    required this.icon,
    required this.tap,
    required this.color,
  });
  final String id, title;
  final IconData icon;
  final VoidCallback? tap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(13);
    final enabled = tap != null;
    final field = id.startsWith('field-');
    return Semantics(
      button: true,
      enabled: enabled,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: enabled
                  ? Color.alphaBlend(const Color(0x42103e38), color)
                  : const Color(0xff243336),
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Material(
          borderRadius: radius,
          textStyle: DefaultTextStyle.of(context).style,
          color: enabled ? color : const Color(0xff344349),
          child: InkWell(
            key: ValueKey('carrier-$id'),
            borderRadius: radius,
            onTap: tap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                child: Row(
                  mainAxisAlignment: field
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  spacing: 6,
                  children: [
                    Icon(
                      icon,
                      size: 19,
                      color: enabled ? warehouseJade : muted,
                    ),
                    Flexible(
                      fit: field ? FlexFit.tight : FlexFit.loose,
                      child: Text(
                        title,
                        textAlign: field ? TextAlign.left : TextAlign.center,
                        style: _radioLabel.copyWith(
                          color: enabled ? warehouseInk : muted,
                        ),
                      ),
                    ),
                    if (field)
                      const Icon(
                        Icons.swap_horiz_rounded,
                        size: 20,
                        color: warehouseJade,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
