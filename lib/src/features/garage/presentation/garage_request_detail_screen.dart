import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/app_toast.dart';
import '../application/garage_providers.dart';
import '../domain/garage_models.dart';
import 'garage_conversation_card.dart';
import 'garage_invoice_card.dart';
import 'garage_modal.dart';
import 'garage_order_composition_card.dart';
import 'garage_payment_sheet.dart';
import 'garage_request_form_screen.dart';
import 'garage_request_parts_card.dart';
import 'garage_request_status_progress.dart';
import 'garage_ui.dart';

Future<void> showGarageRequestDetailModal(
  BuildContext context, {
  required int requestId,
}) async {
  int? nextRequestId = requestId;
  while (nextRequestId != null && context.mounted) {
    nextRequestId = await showGarageModalSheet<int>(
      context: context,
      child: GarageRequestDetailScreen(requestId: nextRequestId, modal: true),
    );
  }
}

class GarageRequestDetailScreen extends ConsumerStatefulWidget {
  final int requestId;
  final bool modal;

  const GarageRequestDetailScreen({
    super.key,
    required this.requestId,
    this.modal = false,
  });

  @override
  ConsumerState<GarageRequestDetailScreen> createState() =>
      _GarageRequestDetailScreenState();
}

class _GarageRequestDetailScreenState
    extends ConsumerState<GarageRequestDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _selections = <int, GarageOfferSelection>{};
  int? _selectionOfferId;
  GarageOfferCalculation? _calculation;
  Timer? _calculationDebounce;
  int _calculationRevision = 0;
  bool _calculating = false;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _calculationDebounce?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(garageRequestProvider(widget.requestId));
    await ref.read(garageRequestProvider(widget.requestId).future);
  }

  void _prepareSelections(GarageRequest request) {
    final offer = request.currentOffer;
    if (offer == null || offer.id == _selectionOfferId) return;
    _calculationDebounce?.cancel();
    _calculationRevision++;
    _selectionOfferId = offer.id;
    _selections.clear();
    for (final item in request.order?.items ?? const <GarageOrderItem>[]) {
      if (item.selectedOptionId <= 0) continue;
      _selections[item.selectedOptionId] = GarageOfferSelection(
        requestItemId: item.requestItemId,
        optionId: item.selectedOptionId,
        quantity: item.quantity,
      );
    }
    _calculation = null;
    _calculating = false;
  }

  void _scheduleCalculation(GarageRequest request) {
    _calculationDebounce?.cancel();
    final revision = ++_calculationRevision;
    setState(() {
      _calculation = null;
      _calculating = false;
    });
    final offer = request.currentOffer;
    if (offer == null || !_selectionValid(offer)) return;
    _calculationDebounce = Timer(
      const Duration(milliseconds: 450),
      () => _calculate(request, revision: revision),
    );
  }

  Future<GarageOfferCalculation?> _calculate(
    GarageRequest request, {
    int? revision,
    bool showError = false,
  }) async {
    final offer = request.currentOffer;
    if (offer == null || _working) return null;
    if (!_selectionValid(offer)) {
      if (showError) {
        _show('Выберите хотя бы одну запчасть', error: true);
      }
      return null;
    }
    _calculationDebounce?.cancel();
    final activeRevision = revision ?? ++_calculationRevision;
    final selections = _selections.values.toList(growable: false);
    setState(() => _calculating = true);
    try {
      final calculation = await ref
          .read(garageRepositoryProvider)
          .calculateOffer(request.id, offer.id, selections);
      if (!mounted || activeRevision != _calculationRevision) return null;
      setState(() {
        _calculation = calculation;
        _calculating = false;
      });
      return calculation;
    } catch (_) {
      if (!mounted || activeRevision != _calculationRevision) return null;
      setState(() => _calculating = false);
      if (showError) {
        _show('Не удалось рассчитать предложение', error: true);
      }
      return null;
    }
  }

  bool _selectionValid(GarageOffer offer) {
    if (_selections.isEmpty) return false;
    return _selections.values.every(
      (selection) =>
          selection.quantity > 0 &&
          selection.quantity <= 999 &&
          offer
              .optionsFor(selection.requestItemId)
              .any((option) => option.id == selection.optionId),
    );
  }

  Future<void> _accept(GarageRequest request) async {
    final offer = request.currentOffer;
    if (offer == null || _working) return;
    if (_calculation == null) {
      final calculation = await _calculate(request, showError: true);
      if (!mounted || calculation == null) return;
    }
    setState(() => _working = true);
    try {
      final repository = ref.read(garageRepositoryProvider);
      final selections = _selections.values.toList(growable: false);
      late final GarageOrder order;
      if (request.order == null) {
        final accepted = await repository.acceptOffer(
          request.id,
          offer.id,
          selections,
          idempotencyKey: const Uuid().v4(),
        );
        order = accepted.order;
      } else {
        order = await repository.updateOrderSelection(
          request.order!.id,
          selections,
        );
      }
      if (!mounted) return;
      ref.invalidate(garageRequestProvider(request.id));
      ref.invalidate(garageRequestsProvider);
      ref.invalidate(garageOrdersProvider);
      setState(() => _working = false);
      final sent = await showGaragePaymentSheet(
        context: context,
        orderId: order.id,
        orderNumber: order.orderNumber,
      );
      if (!mounted) return;
      await _refresh();
      if (!mounted) return;
      _tabController.animateTo(2);
      if (sent == true) {
        _show('Чек отправлен на проверку');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _working = false);
      _show(
        'Не удалось подтвердить предложение. Обновите страницу и проверьте срок действия.',
        error: true,
      );
    }
  }

  Future<void> _submitDraft(GarageRequest request) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await ref
          .read(garageRepositoryProvider)
          .submitRequest(request.id, idempotencyKey: const Uuid().v4());
      if (!mounted) return;
      ref.invalidate(garageRequestProvider(request.id));
      ref.invalidate(garageRequestsProvider);
      setState(() => _working = false);
      _show('Заявка отправлена');
    } catch (_) {
      if (!mounted) return;
      setState(() => _working = false);
      _show('Не удалось отправить заявку', error: true);
    }
  }

  Future<void> _editDraft(GarageRequest request) async {
    if (widget.modal) {
      await showGarageRequestFormModal(context, requestId: request.id);
    } else {
      await context.push('/garage/requests/${request.id}/edit');
    }
    if (!mounted) return;
    await _refresh();
  }

  Future<void> _cancel(GarageRequest request) async {
    if (_working) return;
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              tr(
                context,
                ru: 'Отменить заявку?',
                en: 'Cancel the request?',
                be: 'Адмяніць заяўку?',
                zh: '取消请求?',
              ),
            ),
            content: Text(
              tr(
                context,
                ru: 'После отмены предложение станет недоступно. История сохранится.',
                en: 'Once the offer is cancelled, the story will continue.',
                be: 'Пасля адмены прапанова стане недаступна. Гісторыя захаваецца.',
                zh: '一旦取消这项提议,这个故事将继续下去。',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(
                  tr(context, ru: 'Назад', en: 'Back', be: 'Назад', zh: '后退'),
                ),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(
                  tr(
                    context,
                    ru: 'Отменить заявку',
                    en: 'Cancel request',
                    be: 'Скасаваць заяўку',
                    zh: '请求取消',
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed || !mounted) return;
    setState(() => _working = true);
    try {
      await ref.read(garageRepositoryProvider).cancelRequest(request.id);
      if (!mounted) return;
      ref.invalidate(garageRequestProvider(request.id));
      ref.invalidate(garageRequestsProvider);
      setState(() => _working = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _working = false);
      _show('Не удалось отменить заявку', error: true);
    }
  }

  Future<void> _clone(GarageRequest request) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final clone = await ref
          .read(garageRepositoryProvider)
          .cloneRequest(request.id, idempotencyKey: const Uuid().v4());
      if (!mounted) return;
      ref.invalidate(garageRequestsProvider);
      if (widget.modal) {
        Navigator.of(context).pop(clone.id);
      } else {
        context.go('/garage/requests/${clone.id}');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _working = false);
      _show('Не удалось создать копию заявки', error: true);
    }
  }

  void _show(String message, {bool error = false}) {
    AppToast.show(context, message, isError: error);
  }

  @override
  Widget build(BuildContext context) {
    final request = ref.watch(garageRequestProvider(widget.requestId));
    final requestStatuses =
        ref.watch(garageRequestStatusesProvider).asData?.value ??
        const <GarageRequestStatusDefinition>[];
    final top = widget.modal ? 0.0 : AppLayout.topBarTotalHeight(context);
    final bottom = widget.modal
        ? MediaQuery.viewInsetsOf(context).bottom + 26
        : AppLayout.bottomScrollPadding(context);
    return request.when(
      loading: () => ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          widget.modal ? 0 : top * 0.7 + 16,
          16,
          bottom + 26,
        ),
        children: [
          if (widget.modal)
            const AppSkeleton(kind: SkeletonKind.row, count: 1, height: 76)
          else
            GaragePageHeader(
              title: tr(
                context,
                ru: 'Заявка Гаража',
                en: 'Garage\'s request',
                be: 'Заяўка Гаража',
                zh: '停车场的要求',
              ),
            ),
          const SizedBox(height: 12),
          const AppSkeleton(kind: SkeletonKind.detail),
          const SizedBox(height: 12),
          const AppSkeleton(count: 2),
        ],
      ),
      error: (error, _) => ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          widget.modal ? 0 : top * 0.7 + 16,
          16,
          bottom + 26,
        ),
        children: [
          if (widget.modal)
            GarageModalHeader(
              icon: Icons.receipt_long_rounded,
              title: tr(
                context,
                ru: 'Заявка Гаража',
                en: 'Garage\'s request',
                be: 'Заяўка Гаража',
                zh: '停车场的要求',
              ),
              subtitle: tr(
                context,
                ru: 'Карточка заявки недоступна',
                en: 'Request card not available',
                be: 'Картка заяўкі недаступная',
                zh: '请求卡卡不可用',
              ),
            )
          else
            GaragePageHeader(
              title: tr(
                context,
                ru: 'Заявка Гаража',
                en: 'Garage\'s request',
                be: 'Заяўка Гаража',
                zh: '停车场的要求',
              ),
            ),
          const SizedBox(height: 12),
          GarageEmptyState(
            icon: Icons.error_outline_rounded,
            title: tr(
              context,
              ru: 'Заявка не загрузилась',
              en: 'The request has not been loaded',
              be: 'Заяўка не загрузілася',
              zh: '请求尚未装入',
            ),
            subtitle: tr(
              context,
              ru: 'Ссылка могла устареть или соединение прервалось.',
              en: 'The link may have expired or the connection was lost.',
              be: 'Магчыма, спасылка састарэла або сувязь перарвалася.',
              zh: '链接可能已过期或网络连接中断。',
            ),
            action: GarageSecondaryButton(
              label: tr(
                context,
                ru: 'Повторить',
                en: 'Retry',
                be: 'Паўтарыць',
                zh: '重试',
              ),
              icon: Icons.refresh_rounded,
              onPressed: () =>
                  ref.invalidate(garageRequestProvider(widget.requestId)),
            ),
          ),
        ],
      ),
      data: (value) {
        _prepareSelections(value);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            widget.modal ? 0 : top * 0.7 + 16,
            16,
            0,
          ),
          child: Column(
            children: [
              if (widget.modal)
                GarageModalHeader(
                  icon: Icons.receipt_long_rounded,
                  title: value.requestNumber,
                  subtitle: tr(
                    context,
                    ru: 'Карточка заявки Гаража',
                    en: 'Garage request card',
                    be: 'Картка заяўкі Гаража',
                    zh: '停车场申请卡',
                  ),
                )
              else ...[
                GaragePageHeader(
                  title: tr(
                    context,
                    ru: 'Заявка Гаража',
                    en: 'Garage\'s request',
                    be: 'Заяўка Гаража',
                    zh: '停车场的要求',
                  ),
                ),
                const SizedBox(height: 12),
                GarageHeroHeader(
                  icon: Icons.receipt_long_rounded,
                  title: value.requestNumber,
                  subtitle: tr(
                    context,
                    ru: 'Карточка заявки Гаража',
                    en: 'Garage request card',
                    be: 'Картка заяўкі Гаража',
                    zh: '停车场申请卡',
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _detailTabs(),
              const SizedBox(height: 8),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _tabBody(
                      bottom: bottom,
                      children: [
                        _summary(value, requestStatuses),
                        const SizedBox(height: 12),
                        _vehicle(value),
                        const SizedBox(height: 12),
                        _parts(value),
                        const SizedBox(height: 14),
                        _actions(value),
                      ],
                    ),
                    _tabBody(
                      bottom: bottom,
                      children: [
                        if (value.order == null)
                          GarageEmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: tr(
                              context,
                              ru: 'Счёт ещё не сформирован',
                              en: 'The invoice isn\'t yet formed',
                              be: 'Рахунак яшчэ не сфарміраваны',
                              zh: '账单尚未形成',
                            ),
                            subtitle: tr(
                              context,
                              ru: 'Он появится после выбора запчастей и подтверждения покупки.',
                              en: 'It will appear after you select the parts and confirm the purchase.',
                              be: 'Ён з’явіцца пасля выбару запчастак і пацвярджэння куплі.',
                              zh: '选择配件并确认购买后即可查看。',
                            ),
                          )
                        else
                          _invoice(value.order!, requestStatus: value.status),
                      ],
                    ),
                    _tabBody(
                      bottom: bottom,
                      children: [
                        if (value.order == null)
                          GarageEmptyState(
                            icon: Icons.shopping_bag_outlined,
                            title: tr(
                              context,
                              ru: 'Состав заказа пока пуст',
                              en: 'The order is still empty',
                              be: 'Склад замовы пакуль пусты',
                              zh: '顺序仍然为空',
                            ),
                            subtitle: tr(
                              context,
                              ru: 'Выбранные запчасти появятся здесь после подтверждения покупки.',
                              en: 'Selected parts will appear here after you confirm the purchase.',
                              be: 'Выбраныя запчасткі з’явяцца тут пасля пацвярджэння куплі.',
                              zh: '确认购买后，所选配件将显示在这里。',
                            ),
                          )
                        else
                          GarageOrderCompositionCard(order: value.order!),
                      ],
                    ),
                    _tabBody(
                      bottom: bottom,
                      children: [GarageConversationCard(request: value)],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _detailTabs() {
    const tabs = ['Обзор', 'Счёт', 'Состав заказа', 'Общение'];
    const gap = 8.0;
    const minimumTabWidth = 96.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final labelStyle = const TextStyle(
          fontFamily: 'Gilroy',
          fontSize: 13,
          fontWeight: FontWeight.w900,
        );
        final textScaler = MediaQuery.textScalerOf(context);
        final tabWidths = [
          for (final label in tabs)
            math.max(
              minimumTabWidth,
              (TextPainter(
                    text: TextSpan(text: label, style: labelStyle),
                    textDirection: Directionality.of(context),
                    textScaler: textScaler,
                    maxLines: 1,
                  )..layout()).width +
                  32,
            ),
        ];
        final availableWidth = constraints.maxWidth - 8;
        final requiredWidth =
            tabWidths.fold<double>(0, (sum, width) => sum + width) +
            gap * (tabs.length - 1);
        final scrollable = requiredWidth > availableWidth;

        Widget tabButton(int index) {
          final selected = _tabController.index == index;
          return Semantics(
            button: true,
            selected: selected,
            label: tabs[index],
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              height: 42,
              decoration: BoxDecoration(
                gradient: selected && !widget.modal
                    ? context.brandGradient
                    : null,
                color: selected && widget.modal ? context.brandPrimary : null,
                borderRadius: BorderRadius.circular(widget.modal ? 15 : 14),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(widget.modal ? 15 : 14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('garage-detail-tab-$index'),
                  onTap: selected
                      ? null
                      : () => _tabController.animateTo(index),
                  borderRadius: BorderRadius.circular(widget.modal ? 15 : 14),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        style: labelStyle.copyWith(
                          color: selected
                              ? Colors.white
                              : context.appSecondaryInk,
                          fontWeight: selected
                              ? FontWeight.w900
                              : FontWeight.w800,
                        ),
                        child: Text(
                          tabs[index],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: widget.modal ? const Color(0xFFF5F5F7) : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: widget.modal
                ? null
                : Border.all(color: Colors.black.withValues(alpha: 0.04)),
            boxShadow: widget.modal
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 18,
                      spreadRadius: -12,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: AnimatedBuilder(
            animation: _tabController.animation!,
            builder: (context, _) {
              if (scrollable) {
                return SingleChildScrollView(
                  key: const ValueKey('garage-detail-tabs-scroll'),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var index = 0; index < tabs.length; index++) ...[
                        SizedBox(
                          width: tabWidths[index],
                          child: tabButton(index),
                        ),
                        if (index != tabs.length - 1)
                          const SizedBox(width: gap),
                      ],
                    ],
                  ),
                );
              }
              return Row(
                key: const ValueKey('garage-detail-tabs-fill'),
                children: [
                  for (var index = 0; index < tabs.length; index++) ...[
                    Expanded(child: tabButton(index)),
                    if (index != tabs.length - 1) const SizedBox(width: gap),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Widget _tabBody({required double bottom, required List<Widget> children}) {
    return AppRefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(0, 4, 0, bottom + 26),
        children: children,
      ),
    );
  }

  Widget _invoice(GarageOrder order, {required String requestStatus}) {
    final embedded = order.invoice;
    if (embedded != null) {
      return GarageInvoiceCard(
        invoice: embedded,
        order: order,
        onPay:
            canPayGarageRequestOrder(
              order,
              embedded,
              requestStatus: requestStatus,
            )
            ? () => _payOrder(order)
            : null,
      );
    }
    final invoice = ref.watch(garageInvoiceProvider(order.id));
    return invoice.when(
      loading: () => const AppSkeleton(kind: SkeletonKind.summary),
      error: (error, _) => GarageCard(
        child: Text(
          tr(
            context,
            ru: 'Счёт ещё формируется',
            en: 'The invoice\'s still being formed',
            be: 'Рахунак яшчэ фарміруецца',
            zh: '账单仍在形成中',
          ),
          style: TextStyle(
            color: context.appSecondaryInk,
            fontFamily: 'Gilroy',
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      data: (value) => GarageInvoiceCard(
        invoice: value,
        order: order,
        onPay:
            canPayGarageRequestOrder(order, value, requestStatus: requestStatus)
            ? () => _payOrder(order)
            : null,
      ),
    );
  }

  Future<void> _payOrder(GarageOrder order) async {
    final sent = await showGaragePaymentSheet(
      context: context,
      orderId: order.id,
      orderNumber: order.orderNumber,
    );
    if (!mounted || sent != true) return;
    _show('Чек отправлен на проверку');
    await _refresh();
  }

  Widget _summary(
    GarageRequest request,
    List<GarageRequestStatusDefinition> requestStatuses,
  ) {
    final status = canonicalGarageRequestStatus(
      request.status,
      order: request.order,
    );
    return GarageCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    context,
                    ru: 'Статус заявки',
                    en: 'Status of request',
                    be: 'Статус заяўкі',
                    zh: '提出请求的情况',
                  ),
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              GarageStatusChip(
                status: status,
                definition: garageRequestStatusDefinition(
                  requestStatuses,
                  status,
                ),
              ),
            ],
          ),
          if (request.clientComment != null) ...[
            const SizedBox(height: 12),
            Text(
              request.clientComment!,
              style: TextStyle(
                color: context.appSecondaryInk,
                fontFamily: 'Gilroy',
                fontSize: 13.5,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          GarageRequestStatusProgress(
            request: request,
            statuses: requestStatuses,
          ),
        ],
      ),
    );
  }

  Widget _vehicle(GarageRequest request) {
    final snapshot = request.vehicleSnapshot ?? const <String, dynamic>{};
    final title = [
      snapshot['make'],
      snapshot['model'],
      snapshot['modelYear'],
    ].where((value) => value != null).join(' ');
    return GarageCard(
      child: Row(
        children: [
          Icon(
            Icons.directions_car_filled_rounded,
            color: context.brandInk,
            size: 30,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tr(
                    context,
                    ru: 'Автомобиль',
                    en: 'Vehicle',
                    be: 'Аўтамабіль',
                    zh: '车辆',
                  ),
                  style: TextStyle(
                    color: context.appSecondaryInk,
                    fontFamily: 'Gilroy',
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  title.isEmpty ? 'Автомобиль #${request.vehicleId}' : title,
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _parts(GarageRequest request) {
    final offer = request.currentOffer;
    final existingOrder = request.order;
    final editable =
        offer != null &&
        (existingOrder == null
            ? offer.status == 'published'
            : _canEditGarageOrderSelection(existingOrder));
    return GarageCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr(
                    context,
                    ru: 'Запчасти',
                    en: 'Spare parts',
                    be: 'Запчасткі',
                    zh: '备件',
                  ),
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              GaragePartsBadge(
                label:
                    '${request.items.length} ${_partsCountLabel(request.items.length)}',
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (var index = 0; index < request.items.length; index++) ...[
            GaragePartPositionCard(
              item: request.items[index],
              options:
                  offer?.optionsFor(request.items[index].id) ??
                  const <GaragePartOption>[],
              hasPublishedOffer: offer != null,
              selections: _selections,
              enabled: editable && !_working,
              onOptionChanged: (option, selected) {
                setState(() {
                  if (selected) {
                    _selections[option.id] = GarageOfferSelection(
                      requestItemId: request.items[index].id,
                      optionId: option.id,
                      quantity: 1,
                    );
                  } else {
                    _selections.remove(option.id);
                  }
                });
                _scheduleCalculation(request);
              },
              onQuantityChanged: (option, quantity) {
                final current = _selections[option.id];
                if (current == null) return;
                setState(() {
                  _selections[option.id] = current.copyWith(quantity: quantity);
                });
                _scheduleCalculation(request);
              },
            ),
            if (index != request.items.length - 1) const SizedBox(height: 10),
          ],
          if (offer != null) ...[
            const SizedBox(height: 4),
            const Divider(height: 22),
          ],
          if (offer != null && _calculation != null) ...[
            GarageInfoRow(
              label: tr(
                context,
                ru: 'Товары',
                en: 'Items',
                be: 'Прадукты',
                zh: '项目 项目 项目 项目',
              ),
              value: garageMoney(_calculation!.goodsTotalCny, '¥'),
            ),
            GarageInfoRow(
              label: tr(
                context,
                ru: 'Доставка по Китаю',
                en: 'Delivery for China',
                be: 'Дастаўка па Кітаі',
                zh: '向中国交付货物',
              ),
              value: garageMoney(_calculation!.chinaDeliveryTotalCny, '¥'),
            ),
            if (_calculation!.discountCny > 0)
              GarageInfoRow(
                label: tr(
                  context,
                  ru: 'Скидка',
                  en: 'Discount',
                  be: 'Зніжка',
                  zh: '贴贴现',
                ),
                value: '-${garageMoney(_calculation!.discountCny, '¥')}',
              ),
            GarageInfoRow(
              label: tr(
                context,
                ru: 'Итого',
                en: 'Total',
                be: 'Разам',
                zh: '共计共计',
              ),
              value:
                  '${garageMoney(_calculation!.totalCny, '¥')} · ${garageMoney(_calculation!.totalRub, '₽')}',
              emphasized: true,
            ),
            const SizedBox(height: 12),
          ] else if (offer != null && existingOrder != null) ...[
            GarageInfoRow(
              label: tr(
                context,
                ru: 'Текущая сумма заказа',
                en: 'Current order amount',
                be: 'Бягучая сума замовы',
                zh: '现定数额',
              ),
              value:
                  '${garageMoney(existingOrder.totalCny, '¥')} · ${garageMoney(existingOrder.totalRub, '₽')}',
              emphasized: true,
            ),
            const SizedBox(height: 12),
          ],
          if (_calculating) ...[
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 7),
            Text(
              tr(
                context,
                ru: 'Стоимость обновляется автоматически…',
                en: 'The cost is automatically updated…',
                be: 'Кошт абнаўляецца аўтаматычна...',
                zh: '成本会自动更新...',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.appSecondaryInk,
                fontFamily: 'Gilroy',
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (offer != null && editable) ...[
            GaragePrimaryButton(
              label: existingOrder == null
                  ? 'Купить выбранное'
                  : 'Сохранить и перейти к оплате',
              icon: Icons.shopping_cart_checkout_rounded,
              onPressed: () => _accept(request),
              loading: _working,
            ),
          ] else if (offer != null && existingOrder != null)
            Text(
              tr(
                context,
                ru: 'Состав и количество зафиксированы после отправки оплаты.',
                en: 'The composition and quantity are recorded after payment has been sent.',
                be: 'Склад і колькасць зафіксаваныя пасля адпраўкі аплаты.',
                zh: '组成和数量在付款后记录。',
              ),
              style: TextStyle(
                color: context.appSecondaryInk,
                fontFamily: 'Gilroy',
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
        ],
      ),
    );
  }

  Widget _actions(GarageRequest request) {
    final status = canonicalGarageRequestStatus(
      request.status,
      order: request.order,
    );
    final canCancel = {
      'draft',
      'new',
      'in_progress',
      'pending_confirmation',
    }.contains(status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (status == 'draft') ...[
          GarageSecondaryButton(
            label: tr(
              context,
              ru: 'Редактировать черновик',
              en: 'Edit Draft',
              be: 'Рэдагаваць чарнавік',
              zh: '编辑草稿',
            ),
            icon: Icons.edit_outlined,
            onPressed: _working ? null : () => _editDraft(request),
          ),
          const SizedBox(height: 10),
          GaragePrimaryButton(
            label: tr(
              context,
              ru: 'Отправить заявку',
              en: 'Send request',
              be: 'Адправіць заяўку',
              zh: '发送请求',
            ),
            icon: Icons.send_rounded,
            onPressed: request.items.isEmpty
                ? null
                : () => _submitDraft(request),
            loading: _working,
          ),
          const SizedBox(height: 10),
        ],
        if (canCancel)
          GarageSecondaryButton(
            label: tr(
              context,
              ru: 'Отменить заявку',
              en: 'Cancel request',
              be: 'Скасаваць заяўку',
              zh: '请求取消',
            ),
            icon: Icons.cancel_outlined,
            color: Colors.redAccent,
            onPressed: _working ? null : () => _cancel(request),
          ),
        if (request.status == 'cancelled' ||
            request.status == 'converted_to_order' ||
            status == 'paid') ...[
          GarageSecondaryButton(
            label: tr(
              context,
              ru: 'Создать новую на основе этой',
              en: 'Create a new one based on this',
              be: 'Стварыць новую на аснове гэтай',
              zh: '基于此创建一个基于此新建一个',
            ),
            icon: Icons.copy_rounded,
            onPressed: _working ? null : () => _clone(request),
          ),
        ],
      ],
    );
  }
}

bool _canEditGarageOrderSelection(GarageOrder order) {
  return order.status == 'awaiting_payment' &&
      order.paidAt == null &&
      order.invoice?.status == 'unpaid' &&
      order.invoice?.paidAt == null;
}

@visibleForTesting
bool canPayGarageRequestOrder(
  GarageOrder order,
  GarageInvoice invoice, {
  required String requestStatus,
}) {
  if (!{
        'unpaid',
        'awaiting_payment',
        'payment_review',
      }.contains(requestStatus) ||
      !{'awaiting_payment', 'payment_review'}.contains(order.status) ||
      !{
        'unpaid',
        'awaiting_payment',
        'payment_review',
      }.contains(invoice.status)) {
    return false;
  }
  final summary = invoice.paymentSummary;
  if (summary != null) {
    if (summary.isPartial) return true;
    if (summary.isUnknown || summary.isFullyCovered) return false;
  }
  return order.status == 'awaiting_payment' &&
      {'unpaid', 'awaiting_payment'}.contains(invoice.status);
}

String _partsCountLabel(int count) {
  final mod100 = count % 100;
  final mod10 = count % 10;
  if (mod100 >= 11 && mod100 <= 14) {
    return 'позиций';
  }
  return switch (mod10) {
    1 => 'позиция',
    2 || 3 || 4 => 'позиции',
    _ => 'позиций',
  };
}
