import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/locale_text.dart';
import '../data/sp_organizer_provider.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import 'sp_finance_ui.dart';
import 'sp_procurement_widgets.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/ui/cargo_design.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';

class SpOrganizerParticipantAddButton extends ConsumerWidget {
  const SpOrganizerParticipantAddButton({super.key, required this.purchaseId});

  final int purchaseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    return Tooltip(
      message: tr(context, ru: 'Добавить участника', zh: '添加参与者'),
      child: OutlinedButton.icon(
        key: const ValueKey('sp-add-participant'),
        style: procurementOutline(context, height: 42, radius: 10, size: 13),
        onPressed: () async {
          final saved = await showSpFinanceModalSheet<bool>(
            context: context,
            builder: (context) =>
                _ParticipantPickerSheet(purchaseId: purchaseId),
          );
          if (!context.mounted || saved != true) return;
          ref.invalidate(spOrganizerParticipantsProvider(purchaseId));
          ref.invalidate(spV2PurchaseDetailProvider(purchaseId));
        },
        icon: CargoIcon(
          'procurementPlus',
          color: design.ink,
          width: 17,
          height: 17,
        ),
        label: Text(tr(context, ru: 'Добавить', zh: '添加')),
      ),
    );
  }
}

class _ParticipantPickerSheet extends ConsumerStatefulWidget {
  final int purchaseId;

  const _ParticipantPickerSheet({required this.purchaseId});

  @override
  ConsumerState<_ParticipantPickerSheet> createState() =>
      _ParticipantPickerSheetState();
}

class _ParticipantPickerSheetState
    extends ConsumerState<_ParticipantPickerSheet> {
  int? _savingCustomerId;
  bool _savingSelf = false;

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _comment = TextEditingController();
  bool _savingNew = false;
  bool _createOutcomeUnknown = false;
  int? _createdCustomerId;
  String? _error;

  bool get _busy => _savingSelf || _savingCustomerId != null || _savingNew;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    String label(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return UnsavedFormGuard(
      controllers: [_name, _phone, _comment],
      isBusy: _busy,
      child: CargoProfileSheet(
        title: label('Добавить участника', '添加参与者'),
        footer: ProcurementActions(
          cancelLabel: label('Отмена', '取消'),
          confirmLabel: _busy
              ? label('Сохраняем…', '正在保存…')
              : label('Сохранить', '保存'),
          onCancel: _busy ? null : () => Navigator.of(context).maybePop(),
          onConfirm: _busy || _createOutcomeUnknown ? null : _saveNewCustomer,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            SpProcurementField(controller: _name, title: label('Имя', '姓名')),
            SpProcurementField(
              controller: _phone,
              title: label('Телефон', '电话'),
              keyboardType: TextInputType.phone,
            ),
            SpProcurementField(
              controller: _comment,
              title: label('Комментарий', '备注'),
              hint: label('Необязательно', '选填'),
              maxLines: 3,
            ),
            if (_error case final message?)
              Text(
                message,
                style: design.text(
                  13,
                  FontWeight.w700,
                  color: cargoProfileDanger(context),
                ),
              ),
            CargoProfileCard(
              children: [
                SpSettingRow(
                  title: label('Выбрать из справочника', '从客户目录选择'),
                  onTap: _busy ? null : _chooseExisting,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseExisting() async {
    final customers = await ref.read(spV2CustomersProvider.future).catchError((
      Object error,
    ) {
      if (mounted) {
        setState(
          () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
        );
      }
      return <SpV2Customer>[];
    });
    if (!mounted) return;
    final result = await showSpChoice<SpV2Customer?>(
      context,
      title: tr(context, ru: 'Участник из справочника', zh: '从客户目录选择'),
      options: [
        (null, tr(context, ru: 'Я', zh: '我')),
        for (final customer in customers)
          (
            customer,
            '${customer.fullName} · ${_customerSubtitle(context, customer)}',
          ),
      ],
      selected: null,
    );
    if (!mounted || result == null) return;
    final customer = result.$1;
    if (customer == null) {
      await _saveSelf();
    } else {
      await _saveCustomer(customer);
    }
  }

  Future<void> _saveNewCustomer() async {
    if (_busy || _createOutcomeUnknown) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(
        () =>
            _error = tr(context, ru: 'Укажите имя участника.', zh: '请输入参与者姓名。'),
      );
      return;
    }
    final phone = _phone.text.trim();
    final comment = _comment.text.trim();
    setState(() {
      _savingNew = true;
      _error = null;
    });
    try {
      final id =
          _createdCustomerId ??
          (await ref
                  .read(spV2RepositoryProvider)
                  .createCustomer(
                    fullName: name,
                    phone: phone.isEmpty ? null : phone,
                    comment: comment.isEmpty ? null : comment,
                  ))
              .id;
      if (!mounted) return;
      _createdCustomerId = id;
      ref.invalidate(spV2CustomersProvider);
      await _save(customerId: id);
    } catch (error) {
      if (!mounted) return;
      ref.invalidate(spV2CustomersProvider);
      setState(() {
        final rejected =
            error is DioException &&
            const {
              400,
              401,
              403,
              404,
              422,
            }.contains(error.response?.statusCode);
        _createOutcomeUnknown = !rejected;
        _error = rejected
            ? ErrorUtils.getErrorInfo(error).getMessage(context)
            : tr(
                context,
                ru: 'Не удалось подтвердить создание клиента. Проверьте справочник перед добавлением.',
                zh: '无法确认客户是否已创建，请先查看客户目录。',
              );
      });
    } finally {
      if (mounted) setState(() => _savingNew = false);
    }
  }

  String _customerSubtitle(BuildContext context, SpV2Customer customer) {
    final details = [
      customer.phone,
      customer.city,
    ].whereType<String>().where((value) => value.isNotEmpty).toList();
    return details.isEmpty
        ? tr(context, ru: 'Клиент организатора', zh: '团长客户')
        : details.join(' · ');
  }

  Future<void> _saveSelf() async {
    if (_savingSelf || _savingCustomerId != null) return;
    setState(() => _savingSelf = true);
    await _save(self: true);
  }

  Future<void> _saveCustomer(SpV2Customer customer) async {
    if (_savingSelf || _savingCustomerId != null) return;
    setState(() => _savingCustomerId = customer.id);
    await _save(customerId: customer.id);
  }

  Future<void> _save({int? customerId, bool self = false}) async {
    try {
      await ref
          .read(spOrganizerRepositoryProvider)
          .saveParticipant(
            widget.purchaseId,
            customerId: customerId,
            self: self,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingCustomerId = null;
        _savingSelf = false;
        _error = ErrorUtils.getErrorInfo(error).getMessage(context);
      });
    }
  }
}
