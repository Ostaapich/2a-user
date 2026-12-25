import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/utils/error_utils.dart';
import '../../core/utils/locale_text.dart';
import 'game/warehouse_art.dart';
import 'merch_api.dart';

const _title = TextStyle(
  color: warehouseInk,
  fontWeight: FontWeight.w800,
  fontSize: 18,
  height: 1.2,
);
const _body = TextStyle(
  color: Color(0xff416159),
  fontWeight: FontWeight.w500,
  fontSize: 14,
  height: 1.28,
);
const _warning = Color(0xff933820);

/// Lives in the album list. Keep the pending operation while scrolling. If the
/// album closes, the next visit resumes with a read, never another POST.
class MerchPanel extends StatefulWidget {
  const MerchPanel({
    super.key,
    required this.api,
    required this.journal,
    required this.clientCode,
    required this.isCurrent,
  });

  final MerchApi api;
  final GiftJournal journal;
  final String clientCode;
  final bool Function() isCurrent;

  @override
  State<MerchPanel> createState() => _MerchPanelState();
}

class _MerchPanelState extends State<MerchPanel>
    with AutomaticKeepAliveClientMixin {
  MerchSnapshot? _balance;
  GiftOrder? _pending;
  Gift? _choice;
  bool _busy = false;
  bool _legacy = false;
  bool _received = false;
  Object? _error;
  String? _rejection;
  bool get _active => mounted && widget.isCurrent();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);
  String _name(Gift gift) => switch (gift) {
    Gift.opener => _t('Открывашка', '开瓶器'),
    Gift.keychain => _t('Брелок', '钥匙扣'),
    Gift.cap => _t('Кепка', '帽子'),
  };

  String _code(Object error) {
    if (error is DioException) {
      if (error.response?.data case {'code': String code}) return code;
    }
    return '';
  }

  int? _status(Object error) =>
      error is DioException ? error.response?.statusCode : null;

  Future<void> _storage(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      throw const GiftStorageError();
    }
  }

  Future<void> _accept(MerchSnapshot value) async {
    final order = _pending;
    if (order != null && (value.applied || value.version > order.version)) {
      await _storage(() => widget.journal.finish(order));
      if (!_active) return;
      _pending = null;
      _received = value.applied;
      if (!value.applied) _rejection = 'merch_changed';
    }
    _balance = value;
  }

  Future<void> _readBack() async {
    try {
      final value = await widget.api.load(_pending);
      if (_active) await _accept(value);
    } catch (error) {
      if (!_active) return;
      if (_status(error) == 404 &&
          _code(error) != 'client_code_not_found' &&
          _pending == null) {
        _legacy = true;
      } else {
        _error = error;
      }
    }
  }

  Future<void> _refresh() async {
    if (_busy || !_active) return;
    setState(() {
      _busy = true;
      _error = null;
      _choice = null;
      _received = false;
      _rejection = null;
    });
    try {
      _pending = widget.journal.read();
      await _readBack();
    } catch (_) {
      if (mounted) _error = const GiftStorageError();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final current = _balance;
    final gift = _pending?.prize ?? _choice;
    if (_busy ||
        !_active ||
        current == null ||
        gift == null ||
        _error != null) {
      return;
    }
    if (!current.enabled || gift.cost > current.stamps) {
      return;
    }

    final order = _pending ?? GiftOrder(gift, current.version);
    setState(() {
      _busy = true;
      _received = false;
      _rejection = null;
      _choice = null;
      _pending = order;
    });
    try {
      await _storage(() => widget.journal.record(order));
      if (!_active) return;
      MerchSnapshot result;
      try {
        result = await widget.api.submit(order);
      } catch (error) {
        if (!_active) return;
        final status = _status(error);
        final code = _code(error);
        if (status == 401 || status == 403 || code == 'client_code_not_found') {
          _error = error;
          return;
        }
        if ((status == 409 &&
                const {
                  'merch_disabled',
                  'insufficient_stamps',
                  'merch_changed',
                  'request_conflict',
                }.contains(code)) ||
            (status == 400 && code == 'invalid_merch')) {
          await _storage(() => widget.journal.finish(order));
          if (!_active) return;
          _pending = null;
          _rejection = code;
        }
        await _readBack();
        return;
      }
      if (_active) await _accept(result);
    } catch (error) {
      if (mounted) _error = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _message(Object error) {
    if (error is GiftStorageError) {
      return _t(
        'Не удалось проверить сохранение заявки. Проверьте память телефона. Если ошибка повторится, обратитесь в поддержку.',
        '无法核对礼品申请记录。请检查存储空间，如仍有问题请联系客服。',
      );
    }
    final status = _status(error);
    if (status == 403 || _code(error) == 'client_code_not_found') {
      return _t(
        'Этот код недоступен. Выберите другой код в кабинете.',
        '此客户编号不可用，请在个人中心切换编号。',
      );
    }
    if (status == 401) {
      return ErrorUtils.getErrorInfo(error).getMessage(context);
    }
    final pending = _pending != null;
    if (status == 404 || (status != null && status >= 500)) {
      return pending
          ? _t(
              'Сервис наград временно недоступен. Заявка сохранена на устройстве. Проверьте результат позже.',
              '奖励服务暂不可用。申请已保存在本机，请稍后核对结果。',
            )
          : _t(
              'Награды за отправки временно недоступны. Попробуйте позже.',
              '发货奖励暂不可用，请稍后重试。',
            );
    }
    if (error is TimeoutException ||
        error is DioException &&
            (error.type == DioExceptionType.connectionTimeout ||
                error.type == DioExceptionType.sendTimeout ||
                error.type == DioExceptionType.receiveTimeout ||
                error.error is TimeoutException)) {
      return pending
          ? _t(
              'Сервис наград не ответил вовремя. Проверьте результат заявки позже.',
              '奖励服务响应超时，请稍后核对申请结果。',
            )
          : _t(
              'Сервис наград не ответил вовремя. Обновите данные позже.',
              '奖励服务响应超时，请稍后刷新。',
            );
    }
    if (error is FormatException ||
        error is DioException && error.error is FormatException) {
      return pending
          ? _t(
              'Не удалось прочитать ответ сервиса наград. Проверьте результат заявки позже.',
              '无法读取奖励服务的回复，请稍后核对申请结果。',
            )
          : _t(
              'Не удалось прочитать данные о наградах. Обновите их позже.',
              '无法读取奖励信息，请稍后刷新。',
            );
    }
    return ErrorUtils.getErrorInfo(error).getMessage(context);
  }

  String _reason(String code) => switch (code) {
    'merch_disabled' => _t('Агент приостановил приём заявок.', '代理已暂停接受申请。'),
    'insufficient_stamps' => _t(
      'Для этого подарка пока не хватает марок.',
      '印花不足，暂时无法申请这份礼品。',
    ),
    'merch_changed' => _t(
      'Баланс изменился. Проверьте историю перед новой заявкой.',
      '余额有变动，请核对记录后再申请。',
    ),
    _ => _t(
      'Заявку не удалось подтвердить. Проверьте историю или обратитесь в поддержку.',
      '无法确认申请，请核对记录或联系客服。',
    ),
  };

  Widget _primary(String label, VoidCallback action) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 46),
      backgroundColor: warehouseJade,
      foregroundColor: Colors.white,
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.merge(_title.copyWith(fontSize: 15)),
    ),
    onPressed: _busy ? null : action,
    child: Text(label, textAlign: TextAlign.center),
  );

  Widget _notice(String text, {bool warning = false}) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      style: _body.copyWith(
        fontWeight: FontWeight.w700,
        color: warning ? _warning : warehouseJade,
      ),
    ),
  );

  Widget _review(Gift gift, bool retry) {
    final cost = gift.cost;
    final code = widget.clientCode;
    final title = _name(gift);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        _giftLine(gift, enabled: false),
        if (retry)
          _notice(
            _t(
              'Заявка пока не подтверждена. Можно повторить отправку той же заявки.',
              '申请尚未确认，可以使用原申请编号重新提交。',
            ),
            warning: true,
          ),
        Text(
          tr(
            context,
            ru: 'Код $code. За «$title» спишется $cost марок. Сотрудник проверит наличие подарка для следующей отправки. При отмене марки вернутся.',
            en: 'Code $code. “$title” costs $cost stamps. Staff will check availability for the next shipment. Stamps are returned if cancelled.',
            be: 'Код $code. За «$title» спішацца $cost марак. Супрацоўнік праверыць наяўнасць падарунка для наступнай адпраўкі. Пры адмене маркі вярнуцца.',
            zh: '客户编号 $code。申请$title 将扣除 $cost 枚印花。工作人员将核对礼品库存，以便随下批货发出。取消后退回印花。',
          ),
          style: _body,
        ),
        _primary(
          retry
              ? _t('Повторить заявку', '重新提交原申请')
              : _t('Подтвердить заявку', '确认申请'),
          _submit,
        ),
        TextButton(
          onPressed: _busy
              ? null
              : retry
              ? _refresh
              : () => setState(() => _choice = null),
          child: Text(
            retry ? _t('Проверить результат', '核对结果') : _t('Назад', '返回'),
            style: _title.copyWith(fontSize: 14, color: warehouseJade),
          ),
        ),
      ],
    );
  }

  Widget _giftLine(Gift gift, {required bool enabled}) {
    final cost = gift.cost;
    final name = _name(gift);
    return Material(
      color: enabled ? const Color(0xffe0f4eb) : warehousePaper,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: enabled
            ? () => setState(() {
                _choice = gift;
                _received = false;
                _rejection = null;
              })
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            spacing: 10,
            children: [
              CustomPaint(size: const Size.square(46), painter: _GiftArt(gift)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: _title.copyWith(fontSize: 16)),
                    Text(
                      tr(
                        context,
                        ru: '$cost марок',
                        en: 'DM $cost',
                        be: '$cost марак',
                        zh: '$cost 枚印花',
                      ),
                      style: _body,
                    ),
                  ],
                ),
              ),
              if (enabled)
                const Icon(Icons.chevron_right_rounded, color: warehouseJade),
            ],
          ),
        ),
      ),
    );
  }

  Widget _history(GiftReceipt request) {
    final cost = request.prize.cost;
    final status = switch (request.status) {
      GiftStatus.pending => tr(
        context,
        ru: 'На рассмотрении · −$cost',
        en: 'Under consideration · -$cost',
        be: 'На разглядзе · −$cost',
        zh: '待处理 · −$cost',
      ),
      GiftStatus.fulfilled => tr(
        context,
        ru: 'Вложен в отправку · −$cost',
        en: 'Added to dispatch · -$cost',
        be: 'Далучаны да адпраўкі · −$cost',
        zh: '已装包 · −$cost',
      ),
      GiftStatus.cancelled => tr(
        context,
        ru: 'Отменено · возвращено $cost',
        en: 'Cancelled · returned $cost',
        be: 'Скасавана · вернуты $cost',
        zh: '已取消 · 退回 $cost',
      ),
    };
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(request.created.toLocal());
    return Row(
      spacing: 10,
      children: [
        CustomPaint(
          size: const Size.square(36),
          painter: _GiftArt(request.prize),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_name(request.prize)} · $date',
                style: _title.copyWith(fontSize: 14),
              ),
              Text(status, style: _body),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final current = _balance;
    final pending = _pending;
    final error = _error;
    final choice = _choice;
    // The program is opt-in. Don't flash a rewards card before the first
    // response, but keep reconciliation visible for a saved gift request.
    if (_legacy ||
        !widget.isCurrent() ||
        (_busy && current == null && pending == null)) {
      return const SizedBox.shrink();
    }
    final showGifts =
        current != null &&
        (current.enabled ||
            current.history.isNotEmpty ||
            pending != null ||
            _rejection != null ||
            _received);
    if (!_busy && error == null && !showGifts && current?.coins != true) {
      return const SizedBox.shrink();
    }
    final stamps = current?.stamps ?? 0;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            if (error != null) ...[
              _notice(_message(error), warning: true),
              if (_status(error) != 401 &&
                  _status(error) != 403 &&
                  _code(error) != 'client_code_not_found')
                _primary(
                  pending == null
                      ? _t('Обновить данные', '刷新')
                      : _t('Проверить результат', '核对结果'),
                  _refresh,
                ),
            ] else if (_busy) ...[
              Text(
                _t('Проверяем награды за отправки…', '正在核对发货奖励…'),
                style: _body,
              ),
              const LinearProgressIndicator(
                color: warehouseJade,
                backgroundColor: warehouseSky,
              ),
            ] else if (current != null) ...[
              if (showGifts) ...[
                Row(
                  spacing: 6,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_t('Подарки за марки', '印花礼品'), style: _title),
                          Text(
                            tr(
                              context,
                              ru: 'Код ${widget.clientCode}',
                              zh: '客户编号 ${widget.clientCode}',
                              en: 'Code ${widget.clientCode}',
                              be: 'Код ${widget.clientCode}',
                            ),
                            style: _body,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: _t('Обновить заявки', '刷新申请'),
                      onPressed: _refresh,
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: warehouseJade,
                      ),
                    ),
                  ],
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: warehouseInk,
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      spacing: 10,
                      children: [
                        const Icon(
                          Icons.local_post_office_rounded,
                          size: 28,
                          color: warehouseGold,
                        ),
                        Expanded(
                          child: Text(
                            _t('Марок в запасе', '可用印花'),
                            style: _body.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 105),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '$stamps',
                              style: _title.copyWith(
                                color: warehouseGold,
                                fontSize: 23,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (current.coins)
                Text(
                  tr(
                    context,
                    ru: 'За каждый новый трек в отправленной сборке — ${current.enabled ? "1 марка и " : ""}1 монета. Лимит монет по всем кодам — 80 в день и 2 000 в месяц.',
                    en: 'For each new track, ${current.enabled ? "1 марка и " : ""}1 coins are sent, and the coins are reduced by all codes, 80 per day and 2,000 per month.',
                    be: 'За кожны новы трэк у адпраўленай зборцы - ${current.enabled ? "1 марка и " : ""}1 манета. Ліміт манет па ўсіх кодах - 80 у дзень і 2 000 у месяц.',
                    zh: '合箱发货后，每个新运单号可获${current.enabled ? " 1 枚印花和" : ""} 1 枚金币。所有客户编号共用每日 80 枚、每月 2,000 枚的金币上限。',
                  ),
                  style: _body,
                ),
              if (_received)
                _notice(
                  _t(
                    'Заявка зарегистрирована. Статус виден в истории.',
                    '申请已登记，可在记录中查看状态。',
                  ),
                ),
              if (_rejection case final reason?)
                _notice(_reason(reason), warning: true),
              if (pending != null && !current.enabled)
                _notice(_reason('merch_disabled'))
              else if (pending != null && current.stamps < pending.prize.cost)
                _notice(_reason('insufficient_stamps'))
              else if (pending != null)
                _review(pending.prize, true)
              else if (choice != null)
                _review(choice, false)
              else if (current.enabled) ...[
                Text(
                  tr(
                    context,
                    ru: '${current.coins ? "" : "За каждый новый трек в отправленной сборке — 1 марка. "}Выберите подарок. Наклейки останутся в альбоме.',
                    en: '${current.coins ? "" : "За каждый новый трек в отправленной сборке — 1 марка. "} Pick a present, the stickers will remain on the album.',
                    be: '${current.coins ? "" : "За каждый новый трек в отправленной сборке — 1 марка. "}Выберыце падарунак. Налепкі застануцца ў альбоме.',
                    zh: '${current.coins ? "" : "合箱发货后，每个新运单号可获 1 枚印花。"}选择礼品后，游戏贴纸仍会保留在收藏册中。',
                  ),
                  style: _body,
                ),
                for (final gift in Gift.values)
                  _giftLine(gift, enabled: stamps >= gift.cost),
              ] else if (current.history.isNotEmpty && _rejection == null)
                _notice(_reason('merch_disabled')),
              if (current.history.isNotEmpty) ...[
                Text(
                  _t('Последние заявки', '最近的申请'),
                  style: _title.copyWith(fontSize: 16),
                ),
                for (final request in current.history) _history(request),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _GiftArt extends CustomPainter {
  const _GiftArt(this.gift);
  final Gift gift;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    final ink = Paint()..color = warehouseInk;
    final jade = Paint()..color = warehouseJade;
    final gold = Paint()..color = warehouseGold;
    final shine = Paint()..color = const Color(0xffffe7ad);
    canvas.drawOval(
      const Rect.fromLTWH(6, 39, 36, 5),
      Paint()..color = const Color(0x1a103e38),
    );
    switch (gift) {
      case Gift.opener:
        canvas.translate(24, 24);
        canvas.rotate(0.49);
        final handle = RRect.fromRectAndRadius(
          const Rect.fromLTWH(-5, -2, 10, 22),
          const Radius.circular(5),
        );
        canvas.drawRRect(handle, ink);
        canvas.drawRRect(handle.shift(const Offset(-1.3, -1.8)), jade);
        canvas.drawCircle(const Offset(-1, 14), 2, gold);
        final head = Path()
          ..fillType = PathFillType.evenOdd
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-12, -20, 24, 20),
              const Radius.circular(6),
            ),
          )
          ..addRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-8, -15, 16, 10),
              const Radius.circular(3),
            ),
          );
        canvas.drawPath(head, Paint()..color = const Color(0xffb7771d));
        canvas.drawPath(head.shift(const Offset(-1, -2)), gold);
        canvas.drawRect(const Rect.fromLTWH(-5, -10, 8, 4), gold);
        canvas.drawLine(
          const Offset(-7, -20),
          const Offset(5, -20),
          shine..strokeWidth = 2,
        );
      case Gift.keychain:
        canvas.drawCircle(
          const Offset(30, 13),
          9,
          Paint()
            ..color = const Color(0xffcf8b29)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3,
        );
        canvas.drawCircle(
          const Offset(29, 12),
          9,
          gold
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
        canvas.drawLine(
          const Offset(22, 18),
          const Offset(17, 25),
          ink..strokeWidth = 4,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4, 24)
            ..lineTo(17, 18)
            ..lineTo(31, 24)
            ..lineTo(31, 36)
            ..lineTo(17, 43)
            ..lineTo(4, 36)
            ..close(),
          jade,
        );
        canvas.drawPath(
          Path()
            ..moveTo(17, 31)
            ..lineTo(31, 24)
            ..lineTo(31, 36)
            ..lineTo(17, 43)
            ..close(),
          ink,
        );
        canvas.drawPath(
          Path()
            ..moveTo(4, 24)
            ..lineTo(17, 18)
            ..lineTo(31, 24)
            ..lineTo(17, 31)
            ..close(),
          Paint()..color = const Color(0xff66bfab),
        );
        canvas.drawPath(
          Path()
            ..moveTo(10, 21)
            ..lineTo(25, 27)
            ..lineTo(25, 32),
          gold..strokeWidth = 3,
        );
      case Gift.cap:
        canvas.drawPath(
          Path()
            ..moveTo(7, 30)
            ..quadraticBezierTo(6, 8, 23, 8)
            ..quadraticBezierTo(41, 8, 41, 30)
            ..quadraticBezierTo(23, 37, 7, 30),
          jade,
        );
        canvas.drawPath(
          Path()
            ..moveTo(22, 8)
            ..quadraticBezierTo(41, 8, 41, 30)
            ..lineTo(30, 33)
            ..quadraticBezierTo(31, 13, 22, 8),
          ink,
        );
        canvas.drawPath(
          Path()
            ..moveTo(7, 29)
            ..quadraticBezierTo(22, 29, 39, 34)
            ..quadraticBezierTo(26, 43, 16, 39)
            ..lineTo(4, 34)
            ..close(),
          Paint()..color = const Color(0xffbc7728),
        );
        canvas.drawPath(
          Path()
            ..moveTo(7, 28)
            ..quadraticBezierTo(23, 27, 40, 32)
            ..quadraticBezierTo(26, 41, 16, 37)
            ..lineTo(4, 32)
            ..close(),
          gold,
        );
        canvas.drawCircle(const Offset(24, 8), 2.4, gold);
        canvas.drawCircle(const Offset(16, 20), 5, shine);
        canvas.drawRect(const Rect.fromLTWH(14, 18, 4, 4), jade);
    }
  }

  @override
  bool shouldRepaint(_GiftArt oldDelegate) => oldDelegate.gift != gift;
}
