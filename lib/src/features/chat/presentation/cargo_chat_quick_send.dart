import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/app_refresh_indicator.dart';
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
  final dateFormat = DateFormat('dd.MM.yyyy HH:mm');
  final buffer = StringBuffer();

  if (isZh(context)) {
    buffer.writeln('📦 **运单信息**');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🔢 编号: ${track.code}');
    buffer.writeln('📊 状态: ${track.status}');
    buffer.writeln('📅 日期: ${dateFormat.format(track.date)}');

    if (track.comment != null) {
      buffer.writeln('💬 备注: ${track.comment}');
    }

    if (track.assembly != null) {
      buffer.writeln('');
      buffer.writeln('📁 **组装:** ${track.assembly!.number}');
      buffer.writeln(
        '   • 状态: ${track.assembly!.statusName ?? track.assembly!.status}',
      );
    }

    if (track.photoReportUrls.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📸 照片报告: ${track.photoReportUrls.length} 张');
    }

    final activePhoto = track.activePhotoRequest;
    if (activePhoto != null) {
      buffer.writeln('📷 照片请求: ${activePhoto.status}');
    }
  } else {
    buffer.writeln('📦 **Информация о треке**');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🔢 Номер: ${track.code}');
    buffer.writeln('📊 Статус: ${track.status}');
    buffer.writeln('📅 Дата: ${dateFormat.format(track.date)}');

    if (track.comment != null) {
      buffer.writeln('💬 Комментарий: ${track.comment}');
    }

    if (track.assembly != null) {
      buffer.writeln('');
      buffer.writeln('📁 **Сборка:** ${track.assembly!.number}');
      buffer.writeln(
        '   • Статус: ${track.assembly!.statusName ?? track.assembly!.status}',
      );
    }

    if (track.photoReportUrls.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📸 Фото отчёт: ${track.photoReportUrls.length} фото');
    }

    final activePhoto = track.activePhotoRequest;
    if (activePhoto != null) {
      buffer.writeln('📷 Запрос фото: ${activePhoto.status}');
    }
  }

  return buffer.toString();
}

String _invoiceMessage(BuildContext context, InvoiceItem invoice) {
  final dateFormat = DateFormat('dd.MM.yyyy');
  final buffer = StringBuffer();

  if (isZh(context)) {
    buffer.writeln('🧾 **发票信息**');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🔢 编号: ${invoice.invoiceNumber}');
    buffer.writeln('📊 状态: ${invoice.status}');
    if (invoice.sendDate != null) {
      buffer.writeln('📅 发货日期: ${dateFormat.format(invoice.sendDate!)}');
    }
    buffer.writeln('');
    buffer.writeln('📦 **货物参数:**');
    buffer.writeln('   • 件数: ${invoice.placesCount}');
    buffer.writeln('   • 重量: ${invoice.weight.toStringAsFixed(1)} 公斤');
    buffer.writeln('   • 体积: ${invoice.volume.toStringAsFixed(2)} 立方米');
    buffer.writeln('   • 密度: ${invoice.density.toStringAsFixed(0)} 公斤/立方米');

    if (invoice.tariffName != null) {
      buffer.writeln('   • 费率: ${invoice.tariffName}');
    }

    buffer.writeln('');
    buffer.writeln('💰 **费用:**');
    if (invoice.tariffBaseCost != null && invoice.tariffBaseCost! > 0) {
      buffer.writeln(
        '   • 费率: \$${invoice.tariffBaseCost!.toStringAsFixed(2)}/公斤',
      );
    }
    if (invoice.insuranceCost != null && invoice.insuranceCost! > 0) {
      buffer.writeln('   • 保险: \$${invoice.insuranceCost!.toStringAsFixed(2)}');
    }
    final packagingTotal = invoice.resolvedPackagingCostTotal;
    if (packagingTotal != null && packagingTotal > 0) {
      buffer.writeln('   • 包装: \$${packagingTotal.toStringAsFixed(2)}');
    }
    buffer.writeln('   • **合计:** ${invoice.totalCostRub.toStringAsFixed(0)} ₽');

    if (invoice.scalePhotoUrls.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📸 照片: ${invoice.scalePhotoUrls.length} 张');
    }
  } else {
    buffer.writeln('🧾 **Информация о счёте**');
    buffer.writeln('━━━━━━━━━━━━━━━━━━━━');
    buffer.writeln('🔢 Номер: ${invoice.invoiceNumber}');
    buffer.writeln('📊 Статус: ${invoice.status}');
    if (invoice.sendDate != null) {
      buffer.writeln(
        '📅 Дата отправки: ${dateFormat.format(invoice.sendDate!)}',
      );
    }
    buffer.writeln('');
    buffer.writeln('📦 **Параметры груза:**');
    buffer.writeln('   • Мест: ${invoice.placesCount}');
    buffer.writeln('   • Вес: ${invoice.weight.toStringAsFixed(1)} кг');
    buffer.writeln('   • Объём: ${invoice.volume.toStringAsFixed(2)} м³');
    buffer.writeln(
      '   • Плотность: ${invoice.density.toStringAsFixed(0)} кг/м³',
    );

    if (invoice.tariffName != null) {
      buffer.writeln('   • Тариф: ${invoice.tariffName}');
    }

    buffer.writeln('');
    buffer.writeln('💰 **Стоимость:**');
    if (invoice.tariffBaseCost != null && invoice.tariffBaseCost! > 0) {
      buffer.writeln(
        '   • Тариф: \$${invoice.tariffBaseCost!.toStringAsFixed(2)}/кг',
      );
    }
    if (invoice.insuranceCost != null && invoice.insuranceCost! > 0) {
      buffer.writeln(
        '   • Страховка: \$${invoice.insuranceCost!.toStringAsFixed(2)}',
      );
    }
    final packagingTotal = invoice.resolvedPackagingCostTotal;
    if (packagingTotal != null && packagingTotal > 0) {
      buffer.writeln('   • Упаковка: \$${packagingTotal.toStringAsFixed(2)}');
    }
    buffer.writeln(
      '   • **Итого:** ${invoice.totalCostRub.toStringAsFixed(0)} ₽',
    );

    if (invoice.scalePhotoUrls.isNotEmpty) {
      buffer.writeln('');
      buffer.writeln('📸 Фото: ${invoice.scalePhotoUrls.length} шт.');
    }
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
      loading: () => const Center(child: AppParcelLoadingIndicator()),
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
      loading: () => const Center(child: AppParcelLoadingIndicator()),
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
