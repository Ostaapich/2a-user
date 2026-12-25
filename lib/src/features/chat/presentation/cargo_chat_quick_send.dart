import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../payments/presentation/cargo_payment_sheet.dart';
import 'cargo_chat_design.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../invoices/domain/invoice_item.dart';
import '../../tracks/data/tracks_provider.dart';
import '../../tracks/domain/track_item.dart';

void showCargoChatQuickSendSheet(
  BuildContext context,
  ValueChanged<String> onSend,
) {
  HapticFeedback.mediumImpact();
  showBlurredModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    barrierColor: cargoPaymentScrim,
    backdropBlurSigma: 6,
    mobileBorderRadius: cargoPaymentRadius,
    builder: (context) => _CargoChatQuickSendSheet(
      onTrackSelected: (item) => onSend(_trackMessage(context, item)),
      onInvoiceSelected: (item) => onSend(_invoiceMessage(context, item)),
    ),
  );
}

String _trackMessage(BuildContext context, TrackItem track) {
  String label(String ru, String zh, String en, String be) =>
      tr(context, ru: ru, zh: zh, en: en, be: be);
  final dateFormat = DateFormat('dd.MM.yyyy HH:mm');
  final status = label('Статус', '状态', 'Status', 'Статус');
  final buffer = StringBuffer()
    ..writeln(
      '📦 **${label('Информация о треке', '运单信息', 'Tracking details', 'Звесткі пра трэк')}**',
    )
    ..writeln('━━━━━━━━━━━━━━━━━━━━')
    ..writeln('🔢 ${label('Номер', '编号', 'Number', 'Нумар')}: ${track.code}')
    ..writeln('📊 $status: ${localizedStatusName(context, track.status)}')
    ..writeln(
      '📅 ${label('Дата', '日期', 'Date', 'Дата')}: ${dateFormat.format(track.date)}',
    );
  if (track.comment != null) {
    buffer.writeln(
      '💬 ${label('Комментарий', '备注', 'Comment', 'Каментарый')}: ${track.comment}',
    );
  }
  final assembly = track.assembly;
  if (assembly != null) {
    buffer.writeln();
    buffer.writeln(
      '📁 **${label('Сборка', '组装', 'Consolidation', 'Зборка')}:** ${assembly.number}',
    );
    buffer.writeln(
      '   • $status: ${localizedStatusName(context, assembly.statusName ?? assembly.status)}',
    );
  }
  if (track.photoReportUrls.isNotEmpty) {
    final n = track.photoReportUrls.length;
    buffer.writeln();
    buffer.writeln(
      '📸 ${label('Фото отчёт: $n фото', '照片报告: $n 张', 'Photo report: $n', 'Фотасправаздача: $n фота')}',
    );
  }
  final activePhoto = track.activePhotoRequest;
  if (activePhoto != null) {
    buffer.writeln(
      '📷 ${label('Запрос фото', '照片请求', 'Photo request', 'Запыт фота')}: ${localizedStatusName(context, activePhoto.status)}',
    );
  }
  return buffer.toString();
}

String _invoiceMessage(BuildContext context, InvoiceItem invoice) {
  String label(String ru, String zh, String en, String be) =>
      tr(context, ru: ru, zh: zh, en: en, be: be);
  final kg = label('кг', '公斤', 'kg', 'кг');
  final volume = label('м³', '立方米', 'm³', 'м³');
  final tariff = label('Тариф', '费率', 'Rate', 'Тарыф');
  final buffer = StringBuffer()
    ..writeln(
      '🧾 **${label('Информация о счёте', '发票信息', 'Invoice details', 'Звесткі пра рахунак')}**',
    )
    ..writeln('━━━━━━━━━━━━━━━━━━━━')
    ..writeln(
      '🔢 ${label('Номер', '编号', 'Number', 'Нумар')}: ${invoice.invoiceNumber}',
    )
    ..writeln(
      '📊 ${label('Статус', '状态', 'Status', 'Статус')}: ${localizedStatusName(context, invoice.status)}',
    );
  if (invoice.sendDate != null) {
    final date = DateFormat('dd.MM.yyyy').format(invoice.sendDate!);
    buffer.writeln(
      '📅 ${label('Дата отправки', '发货日期', 'Dispatch date', 'Дата адпраўкі')}: $date',
    );
  }
  buffer.writeln();
  buffer.writeln(
    '📦 **${label('Параметры груза', '货物参数', 'Shipment details', 'Параметры грузу')}:**',
  );
  buffer.writeln(
    '   • ${label('Мест', '件数', 'Packages', 'Месцаў')}: ${invoice.placesCount}',
  );
  buffer.writeln(
    '   • ${label('Вес', '重量', 'Weight', 'Вага')}: ${invoice.weight.toStringAsFixed(1)} $kg',
  );
  buffer.writeln(
    '   • ${label('Объём', '体积', 'Volume', 'Аб’ём')}: ${invoice.volume.toStringAsFixed(2)} $volume',
  );
  buffer.writeln(
    '   • ${label('Плотность', '密度', 'Density', 'Шчыльнасць')}: ${invoice.density.toStringAsFixed(0)} $kg/$volume',
  );
  if (invoice.tariffName != null) {
    buffer.writeln('   • $tariff: ${invoice.tariffName}');
  }
  buffer.writeln();
  buffer.writeln('💰 **${label('Стоимость', '费用', 'Cost', 'Кошт')}:**');
  if (invoice.tariffBaseCost != null && invoice.tariffBaseCost! > 0) {
    buffer.writeln(
      '   • $tariff: \$${invoice.tariffBaseCost!.toStringAsFixed(2)}/$kg',
    );
  }
  if (invoice.insuranceCost != null && invoice.insuranceCost! > 0) {
    buffer.writeln(
      '   • ${label('Страховка', '保险', 'Insurance', 'Страхоўка')}: \$${invoice.insuranceCost!.toStringAsFixed(2)}',
    );
  }
  final packagingTotal = invoice.resolvedPackagingCostTotal;
  if (packagingTotal != null && packagingTotal > 0) {
    buffer.writeln(
      '   • ${label('Упаковка', '包装', 'Packaging', 'Упакоўка')}: \$${packagingTotal.toStringAsFixed(2)}',
    );
  }
  buffer.writeln(
    '   • **${label('Итого', '合计', 'Total', 'Разам')}:** ${invoice.totalCostRub.toStringAsFixed(0)} ₽',
  );
  if (invoice.scalePhotoUrls.isNotEmpty) {
    final n = invoice.scalePhotoUrls.length;
    buffer.writeln();
    buffer.writeln(
      '📸 ${label('Фото: $n шт.', '照片: $n 张', 'Photos: $n', 'Фота: $n шт.')}',
    );
  }
  return buffer.toString();
}

class _CargoChatQuickSendSheet extends ConsumerStatefulWidget {
  final Function(TrackItem) onTrackSelected;
  final Function(InvoiceItem) onInvoiceSelected;

  const _CargoChatQuickSendSheet({
    required this.onTrackSelected,
    required this.onInvoiceSelected,
  });

  @override
  ConsumerState<_CargoChatQuickSendSheet> createState() =>
      _CargoChatQuickSendSheetState();
}

class _CargoChatQuickSendSheetState
    extends ConsumerState<_CargoChatQuickSendSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clientCodeAsync = ref.watch(clientCodesControllerProvider);
    final clientCode = clientCodeAsync.value?.activeCode ?? '';
    final design = CargoDesign(context);

    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: BoxDecoration(
        color: design.surface,
        borderRadius: cargoPaymentRadius,
      ),
      child: Column(
        children: [
          const CargoSheetHandle(bottom: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                tr(context, ru: 'Быстрая отправка', zh: '快速发送'),
                style: design.text(25, FontWeight.w800, lineHeight: 31),
              ),
            ),
          ),
          // Search
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: AppSearchField(
              controller: _searchController,
              cargo: true,
              onChanged: (value) => setState(() => _searchQuery = value),
              hintText: tr(context, ru: 'Поиск по номеру...', zh: '按编号搜索...'),
            ),
          ),

          const SizedBox(height: 12),

          // Tabs
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: design.muted,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: design.box(radius: 9),
              labelColor: design.ink,
              unselectedLabelColor: design.secondary,
              labelStyle: design.text(14, FontWeight.w800),
              unselectedLabelStyle: design.text(14, FontWeight.w700),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              padding: const EdgeInsets.all(4),
              tabs: [
                Tab(
                  text: tr(context, ru: 'Треки', zh: '运单'),
                ),
                Tab(
                  text: tr(context, ru: 'Счета', zh: '发票'),
                ),
              ],
            ),
          ),

          const SizedBox(height: 8),

          // Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTracksList(clientCode),
                _buildInvoicesList(clientCode),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTracksList(String clientCode) {
    final tracksAsync = ref.watch(tracksSimpleListProvider(clientCode));

    return tracksAsync.when(
      loading: () => const AppSkeleton(kind: SkeletonKind.row),
      error: (error, _) => _loadError(
        error,
        () => ref.invalidate(tracksSimpleListProvider(clientCode)),
      ),
      data: (tracks) {
        final filtered = tracks
            .where(
              (t) =>
                  t.code.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                  t.status.toLowerCase().contains(_searchQuery.toLowerCase()),
            )
            .toList();

        if (filtered.isEmpty) {
          return Center(
            child: Text(
              tr(context, ru: 'Треки не найдены', zh: '未找到运单'),
              style: CargoDesign(context).text(
                13,
                FontWeight.w600,
                color: CargoDesign(context).secondary,
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final track = filtered[index];
            return _QuickSendListTile(
              icon: 'assemblyDetailBox',
              title: track.code,
              description:
                  '${track.status} · ${DateFormat('dd.MM.yyyy').format(track.date)}',
              onTap: () {
                widget.onTrackSelected(track);
                Navigator.pop(context);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildInvoicesList(String clientCode) {
    final invoicesAsync = ref.watch(invoicesListProvider(clientCode));

    return invoicesAsync.when(
      loading: () => const AppSkeleton(kind: SkeletonKind.row),
      error: (error, _) => _loadError(
        error,
        () => ref.invalidate(invoicesListProvider(clientCode)),
      ),
      data: (invoices) {
        final filtered = invoices
            .where(
              (i) =>
                  i.invoiceNumber.toLowerCase().contains(
                    _searchQuery.toLowerCase(),
                  ) ||
                  i.status.toLowerCase().contains(_searchQuery.toLowerCase()),
            )
            .toList();

        if (filtered.isEmpty) {
          return Center(
            child: Text(
              tr(context, ru: 'Счета не найдены', zh: '未找到发票'),
              style: CargoDesign(context).text(
                13,
                FontWeight.w600,
                color: CargoDesign(context).secondary,
              ),
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          itemCount: filtered.length,
          itemBuilder: (context, index) {
            final invoice = filtered[index];
            final date = invoice.sendDate;
            final dateLabel = date == null
                ? ''
                : ' · ${DateFormat('dd.MM.yyyy').format(date)}';
            return _QuickSendListTile(
              icon: 'invoiceReceipt',
              title: invoice.invoiceNumber,
              description:
                  '${invoice.status}$dateLabel · ${invoice.totalCostRub.toStringAsFixed(0)} ₽',
              onTap: () {
                widget.onInvoiceSelected(invoice);
                Navigator.pop(context);
              },
            );
          },
        );
      },
    );
  }

  Widget _loadError(Object error, VoidCallback onRetry) {
    final design = CargoDesign(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Text(
              ErrorUtils.getErrorInfo(error).getMessage(context),
              style: design.text(13, FontWeight.w600, color: design.secondary),
              textAlign: TextAlign.center,
            ),
            OutlinedButton(
              onPressed: onRetry,
              style: design.outline(),
              child: Text(tr(context, ru: 'Повторить', zh: '重试')),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSendListTile extends StatelessWidget {
  const _QuickSendListTile({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final String icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: design.box(radius: 13),
      child: CargoChatActionRow(
        icon: CargoIcon(icon, width: 19, color: design.ink),
        label: title,
        description: description,
        trailingIcon: CargoIcon(
          'paymentChatSend',
          width: 19,
          color: design.ink,
        ),
        onTap: onTap,
      ),
    );
  }
}
