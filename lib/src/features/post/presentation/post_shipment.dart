import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';
import '../data/post_api.dart';
import 'post_design.dart';
import 'post_payment.dart';
import 'post_widgets.dart';

part 'post_shipment_cards.dart';
part 'post_wide_shipment.dart';

Future<void> showPostShipment(BuildContext context, String shipmentId) =>
    context.push<void>('/post/shipments/$shipmentId');

class PostShipmentScreen extends ConsumerStatefulWidget {
  const PostShipmentScreen({super.key, required this.shipmentId});
  final String shipmentId;

  @override
  ConsumerState<PostShipmentScreen> createState() => _PostShipmentState();
}

class _PostShipmentState extends ConsumerState<PostShipmentScreen> {
  PostRecord? _data;
  Object? _error;
  final _scroll = ScrollController();
  bool _busy = false;
  bool _checking = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _failed(Object error) {
    if (!mounted) return;
    setState(() => _error = error);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  bool get _canWrite {
    final data = ref.read(postOverviewProvider).value;
    return data != null &&
        data['setupRequired'] != true &&
        (data['enabled'] == true || data['hasHistory'] == true) &&
        !_checking;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() => _busy = true);
    final api = ref.read(postApiProvider);
    try {
      final data = await api.shipment(widget.shipmentId);
      if (mounted) {
        setState(() {
          _data = data;
          _checking = false;
          _error = null;
        });
      }
    } catch (error) {
      _failed(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _action(String action, {int? version}) async {
    if (_busy || !_canWrite) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = ref.read(postApiProvider);
    try {
      final data = await api.change(
        widget.shipmentId,
        action,
        version: version,
      );
      if (mounted) setState(() => _data = data);
    } catch (error) {
      if (!mounted) return;
      // Re-open server state after a timeout before allowing payment or a second write.
      if (action == 'invoice' || action == 'cancel') {
        try {
          final current = await api.shipment(widget.shipmentId);
          if (!mounted) return;
          setState(() => _data = current);
          if (action == 'invoice' && current['invoiceId'] != null ||
              action == 'cancel' && current['state'] == 'cancelled') {
            return;
          }
        } catch (_) {
          // Never repeat a payment-related write until the current state is known.
          if (mounted) setState(() => _checking = true);
        }
      }
      _failed(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pay(PostRecord row) async {
    if (_busy || !_canWrite) return;
    setState(() => _busy = true);
    try {
      await context.push(postInvoiceRoute(row));
    } finally {
      if (mounted) {
        _busy = false;
        _checking = true;
        await _load();
      }
    }
  }

  Future<void> _cancel() async {
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr(dialog, ru: 'Отменить подготовку?', zh: '取消备货？')),
        content: Text(
          tr(
            dialog,
            ru: 'Треки снова будут доступны для выбора в другой посылке.',
            zh: '所选运单将可加入其他包裹。',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr(dialog, ru: 'Оставить', zh: '保留')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr(dialog, ru: 'Отменить отправку', zh: '取消包裹')),
          ),
        ],
      ),
    );
    if (accepted == true && mounted) await _action('cancel');
  }

  Future<void> _photo() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final bytes = await ref.read(postApiProvider).photo(widget.shipmentId);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: InteractiveViewer(
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              semanticLabel: tr(context, ru: 'Фотоотчёт посылки', zh: '包裹照片'),
            ),
          ),
        ),
      );
    } catch (error) {
      _failed(error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/post');
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = _data;
    final overview = ref.watch(postOverviewProvider);
    final setup = overview.value?['setupRequired'] == true;
    final error = _error ?? overview.error;
    final d = PostDesign(context);
    return PostPage(
      tab: PostTab.shipments,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          controller: _scroll,
          padding: d.wide
              ? EdgeInsets.zero
              : const EdgeInsets.fromLTRB(16, 0, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (d.wide)
              PostWideTitle(
                row?['reference']?.toString() ?? '2A Post',
                onBack: _back,
                subtitle: row == null
                    ? null
                    : [
                        row['cityName'],
                        row['deliveryMode'] == 'pickup'
                            ? tr(context, ru: 'ПВЗ СДЭК', zh: 'СДЭК 自提点')
                            : tr(context, ru: 'доставка до адреса', zh: '送货上门'),
                      ].whereType<String>().join(' · '),
              )
            else
              PostSectionTitle(
                row?['reference']?.toString() ?? '2A Post',
                onBack: _back,
                subtitle: row == null
                    ? null
                    : row['deliveryMode'] == 'pickup'
                    ? tr(
                        context,
                        ru: 'Доставка в пункт выдачи СДЭК',
                        zh: '配送至 СДЭК 自提点',
                      )
                    : tr(context, ru: 'Доставка до вашего адреса', zh: '送货上门'),
              ),
            SizedBox(height: d.wide ? 14 : 17),
            if (_busy && row == null && !setup && error == null)
              const _WideTransit(
                tracking: [AppSkeleton(kind: SkeletonKind.detail, post: true)],
                delivery: [
                  AppSkeleton(
                    kind: SkeletonKind.detail,
                    post: true,
                    height: 164,
                  ),
                ],
                actions: [],
              )
            else if (_busy)
              const LinearProgressIndicator(),
            if (setup) ...[
              PostSetupNotice(
                onRefresh: () => ref.invalidate(postOverviewProvider),
              ),
              const SizedBox(height: 12),
            ],
            if (error != null) ...[
              Text(
                _checking
                    ? tr(
                        context,
                        ru: 'Не удалось проверить состояние отправки. Обновите данные перед следующим действием.',
                        zh: '无法核对包裹状态，请刷新后继续。',
                      )
                    : postErrorText(context, error),
                style: d.text(14, FontWeight.w700, color: d.warning),
              ),
              const SizedBox(height: 8),
              PostFormButton(
                tr(context, ru: 'Обновить', zh: '刷新'),
                outlined: true,
                onPressed: _busy
                    ? null
                    : () {
                        if (overview.hasError) {
                          ref.invalidate(postOverviewProvider);
                        }
                        _load();
                      },
              ),
              const SizedBox(height: 12),
            ],
            if (row != null) ..._body(context, row, _canWrite),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, PostRecord row, bool canWrite) {
    final d = PostDesign(context);
    final quote = postRecord(row['quote']);
    final invoice = row['invoiceId'] != null;
    final paid = row['paid'] == true;
    final review =
        !paid &&
        (row['invoiceStatus'] == 'payment_review' ||
            row['invoiceStatus'] == 'paid');
    final preparing = row['state'] == 'preparing';
    final cancelled = row['state'] == 'cancelled';
    final quoteExpiresAt = DateTime.tryParse(
      row['quoteExpiresAt']?.toString() ?? '',
    );
    final quoteCurrent =
        preparing &&
        quote.isNotEmpty &&
        row['quoteVersion'] is int &&
        quoteExpiresAt != null &&
        quoteExpiresAt.isAfter(DateTime.now());
    final events = postRows(row['events']);
    final tracks = postRows(row['tracks'])
        .map((track) => track['trackNumber']?.toString() ?? '')
        .where((number) => number.isNotEmpty)
        .toList();
    final carriers = <String, String>{
      if (row['etowerTrackingNumber'] case final String number
          when number.isNotEmpty)
        'eTower': number,
      if (row['cdekTrackingNumber'] case final String number
          when number.isNotEmpty)
        'СДЭК': number,
    };
    final waiting =
        carriers.isNotEmpty &&
        !events.any((e) => e['source'] == 'etower' || e['source'] == 'cdek');
    final issue = row['issueCode'] != null;
    final showQuote =
        quoteCurrent || (invoice && !paid && !review && !cancelled);
    final status = paid && row['state'] == 'invoiced'
        ? tr(context, ru: 'Готовим к отправке', zh: '正在准备寄件')
        : review
        ? tr(context, ru: 'Проверяем оплату', zh: '正在核对付款')
        : postState(context, row['state'] as String?);
    final transit =
        d.wide && carriers.isNotEmpty && paid && !cancelled && !preparing;
    final photo = <Widget>[
      if (row['photoReady'] == true) ...[
        const SizedBox(height: 12),
        PostFormButton(
          tr(context, ru: 'Смотреть фотоотчёт', zh: '查看照片报告'),
          outlined: true,
          onPressed: _busy ? null : _photo,
        ),
      ],
    ];
    final trackingActions = <Widget>[
      if (carriers.isNotEmpty && canWrite)
        TextButton(
          onPressed: _busy ? null : () => _action('tracking'),
          child: Text(tr(context, ru: 'Обновить отслеживание', zh: '更新物流')),
        ),
      if (waiting || issue) ...[
        const SizedBox(height: 12),
        if (waiting)
          Text(
            tr(
              context,
              ru: 'Для исправлений после передачи данных обращайтесь в поддержку.',
              zh: '如需修改已提交的信息，请联系客服。',
            ),
            style: d.text(
              13,
              FontWeight.w500,
              color: d.secondary,
              height: 18 / 13,
            ),
          ),
        const SizedBox(height: 16),
        PostFormButton(
          tr(context, ru: 'Связаться с поддержкой', zh: '联系客服'),
          outlined: true,
          onPressed: () => context.push('/support'),
        ),
      ],
    ];
    final overview = <Widget>[
      if (carriers.isNotEmpty) ...[
        _TrackingCard(
          carriers: carriers,
          tracks: waiting || transit ? tracks : const [],
        ),
        if (waiting) ...[
          const SizedBox(height: 16),
          _Notice(
            title: row['state'] == 'manifested'
                ? tr(
                    context,
                    ru: 'Данные переданы перевозчику',
                    zh: '已将信息发给承运商',
                  )
                : tr(context, ru: 'Ждём первое событие', zh: '等待首次物流更新'),
            body: tr(
              context,
              ru: 'Номер уже присвоен. Здесь появятся события от перевозчика.',
              zh: '运单号已生成，承运商的物流动态将在这里显示。',
            ),
            inset: false,
          ),
        ],
      ] else
        _Notice(
          title: status,
          body: review
              ? tr(
                  context,
                  ru: 'Статус обновится после подтверждения платежа. Повторно оплачивать счёт не нужно.',
                  zh: '确认付款后将更新状态，无需重复付款。',
                )
              : paid && row['state'] == 'invoiced'
              ? tr(
                  context,
                  ru: 'Трек доставки появится после передачи посылки перевозчику.',
                  zh: '包裹交给承运商后会显示运单号。',
                )
              : preparing && row['packedAt'] == null
              ? tr(
                  context,
                  ru: 'Расчёт станет доступен после упаковки и взвешивания.',
                  zh: '打包称重后可进行报价。',
                )
              : null,
          warning: review,
          done: paid,
        ),
      if (!transit &&
          carriers.isNotEmpty &&
          !waiting &&
          !events.any((event) => event['code'] == row['state'])) ...[
        const SizedBox(height: 12),
        PostStateBadge(status),
      ],
      if (issue) ...[
        const SizedBox(height: 12),
        Text(
          tr(
            context,
            ru: 'Сотрудник 2A уточняет детали доставки.',
            zh: '2A 正在核实配送情况。',
          ),
          style: d.text(14, FontWeight.w700, color: d.warning),
        ),
      ],
      if (carriers.isNotEmpty && events.isNotEmpty) ...[
        if (transit) const SizedBox(height: 15),
        _History(events),
      ],
    ];
    if (transit) {
      return [
        _WideTransit(
          tracking: overview,
          actions: trackingActions,
          delivery: [
            _Destination(row: row, tracks: const []),
            ...photo,
          ],
        ),
      ];
    }
    return [
      ...overview,
      if (invoice) ...[
        const SizedBox(height: 23),
        if (carriers.isEmpty) ...[
          Text(
            tr(context, ru: 'Счёт', zh: '账单'),
            style: d.text(18, FontWeight.w800),
          ),
          const SizedBox(height: 8),
        ],
        _InvoiceCard(row: row, review: review, paid: paid),
      ],
      if (invoice && !paid && !cancelled && canWrite && review) ...[
        const SizedBox(height: 22),
        PostFormButton(
          tr(context, ru: 'Проверить статус', zh: '查询状态'),
          onPressed: _busy ? null : _load,
        ),
        TextButton(
          onPressed: _busy ? null : () => _pay(row),
          child: Text(tr(context, ru: 'Посмотреть оплату', zh: '查看付款')),
        ),
      ],
      const SizedBox(height: 17),
      _Destination(row: row, tracks: waiting ? const [] : tracks),
      ...photo,
      if (showQuote && quote.isNotEmpty) ...[
        const SizedBox(height: 17),
        _QuoteCard(quote: quote),
      ],
      if (canWrite &&
          preparing &&
          row['packedAt'] != null &&
          !quoteCurrent) ...[
        const SizedBox(height: 18),
        PostFormButton(
          tr(context, ru: 'Рассчитать со СДЭК', zh: '计算含 СДЭК 费用'),
          onPressed: _busy ? null : () => _action('quote'),
        ),
      ],
      if (canWrite && quoteCurrent) ...[
        const SizedBox(height: 18),
        PostFormButton(
          tr(context, ru: 'Подтвердить и выставить счёт', zh: '确认并开具账单'),
          onPressed: _busy
              ? null
              : () => _action('invoice', version: row['quoteVersion'] as int),
        ),
      ],
      if (canWrite && invoice && !paid && showQuote) ...[
        const SizedBox(height: 18),
        PostFormButton(
          tr(context, ru: 'Перейти к оплате', zh: '前往付款'),
          onPressed: _busy ? null : () => _pay(row),
        ),
      ],
      if (canWrite && preparing)
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: Text(tr(context, ru: 'Отменить подготовку', zh: '取消备货')),
        ),
      if (carriers.isEmpty && events.isNotEmpty) _History(events),
      ...trackingActions,
      if (!d.wide && !waiting && !issue) ...[
        const SizedBox(height: 12),
        PostFormButton(
          tr(context, ru: 'Назад', zh: '返回'),
          outlined: true,
          onPressed: _back,
        ),
      ],
    ];
  }
}
