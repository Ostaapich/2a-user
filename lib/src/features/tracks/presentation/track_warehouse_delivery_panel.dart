import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../data/track_warehouse_delivery_repository.dart';
import '../domain/track_item.dart';

bool canShowTrackWarehouseDelivery(TrackItem track) {
  if (track.id == null) return false;
  if (track.statusCode == 'pending') return true;
  return track.statusCode.isEmpty && track.status == 'В ожидании';
}

class TrackWarehouseDeliveryButton extends StatelessWidget {
  final VoidCallback onPressed;

  const TrackWarehouseDeliveryButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;
    return Semantics(
      button: true,
      label: tr(context, ru: 'Статус доставки до склада', zh: '到仓物流状态'),
      child: Material(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          key: const ValueKey('warehouse-delivery-button'),
          onTap: onPressed,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              border: Border.all(color: accent.withValues(alpha: 0.18)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.local_shipping_outlined,
                    color: accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr(context, ru: 'Статус доставки до склада', zh: '到仓物流状态'),
                    style: TextStyle(
                      color: context.appInk,
                      fontFamily: 'Gilroy',
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.chevron_right_rounded, color: accent, size: 23),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TrackWarehouseDeliveryPanel extends ConsumerStatefulWidget {
  final TrackItem track;

  const TrackWarehouseDeliveryPanel({super.key, required this.track});

  @override
  ConsumerState<TrackWarehouseDeliveryPanel> createState() =>
      _TrackWarehouseDeliveryPanelState();
}

class _TrackWarehouseDeliveryPanelState
    extends ConsumerState<TrackWarehouseDeliveryPanel> {
  static const _pollInterval = Duration(seconds: 20);

  TrackWarehouseDelivery? _delivery;
  Timer? _pollTimer;
  bool _loading = true;
  bool _requesting = false;
  bool _reading = false;
  int _generation = 0;
  int _requestSequence = 0;
  bool _automaticAttempted = false;
  String? _errorCode;

  bool get _isPending =>
      widget.track.statusCode == 'pending' || widget.track.isPending;

  @override
  void initState() {
    super.initState();
    unawaited(_load(initial: true));
  }

  @override
  void didUpdateWidget(covariant TrackWarehouseDeliveryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id ||
        oldWidget.track.statusCode != widget.track.statusCode ||
        oldWidget.track.status != widget.track.status ||
        oldWidget.track.code != widget.track.code) {
      _generation++;
      _reading = false;
      _requesting = false;
      _pollTimer?.cancel();
      _delivery = null;
      _automaticAttempted = false;
      _errorCode = null;
      unawaited(_load(initial: true));
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool initial = false}) async {
    final trackId = widget.track.id;
    if (!mounted || _reading || _requesting || trackId == null) return;
    final generation = _generation;
    final sequence = _requestSequence;
    bool current() =>
        mounted && generation == _generation && sequence == _requestSequence;
    _reading = true;
    if (initial) setState(() => _loading = true);
    try {
      final delivery = await ref
          .read(trackWarehouseDeliveryRepositoryProvider)
          .get(trackId);
      if (!current()) return;
      setState(() {
        _delivery = delivery;
        _loading = false;
        _errorCode = null;
      });
      _configurePolling(delivery);

      if (_isPending &&
          delivery.configured &&
          delivery.automatic &&
          !_automaticAttempted &&
          delivery.subscriptionStatus != 'active' &&
          delivery.subscriptionStatus != 'subscribing') {
        _automaticAttempted = true;
        await _request(automatic: true);
      }
    } on TrackWarehouseDeliveryException catch (error) {
      if (!current()) return;
      setState(() {
        _loading = false;
        _errorCode = error.code ?? 'UNKNOWN';
      });
    } finally {
      if (_generation == generation) _reading = false;
    }
  }

  Future<void> _request({required bool automatic}) async {
    final trackId = widget.track.id;
    if (!mounted || trackId == null || _requesting) return;
    final generation = _generation;
    _requestSequence++;
    setState(() {
      _requesting = true;
      _errorCode = null;
    });
    try {
      final delivery = await ref
          .read(trackWarehouseDeliveryRepositoryProvider)
          .request(trackId, automatic: automatic);
      if (!mounted || generation != _generation) return;
      setState(() => _delivery = delivery);
      _configurePolling(delivery);
    } on TrackWarehouseDeliveryException catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() => _errorCode = error.code ?? 'UNKNOWN');
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _requesting = false);
      }
    }
  }

  void _configurePolling(TrackWarehouseDelivery delivery) {
    _pollTimer?.cancel();
    if (delivery.subscriptionStatus != 'active' &&
        delivery.subscriptionStatus != 'subscribing') {
      return;
    }
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      if (mounted && !_loading && !_requesting) unawaited(_load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    if (_loading) {
      return AppSkeleton(
        kind: SkeletonKind.summary,
        label: tr(context, ru: 'Загружаем историю доставки…', zh: '正在加载物流记录…'),
      );
    }

    final delivery = _delivery;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (delivery != null && delivery.hasTracking) ...[
          _DeliverySummary(delivery: delivery),
          const SizedBox(height: 12),
        ],
        _DeliveryNotice(isPending: _isPending),
        const SizedBox(height: 12),
        if (delivery == null) ...[
          _MessageCard(
            icon: Icons.error_outline_rounded,
            color: design.statusInk('returned'),
            text: _errorText(context),
          ),
          const SizedBox(height: 12),
          _RefreshButton(
            loading: false,
            label: tr(context, ru: 'Повторить запрос', zh: '重新查询'),
            onPressed: () => _load(initial: true),
          ),
        ] else ...[
          if (!delivery.configured)
            _MessageCard(
              icon: Icons.settings_outlined,
              color: design.statusInk('return_requested'),
              text: tr(
                context,
                ru: 'Сервис отслеживания временно не настроен.',
                zh: '物流查询服务暂未配置。',
              ),
            )
          else if (_errorCode != null || delivery.lastError != null)
            _MessageCard(
              icon: Icons.error_outline_rounded,
              color: design.statusInk('returned'),
              text: _errorText(context),
            )
          else if (delivery.isWaiting)
            _MessageCard(
              icon: Icons.sync_rounded,
              color: design.statusInk('pending'),
              text: tr(
                context,
                ru: 'Запрос принят. Ожидаем первое обновление от службы доставки.',
                zh: '查询已提交，正在等待快递公司的首次更新。',
              ),
            )
          else if (!delivery.hasTracking)
            _MessageCard(
              icon: Icons.route_outlined,
              color: design.secondary,
              text: tr(
                context,
                ru: 'Информация о доставке пока не получена.',
                zh: '暂未获取到物流信息。',
              ),
            ),
          if (delivery.configured) ...[
            const SizedBox(height: 12),
            _RefreshButton(
              loading: _requesting,
              label: _errorCode != null || delivery.lastError != null
                  ? tr(context, ru: 'Повторить запрос', zh: '重新查询')
                  : delivery.trace.isEmpty
                  ? tr(context, ru: 'Получить информацию', zh: '获取物流信息')
                  : tr(context, ru: 'Проверить обновления', zh: '检查更新'),
              onPressed: () => _request(automatic: false),
            ),
          ],
          if (delivery.isDelivered && _isPending) ...[
            const SizedBox(height: 12),
            _MessageCard(
              icon: Icons.warehouse_outlined,
              color: design.statusInk('return_requested'),
              text: tr(
                context,
                ru: 'Перевозчик отметил доставку, но трек ещё не отсканирован на нашем складе.',
                zh: '快递公司已标记送达，但包裹尚未在我们的仓库扫码入库。',
              ),
            ),
          ],
          if (delivery.trace.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              tr(context, ru: 'История доставки', zh: '物流记录'),
              style: design.text(16, FontWeight.w800, lineHeight: 21),
            ),
            const SizedBox(height: 10),
            for (var index = 0; index < delivery.trace.length; index++) ...[
              _DeliveryEventCard(
                event: delivery.trace[index],
                latest: index == 0,
                color: index == 0
                    ? _stateColor(delivery, context)
                    : design.secondary,
              ),
              if (index != delivery.trace.length - 1) const SizedBox(height: 8),
            ],
          ],
        ],
      ],
    );
  }

  String _errorText(BuildContext context) {
    switch (_errorCode) {
      case 'NOT_CONFIGURED':
        return tr(
          context,
          ru: 'Сервис отслеживания временно не настроен.',
          zh: '物流查询服务暂未配置。',
        );
      case 'CARRIER_NOT_RECOGNIZED':
        return tr(
          context,
          ru: 'Не удалось определить службу доставки для этого трека.',
          zh: '无法识别该单号的快递公司。',
        );
      case 'NO_TRACKING_DATA':
        return tr(
          context,
          ru: 'Служба доставки пока не вернула информацию по этому треку.',
          zh: '快递公司暂未返回该单号的物流信息。',
        );
      default:
        return tr(
          context,
          ru: 'Не удалось получить статус доставки. Попробуйте ещё раз.',
          zh: '无法获取物流状态，请稍后重试。',
        );
    }
  }
}

class _DeliveryNotice extends StatelessWidget {
  final bool isPending;

  const _DeliveryNotice({required this.isPending});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return _MessageCard(
      icon: Icons.info_outline_rounded,
      color: design.secondary,
      text: tr(
        context,
        ru: isPending
            ? 'Это статус доставки по Китаю до нашего склада. Статус «На складе» появится только после фактического сканирования посылки.'
            : 'Это история доставки по Китаю до нашего склада. Статус «На складе» подтверждается фактическим сканированием посылки.',
        zh: isPending
            ? '这里显示包裹在中国境内送达我司仓库前的物流状态。只有仓库实际扫码后，状态才会变为“已入库”。'
            : '这里显示包裹在中国境内送达我司仓库的物流记录。“已入库”状态以仓库实际扫码为准。',
      ),
    );
  }
}

class _DeliverySummary extends StatelessWidget {
  final TrackWarehouseDelivery delivery;

  const _DeliverySummary({required this.delivery});

  @override
  Widget build(BuildContext context) {
    final color = _stateColor(delivery, context);
    final carrier = delivery.carrierName ?? delivery.carrierCode ?? '—';
    final lastUpdate = delivery.lastSyncedAt == null
        ? '—'
        : DateFormat(
            'dd.MM.yyyy HH:mm',
          ).format(delivery.lastSyncedAt!.toLocal());
    return _Surface(
      child: Column(
        children: [
          _SummaryRow(
            label: tr(context, ru: 'Статус доставки', zh: '物流状态'),
            value: _stateLabel(context, delivery.externalState),
            valueColor: color,
          ),
          const Divider(height: 20),
          _SummaryRow(
            label: tr(context, ru: 'Служба доставки', zh: '快递公司'),
            valueWidget: _TranslatedText(
              text: carrier,
              textAlign: TextAlign.right,
            ),
          ),
          const Divider(height: 20),
          _SummaryRow(
            label: tr(context, ru: 'Последнее обновление', zh: '最后更新'),
            value: lastUpdate,
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String? value;
  final Color? valueColor;
  final Widget? valueWidget;

  const _SummaryRow({
    required this.label,
    this.value,
    this.valueColor,
    this.valueWidget,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: design.text(
              13,
              FontWeight.w600,
              lineHeight: 17,
              color: design.secondary,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child:
              valueWidget ??
              Text(
                value ?? '—',
                textAlign: TextAlign.right,
                style: design.text(
                  13,
                  FontWeight.w700,
                  lineHeight: 17,
                  color: valueColor,
                ),
              ),
        ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return _Surface(
      backgroundColor: design.inset,
      child: Row(
        spacing: 10,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: design.muted,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          Expanded(
            child: Text(
              text,
              style: design.text(
                13,
                FontWeight.w600,
                lineHeight: 17,
                color: design.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RefreshButton extends StatelessWidget {
  final bool loading;
  final String label;
  final VoidCallback onPressed;

  const _RefreshButton({
    required this.loading,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return FilledButton.icon(
      onPressed: loading ? null : onPressed,
      style: design.filled().copyWith(
        textStyle: WidgetStatePropertyAll(
          design.text(14, FontWeight.w800, lineHeight: 18),
        ),
      ),
      icon: loading
          ? SizedBox.square(
              dimension: 17,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: design.secondary,
              ),
            )
          : CargoIcon(
              'trackReviewRefresh',
              width: 19,
              height: 19,
              color: design.onAccent,
            ),
      label: Text(label, textAlign: TextAlign.center),
    );
  }
}

class _DeliveryEventCard extends StatelessWidget {
  final TrackWarehouseDeliveryEvent event;
  final bool latest;
  final Color color;

  const _DeliveryEventCard({
    required this.event,
    required this.latest,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final location = event.areaName ?? event.location;
    return _Surface(
      borderColor: latest ? color.withValues(alpha: 0.25) : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              latest ? Icons.local_shipping_rounded : Icons.route_outlined,
              color: color,
              size: 18,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TranslatedText(text: event.context),
                if (location?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 5),
                  _TranslatedText(text: location!, secondary: true),
                ],
                if (event.time.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    event.time,
                    style: design.text(
                      12,
                      FontWeight.w600,
                      lineHeight: 16,
                      color: design.secondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TranslatedText extends ConsumerWidget {
  final String text;
  final bool secondary;
  final TextAlign textAlign;

  const _TranslatedText({
    required this.text,
    this.secondary = false,
    this.textAlign = TextAlign.left,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final baseStyle = secondary
        ? design.text(
            12,
            FontWeight.w600,
            lineHeight: 16,
            color: design.secondary,
          )
        : design.text(13, FontWeight.w700, lineHeight: 17);
    if (isZh(context) || !_containsCjk(text)) {
      return Text(text, style: baseStyle, textAlign: textAlign);
    }
    final translated = ref.watch(warehouseDeliveryTranslationProvider(text));
    return translated.when(
      data: (value) => Text(value, style: baseStyle, textAlign: textAlign),
      loading: () => Text(text, style: baseStyle, textAlign: textAlign),
      error: (_, _) => Text(text, style: baseStyle, textAlign: textAlign),
    );
  }
}

class _Surface extends StatelessWidget {
  final Widget child;
  final Color? backgroundColor;
  final Color? borderColor;

  const _Surface({this.backgroundColor, this.borderColor, required this.child});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: design
          .box(color: backgroundColor, radius: 15)
          .copyWith(border: Border.all(color: borderColor ?? design.border)),
      child: child,
    );
  }
}

Color _stateColor(TrackWarehouseDelivery delivery, BuildContext context) {
  final design = CargoDesign(context);
  if (delivery.isDelivered) return design.statusInk('delivered');
  if (const {'2', '4', '6', '13', '14'}.contains(delivery.externalState)) {
    return design.statusInk('returned');
  }
  if (delivery.externalState == '5') {
    return design.statusInk('return_requested');
  }
  return design.statusInk('pending');
}

String _stateLabel(BuildContext context, String? state) {
  switch (state) {
    case '0':
      return tr(context, ru: 'В пути', zh: '运输中');
    case '1':
      return tr(context, ru: 'Принято перевозчиком', zh: '已揽收');
    case '2':
      return tr(context, ru: 'Проблема при доставке', zh: '运输异常');
    case '3':
      return tr(context, ru: 'Доставлено перевозчиком', zh: '快递已送达');
    case '4':
      return tr(context, ru: 'Отказ от получения', zh: '拒收');
    case '5':
      return tr(context, ru: 'Передано курьеру', zh: '派送中');
    case '6':
      return tr(context, ru: 'Возвращается отправителю', zh: '退回中');
    case '7':
      return tr(context, ru: 'Передано другому перевозчику', zh: '转投其他快递');
    case '10':
      return tr(context, ru: 'Ожидает таможенного оформления', zh: '等待清关');
    case '11':
      return tr(context, ru: 'На таможенном оформлении', zh: '清关中');
    case '12':
      return tr(context, ru: 'Таможенное оформление завершено', zh: '清关完成');
    case '13':
      return tr(context, ru: 'Проблема на таможне', zh: '清关异常');
    case '14':
      return tr(context, ru: 'Получатель отказался', zh: '收件人拒收');
    default:
      return tr(context, ru: 'Нет данных', zh: '暂无数据');
  }
}

bool _containsCjk(String value) => RegExp(r'[\u3400-\u9FFF]').hasMatch(value);
