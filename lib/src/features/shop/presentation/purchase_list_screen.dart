import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_client.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../otcommerce/data/otcommerce_store_navigation.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/purchase_provider.dart';
import '../domain/purchase_list.dart';
import 'shop_procurement_ui.dart';

class PurchaseListScreen extends ConsumerStatefulWidget {
  const PurchaseListScreen({super.key});

  @override
  ConsumerState<PurchaseListScreen> createState() => _PurchaseListScreenState();
}

class _PurchaseListScreenState extends ConsumerState<PurchaseListScreen> {
  final _note = TextEditingController();
  final _updating = <int>{};
  bool _sending = false;
  bool _sent = false;
  bool _sendFailed = false;
  bool _outcomeUnknown = false;
  int? _failedListId;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      ref.invalidate(activePurchaseListProvider);
      await ref.read(activePurchaseListProvider.future);
    } catch (_) {
      // The provider exposes the error to the page.
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activePurchaseListProvider);
    final list = state.value;
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final hasItems = list != null && list.items.isNotEmpty;
    final canSend = !_sending && _updating.isEmpty;
    return ShopPurchasePage(
      title: label('Список выкупа', '代购清单'),
      fallback: '/shop',
      onRefresh: _refresh,
      footer: !_sent && !_sendFailed && hasItems
          ? _SubmitBar(
              list: list,
              sending: _sending,
              onSubmit: canSend ? () => _submit(list.id) : null,
            )
          : null,
      children: [
        if (_sent) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: design.dark
                  ? const Color(0xFF263A2E)
                  : const Color(0xFFDEF1E5),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                spacing: 10,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CargoProfileIcon(
                    'procurementCheck',
                    color: design.statusInk('delivered'),
                    fill: design.surface,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          label('Заявка отправлена', '申请已提交'),
                          style: design.text(
                            16,
                            FontWeight.w800,
                            lineHeight: 20,
                          ),
                        ),
                        Text(
                          label(
                            'Её статус появится в разделе «Мои заявки».',
                            '可在「我的申请」查看状态。',
                          ),
                          style: design.text(
                            13,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 18,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 17),
          OutlinedButton(
            style: procurementOutline(context),
            onPressed: () => context.push('/shop/purchases'),
            child: Text(label('К заявкам', '查看申请')),
          ),
        ] else if (state.isLoading && !hasItems && !_sendFailed)
          AppSkeleton(label: label('Загружаем список выкупа', '正在加载代购清单'))
        else if (state.hasError && !hasItems && !_sendFailed) ...[
          HelpStateCard(
            title: label('Не удалось загрузить список', '无法加载清单'),
            message: ErrorUtils.getErrorInfo(state.error!).getMessage(context),
            onRetry: _refresh,
          ),
          const SizedBox(height: 17),
          const PurchaseHistoryButton(),
        ] else ...[
          if (_sendFailed)
            HelpStateCard(
              title: _outcomeUnknown
                  ? label('Проверяем отправку заявки', '核实申请提交状态')
                  : label('Не удалось отправить заявку', '无法提交申请'),
              message: _outcomeUnknown
                  ? label(
                      'Проверьте статус заявки перед повторной отправкой.',
                      '请先确认申请状态，再重新提交。',
                    )
                  : label(
                      'Товары остались в списке. Попробуйте отправить ещё раз.',
                      '商品仍在清单中，请重新提交。',
                    ),
              onRetry: canSend && _failedListId != null
                  ? () => _outcomeUnknown
                        ? _recoverSubmission(_failedListId!)
                        : _submit(_failedListId!)
                  : null,
            )
          else
            const PurchaseHistoryButton(),
          if (!hasItems && !_sendFailed) ...[
            const SizedBox(height: 17),
            HelpStateCard(
              icon: 'procurementBlank',
              title: label('Список пуст', '清单为空'),
              message: label(
                'Добавьте товары из каталога, чтобы отправить заявку на выкуп.',
                '从商品目录添加商品后，即可提交代购申请。',
              ),
            ),
            const SizedBox(height: 17),
            FilledButton(
              style: procurementFilled(context),
              onPressed: _openCatalog,
              child: Text(label('Перейти в каталог', '前往商品目录')),
            ),
          ],
          if (list != null)
            for (final item in list.items) ...[
              const SizedBox(height: 17),
              Dismissible(
                key: ValueKey(item.id),
                direction: _sending || _updating.contains(item.id)
                    ? DismissDirection.none
                    : DismissDirection.endToStart,
                confirmDismiss: (_) async {
                  await _confirmDelete(list.id, item);
                  return false;
                },
                background: Container(
                  padding: const EdgeInsetsDirectional.only(end: 16),
                  alignment: AlignmentDirectional.centerEnd,
                  decoration: BoxDecoration(
                    color: cargoProfileDangerFill(context),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    Icons.delete_outline,
                    color: cargoProfileDanger(context),
                  ),
                ),
                child: ShopPurchaseItem(
                  item: item,
                  onOpen: () => context.push(
                    Uri(
                      path: '/shop/item/${item.externalItemId}',
                      queryParameters: {'provider': item.provider},
                    ).toString(),
                  ),
                  quantityControls: _QuantityControls(
                    quantity: item.quantity,
                    onChange: _sending || _updating.contains(item.id)
                        ? null
                        : (value) =>
                              _changeItem(list.id, item.id, quantity: value),
                  ),
                  menu: PopupMenuButton<String>(
                    tooltip: label('Действия с товаром', '商品操作'),
                    enabled: !_sending && !_updating.contains(item.id),
                    color: design.surface,
                    icon: CargoIcon(
                      'procurementMore',
                      width: 19,
                      height: 19,
                      color: design.ink,
                    ),
                    onSelected: (_) => _confirmDelete(list.id, item),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          label('Удалить', '删除'),
                          style: design.text(
                            14,
                            FontWeight.w700,
                            color: cargoProfileDanger(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          if (hasItems) ...[
            const SizedBox(height: 17),
            CargoProfileCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 5,
                    children: [
                      Text(
                        label('Комментарий к заявке', '申请备注'),
                        style: design.text(13, FontWeight.w700, lineHeight: 17),
                      ),
                      Semantics(
                        label: label('Комментарий к заявке', '申请备注'),
                        child: TextField(
                          controller: _note,
                          readOnly: _sending,
                          minLines: 1,
                          maxLines: 4,
                          style: design.text(
                            15,
                            FontWeight.w700,
                            lineHeight: 20,
                          ),
                          decoration: appInputDecoration(
                            context,
                            hintText: label('Пожелания, уточнения…', '补充说明…'),
                            hintStyle: design.text(
                              15,
                              FontWeight.w600,
                              color: design.secondary,
                            ),
                            fillColor: design.surface,
                            borderColor: design.border,
                            radius: 11,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  void _openCatalog() {
    final requests = ref.read(otcommerceCatalogOpenRequestProvider.notifier);
    context.go('/shop');
    WidgetsBinding.instance.addPostFrameCallback((_) => requests.open());
  }

  Future<void> _confirmDelete(int listId, PurchaseItem item) async {
    final choice = await confirmProcurementAction(
      context,
      title: tr(context, ru: 'Удалить товар?', zh: '删除商品？'),
      message: tr(
        context,
        ru: '«${item.title}» будет удалён из списка.',
        en: '${item.title} will be removed from the list.',
        be: '«${item.title}» будзе выдалены з спісу.',
        zh: '将从清单删除「${item.title}」。',
      ),
      confirmLabel: tr(context, ru: 'Удалить', zh: '删除'),
      danger: true,
    );
    if (mounted && choice) await _changeItem(listId, item.id);
  }

  Future<void> _changeItem(int listId, int itemId, {int? quantity}) async {
    if ((quantity != null && quantity < 1) ||
        _sending ||
        _updating.contains(itemId)) {
      return;
    }
    setState(() => _updating.add(itemId));
    try {
      final api = ref.read(apiClientProvider);
      final path = '/shop/purchase-lists/$listId/items/$itemId';
      if (quantity == null) {
        await api.delete(path);
      } else {
        await api.patch(path, data: {'quantity': quantity});
      }
      if (mounted) await _refresh();
    } catch (error) {
      if (!mounted) return;
      AppToast.showFromSnackBar(
        context,
        SnackBar(
          content: Text(ErrorUtils.getErrorInfo(error).getMessage(context)),
        ),
      );
      await _refresh();
    } finally {
      if (mounted) setState(() => _updating.remove(itemId));
    }
  }

  Future<void> _submit(int listId) async {
    if (_sending || _updating.isNotEmpty || _outcomeUnknown) return;
    setState(() => _sending = true);
    try {
      final note = _note.text.trim();
      await ref
          .read(apiClientProvider)
          .post(
            '/shop/purchase-lists/$listId/submit',
            data: note.isNotEmpty ? {'note': note} : {},
          );
      if (mounted) _showSuccess();
    } catch (_) {
      if (mounted) await _checkSubmission(listId);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _recoverSubmission(int listId) async {
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await _checkSubmission(listId);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _checkSubmission(int listId) async {
    PurchaseList? result;
    try {
      result = await ref.refresh(purchaseListDetailProvider(listId).future);
    } catch (_) {
      // A failed read leaves the outcome unknown.
    }
    if (!mounted) return;
    if (result != null &&
        const {
          'submitted',
          'processing',
          'completed',
        }.contains(result.status)) {
      _showSuccess();
      return;
    }
    setState(() {
      _sendFailed = true;
      _failedListId = listId;
      _outcomeUnknown = result?.isDraft != true;
    });
  }

  void _showSuccess() {
    ref.invalidate(activePurchaseListProvider);
    ref.invalidate(purchaseListsProvider);
    _note.clear();
    setState(() {
      _sent = true;
      _sendFailed = false;
      _failedListId = null;
      _outcomeUnknown = false;
    });
  }
}

class _SubmitBar extends StatelessWidget {
  const _SubmitBar({required this.list, required this.sending, this.onSubmit});

  final PurchaseList list;
  final bool sending;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final summary = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 3,
      children: [
        Text(
          tr(
            context,
            ru: '${list.totalItems} шт.',
            be: '${list.totalItems} шт.',
            en: '${list.totalItems} pcs',
            zh: '${list.totalItems} 件',
          ),
          style: design.text(
            12,
            FontWeight.w700,
            color: design.secondary,
            lineHeight: 16,
          ),
        ),
        Text(
          shopPurchaseTotal(context, list),
          style: design.text(20, FontWeight.w800, lineHeight: 24),
        ),
      ],
    );
    final style = design
        .filled(height: 42, radius: 10)
        .copyWith(
          textStyle: WidgetStatePropertyAll(
            design.text(13, FontWeight.w800, lineHeight: 18),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(186, 42)),
        );
    final button = FilledButton.icon(
      style: style,
      onPressed: onSubmit,
      icon: CargoIcon(
        'procurementSend',
        width: 17,
        height: 17,
        color: onSubmit == null ? design.secondary : design.onAccent,
      ),
      label: Text(
        sending
            ? tr(context, ru: 'Отправляем…', zh: '正在提交…')
            : tr(context, ru: 'Отправить менеджеру', zh: '提交给客服'),
        textAlign: TextAlign.center,
      ),
    );
    return CargoProfileCard(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: LayoutBuilder(
            builder: (context, constraints) =>
                constraints.maxWidth < 260 ||
                    MediaQuery.textScalerOf(context).scale(13) > 18
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [summary, button],
                  )
                : Row(
                    spacing: 8,
                    children: [
                      Expanded(child: summary),
                      button,
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

class _QuantityControls extends StatelessWidget {
  const _QuantityControls({required this.quantity, this.onChange});
  final int quantity;
  final ValueChanged<int>? onChange;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    Widget action(IconData icon, String text, int amount) => IconButton(
      iconSize: 15,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 30, minHeight: 36),
      tooltip: text,
      onPressed: onChange == null || amount < 1
          ? null
          : () => onChange!(amount),
      icon: Icon(icon),
      color: design.ink,
    );
    return Container(
      constraints: const BoxConstraints(minWidth: 99),
      decoration: design.box(color: design.inset, radius: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          action(
            Icons.remove,
            tr(context, ru: 'Уменьшить количество', zh: '减少数量'),
            quantity - 1,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              '$quantity',
              style: design.text(14, FontWeight.w800, lineHeight: 20),
            ),
          ),
          action(
            Icons.add,
            tr(context, ru: 'Увеличить количество', zh: '增加数量'),
            quantity + 1,
          ),
        ],
      ),
    );
  }
}
