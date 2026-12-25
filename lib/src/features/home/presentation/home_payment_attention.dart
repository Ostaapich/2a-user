import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../auth/data/auth_provider.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../invoices/domain/invoice_item.dart';
import '../../invoices/presentation/cargo_invoice_design.dart';
import '../../invoices/presentation/invoices_screen.dart';
import 'cargo_home_widgets.dart';

String _invoiceCountRu(int count) {
  final noun = count % 100 >= 11 && count % 100 <= 14
      ? 'счетов'
      : switch (count % 10) {
          1 => 'счёт',
          2 || 3 || 4 => 'счёта',
          _ => 'счетов',
        };
  return '$count $noun';
}

Color _invoiceRowFill(CargoDesign design) =>
    design.dark && design.palette == null
    ? const Color(0xFF332F29)
    : design.muted;

/// The count and selector share the server's unpaid invoice filter.
class HomePaymentAttentionCard extends StatelessWidget {
  const HomePaymentAttentionCard({
    super.key,
    required this.clientCode,
    required this.count,
  });

  final String clientCode;
  final int count;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return CargoHomeAction(
      key: const ValueKey('home-payment-attention'),
      title: tr(
        context,
        ru: '${_invoiceCountRu(count)} к оплате',
        en: 'Invoices due: $count',
        be: 'Рахункаў да аплаты: $count',
        zh: '$count 笔待付账单',
      ),
      subtitle: tr(
        context,
        ru: 'Посмотреть счёт и выбрать способ оплаты',
        zh: '查看账单并选择付款方式',
      ),
      icon: 'payment',
      fill: design.inset,
      iconFill: design.accent,
      onTap: () => showBlurredModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: design.surface,
        barrierColor: design.bubble
            ? const Color(0x9901020C)
            : design.dark
            ? const Color(0x8C090806)
            : const Color(0x59171611),
        backdropBlurSigma: 5,
        mobileBorderRadius: BorderRadius.vertical(
          top: Radius.circular(design.bubble ? 29 : 28),
        ),
        sideBorderRadius: const BorderRadius.horizontal(
          left: Radius.circular(24),
        ),
        builder: (_) => _HomePaymentAttentionSheet(clientCode: clientCode),
      ),
    );
  }
}

class _HomePaymentAttentionSheet extends ConsumerStatefulWidget {
  const _HomePaymentAttentionSheet({required this.clientCode});
  final String clientCode;

  @override
  ConsumerState<_HomePaymentAttentionSheet> createState() =>
      _HomePaymentAttentionSheetState();
}

class _HomePaymentAttentionSheetState
    extends ConsumerState<_HomePaymentAttentionSheet> {
  final _scroll = ScrollController();
  int _pages = 1;
  InvoiceDirectoryPage? _lastPage;
  (int?, String?, bool)? _owner;
  bool _accountChanged = false;

  InvoiceDirectoryQuery get _query => (
    clientCode: widget.clientCode,
    search: '',
    status: 'unpaid',
    pages: _pages,
  );

  void _retry() {
    ref.invalidate(
      invoiceDirectoryPageProvider((
        clientCode: widget.clientCode,
        search: '',
        status: 'unpaid',
        page: _pages,
      )),
    );
    ref.invalidate(invoiceDirectoryProvider(_query));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final owner = ref.watch(
      authProvider.select(
        (state) => (state.clientId, state.userDomain, state.isLoggedIn),
      ),
    );
    final activeCode = ref.watch(activeClientCodeProvider);
    _owner ??= owner;
    if (_owner != owner || activeCode != widget.clientCode) {
      _accountChanged = true;
      _lastPage = null;
    }

    final queryProvider = invoiceDirectoryProvider(_query);
    final state = _accountChanged ? null : ref.watch(queryProvider);
    if (!_accountChanged && _pages > 1) {
      ref.listen(queryProvider, (previous, next) {
        if (next.hasError && previous?.hasError != true) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scroll.hasClients) _scroll.jumpTo(0);
          });
        }
      });
    }
    if (state?.asData case final latest?) _lastPage = latest.value;
    final page = _lastPage;
    final items = page?.items ?? const <InvoiceItem>[];
    final hasError = state?.hasError == true;
    final isLoading = state?.isLoading == true;
    final initialLoading = !_accountChanged && page == null && !hasError;
    final hasMore = page?.hasMore == true && !hasError;
    final sideSheet = AppLayout.useSideNavigation(context);
    final design = CargoDesign(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    Widget? message;
    String? subtitle;
    double bottomPadding = items.length > 1 ? 27 : 31;
    if (_accountChanged) {
      bottomPadding = 36;
      message = _PayableListMessage(
        icon: 'payableInvoiceSwitch',
        title: tr(context, ru: 'Выбранный клиент изменился', zh: '当前客户已更改'),
        subtitle: tr(
          context,
          ru: 'Откройте список счетов заново.',
          zh: '请重新打开账单列表。',
        ),
        minHeight: 112,
      );
    } else if (initialLoading) {
      bottomPadding = 49;
      subtitle = tr(context, ru: 'Загружаем список', zh: '正在加载账单');
    } else if (hasError) {
      if (page == null) {
        bottomPadding = 25;
        final errorInfo = ErrorUtils.getErrorInfo(state?.error);
        message = _PayableListMessage(
          icon: 'payableInvoiceAlert',
          title: tr(context, ru: 'Не удалось загрузить счета', zh: '无法加载账单'),
          subtitle: errorInfo.icon == Icons.error_outline_rounded
              ? tr(
                  context,
                  ru: 'Повторите попытку, чтобы обновить список.',
                  zh: '请重试以更新账单列表。',
                )
              : errorInfo.getMessage(context),
          minHeight: 147,
          onRetry: _retry,
        );
      } else {
        message = _PayableListMessage(
          icon: 'payableInvoiceAlert',
          title: tr(
            context,
            ru: 'Не удалось загрузить следующую страницу',
            zh: '无法加载下一页',
          ),
          minHeight: 114,
          onRetry: _retry,
        );
      }
    } else if (items.isEmpty) {
      bottomPadding = 39;
      message = _PayableListMessage(
        icon: 'payableInvoiceEmpty',
        title: tr(context, ru: 'Нет счетов, требующих оплаты', zh: '暂无待付款账单'),
        minHeight: 85,
      );
    }
    if (items.isNotEmpty && page != null) {
      subtitle = tr(
        context,
        ru: _invoiceCountRu(page.total),
        be: 'Рахункаў: ${page.total}',
        en: 'Invoices: ${page.total}',
        zh: '共 ${page.total} 笔账单',
      );
    }

    final leadingCount = message == null ? 0 : 1;
    return ColoredBox(
      key: const ValueKey('home-payment-invoices-sheet'),
      color: design.surface,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: sideSheet ? 24 : 16),
        child: Column(
          mainAxisSize: sideSheet ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sideSheet)
              const SizedBox(height: 29)
            else
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 9, bottom: 12),
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color:
                        design.dark && design.border == const Color(0xFF565146)
                        ? const Color(0xFF6A645A)
                        : design.border,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            _PaymentAttentionHeader(subtitle: subtitle),
            const SizedBox(height: 13),
            Flexible(
              child: Align(
                alignment: Alignment.topLeft,
                heightFactor: sideSheet ? null : 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 612),
                  child: ListView.separated(
                    key: const ValueKey('home-payment-invoice-list'),
                    controller: _scroll,
                    primary: false,
                    shrinkWrap: !sideSheet,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.only(
                      bottom: math.max(
                        sideSheet
                            ? 8
                            : hasMore
                            ? 34
                            : bottomPadding,
                        8 + safeBottom,
                      ),
                    ),
                    itemCount: initialLoading
                        ? 2
                        : leadingCount + items.length + (hasMore ? 1 : 0),
                    separatorBuilder: (_, index) => SizedBox(
                      height: message != null && index == 0 ? 12 : 10,
                    ),
                    itemBuilder: (context, index) {
                      if (initialLoading) {
                        return const _PayableInvoicePlaceholder();
                      }
                      if (message != null && index == 0) return message;
                      final itemIndex = index - leadingCount;
                      if (itemIndex == items.length) {
                        return _PayableListButton(
                          key: const ValueKey('home-payment-invoices-more'),
                          label: isLoading
                              ? tr(
                                  context,
                                  ru: 'Загружаем счета…',
                                  zh: '正在加载账单…',
                                )
                              : tr(context, ru: 'Показать ещё', zh: '加载更多'),
                          icon: 'payableInvoiceMore',
                          onPressed: isLoading
                              ? null
                              : () => setState(() => _pages++),
                        );
                      }
                      final item = items[itemIndex];
                      return ClientInvoiceTile(
                        key: ValueKey(item.id),
                        item: item,
                        clientCode: widget.clientCode,
                        detailTriggerBuilder: (openDetails) =>
                            _PayableInvoiceRow(item: item, onTap: openDetails),
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentAttentionHeader extends StatelessWidget {
  const _PaymentAttentionHeader({this.subtitle});
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    return ConstrainedBox(
      key: const ValueKey('home-payment-invoices-header'),
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        spacing: 12,
        children: [
          Container(
            width: 40,
            height: 40,
            margin: const EdgeInsets.only(bottom: 4),
            decoration: BoxDecoration(
              color: design.accent,
              borderRadius: design.corners(12, 20),
            ),
            alignment: Alignment.center,
            child: CargoIcon(
              'payableInvoiceCard',
              color: design.onAccent,
              width: 22,
              height: 22,
            ),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 1,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    tr(context, ru: 'Счета к оплате', zh: '待付款账单'),
                    style: design.text(
                      narrow ? 22 : 24,
                      FontWeight.w800,
                      lineHeight: 28,
                    ),
                  ),
                ),
                if (subtitle case final caption?)
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      caption,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 17,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PayableInvoiceRow extends StatelessWidget {
  const _PayableInvoiceRow({required this.item, required this.onTap});

  final InvoiceItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final narrow = MediaQuery.sizeOf(context).width <= 360;
    final (label, statusInk, statusFill) = cargoInvoiceListStatus(
      context,
      item,
    );
    final code = item.status.toLowerCase();
    final useDarkAmber =
        design.dark &&
        (code == 'unpaid' ||
            code == 'pending' ||
            item.paymentSummary?.isPartial == true);
    final ink = useDarkAmber ? const Color(0xFFFFD794) : statusInk;
    final fill = useDarkAmber ? const Color(0xFF412A14) : statusFill;

    return design.withCardShadow(
      Material(
        key: ValueKey('home-payable-invoice-${item.id}'),
        color: design.bubble
            ? design.surface
            : design.dark
            ? _invoiceRowFill(design)
            : Colors.white,
        borderOnForeground: false,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: design.corners(16, 24),
          side: BorderSide(color: design.border),
        ),
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 12, 13, 7),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    spacing: 13,
                    children: [
                      Expanded(
                        child: Text(
                          item.invoiceNumber,
                          style: design.text(
                            narrow ? 17 : 19,
                            FontWeight.w800,
                            lineHeight: 24,
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * .52,
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: fill,
                            borderRadius: design.corners(8, 20),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              spacing: 5,
                              children: [
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: ink,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const SizedBox.square(dimension: 6),
                                ),
                                Flexible(
                                  child: Text(
                                    label,
                                    style: design.text(
                                      narrow ? 11 : 12.5,
                                      FontWeight.w800,
                                      color: ink,
                                      lineHeight: 17,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CargoPerforation(
                background: design.surface,
                height: 10,
                lineInset: 12,
                strokeWidth: 1,
                dashLength: 4,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(13, 8, 12, 9),
                child: LayoutBuilder(
                  builder: (context, constraints) => Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          cargoInvoiceListDate(context, item),
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 18,
                          ),
                        ),
                      ),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * .62,
                        ),
                        child: Text(
                          cargoInvoiceUsdAmount(item.totalCostUsd),
                          textAlign: TextAlign.right,
                          style: design.text(
                            narrow ? 24 : 27,
                            FontWeight.w800,
                            lineHeight: 34,
                          ),
                        ),
                      ),
                      CargoIcon(
                        'payableInvoiceNext',
                        color: design.secondary,
                        width: 13,
                        height: 13,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PayableListMessage extends StatelessWidget {
  const _PayableListMessage({
    required this.icon,
    required this.title,
    required this.minHeight,
    this.subtitle,
    this.onRetry,
  });

  final String icon;
  final String title;
  final double minHeight;
  final String? subtitle;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final error = onRetry != null;
    final compactError = error && subtitle == null;
    final iconSize = compactError ? 19.0 : 21.0;
    final ink = error
        ? design.dark
              ? const Color(0xFFFFB2AC)
              : design.dangerInk
        : design.ink;
    final fill = error
        ? design.dark
              ? const Color(0xFF432425)
              : design.dangerFill
        : _invoiceRowFill(design);
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        padding: EdgeInsets.fromLTRB(13, compactError ? 13 : 14, 13, 10),
        decoration: BoxDecoration(
          color: fill,
          border: error ? null : Border.all(color: design.border),
          borderRadius: design.corners(16, 24),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: compactError ? 11 : 12,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: CargoIcon(
                icon,
                color: error ? ink : design.secondary,
                width: iconSize,
                height: iconSize,
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: design.text(
                      compactError ? 15 : 16,
                      FontWeight.w800,
                      lineHeight: compactError ? 20 : 21,
                      color: ink,
                    ),
                  ),
                  if (subtitle case final caption?) ...[
                    const SizedBox(height: 4),
                    Text(
                      caption,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: error ? ink : design.secondary,
                        lineHeight: 17,
                      ),
                    ),
                  ],
                  if (onRetry != null) ...[
                    SizedBox(height: compactError ? 27 : 31),
                    SizedBox(
                      width: 142,
                      child: _PayableListButton(
                        key: const ValueKey('home-payment-invoices-retry'),
                        label: tr(context, ru: 'Повторить', zh: '重试'),
                        icon: 'payableInvoiceRetry',
                        onPressed: onRetry,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PayableListButton extends StatelessWidget {
  const _PayableListButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final String icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return OutlinedButton(
      onPressed: onPressed,
      style: design
          .outline(fill: _invoiceRowFill(design), radius: 12)
          .copyWith(
            padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
            textStyle: WidgetStatePropertyAll(
              design.text(14, FontWeight.w800, lineHeight: 20),
            ),
          ),
      child: Row(
        spacing: 3,
        children: [
          CargoIcon(
            icon,
            color: onPressed == null ? design.secondary : design.ink,
            width: 16,
            height: 16,
          ),
          Expanded(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

class _PayableInvoicePlaceholder extends StatelessWidget {
  const _PayableInvoicePlaceholder();

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final fill = _invoiceRowFill(design);
    final bar = Color.lerp(
      fill,
      design.dark ? design.border : design.surface,
      design.dark ? .46 : .035,
    )!;
    Widget line(double width, double height, double radius) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: bar,
        borderRadius: BorderRadius.circular(radius),
      ),
    );

    return Container(
      height: 81,
      decoration: design.box(color: fill, radius: 15, bubbleRadius: 24),
      padding: const EdgeInsets.fromLTRB(13, 13, 15, 14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: line(83, 14, 4)),
              Flexible(child: line(107, 16, 8)),
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: line(91, 12, 4)),
              Flexible(child: line(88, 20, 5)),
            ],
          ),
        ],
      ),
    );
  }
}
