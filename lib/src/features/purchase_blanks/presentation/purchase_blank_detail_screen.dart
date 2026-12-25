import 'dart:typed_data';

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
import '../data/blank_item_save_session.dart';
import '../data/purchase_blank_model.dart';
import '../data/purchase_blanks_provider.dart';
import 'procurement_ui.dart';
import 'widgets/blank_item_card.dart';
import 'widgets/blank_item_form.dart';
import 'widgets/blank_status_badge.dart';

class PurchaseBlankDetailScreen extends ConsumerStatefulWidget {
  const PurchaseBlankDetailScreen({super.key, required this.blankId});

  final int blankId;

  @override
  ConsumerState<PurchaseBlankDetailScreen> createState() =>
      _PurchaseBlankDetailScreenState();
}

class _PurchaseBlankDetailScreenState
    extends ConsumerState<PurchaseBlankDetailScreen> {
  final _scroll = ScrollController();
  BlankItemSaveSession? _addSaveSession;
  final _editSaveSessions = <int, BlankItemSaveSession>{};
  bool _busy = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<PurchaseBlank?> _reload() async {
    final provider = purchaseBlankDetailProvider(widget.blankId);
    ref.invalidate(provider);
    try {
      return await ref.read(provider.future);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(purchaseBlankDetailProvider(widget.blankId));
    final blank = state.value;
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    final number = '№${widget.blankId}';
    return HelpPageList(
      controller: _scroll,
      onRefresh: _reload,
      children: [
        ProcurementHeader(
          blank == null
              ? label('Бланк выкупа', '代购表单')
              : tr(
                  context,
                  ru: 'Бланк $number',
                  zh: '表单 $number',
                  en: 'Form $number',
                  be: 'Бланк $number',
                ),
          fallback: '/purchase-blanks',
        ),
        const SizedBox(height: 17),
        if (blank == null && state.isLoading && !state.hasError)
          AppSkeleton(
            kind: SkeletonKind.detail,
            label: label('Загружаем бланк', '正在加载表单'),
          )
        else if (blank == null) ...[
          HelpStateCard(
            icon: 'procurementBlank',
            title: state.hasError
                ? label('Не удалось загрузить бланк', '无法加载表单')
                : label('Бланк не найден', '未找到表单'),
            message: state.hasError
                ? label('Проверьте подключение к интернету.', '请检查网络连接。')
                : label(
                    'Откройте список и выберите другой бланк.',
                    '请返回列表并选择其他表单。',
                  ),
            onRetry: state.hasError ? _reload : null,
          ),
          if (!state.hasError) ...[
            const SizedBox(height: 17),
            FilledButton(
              style: procurementFilled(context),
              onPressed: () {
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/purchase-blanks');
                }
              },
              child: Text(label('К бланкам', '返回表单列表')),
            ),
          ],
        ] else ...[
          CargoProfileCard(
            radius: 16,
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
                      child: Text(
                        tr(
                          context,
                          ru: 'Создан ${procurementDate(context, blank.createdAt)}',
                          en: '${procurementDate(context, blank.createdAt)} created',
                          be: 'Створаны ${procurementDate(context, blank.createdAt)}',
                          zh: '创建于 ${procurementDate(context, blank.createdAt)}',
                        ),
                        style: design.text(18, FontWeight.w800, lineHeight: 23),
                      ),
                    ),
                    BlankStatusBadge(status: blank.status, compact: true),
                  ],
                ),
              ),
            ],
          ),
          if (blank.status == PurchaseBlankStatus.submitted ||
              blank.status == PurchaseBlankStatus.inProgress) ...[
            const SizedBox(height: 17),
            CargoProfileCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Text(
                        blank.status == PurchaseBlankStatus.submitted
                            ? label('Бланк у менеджера', '表单已提交给客服')
                            : label('Выкуп в работе', '正在代购'),
                        style: design.text(15, FontWeight.w700, lineHeight: 20),
                      ),
                      Text(
                        blank.status == PurchaseBlankStatus.submitted
                            ? label(
                                'После проверки появятся комиссия, доставка и итоговая сумма.',
                                '核实后会显示佣金、运费及总金额。',
                              )
                            : label(
                                'Менеджер проверяет цены и наличие у продавца.',
                                '客服正在核实价格和库存。',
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
          ],
          if (blank.status == PurchaseBlankStatus.completed ||
              (blank.status != PurchaseBlankStatus.newBlank &&
                  blank.totalAmountCny != null)) ...[
            const SizedBox(height: 17),
            _BlankTotals(blank: blank, draft: false),
          ],
          if (blank.employeeComment case final comment?
              when comment.trim().isNotEmpty) ...[
            const SizedBox(height: 17),
            HelpStateCard(
              icon: 'helpChat',
              title: label('Комментарий менеджера', '客服备注'),
              message: comment,
            ),
          ],
          const SizedBox(height: 17),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  label('Товары', '商品'),
                  style: design.text(19, FontWeight.w800, lineHeight: 24),
                ),
              ),
              if (blank.status.isEditableByClient && blank.items.isNotEmpty)
                TrainingTarget(
                  id: 'purchase.item.add',
                  child: OutlinedButton.icon(
                    style: procurementOutline(
                      context,
                      height: 42,
                      radius: 10,
                      size: 13,
                    ),
                    onPressed: _busy ? null : () => _openItemForm(blank),
                    icon: CargoIcon(
                      'procurementPlus',
                      width: 17,
                      height: 17,
                      color: design.ink,
                    ),
                    label: Text(label('Добавить', '添加')),
                  ),
                ),
            ],
          ),
          if (blank.items.isEmpty) ...[
            const SizedBox(height: 17),
            HelpStateCard(
              icon: 'helpBox',
              title: label('Товаров пока нет', '暂无商品'),
              message: blank.status.isEditableByClient
                  ? label(
                      'Добавьте ссылку, количество и цену товара.',
                      '请添加商品链接、数量和价格。',
                    )
                  : null,
            ),
            if (blank.status.isEditableByClient) ...[
              const SizedBox(height: 17),
              TrainingTarget(
                id: 'purchase.item.add.empty',
                child: FilledButton.icon(
                  style: procurementFilled(context),
                  onPressed: _busy ? null : () => _openItemForm(blank),
                  icon: CargoIcon(
                    'procurementPlus',
                    width: 18,
                    height: 18,
                    color: design.onAccent,
                  ),
                  label: Text(label('Добавить товар', '添加商品')),
                ),
              ),
            ],
          ],
          for (final item in blank.items) ...[
            const SizedBox(height: 17),
            BlankItemCard(
              item: item,
              isEditable: blank.status.isEditableByClient,
              cancelled: blank.status == PurchaseBlankStatus.cancelled,
              onEdit: _busy ? null : () => _openItemForm(blank, item),
              onDelete: _busy ? null : () => _deleteItem(blank, item),
            ),
          ],
          if (blank.status.isEditableByClient && blank.items.isNotEmpty) ...[
            const SizedBox(height: 17),
            _BlankTotals(blank: blank, draft: true),
            const SizedBox(height: 17),
            TrainingTarget(
              id: 'purchase.submit',
              child: FilledButton.icon(
                style: procurementFilled(context),
                onPressed: _busy
                    ? null
                    : () => _changeStatus(blank, submit: true),
                icon: CargoIcon(
                  "procurementSend",
                  width: 18,
                  height: 18,
                  color: design.onAccent,
                ),
                label: Text(label('Отправить бланк', '提交表单')),
              ),
            ),
          ],
          if (blank.status.isCancellableByClient) ...[
            const SizedBox(height: 17),
            OutlinedButton(
              style: procurementOutline(context),
              onPressed: _busy
                  ? null
                  : () => _changeStatus(blank, submit: false),
              child: Text(label('Отменить бланк', '取消表单')),
            ),
          ],
          for (final track
              in blank.items
                  .map((item) => item.trackNumber?.trim())
                  .whereType<String>()
                  .where((code) => code.isNotEmpty)
                  .toSet()) ...[
            const SizedBox(height: 17),
            CargoProfileCard(
              children: [
                CargoProfileRow(
                  title: label('Трек по Китаю', '中国境内运单'),
                  subtitle: track,
                  icon: 'procurementDelivery',
                  onTap: () => context.push(
                    Uri(
                      path: '/tracks',
                      queryParameters: {'trackCode': track, 'view': 'singles'},
                    ).toString(),
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }

  Future<void> _openItemForm(
    PurchaseBlank blank, [
    PurchaseBlankItem? item,
  ]) async {
    if (_busy) return;
    if (item == null) _addSaveSession = BlankItemSaveSession();
    await showCargoProfileSheet<void>(
      context,
      (sheetContext) => BlankItemForm(
        inSheet: true,
        existingItem: item,
        onCancel: () => Navigator.of(sheetContext).pop(),
        onSave:
            ({
              required productName,
              required productUrl,
              characteristics,
              required quantity,
              required unitPrice,
              newPhotos,
              newPhotoNames,
            }) async {
              if (item == null) {
                await _addItem(
                  blank.id,
                  productName: productName,
                  productUrl: productUrl,
                  characteristics: characteristics,
                  quantity: quantity,
                  unitPrice: unitPrice,
                  newPhotos: newPhotos,
                  newPhotoNames: newPhotoNames,
                );
              } else {
                await _updateItem(
                  blank.id,
                  item.id,
                  productName: productName,
                  productUrl: productUrl,
                  characteristics: characteristics,
                  quantity: quantity,
                  unitPrice: unitPrice,
                  newPhotos: newPhotos,
                  newPhotoNames: newPhotoNames,
                );
              }
              if (sheetContext.mounted) Navigator.of(sheetContext).pop();
            },
      ),
    );
    if (!mounted) return;
    _addSaveSession = null;
    if (item != null) _editSaveSessions.remove(item.id);
    await _reload();
  }

  Future<void> _addItem(
    int blankId, {
    required String productName,
    required String productUrl,
    String? characteristics,
    required int quantity,
    required double unitPrice,
    List<Uint8List>? newPhotos,
    List<String>? newPhotoNames,
  }) async {
    final notifier = ref.read(purchaseBlanksProvider.notifier);
    final session = _addSaveSession ??= BlankItemSaveSession();
    await session.save(
      saveItem: (savedId) async {
        final item = savedId == null
            ? await notifier.addItem(
                blankId,
                productName: productName,
                productUrl: productUrl,
                characteristics: characteristics,
                quantity: quantity,
                unitPrice: unitPrice,
              )
            : await notifier.updateItem(
                blankId,
                savedId,
                productName: productName,
                productUrl: productUrl,
                characteristics: characteristics,
                quantity: quantity,
                unitPrice: unitPrice,
              );
        return item?.id;
      },
      photos: newPhotos ?? const [],
      uploadPhoto: (itemId, bytes, index) => notifier.uploadItemPhoto(
        blankId,
        itemId,
        bytes.toList(),
        newPhotoNames?[index] ?? 'photo_$index.jpg',
      ),
    );
  }

  Future<void> _updateItem(
    int blankId,
    int itemId, {
    required String productName,
    required String productUrl,
    String? characteristics,
    required int quantity,
    required double unitPrice,
    List<Uint8List>? newPhotos,
    List<String>? newPhotoNames,
  }) async {
    final notifier = ref.read(purchaseBlanksProvider.notifier);
    final session = _editSaveSessions.putIfAbsent(
      itemId,
      () => BlankItemSaveSession(savedItemId: itemId),
    );
    await session.save(
      saveItem: (_) async => (await notifier.updateItem(
        blankId,
        itemId,
        productName: productName,
        productUrl: productUrl,
        characteristics: characteristics,
        quantity: quantity,
        unitPrice: unitPrice,
      ))?.id,
      photos: newPhotos ?? const [],
      uploadPhoto: (savedId, bytes, index) => notifier.uploadItemPhoto(
        blankId,
        savedId,
        bytes.toList(),
        newPhotoNames?[index] ?? 'photo_$index.jpg',
      ),
    );
  }

  Future<void> _deleteItem(PurchaseBlank blank, PurchaseBlankItem item) async {
    final confirmed = await confirmProcurementAction(
      context,
      title: tr(context, ru: 'Удалить товар?', zh: '删除商品？'),
      message: tr(
        context,
        ru: '«${item.productName}» будет удалён из бланка.',
        en: '${item.productName} will be removed from the form.',
        be: '«${item.productName}Выдаліць з бланка.',
        zh: '将从表单删除「${item.productName}」。',
      ),
      confirmLabel: tr(context, ru: 'Удалить', zh: '删除'),
      danger: true,
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    try {
      final success = await ref
          .read(purchaseBlanksProvider.notifier)
          .deleteItem(blank.id, item.id);
      if (!mounted) return;
      final refreshed = await _reload();
      if (!mounted) return;
      if (!success &&
          (refreshed == null ||
              refreshed.items.any((entry) => entry.id == item.id))) {
        _notify(
          tr(
            context,
            ru: 'Не удалось подтвердить удаление товара.',
            zh: '无法确认商品已删除。',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeStatus(
    PurchaseBlank blank, {
    required bool submit,
  }) async {
    final confirmed = await confirmProcurementAction(
      context,
      title: submit
          ? tr(context, ru: 'Отправить бланк?', zh: '提交表单？')
          : tr(context, ru: 'Отменить бланк?', zh: '取消表单？'),
      message: submit
          ? tr(
              context,
              ru: 'Менеджер проверит позиции (${blank.itemsCount}). Комиссия и доставка появятся в бланке после проверки.',
              en: 'The manager will check the positions (${blank.itemsCount}) and the delivery will appear on the form after the check.',
              be: 'Менеджэр праверыць пазіцыі (${blank.itemsCount}). Камісія і дастаўка з\'явяцца ў бланку пасля праверкі.',
              zh: '客服将核实 ${blank.itemsCount} 项商品。核实后会显示佣金和运费。',
            )
          : tr(
              context,
              ru: 'Бланк останется в истории со статусом «Отменён».',
              zh: '表单将保留在历史记录中，状态为「已取消」。',
            ),
      confirmLabel: submit
          ? tr(context, ru: 'Отправить', zh: '提交')
          : tr(context, ru: 'Отменить бланк', zh: '取消表单'),
      danger: !submit,
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    try {
      final notifier = ref.read(purchaseBlanksProvider.notifier);
      final success = await (submit
          ? notifier.submitBlank(blank.id)
          : notifier.cancelBlank(blank.id));
      if (!mounted) return;
      final refreshed = await _reload();
      if (!mounted) return;
      final status = refreshed?.status;
      final applied =
          success ||
          (submit
              ? status == PurchaseBlankStatus.submitted ||
                    status == PurchaseBlankStatus.inProgress ||
                    status == PurchaseBlankStatus.completed
              : status == PurchaseBlankStatus.cancelled);
      _notify(
        applied
            ? submit
                  ? tr(context, ru: 'Бланк отправлен', zh: '表单已提交')
                  : tr(context, ru: 'Бланк отменён', zh: '表单已取消')
            : tr(
                context,
                ru: 'Не удалось подтвердить изменение. Проверьте статус бланка.',
                zh: '无法确认操作结果，请查看表单状态。',
              ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notify(String message) =>
      AppToast.showFromSnackBar(context, SnackBar(content: Text(message)));
}

class _BlankTotals extends StatelessWidget {
  const _BlankTotals({required this.blank, required this.draft});

  final PurchaseBlank blank;
  final bool draft;

  @override
  Widget build(BuildContext context) {
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    String rubles(double? value) => value == null
        ? '—'
        : '${procurementAmount(context, value, symbol: '')} ₽';
    final commissioned = blank.items.where((item) => item.commission != null);
    final shipping = blank.items.where(
      (item) => item.chinaShippingCostYuan != null,
    );
    final quantity = blank.items.fold(0, (sum, item) => sum + item.quantity);
    final rows = draft
        ? [
            (label('Позиций', '商品种类'), '${blank.itemsCount}'),
            (
              label('Всего товаров', '商品总数'),
              tr(
                context,
                ru: '$quantity шт.',
                zh: '$quantity 件',
                en: '$quantity pcs',
                be: '$quantity шт.',
              ),
            ),
          ]
        : [
            (
              label('Стоимость товаров', '商品金额'),
              procurementAmount(context, blank.clientTotalCny),
            ),
            (
              label('Комиссия за выкуп', '代购佣金'),
              commissioned.isNotEmpty
                  ? procurementAmount(
                      context,
                      commissioned.fold<double>(
                        0.0,
                        (sum, item) => sum + item.commission!,
                      ),
                    )
                  : blank.commissionPercent != null
                  ? '${procurementAmount(context, blank.commissionPercent, symbol: '')}%'
                  : '—',
            ),
            (
              label('Доставка по Китаю', '中国境内运费'),
              procurementAmount(
                context,
                shipping.isEmpty
                    ? null
                    : shipping.fold<double>(
                        0.0,
                        (sum, item) => sum + item.chinaShippingCostYuan!,
                      ),
              ),
            ),
            (label('Итого в рублях', '卢布总额'), rubles(blank.totalAmountRub)),
            ('USD/CNY', procurementAmount(context, blank.usdToCny)),
            ('USD/RUB', rubles(blank.usdToRub)),
          ];
    return ProcurementBalance(
      title: draft
          ? label('Стоимость товаров', '商品金额')
          : label('Итого к оплате', '应付总额'),
      amount: procurementAmount(
        context,
        draft ? blank.clientTotalCny : blank.totalAmountCny,
      ),
      rows: rows,
      note: draft
          ? label(
              'Менеджер уточнит комиссию и доставку по Китаю.',
              '客服将核实佣金和中国境内运费。',
            )
          : null,
    );
  }
}
