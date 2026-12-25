import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../assemblies/domain/box.dart';
import '../../tracks/presentation/widgets/track_sheet_surface.dart';
import '../data/client_carrier_tracking.dart';

class ClientCarrierTrackingPanel extends ConsumerWidget {
  const ClientCarrierTrackingPanel({
    super.key,
    required this.target,
    this.boxes = const [],
    this.margin = EdgeInsets.zero,
  });

  final ClientCarrierTarget target;
  final List<Box> boxes;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = clientCarrierTrackingProvider(target);
    final result = ref.watch(provider);
    final design = CargoDesign(context);
    final invoice = target.invoiceId != null;
    final title = _trackingTitle(context);

    void openHistory([int? shipmentId]) => showCargoTrackSheet<void>(
      context: context,
      builder: (_) => _CarrierHistorySheet(
        target: target,
        boxes: boxes,
        expandedShipmentId: shipmentId,
      ),
    );

    Widget heading() =>
        Text(title, style: design.text(17, FontWeight.w800, lineHeight: 22));

    Widget section(Widget child) => Padding(padding: margin, child: child);

    return result.when(
      loading: () => const SizedBox.shrink(),
      error: (error, _) => section(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 7,
          children: [
            heading(),
            _trackingError(
              context,
              error,
              result.isLoading ? null : () => ref.invalidate(provider),
            ),
          ],
        ),
      ),
      data: (data) {
        if (data.shipments.isEmpty) return const SizedBox.shrink();
        final shipments = _orderedShipments(data, boxes);
        if (invoice) {
          return section(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                heading(),
                for (final shipment in shipments)
                  _InvoiceShipmentRow(
                    shipment: shipment,
                    onOpen: () => openHistory(shipment.id),
                  ),
              ],
            ),
          );
        }

        final trackedIds = shipments.expand((s) => s.boxIds).toSet();
        final missingCount = boxes
            .where((box) => !trackedIds.contains(box.id))
            .length;
        final places = shipments.fold(
          missingCount,
          (total, shipment) => total + shipment.places,
        );
        final arrived = shipments.fold(
          0,
          (total, shipment) => total + shipment.arrived,
        );
        return section(
          _TrackingSurface(
            radius: 15,
            bubbleRadius: 24,
            raised: true,
            fill: design.surface,
            onTap: openHistory,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 8,
                children: [
                  Text(
                    title,
                    style: design.text(15, FontWeight.w800, lineHeight: 20),
                  ),
                  Divider(height: 1, color: design.border),
                  Row(
                    spacing: 10,
                    children: [
                      const _TrackingBadge(),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 1,
                          children: [
                            Text(
                              _arrivalLabel(context, arrived, places),
                              style: design.text(
                                15,
                                FontWeight.w800,
                                lineHeight: 19,
                              ),
                            ),
                            Text(
                              tr(
                                context,
                                ru: 'Данные обновляются по мере движения.',
                                zh: '物流动态将持续更新。',
                              ),
                              style: _trackingSecondary(context),
                            ),
                          ],
                        ),
                      ),
                      CargoIcon(
                        'carrierAssemblyNext',
                        width: 17,
                        height: 17,
                        color: design.secondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _InvoiceShipmentRow extends StatelessWidget {
  const _InvoiceShipmentRow({required this.shipment, required this.onOpen});

  final ClientCarrierShipment shipment;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final historyMissing = shipment.pending || shipment.events.isEmpty;
    return _TrackingSurface(
      key: ValueKey('invoice.carrier.${shipment.id}'),
      radius: 12,
      bubbleRadius: 20,
      fill: design.inset,
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        child: Row(
          spacing: 10,
          children: [
            const _TrackingBadge(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 1,
                children: [
                  Text(
                    shipment.number,
                    style: design.text(15, FontWeight.w800, lineHeight: 20),
                  ),
                  Text(
                    _arrivalLabel(context, shipment.arrived, shipment.places),
                    style: design.text(
                      13,
                      FontWeight.w700,
                      lineHeight: 18,
                      color: design.secondary,
                    ),
                  ),
                  Text(
                    historyMissing
                        ? tr(
                            context,
                            ru: 'История перевозчика ещё не загружена',
                            zh: '尚未加载承运商记录',
                          )
                        : _shipmentStatus(context, shipment),
                    style: _trackingSecondary(context, size: 12),
                  ),
                ],
              ),
            ),
            CargoIcon(
              'carrierInvoiceNext',
              width: 19,
              height: 19,
              color: design.secondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _TrackingBadge extends StatelessWidget {
  const _TrackingBadge();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: design.muted,
        borderRadius: design.corners(8, 17),
      ),
      child: CargoIcon(
        'carrierAssemblyTruck',
        width: 20,
        height: 20,
        color: design.ink,
      ),
    );
  }
}

class _TrackingSurface extends StatelessWidget {
  const _TrackingSurface({
    super.key,
    required this.radius,
    required this.fill,
    required this.child,
    this.bubbleRadius,
    this.raised = false,
    this.onTap,
  });

  final double radius;
  final double? bubbleRadius;
  final bool raised;
  final Color fill;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final outline = design.corners(radius, bubbleRadius ?? radius);
    final panel = Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: outline,
        side: BorderSide(color: design.border),
      ),
      child: onTap == null
          ? child
          : InkWell(borderRadius: outline, onTap: onTap, child: child),
    );
    return raised
        ? design.withCardShadow(panel, radius: bubbleRadius ?? radius)
        : panel;
  }
}

class _CarrierHistorySheet extends ConsumerWidget {
  const _CarrierHistorySheet({
    required this.target,
    required this.boxes,
    required this.expandedShipmentId,
  });

  final ClientCarrierTarget target;
  final List<Box> boxes;
  final int? expandedShipmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = clientCarrierTrackingProvider(target);
    final result = ref.watch(provider);
    final design = CargoDesign(context);
    void refresh() => ref.invalidate(provider);
    return TrackSheetSurface(
      cargo: true,
      icon: Icons.local_shipping_outlined,
      title: tr(context, ru: 'Данные перевозчика', zh: '承运商物流信息'),
      subtitle: '',
      sectionGap: 12,
      titleAction: IconButton(
        onPressed: result.isLoading ? null : refresh,
        tooltip: tr(context, ru: 'Обновить статусы', zh: '刷新物流状态'),
        color: design.ink,
        icon: const Icon(Icons.refresh_rounded, size: 20),
      ),
      footer: OutlinedButton(
        style: design.outline(radius: 12, height: 48),
        onPressed: () => Navigator.of(context).pop(),
        child: Text(tr(context, ru: 'Закрыть', zh: '关闭')),
      ),
      child: result.when(
        loading: () => const AppSkeleton(kind: SkeletonKind.row),
        error: (error, _) =>
            _trackingError(context, error, result.isLoading ? null : refresh),
        data: (data) {
          final ordered = _orderedShipments(data, boxes);
          final shipments = expandedShipmentId == null
              ? ordered
              : ordered
                    .where((shipment) => shipment.id == expandedShipmentId)
                    .toList();
          if (shipments.isEmpty) {
            return Text(
              tr(
                context,
                ru: 'История перевозчика пока недоступна',
                zh: '暂时无法查看承运商记录',
              ),
              style: _trackingSecondary(context),
            );
          }
          final trackedIds = ordered.expand((s) => s.boxIds).toSet();
          final missing = <String, List<Box>>{};
          for (final box in boxes.where(
            (box) => !trackedIds.contains(box.id),
          )) {
            (missing[(box.orderNumber ?? '').trim()] ??= []).add(box);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (missing.isNotEmpty ||
                  shipments.any((s) => s.pending || s.tracked < s.places))
                Text(
                  tr(
                    context,
                    ru: 'По части коробок история ещё не получена.',
                    zh: '部分箱子的物流记录尚未获取。',
                  ),
                  style: _trackingSecondary(context),
                ),
              for (final shipment in shipments)
                _ShipmentCard(
                  key: ValueKey((target, shipment.id)),
                  shipment: shipment,
                  boxes: boxes
                      .where((b) => shipment.boxIds.contains(b.id))
                      .toList(),
                  initiallyExpanded: expandedShipmentId == shipment.id,
                ),
              for (final entry in missing.entries)
                Text(
                  [
                    if (entry.key.isNotEmpty) entry.key,
                    _boxLabel(context, entry.value),
                    tr(
                      context,
                      ru: 'История доставки пока не получена',
                      zh: '尚未获取物流记录',
                    ),
                  ].join(' · '),
                  style: _trackingSecondary(context),
                ),
            ],
          );
        },
      ),
    );
  }
}

List<ClientCarrierShipment> _orderedShipments(
  ClientCarrierTracking data,
  List<Box> boxes,
) {
  int firstBox(ClientCarrierShipment shipment) => boxes
      .where((box) => shipment.boxIds.contains(box.id))
      .fold(1 << 30, (first, box) => box.number < first ? box.number : first);
  return [...data.shipments]..sort((a, b) {
    final order = firstBox(a).compareTo(firstBox(b));
    return order != 0 ? order : a.number.compareTo(b.number);
  });
}

Widget _trackingError(BuildContext context, Object error, VoidCallback? retry) {
  final design = CargoDesign(context);
  return _TrackingSurface(
    radius: 12,
    fill: design.inset,
    child: Padding(
      padding: const EdgeInsets.all(11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 7,
        children: [
          Text(
            ErrorUtils.getErrorInfo(error).getMessage(context),
            style: _trackingSecondary(context),
          ),
          OutlinedButton(
            style: design.outline(height: 40),
            onPressed: retry,
            child: Text(tr(context, ru: 'Повторить', zh: '重试')),
          ),
        ],
      ),
    ),
  );
}

String _trackingTitle(BuildContext context) =>
    tr(context, ru: 'Движение груза', zh: '货物运输动态');

String _arrivalLabel(BuildContext context, int arrived, int places) => tr(
  context,
  ru: 'Прибыло $arrived из $places мест',
  en: '$arrived out of $places seats arrived',
  be: 'Прыбыла $arrived з $places месцаў',
  zh: '已到达 $arrived/$places 件',
);

String _shipmentStatus(BuildContext context, ClientCarrierShipment shipment) {
  if (shipment.pending) {
    return tr(context, ru: 'Ожидается загрузка истории', zh: '等待加载物流记录');
  }
  final label = isZh(context) ? shipment.labelZh : shipment.labelRu;
  return label.isNotEmpty
      ? label
      : tr(context, ru: 'Статус уточняется', zh: '状态待确认');
}

TextStyle _trackingSecondary(BuildContext context, {double size = 13}) {
  final design = CargoDesign(context);
  return design.text(
    size,
    FontWeight.w600,
    color: design.secondary,
    lineHeight: 17,
  );
}

String _boxLabel(BuildContext context, List<Box> boxes) {
  if (boxes.isEmpty) return '';
  final numbers = boxes.map((b) => b.number).toSet().toList()..sort();
  return tr(
    context,
    ru: 'Коробки № ${numbers.join(', ')}',
    en: 'Boxes № ${numbers.join(', ')}',
    be: 'Скрынкі № ${numbers.join(', ')}',
    zh: '箱号 ${numbers.join('、')}',
  );
}

String carrierTrackingDate(
  String? raw, {
  bool dateOnly = false,
  bool local = false,
}) {
  final date = DateTime.tryParse(raw ?? '');
  if (date == null) return '—';
  // Carrier wall-clock dates have no timezone. Never shift a calendar-only event.
  final value = local && !dateOnly ? date.toLocal() : date;
  return DateFormat(dateOnly ? 'dd.MM.yyyy' : 'dd.MM.yyyy HH:mm').format(value);
}

class _ShipmentCard extends StatelessWidget {
  const _ShipmentCard({
    super.key,
    required this.shipment,
    required this.boxes,
    required this.initiallyExpanded,
  });
  final ClientCarrierShipment shipment;
  final List<Box> boxes;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final s = shipment;
    final design = CargoDesign(context);
    return _TrackingSurface(
      radius: 12,
      fill: design.inset,
      child: ExpansionTile(
        key: PageStorageKey((s.id, s.number)),
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 11),
        childrenPadding: const EdgeInsets.fromLTRB(11, 4, 11, 10),
        iconColor: design.secondary,
        collapsedIconColor: design.secondary,
        title: Text(
          s.number,
          style: design.text(15, FontWeight.w800, lineHeight: 20),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              if (boxes.isNotEmpty)
                Text(
                  _boxLabel(context, boxes),
                  style: _trackingSecondary(context),
                ),
              Text(
                _shipmentStatus(context, s),
                style: design.text(13, FontWeight.w700),
              ),
              Text(
                _arrivalLabel(context, s.arrived, s.places),
                style: _trackingSecondary(context),
              ),
            ],
          ),
        ),
        children: [
          if (!s.pending && s.updatedAt != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                tr(
                  context,
                  ru: 'Обновлено: ${carrierTrackingDate(s.updatedAt, local: true)}',
                  en: 'Updated: ${carrierTrackingDate(s.updatedAt, local: true)}',
                  be: 'Абноўлена: ${carrierTrackingDate(s.updatedAt, local: true)}',
                  zh: '更新时间：${carrierTrackingDate(s.updatedAt, local: true)}',
                ),
                style: _trackingSecondary(context),
              ),
            ),
          if (s.stale && !s.pending)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  context,
                  ru: 'Данные давно не обновлялись. Показана последняя полученная история.',
                  zh: '数据较久未更新，当前显示最近获取的物流记录。',
                ),
                style: _trackingSecondary(context),
              ),
            ),
          if (s.eta != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                tr(
                  context,
                  ru: 'Ожидаемое прибытие: ${carrierTrackingDate(s.eta, dateOnly: true)} · прогноз',
                  en: 'Expected arrival: ${carrierTrackingDate(s.eta, dateOnly: true)}',
                  be: 'Чаканае прыбыццё: ${carrierTrackingDate(s.eta, dateOnly: true)} · прагноз',
                  zh: '预计到达：${carrierTrackingDate(s.eta, dateOnly: true)} · 预测',
                ),
                style: _trackingSecondary(context),
              ),
            ),
          const SizedBox(height: 10),
          if (s.events.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                tr(
                  context,
                  ru: s.pending
                      ? 'Загружаем историю движения груза.'
                      : 'Подробная история пока не получена.',
                  zh: s.pending ? '正在加载货物运输记录。' : '尚未获取详细物流记录。',
                ),
                style: _trackingSecondary(context),
              ),
            ),
          for (var i = 0; i < s.events.length; i++)
            _EventRow(event: s.events[i], last: i == s.events.length - 1),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.event, required this.last});
  final ClientCarrierEvent event;
  final bool last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 24,
          child: Column(
            children: [
              const SizedBox(height: 4),
              Icon(
                event.forecast
                    ? Icons.schedule_rounded
                    : Icons.check_circle_rounded,
                size: 16,
                color: event.forecast
                    ? CargoDesign(context).secondary
                    : CargoDesign(context).ink,
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 1,
                    color: CargoDesign(context).border,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${isZh(context) ? event.labelZh : event.labelRu}${event.forecast ? tr(context, ru: ' · прогноз', zh: ' · 预测') : ''}',
                  style: CargoDesign(context).text(13, FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  carrierTrackingDate(event.date, dateOnly: event.dateOnly),
                  style: _trackingSecondary(context),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
