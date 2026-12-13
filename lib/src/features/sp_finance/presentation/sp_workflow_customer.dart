import 'package:flutter/material.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/cargo_profile_ui.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_repository.dart';
import 'sp_finance_ui.dart';
import 'sp_workflow_ui.dart';

Future<SpV2Customer?> showSpOrderCustomer(
  BuildContext context,
  SpV2Repository repository,
) => showSpFinanceModalSheet<SpV2Customer>(
  context: context,
  builder: (_) => _OrderCustomerPicker(repository),
);

Future<SpV2Customer?> showSpNewCustomer(
  BuildContext context,
  SpV2Repository repository,
) => showSpFinanceModalSheet<SpV2Customer>(
  context: context,
  builder: (_) => _NewCustomer(repository),
);

class _OrderCustomerPicker extends StatefulWidget {
  const _OrderCustomerPicker(this.repository);
  final SpV2Repository repository;

  @override
  State<_OrderCustomerPicker> createState() => _OrderCustomerPickerState();
}

class _OrderCustomerPickerState extends State<_OrderCustomerPicker> {
  final _query = TextEditingController();
  late Future<List<SpV2Customer>> _customers = widget.repository.getCustomers();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String t(String ru, String zh) => tr(context, ru: ru, zh: zh);
    return SpFinanceModalSurface(
      title: t('Выбрать клиента', '选择客户'),
      icon: Icons.person_outline,
      showCloseButton: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            AppSearchField(
              cargo: true,
              controller: _query,
              hintText: t('Имя или телефон', '姓名或电话'),
              onChanged: (_) => setState(() {}),
            ),
            FutureBuilder(
              future: _customers,
              builder: (context, state) {
                if (state.hasError) {
                  return CargoProfileCard(
                    children: [
                      SpWorkflowRow(
                        title: t('Не удалось загрузить клиентов', '无法加载客户'),
                        subtitle: t('Повторить', '重试'),
                        onTap: () => setState(
                          () => _customers = widget.repository.getCustomers(),
                        ),
                      ),
                    ],
                  );
                }
                if (!state.hasData) {
                  return const AppSkeleton(kind: SkeletonKind.row);
                }
                final query = _query.text.trim().toLowerCase();
                final digits = query.replaceAll(RegExp(r'\D'), '');
                final visible = state.data!.where((customer) {
                  return customer.fullName.toLowerCase().contains(query) ||
                      (digits.isNotEmpty &&
                          (customer.phone ?? '')
                              .replaceAll(RegExp(r'\D'), '')
                              .contains(digits));
                }).toList();
                if (visible.isEmpty) {
                  return Text(t('Клиенты не найдены', '找不到客户'));
                }
                return CargoProfileCard(
                  children: [
                    for (final (index, customer) in visible.indexed) ...[
                      if (index > 0) const CargoProfileDivider(),
                      SpWorkflowRow(
                        title: customer.fullName,
                        subtitle: customer.phone,
                        icon: 'menuProfile',
                        onTap: () => Navigator.of(context).pop(customer),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
      footer: SpWorkflowButton(
        t('Новый клиент', '新客户'),
        icon: 'sp22Plus',
        onPressed: () async {
          final customer = await showSpNewCustomer(context, widget.repository);
          if (context.mounted && customer != null) {
            Navigator.of(context).pop(customer);
          }
        },
      ),
    );
  }
}

class _NewCustomer extends StatefulWidget {
  const _NewCustomer(this.repository);
  final SpV2Repository repository;

  @override
  State<_NewCustomer> createState() => _NewCustomerState();
}

class _NewCustomerState extends State<_NewCustomer> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _note.dispose();
    super.dispose();
  }

  String _t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final customer = await widget.repository.createCustomer(
        fullName: _name.text.trim(),
        phone: _phone.text.trim(),
        comment: _note.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(customer);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = ErrorUtils.getErrorInfo(error).getMessage(context),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedFormGuard(
    controllers: [_name, _phone, _note],
    isBusy: _saving,
    child: SpFinanceModalSurface(
      title: _t('Новый клиент', '新客户'),
      icon: Icons.person_add_outlined,
      showCloseButton: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      body: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              ProcurementField(
                controller: _name,
                label: _t('Имя клиента', '客户姓名'),
                validator: (value) => value?.trim().isNotEmpty == true
                    ? null
                    : _t('Введите имя клиента', '请输入客户姓名'),
              ),
              ProcurementField(
                controller: _phone,
                label: _t('Телефон', '电话'),
                keyboardType: TextInputType.phone,
              ),
              ProcurementField(
                controller: _note,
                label: _t('Заметка', '备注'),
                maxLines: 2,
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      footer: SpWorkflowButton(
        _t('Сохранить клиента', '保存客户'),
        onPressed: _saving ? null : _save,
      ),
    ),
  );
}
