import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../training/presentation/training_target.dart';
import '../data/purchase_blank_model.dart';
import '../data/purchase_blanks_provider.dart';
import 'procurement_ui.dart';
import 'widgets/blank_status_badge.dart';

class PurchaseBlanksScreen extends ConsumerStatefulWidget {
  const PurchaseBlanksScreen({super.key});

  @override
  ConsumerState<PurchaseBlanksScreen> createState() =>
      _PurchaseBlanksScreenState();
}

class _PurchaseBlanksScreenState extends ConsumerState<PurchaseBlanksScreen> {
  final _scroll = ScrollController();
  PurchaseBlankStatus? _status;
  bool _initialLoad = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _reload();
      if (mounted) setState(() => _initialLoad = false);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() => ref.read(purchaseBlanksProvider.notifier).reload();

  Future<void> _createBlank() async {
    if (_creating) return;
    setState(() => _creating = true);
    try {
      final blank = await ref
          .read(purchaseBlanksProvider.notifier)
          .createBlank();
      if (!mounted) return;
      if (blank == null) {
        await _reload();
        if (!mounted) return;
        AppToast.showFromSnackBar(
          context,
          SnackBar(
            content: Text(
              tr(
                context,
                ru: 'Не удалось подтвердить создание. Проверьте список бланков.',
                zh: '无法确认是否已创建，请查看表单列表。',
              ),
            ),
          ),
        );
        return;
      }
      context.push('/purchase-blanks/${blank.id}');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _showFilter() async {
    final choice = await showCargoProfileSheet<(PurchaseBlankStatus?,)>(
      context,
      (_) => _StatusFilter(initial: _status),
    );
    if (!mounted || choice == null) return;
    setState(() => _status = choice.$1);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(purchaseBlanksProvider);
    final design = CargoDesign(context);
    final loading = (_initialLoad || state.isLoading) && state.blanks.isEmpty;
    final failed = state.error != null && state.blanks.isEmpty;
    final empty = state.blanks.isEmpty && !loading && !failed;
    final selected = state.blanks
        .where((blank) => _status == null || blank.status == _status)
        .toList();
    final onCreate = _creating ? null : _createBlank;
    final icon = CargoIcon(
      'procurementPlus',
      width: empty ? 18 : 17,
      height: empty ? 18 : 17,
      color: empty ? design.onAccent : design.ink,
    );
    return HelpPageList(
      controller: _scroll,
      onRefresh: _reload,
      children: [
        ProcurementHeader(tr(context, ru: 'Выкуп по бланку', zh: '表单代购')),
        const SizedBox(height: 17),
        if (loading) ...[
          const AppSkeleton(kind: SkeletonKind.tiles, count: 1, height: 46),
          const SizedBox(height: 17),
          AppSkeleton(
            label: tr(context, ru: 'Загружаем бланки', zh: '正在加载表单'),
          ),
        ] else if (failed || empty)
          HelpStateCard(
            icon: 'procurementBlank',
            title: failed
                ? tr(context, ru: 'Не удалось загрузить бланки', zh: '无法加载表单')
                : tr(context, ru: 'Бланков пока нет', zh: '暂无表单'),
            message: failed
                ? tr(
                    context,
                    ru: 'Проверьте подключение к интернету.',
                    zh: '请检查网络连接。',
                  )
                : tr(
                    context,
                    ru: 'Создайте бланк, чтобы передать менеджеру ссылки на товары.',
                    zh: '创建表单，将商品链接发送给客服。',
                  ),
            onRetry: failed ? _reload : null,
          )
        else ...[
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: OutlinedButton(
                    style:
                        procurementOutline(
                          context,
                          height: 42,
                          radius: 11,
                          size: 13,
                        ).copyWith(
                          padding: const WidgetStatePropertyAll(
                            EdgeInsets.symmetric(horizontal: 8),
                          ),
                        ),
                    onPressed: _showFilter,
                    child: Row(
                      spacing: 7,
                      children: [
                        CargoIcon(
                          'procurementFilter',
                          width: 19,
                          height: 19,
                          color: design.ink,
                        ),
                        Expanded(
                          child: Text(
                            _status?.localizedLabel(context) ??
                                tr(context, ru: 'Все статусы', zh: '全部状态'),
                          ),
                        ),
                        CargoIcon(
                          'procurementDown',
                          width: 17,
                          height: 17,
                          color: design.ink,
                        ),
                      ],
                    ),
                  ),
                ),
                TrainingTarget(
                  id: 'purchase.create',
                  child: OutlinedButton.icon(
                    style: procurementOutline(
                      context,
                      height: 42,
                      radius: 10,
                      size: 13,
                    ),
                    onPressed: onCreate,
                    icon: icon,
                    label: Text(tr(context, ru: 'Новый бланк', zh: '新建表单')),
                  ),
                ),
              ],
            ),
          ),
          for (final (index, blank) in selected.indexed) ...[
            const SizedBox(height: 17),
            _BlankCard(blank: blank, trainingTarget: index == 0),
          ],
          if (selected.isEmpty) ...[
            const SizedBox(height: 17),
            HelpStateCard(
              icon: 'procurementBlank',
              title: tr(
                context,
                ru: 'Бланков с этим статусом нет',
                zh: '此状态下没有表单',
              ),
              message: tr(
                context,
                ru: 'Выберите другой статус.',
                zh: '请选择其他状态。',
              ),
            ),
          ],
        ],
        if (empty) ...[
          const SizedBox(height: 17),
          TrainingTarget(
            id: 'purchase.create',
            child: FilledButton.icon(
              style: procurementFilled(context),
              onPressed: onCreate,
              icon: icon,
              label: Text(tr(context, ru: 'Создать бланк', zh: '创建表单')),
            ),
          ),
        ],
      ],
    );
  }
}

class _StatusFilter extends StatefulWidget {
  const _StatusFilter({required this.initial});
  final PurchaseBlankStatus? initial;

  @override
  State<_StatusFilter> createState() => _StatusFilterState();
}

class _StatusFilterState extends State<_StatusFilter> {
  late PurchaseBlankStatus? _selected = widget.initial;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return CargoProfileSheet(
      title: tr(context, ru: 'Статус бланка', zh: '表单状态'),
      footer: ProcurementActions(
        cancelLabel: tr(context, ru: 'Сбросить', zh: '重置'),
        confirmLabel: tr(context, ru: 'Показать бланки', zh: '显示表单'),
        onCancel: () => Navigator.of(context).pop((null,)),
        onConfirm: () => Navigator.of(context).pop((_selected,)),
      ),
      child: CargoProfileCard(
        children: [
          for (final status in [null, ...PurchaseBlankStatus.values]) ...[
            if (status != null) const CargoProfileDivider(),
            Semantics(
              selected: _selected == status,
              button: true,
              child: Material(
                color: _selected == status ? design.inset : design.surface,
                child: InkWell(
                  onTap: () => setState(() => _selected = status),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 42),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      child: Row(
                        spacing: 9,
                        children: [
                          Expanded(
                            child: Text(
                              status?.localizedLabel(context) ??
                                  tr(context, ru: 'Все статусы', zh: '全部状态'),
                              style: design.text(
                                14,
                                FontWeight.w700,
                                lineHeight: 19,
                              ),
                            ),
                          ),
                          Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: _selected == status
                                  ? design.accent
                                  : design.surface,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _selected == status
                                    ? design.accent
                                    : design.border,
                              ),
                            ),
                            child: _selected == status
                                ? CargoIcon(
                                    'procurementCheck',
                                    width: 14,
                                    height: 14,
                                    color: design.onAccent,
                                  )
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _BlankCard extends StatelessWidget {
  const _BlankCard({required this.blank, required this.trainingTarget});

  final PurchaseBlank blank;
  final bool trainingTarget;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final id = '№${blank.id}';
    final title = Text(
      tr(
        context,
        ru: 'Бланк $id',
        be: 'Бланк $id',
        en: 'Form $id',
        zh: '表单 $id',
      ),
      style: design.text(18, FontWeight.w800, lineHeight: 23),
    );
    return CargoProfileCard(
      hasEdgeCutouts: true,
      radius: 16,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/purchase-blanks/${blank.id}'),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          if (trainingTarget)
                            TrainingTarget(
                              id: 'purchase.request.open',
                              child: title,
                            )
                          else
                            title,
                          Text(
                            procurementDate(
                              context,
                              blank.createdAt,
                              withTime: true,
                            ),
                            style: design.text(
                              12,
                              FontWeight.w700,
                              color: design.secondary,
                              lineHeight: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                    BlankStatusBadge(status: blank.status, compact: true),
                  ],
                ),
              ),
              CargoPerforation(
                background: procurementPageBackground(design),
                height: 10,
                lineInset: 12,
                strokeWidth: 1,
              ),
              ProcurementMetrics([
                (
                  tr(context, ru: 'Товары', zh: '商品'),
                  procurementPositions(context, blank.itemsCount),
                ),
                (
                  tr(context, ru: 'Сумма', zh: '金额'),
                  procurementAmount(
                    context,
                    blank.totalAmountCny ?? blank.clientTotalCny,
                  ),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}
