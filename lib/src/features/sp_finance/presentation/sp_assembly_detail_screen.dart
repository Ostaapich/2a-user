import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:flutter/material.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_refresh_indicator.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/cargo_design.dart';
import '../../help/presentation/help_ui.dart';
import '../../photos/domain/photo_item.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../assemblies/domain/box.dart';
import '../data/sp_models.dart';
import '../data/sp_provider.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import 'sp_finance_ui.dart';

/// Показывает стилизованный SnackBar в едином дизайне приложения
void _showStyledSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  AppToast.showFromSnackBar(
    context,
    SnackBar(
      content: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: AppToast.hide,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: context.appSurface(Colors.white).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isError
                    ? Icons.error_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ),
      ),
      behavior: SnackBarBehavior.floating,
      backgroundColor: isError ? const Color(0xFFE53935) : context.brandPrimary,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      margin: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        AppLayout.bottomBarObstruction(context) + 12,
      ),
      duration: const Duration(seconds: 3),
    ),
  );
}

class SpAssemblyDetailScreen extends ConsumerStatefulWidget {
  final int assemblyId;

  const SpAssemblyDetailScreen({super.key, required this.assemblyId});

  @override
  ConsumerState<SpAssemblyDetailScreen> createState() =>
      _SpAssemblyDetailScreenState();
}

class _SpAssemblyDetailScreenState
    extends ConsumerState<SpAssemblyDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  bool _loadScheduled = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _loadScheduled = false);
        ref.read(spAssembliesControllerProvider.notifier).loadAssemblies();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(spAssembliesControllerProvider);
    final bottomPad = AppLayout.bottomScrollPadding(context);
    final assembly = _firstWhereOrNull<SpAssembly>(
      state.assemblies,
      (a) => a.id == widget.assemblyId,
    );
    if (assembly == null) {
      final failed = state.error != null;
      return ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          cargoProfilePagePadding(context).top,
          16,
          bottomPad,
        ),
        children: [
          SpPageHeader(
            title: tr(context, ru: 'Сборка закупки', zh: '采购集运'),
          ),
          const SizedBox(height: 17),
          if (_loadScheduled || state.isLoading)
            const AppSkeleton(kind: SkeletonKind.detail)
          else
            HelpStateCard(
              icon: 'procurementBlank',
              title: failed
                  ? tr(context, ru: 'Не удалось загрузить сборку', zh: '无法加载集运')
                  : tr(context, ru: 'Сборка не найдена', zh: '未找到集运'),
              message: tr(
                context,
                ru: 'Обновите данные или вернитесь к закупкам.',
                zh: '刷新数据或返回采购。',
              ),
              onRetry: () => ref
                  .read(spAssembliesControllerProvider.notifier)
                  .loadAssemblies(),
            ),
        ],
      );
    }

    return TutorialScreenWrapper(
      screenKey: 'sp_assembly_detail',
      steps: [
        TutorialStep(
          icon: Icons.group_rounded,
          title: tr(
            context,
            ru: 'Участники сборки',
            en: 'Shipment Participants',
            be: 'Удзельнікі зборкі',
            zh: '运输参与者',
          ),
          description: tr(
            context,
            ru: 'Список всех участников совместной покупки с их треками, весом и долей в общем счёте.',
            en: 'A list of all participants in the joint purchase with their parcels, weight and shares in the total invoice.',
            be: 'Спіс усіх удзельнікаў сумеснай пакупкі з іх трэкамі, вагой і доляй у агульным рахунку.',
            zh: '联合采购的所有参与者及其包裹、重量和在账单总额中的份额清单。',
          ),
        ),
        TutorialStep(
          icon: Icons.calculate_rounded,
          title: tr(
            context,
            ru: 'Финансы',
            en: 'Finance',
            be: 'Фінансы',
            zh: '财务 财务',
          ),
          description: tr(
            context,
            ru: 'Итоговая сумма к оплате для каждого участника рассчитывается автоматически по весу и тарифу.',
            en: 'Each participant’s total is calculated automatically using the weight and rate.',
            be: 'Выніковая сума для кожнага ўдзельніка разлічваецца аўтаматычна паводле вагі і тарыфу.',
            zh: '每位参与者的应付总额按重量和费率自动计算。',
          ),
        ),
        TutorialStep(
          icon: Icons.edit_rounded,
          title: tr(
            context,
            ru: 'Редактирование трека',
            en: 'Edit Track',
            be: 'Рэдагаванне трэка',
            zh: '编辑音轨',
          ),
          description: tr(
            context,
            ru: 'Нажмите на трек, чтобы заполнить СП-данные: имя участника, цену в юанях и чистый вес.',
            en: 'Press the track to fill in the group buy data: participant\'s name, price in Yuan and net weight.',
            be: 'Націсніце на трэк, каб запоўніць СП-дадзеныя: імя ўдзельніка, цану ў юанях і чысты вага.',
            zh: '按下填充组购买数据的轨迹:参与者姓名、元价和净重。',
          ),
        ),
        TutorialStep(
          icon: Icons.check_circle_outline_rounded,
          title: tr(
            context,
            ru: 'Отметить оплату',
            en: 'Mark payment',
            be: 'Пазначыць аплату',
            zh: '标记付款',
          ),
          description: tr(
            context,
            ru: 'Чекбокс «Оплачено» рядом с участником — отметьте, когда получите оплату от конкретного человека.',
            en: 'Select “Paid” next to each participant when you receive their payment.',
            be: 'Пазначце «Аплачана» побач з удзельнікам, калі атрымаеце ад яго аплату.',
            zh: '收到某位参与者的付款后，勾选其旁边的“已付款”。',
          ),
        ),
        TutorialStep(
          icon: Icons.copy_rounded,
          title: tr(
            context,
            ru: 'Скопировать для отправки',
            en: 'Copy for dispatch',
            be: 'Скапіраваць для адпраўкі',
            zh: '复制待发',
          ),
          description: tr(
            context,
            ru: '«Скопировать для отправки» формирует текст с суммой для участника — удобно отправить в мессенджер.',
            en: 'A copy for dispatch creates a text with a sum for the participant, which is convenient to send to the massier.',
            be: '«Скапіяваць для адпраўкі» фармуе тэкст з сумай для ўдзельніка — зручна адправіць у месенджер.',
            zh: '发送文件的副本为参与人创建了含有一笔金额的文本,便于发送到按摩师。',
          ),
        ),
      ],
      child: Stack(
        children: [
          AppRefreshIndicator(
            onRefresh: () async {
              await ref
                  .read(spAssembliesControllerProvider.notifier)
                  .loadAssemblies();
            },
            child: ListView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                cargoProfilePagePadding(context).top,
                16,
                bottomPad + 16,
              ),
              children: [
                SpPageHeader(
                  title: tr(
                    context,
                    ru: 'Сборка ${assembly.assemblyNumber ?? assembly.displayName}',
                    en: 'Shipment ${assembly.assemblyNumber ?? assembly.displayName}',
                    be: 'Зборка ${assembly.assemblyNumber ?? assembly.displayName}',
                    zh: '集运 ${assembly.assemblyNumber ?? assembly.displayName}',
                  ),
                ),
                const SizedBox(height: 15),
                _AssemblySummaryCard(assembly: assembly),
                const SizedBox(height: 15),
                _StatsSection(assembly: assembly),
                const SizedBox(height: 15),
                if (assembly.boxes.isNotEmpty) ...[
                  _BoxesSection(assembly: assembly),
                  const SizedBox(height: 15),
                ],
                _TracksSection(assembly: assembly),
                const SizedBox(height: 17),
                _ParticipantsSection(assembly: assembly),
              ],
            ),
          ),
          ScrollToTopButton(controller: _scrollController),
        ],
      ),
    );
  }

  T? _firstWhereOrNull<T>(Iterable<T> items, bool Function(T item) test) {
    for (final item in items) {
      if (test(item)) return item;
    }
    return null;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }
}

class _AssemblySummaryCard extends StatelessWidget {
  final SpAssembly assembly;

  const _AssemblySummaryCard({required this.assembly});

  @override
  Widget build(BuildContext context) {
    final stats = assembly.stats;
    final design = CargoDesign(context);
    return ProcurementTicket(
      title: assembly.displayName,
      subtitle: assembly.name == null ? null : assembly.assemblyNumber,
      status: Text(
        (Localizations.localeOf(context).languageCode == 'zh'
                ? assembly.statusNameZh
                : assembly.statusNameRu) ??
            assembly.statusDisplayName,
        style: design.text(
          13,
          FontWeight.w700,
          color: design.secondary,
          lineHeight: 17,
        ),
      ),
      metrics: [
        (
          tr(context, ru: 'Участники', zh: '参与者'),
          '${stats.participants.length}',
        ),
        (tr(context, ru: 'Треки', zh: '运单'), '${stats.tracksTotal}'),
        (
          tr(context, ru: 'Места', zh: '件数'),
          '${assembly.boxes.isEmpty ? assembly.invoices.firstOrNull?.placesCount ?? 0 : assembly.boxes.length}',
        ),
      ],
    );
  }
}

class _InlineStatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _InlineStatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: SpFinanceUi.labelStyle(
              context,
            ).copyWith(color: color, fontWeight: FontWeight.w700, fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _StatsSection extends StatelessWidget {
  final SpAssembly assembly;

  const _StatsSection({required this.assembly});

  @override
  Widget build(BuildContext context) {
    final stats = assembly.stats;
    final invoice = assembly.invoices.firstOrNull;
    final paid = stats.participants
        .where((participant) => participant.isPaid)
        .length;
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    String weight(double? value) => value == null
        ? '—'
        : '${procurementAmount(context, value, symbol: '', decimals: 1)} ${label('кг', '千克')}';
    final total = assembly.totalShippingCostRub ?? invoice?.deliveryCostRub;
    final values = [
      (
        label('Доставка', '运费'),
        total == null ? '—' : procurementRubles(context, total),
      ),
      (label('Чистый вес', '净重'), weight(stats.totalNetWeightKg)),
      (
        label('Вес с упаковкой', '毛重'),
        weight(stats.grossWeightKg ?? invoice?.weight),
      ),
      (
        label('Оплата участников', '参与者付款'),
        tr(
          context,
          ru: '$paid из ${stats.participants.length}',
          en: '$paid of ${stats.participants.length}',
          be: '$paid з ${stats.participants.length}',
          zh: '$paid / ${stats.participants.length}',
        ),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Text(
          label('Финансы и вес', '费用与重量'),
          style: CargoDesign(context).text(19, FontWeight.w800, lineHeight: 24),
        ),
        CargoProfileCard(
          children: [
            for (final (index, value) in values.indexed) ...[
              if (index > 0) const CargoProfileDivider(),
              CargoProfileDatum(value.$1, value.$2),
            ],
          ],
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailing;

  const _SectionHeader({
    required this.icon,
    required this.title,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: context.brandPrimary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(15),
          ),
          child: Icon(icon, size: 22, color: context.brandInk),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(title, style: SpFinanceUi.sectionTitleStyle(context)),
        ),
        if (trailing != null)
          Builder(
            builder: (context) {
              final color = context.brandPrimary;
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: color.withValues(alpha: 0.16)),
                ),
                child: Text(
                  trailing!,
                  style: TextStyle(
                    color: color,
                    fontFamily: 'Gilroy',
                    fontWeight: FontWeight.w900,
                    fontSize: 11.5,
                    height: 1,
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _ParticipantsSection extends StatelessWidget {
  final SpAssembly assembly;

  const _ParticipantsSection({required this.assembly});

  @override
  Widget build(BuildContext context) {
    if (assembly.stats.participants.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.people_rounded,
            title: tr(
              context,
              ru: 'Участники',
              en: 'Attendance',
              be: 'Удзельнікі',
              zh: '出席情况 出席情况 出席情况 出席情况出席出席 出席情况',
            ),
            trailing: '${assembly.stats.participants.length}',
          ),
          const SizedBox(height: 12),
          ...assembly.stats.participants.map((participant) {
            // Получаем треки участника
            final participantTracks = assembly.tracks
                .where((t) => t.spParticipantName == participant.name)
                .toList();

            // Считаем прибыль по участнику (сумма organizerMarginRub)
            final participantProfit = participantTracks.fold<double>(
              0,
              (sum, t) => sum + (t.organizerMarginRub ?? 0),
            );

            return _ParticipantCard(
              assemblyId: assembly.id,
              participant: participant,
              tracks: participantTracks,
              profit: participantProfit,
            );
          }),
        ],
      ),
    );
  }
}

class _ParticipantCard extends ConsumerStatefulWidget {
  final int assemblyId;
  final SpParticipant participant;
  final List<SpTrack> tracks;
  final double profit;

  const _ParticipantCard({
    required this.assemblyId,
    required this.participant,
    required this.tracks,
    required this.profit,
  });

  @override
  ConsumerState<_ParticipantCard> createState() => _ParticipantCardState();
}

class _ParticipantCardState extends ConsumerState<_ParticipantCard> {
  bool _expanded = false;
  bool _isUpdating = false;

  /// Переключает статус оплаты через API
  Future<void> _togglePaymentStatus() async {
    if (_isUpdating) return;

    setState(() => _isUpdating = true);

    final newStatus = !widget.participant.isPaid;
    final success = await ref
        .read(spAssembliesControllerProvider.notifier)
        .toggleParticipantPayment(
          widget.assemblyId,
          widget.participant.name,
          newStatus,
        );

    if (mounted) {
      setState(() => _isUpdating = false);

      if (!success) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка обновления статуса оплаты',
            en: 'Error in updating the payment status',
            be: 'Памылка абнаўлення статусу аплаты',
            zh: '更新付款状态出错',
          ),
          isError: true,
        );
      }
    }
  }

  /// Формирует текст для копирования и отправки участнику
  Future<void> _copyParticipantInfo() async {
    final buffer = StringBuffer();

    // Итоги
    double totalClientPrice = 0;
    double totalShipping = 0;
    double totalAdditionalExpenses = 0;

    // Для каждого трека: номер, цена товара, стоимость доставки
    for (final track in widget.tracks) {
      final clientPrice = track.clientPriceRub ?? 0;
      final shipping = track.shippingCostRub ?? 0;
      final additionalExpenses = track.additionalExpensesRub ?? 0;

      totalClientPrice += clientPrice;
      totalShipping += shipping;
      totalAdditionalExpenses += additionalExpenses;

      buffer.writeln(
        '${track.trackNumber}, ${clientPrice.toStringAsFixed(2)} ₽, ${shipping.toStringAsFixed(2)} ₽',
      );
    }

    // Итого доставка = доставка + доп. расходы
    final totalShippingWithExpenses = totalShipping + totalAdditionalExpenses;

    // Итого
    buffer.writeln();
    buffer.writeln('Итого товары: ${totalClientPrice.toStringAsFixed(2)} ₽');
    buffer.writeln(
      'Итого доставка: ${totalShippingWithExpenses.toStringAsFixed(2)} ₽',
    );
    buffer.writeln(
      'ВСЕГО: ${(totalClientPrice + totalShippingWithExpenses).toStringAsFixed(2)} ₽',
    );

    final copied = await AppClipboard.copyText(buffer.toString());
    if (!mounted) return;
    if (!copied) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Не удалось скопировать',
          en: 'Unable to copy',
          be: 'Немагчыма скапіяваць',
          zh: '无法复制',
        ),
        isError: true,
      );
      return;
    }
    _showStyledSnackBar(
      context,
      tr(
        context,
        ru: 'Данные скопированы',
        en: 'Data copied',
        be: 'Дадзеныя скапіраваны',
        zh: '复制数据',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Итоги для отображения
    double totalClientPrice = 0;
    double totalShipping = 0;
    double totalAdditionalExpenses = 0;
    for (final track in widget.tracks) {
      totalClientPrice += track.clientPriceRub ?? 0;
      totalShipping += track.shippingCostRub ?? 0;
      totalAdditionalExpenses += track.additionalExpensesRub ?? 0;
    }
    // Итого доставка = доставка + доп. расходы
    final totalShippingWithExpenses = totalShipping + totalAdditionalExpenses;

    final isPaid = widget.participant.isPaid;
    final statusColor = isPaid ? Colors.green.shade700 : context.brandPrimary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: context.appSurface(Colors.white),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: statusColor.withValues(alpha: 0.14)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.045),
              blurRadius: 22,
              spreadRadius: -14,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          children: [
            // Заголовок участника
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    // Чекбокс оплаты
                    GestureDetector(
                      onTap: _isUpdating ? null : _togglePaymentStatus,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isPaid ? statusColor : Colors.white,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isPaid ? statusColor : Colors.grey.shade300,
                            width: 2,
                          ),
                        ),
                        child: isPaid
                            ? const Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        widget.participant.name[0].toUpperCase(),
                        style: TextStyle(
                          color: statusColor,
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.participant.name,
                            style: SpFinanceUi.bodyStyle(
                              context,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr(
                              context,
                              ru: '${widget.participant.trackCount} треков • ${widget.participant.weight.toStringAsFixed(2)} кг',
                              en: 'Parcels: ${widget.participant.trackCount} • ${widget.participant.weight.toStringAsFixed(2)} kg',
                              be: 'Трэкаў: ${widget.participant.trackCount} • ${widget.participant.weight.toStringAsFixed(2)} кг',
                              zh: '${widget.participant.trackCount} 个包裹 • ${widget.participant.weight.toStringAsFixed(2)} 公斤',
                            ),
                            style: SpFinanceUi.labelStyle(context).copyWith(
                              color:
                                  CargoDesign(context).palette?.secondary ??
                                  SpFinanceUi.mutedTextColor,
                            ),
                          ),
                          const SizedBox(height: 5),
                          _InlineStatusChip(
                            label: isPaid ? 'Оплачено' : 'Ожидает оплату',
                            color: statusColor,
                          ),
                        ],
                      ),
                    ),
                    // Прибыль
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${widget.profit.toStringAsFixed(0)} ₽',
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontSize: 15,
                            height: 18 / 15,
                            fontWeight: FontWeight.w700,
                            color: widget.profit > 0
                                ? Colors.green.shade700
                                : Colors.red.shade700,
                          ),
                        ),
                        Text(
                          tr(
                            context,
                            ru: 'прибыль',
                            en: 'profit',
                            be: 'прыбытак',
                            zh: '利润',
                          ),
                          style: SpFinanceUi.labelStyle(context).copyWith(
                            color:
                                CargoDesign(context).palette?.secondary ??
                                SpFinanceUi.mutedTextColor,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      _expanded ? Icons.expand_less : Icons.expand_more,
                      color: Colors.grey.shade600,
                    ),
                  ],
                ),
              ),
            ),

            // Список треков (раскрывающийся)
            if (_expanded) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Заголовок таблицы
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: Text(
                              tr(
                                context,
                                ru: 'Трек',
                                en: 'Tracking number',
                                be: 'Трэк',
                                zh: '运单号',
                              ),
                              style: SpFinanceUi.labelStyle(context).copyWith(
                                color:
                                    CargoDesign(context).palette?.secondary ??
                                    SpFinanceUi.mutedTextColor,
                                fontSize: 10,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              tr(
                                context,
                                ru: 'Цена',
                                en: 'Price',
                                be: 'Цана',
                                zh: '价格',
                              ),
                              style: SpFinanceUi.labelStyle(context).copyWith(
                                color:
                                    CargoDesign(context).palette?.secondary ??
                                    SpFinanceUi.mutedTextColor,
                                fontSize: 10,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              tr(
                                context,
                                ru: 'Доставка',
                                en: 'Delivery',
                                be: 'Дастаўка',
                                zh: '交付交付',
                              ),
                              style: SpFinanceUi.labelStyle(context).copyWith(
                                color:
                                    CargoDesign(context).palette?.secondary ??
                                    SpFinanceUi.mutedTextColor,
                                fontSize: 10,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Таблица треков
                    ...widget.tracks.map((track) {
                      return _TrackInfoRow(track: track);
                    }),

                    // Итого
                    const Divider(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          tr(
                            context,
                            ru: 'Итого товары:',
                            en: 'Total goods:',
                            be: 'Разам тавары:',
                            zh: '总货物:',
                          ),
                          style: SpFinanceUi.bodyStyle(
                            context,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${totalClientPrice.toStringAsFixed(2)} ₽',
                          style: SpFinanceUi.bodyStyle(
                            context,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          tr(
                            context,
                            ru: 'Итого доставка:',
                            en: 'Total delivery:',
                            be: 'Разам дастаўка:',
                            zh: '总交付额:',
                          ),
                          style: SpFinanceUi.bodyStyle(
                            context,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${totalShippingWithExpenses.toStringAsFixed(2)} ₽',
                          style: SpFinanceUi.bodyStyle(
                            context,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          tr(
                            context,
                            ru: 'ВСЕГО:',
                            en: 'TOTAL:',
                            be: 'Усяго:',
                            zh: '共计:',
                          ),
                          style: SpFinanceUi.bodyStyle(
                            context,
                          ).copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${(totalClientPrice + totalShippingWithExpenses).toStringAsFixed(2)} ₽',
                          style: SpFinanceUi.bodyStyle(context).copyWith(
                            fontWeight: FontWeight.w700,
                            color: context.brandPrimary,
                          ),
                        ),
                      ],
                    ),

                    // Кнопка копирования
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _copyParticipantInfo,
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        label: Text(
                          tr(
                            context,
                            ru: 'Скопировать для отправки',
                            en: 'Copy for dispatch',
                            be: 'Скапіраваць для адпраўкі',
                            zh: '复制待发',
                          ),
                          style: TextStyle(
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrackInfoRow extends StatelessWidget {
  final SpTrack track;

  const _TrackInfoRow({required this.track});

  @override
  Widget build(BuildContext context) {
    final clientPrice = track.clientPriceRub ?? 0;
    final shipping = track.shippingCostRub ?? 0;

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          // Трек номер
          Expanded(
            flex: 2,
            child: Text(
              track.trackNumber,
              style: TextStyle(
                color: context.appForeground(SpFinanceUi.textColor),
                fontFamily: 'Gilroy',
                fontWeight: FontWeight.w600,
                fontSize: 11,
                height: 13 / 11,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          // Цена товара
          Expanded(
            child: Text(
              '${clientPrice.toStringAsFixed(2)} ₽',
              style: SpFinanceUi.labelStyle(context).copyWith(fontSize: 11),
              textAlign: TextAlign.right,
            ),
          ),
          // Доставка
          Expanded(
            child: Text(
              '${shipping.toStringAsFixed(2)} ₽',
              style: SpFinanceUi.labelStyle(context).copyWith(fontSize: 11),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}

class _TracksSection extends StatelessWidget {
  final SpAssembly assembly;

  const _TracksSection({required this.assembly});

  @override
  Widget build(BuildContext context) {
    final allTracks = assembly.tracks;
    final spTracksCount = allTracks
        .where((t) => t.spParticipantName != null)
        .length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: SpFinanceUi.cardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.local_shipping_rounded,
            title: tr(
              context,
              ru: 'Треки',
              en: 'Parcels',
              be: 'Трэкі',
              zh: '运单',
            ),
            trailing: '$spTracksCount/${allTracks.length} СП',
          ),
          const SizedBox(height: 12),
          if (allTracks.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  tr(
                    context,
                    ru: 'Нет треков в сборке',
                    en: 'No parcels in shipment',
                    be: 'Няма трэкаў у зборцы',
                    zh: '装运中无包裹',
                  ),
                  style: SpFinanceUi.bodyStyle(context).copyWith(
                    color:
                        CargoDesign(context).palette?.secondary ??
                        SpFinanceUi.mutedTextColor,
                  ),
                ),
              ),
            )
          else
            ...allTracks.map((track) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TrackCard(track: track, assembly: assembly),
              );
            }),
        ],
      ),
    );
  }
}

class _TrackCard extends StatelessWidget {
  final SpTrack track;
  final SpAssembly assembly;

  const _TrackCard({required this.track, required this.assembly});

  /// Проверяет, все ли обязательные поля заполнены
  bool get isComplete {
    return track.spParticipantName != null &&
        track.spParticipantName!.isNotEmpty &&
        track.clientPriceYuan != null &&
        track.clientPriceYuan! > 0 &&
        track.netWeightKg != null &&
        track.netWeightKg! > 0 &&
        track.purchaseRate != null &&
        track.purchaseRate! > 0;
  }

  /// Рассчитывает стоимость доставки автоматически
  double? _calculateShippingCost() {
    final netWeight = track.netWeightKg;
    if (netWeight == null || netWeight <= 0) return null;

    // Проверяем, что у всех СП-треков заполнен вес
    final spTracks = assembly.tracks
        .where(
          (t) => t.spParticipantName != null && t.spParticipantName!.isNotEmpty,
        )
        .toList();
    if (spTracks.isEmpty) return null;

    double totalNetWeight = 0;
    for (final t in spTracks) {
      if (t.netWeightKg == null || t.netWeightKg! <= 0) return null;
      totalNetWeight += t.netWeightKg!;
    }

    if (totalNetWeight <= 0) return null;

    // Общая стоимость доставки
    double totalDeliveryCost = assembly.totalShippingCostRub ?? 0;
    if (totalDeliveryCost == 0 && assembly.invoices.isNotEmpty) {
      for (final invoice in assembly.invoices) {
        totalDeliveryCost += invoice.deliveryCostRub;
      }
    }

    if (totalDeliveryCost <= 0) return null;

    return netWeight * (totalDeliveryCost / totalNetWeight);
  }

  @override
  Widget build(BuildContext context) {
    // Расчёты
    final clientPriceRub =
        track.clientPriceRub ??
        (track.clientPriceYuan != null && track.purchaseRate != null
            ? track.clientPriceYuan! * track.purchaseRate!
            : null);
    final shippingCostRub = _calculateShippingCost() ?? track.shippingCostRub;
    final totalRub = clientPriceRub != null
        ? clientPriceRub + (shippingCostRub ?? 0)
        : null;
    final profitRub =
        track.organizerMarginRub ??
        (track.clientPriceRub != null && track.costPriceRub != null
            ? track.clientPriceRub! - track.costPriceRub!
            : null);

    // Информация о товаре
    final productName = track.productInfo?.title ?? track.productTitle;
    final productTitle = productName?.trim();
    final productQty = track.productInfo?.quantity ?? 1;
    final participantName = track.spParticipantName?.trim();
    final statusColor = isComplete
        ? Colors.green.shade700
        : Colors.orange.shade700;

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: () {
          context.push(
            '/sp-finance/tracks/${track.id}',
            extra: {'assemblyId': assembly.id},
          );
        },
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: context.appSurface(Colors.white),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 24,
                spreadRadius: -14,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.local_shipping_rounded,
                      color: statusColor,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.trackNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appInk,
                            fontFamily: 'Gilroy',
                            fontSize: 17,
                            height: 1.1,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _InlineStatusChip(
                          label: isComplete ? 'Заполнено' : 'Не заполнено',
                          color: statusColor,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: context.appInset(const Color(0xFFF8FAFC)),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Colors.black.withValues(alpha: 0.025),
                      ),
                    ),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: context.appSecondaryInk,
                    ),
                  ),
                ],
              ),

              if ((productTitle != null && productTitle.isNotEmpty) ||
                  (participantName != null && participantName.isNotEmpty)) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: SpFinanceUi.softDecoration(context),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (productTitle != null && productTitle.isNotEmpty)
                        _TrackMetaPill(
                          icon: Icons.inventory_2_rounded,
                          label: tr(
                            context,
                            ru: '$productTitle × $productQty шт.',
                            en: '$productTitle × $productQty pcs',
                            be: '$productTitle × $productQty шт.',
                            zh: '$productTitle × $productQty 件',
                          ),
                        ),
                      if (participantName != null && participantName.isNotEmpty)
                        _TrackMetaPill(
                          icon: Icons.person_rounded,
                          label: participantName,
                          color: context.brandPrimary,
                        ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final itemWidth = (constraints.maxWidth - 8) / 2;

                  return Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _FinanceItem(
                        width: itemWidth,
                        label: tr(
                          context,
                          ru: 'Цена товара',
                          en: 'Price of goods',
                          be: 'Кошт тавару',
                          zh: '货物价格',
                        ),
                        value: clientPriceRub,
                        color: context.brandPrimary,
                      ),
                      _FinanceItem(
                        width: itemWidth,
                        label: tr(
                          context,
                          ru: 'Доставка',
                          en: 'Delivery',
                          be: 'Дастаўка',
                          zh: '交付交付',
                        ),
                        value: shippingCostRub,
                        color: context.brandPrimary,
                      ),
                      _FinanceItem(
                        width: itemWidth,
                        label: tr(
                          context,
                          ru: 'Итого',
                          en: 'Total',
                          be: 'Разам',
                          zh: '共计共计',
                        ),
                        value: totalRub,
                        color: context.brandPrimary,
                        isBold: true,
                      ),
                      _FinanceItem(
                        width: itemWidth,
                        label: tr(
                          context,
                          ru: 'Прибыль',
                          en: 'Profit',
                          be: 'Прыбытак',
                          zh: '利润',
                        ),
                        value: profitRub,
                        color: profitRub != null && profitRub > 0
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                        isBold: true,
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TrackMetaPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _TrackMetaPill({required this.icon, required this.label, this.color});

  @override
  Widget build(BuildContext context) {
    final accent = color ?? context.appSecondaryInk;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: accent),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width - 150,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontFamily: 'Gilroy',
                fontSize: 11.5,
                height: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FinanceItem extends StatelessWidget {
  final double width;
  final String label;
  final double? value;
  final Color color;
  final bool isBold;

  const _FinanceItem({
    required this.width,
    required this.label,
    required this.value,
    required this.color,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasValue = value != null;

    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isBold
              ? color.withValues(alpha: 0.075)
              : context.appInset(const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isBold
                ? color.withValues(alpha: 0.12)
                : Colors.black.withValues(alpha: 0.025),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SpFinanceUi.labelStyle(
                context,
              ).copyWith(fontSize: 10.5, height: 1),
            ),
            const SizedBox(height: 6),
            Text(
              hasValue ? '${value!.toStringAsFixed(0)} ₽' : '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Gilroy',
                fontSize: isBold ? 14 : 13,
                height: 1,
                color: hasValue ? color : Colors.grey.shade400,
                fontWeight: isBold ? FontWeight.w900 : FontWeight.w800,
                letterSpacing: -0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Секция с фото на весах
class _BoxesSection extends StatelessWidget {
  final SpAssembly assembly;

  const _BoxesSection({required this.assembly});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 17,
      children: [
        Text(
          label('Коробки', '箱子'),
          style: design.text(19, FontWeight.w800, lineHeight: 24),
        ),
        for (final box in assembly.boxes) _buildBoxCard(context, box),
      ],
    );
  }

  Widget _buildBoxCard(BuildContext context, Box box) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final gallery = [
      for (final photo in box.photos)
        if (photo.url.isNotEmpty)
          PhotoItem(
            url: ApiConfig.getMediaUrl(photo.url),
            date: assembly.createdAt,
          ),
    ];
    final title = box.displayName(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProcurementTicket(
          title: title,
          subtitle: gallery.isEmpty
              ? label('Фото на весах пока нет', '暂无称重照片')
              : tr(
                  context,
                  ru: 'Фото на весах · ${gallery.length}',
                  en: 'Photo on weights · ${gallery.length}',
                  be: 'Фота на вагах · ${gallery.length}',
                  zh: '称重照片 · ${gallery.length}',
                ),
          onOpen: gallery.isEmpty
              ? null
              : () => PhotoViewerScreen.openFullscreen(
                  context,
                  item: gallery.first,
                  gallery: gallery,
                  initialIndex: 0,
                  title: title,
                ),
          leading: Container(
            width: 52,
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: design.inset,
              border: Border.all(color: design.border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: gallery.isEmpty
                ? Icon(Icons.inventory_2_outlined, size: 20, color: design.ink)
                : AuthenticatedCachedImage(
                    imageUrl: gallery.first.url,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        Icon(Icons.broken_image_outlined, color: design.ink),
                  ),
          ),
          metrics: [
            (label('Габариты', '尺寸'), box.dimensionsDisplay),
            (label('Вес', '重量'), box.weightDisplay),
            (label('Объём', '体积'), box.volumeDisplay),
          ],
          footer: CargoProfileDatum(
            label('Плотность', '密度'),
            box.densityDisplay,
          ),
        ),
      ],
    );
  }
}
