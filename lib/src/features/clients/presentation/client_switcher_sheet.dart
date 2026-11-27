import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/app_toast.dart';
import '../../../core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../assemblies/data/assemblies_provider.dart';
import '../../invoices/data/invoices_provider.dart';
import '../../tracks/data/tracks_provider.dart';
import '../application/client_codes_controller.dart';

Future<void> showClientSwitcherSheet(
  BuildContext context, {
  bool useRootNavigator = false,
}) => showBlurredModalBottomSheet<void>(
  context: context,
  useRootNavigator: useRootNavigator,
  isScrollControlled: true,
  backgroundColor: CargoDesign(context).surface,
  barrierColor: const Color(0x5E14110F),
  backdropBlurSigma: 6,
  mobileBorderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
  builder: (_) => const ClientSwitcherSheet(),
);

class ClientSwitcherSheet extends ConsumerStatefulWidget {
  const ClientSwitcherSheet({super.key});

  @override
  ConsumerState<ClientSwitcherSheet> createState() =>
      _ClientSwitcherSheetState();
}

class _ClientSwitcherSheetState extends ConsumerState<ClientSwitcherSheet> {
  String? _selectingCode;

  Future<void> _selectCode(String code, bool selected) async {
    if (_selectingCode != null) return;
    if (selected) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _selectingCode = code);
    try {
      await ref.read(clientCodesControllerProvider.notifier).selectClient(code);
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        AppToast.show(
          context,
          ErrorUtils.getErrorInfo(error).getMessage(context),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _selectingCode = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(clientCodesControllerProvider);
    final design = CargoDesign(context);
    final safeBottom = MediaQuery.paddingOf(context).bottom;

    return Container(
      width: double.infinity,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * .82,
      ),
      decoration: BoxDecoration(
        color: design.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(29)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const CargoSheetHandle(bottom: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              tr(context, ru: 'Коды клиента', zh: '客户代码'),
              style: design.text(25, FontWeight.w800, lineHeight: 32),
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 22 + safeBottom),
              child: state.when(
                loading: () => Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: CircularProgressIndicator(color: design.accent),
                  ),
                ),
                error: (error, _) {
                  final info = ErrorUtils.getErrorInfo(error);
                  return EmptyState(
                    icon: info.icon,
                    title: info.getTitle(context),
                    message: info.getMessage(context),
                    actionLabel: tr(context, ru: 'Повторить', zh: '重试'),
                    onAction: () =>
                        ref.invalidate(clientCodesControllerProvider),
                  );
                },
                data: (value) => value.codes.isEmpty
                    ? EmptyState(
                        icon: Icons.badge_outlined,
                        title: tr(
                          context,
                          ru: 'Коды клиента пока не найдены',
                          zh: '暂无客户代码',
                        ),
                        message: tr(
                          context,
                          ru: 'После привязки кода он появится в этом списке.',
                          zh: '关联的客户代码会出现在此列表中。',
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, code) in value.codes.indexed) ...[
                            if (index > 0) const SizedBox(height: 9),
                            _ClientCodeOptionCard(
                              code: code,
                              selected: code == value.activeCode,
                              loading: _selectingCode == code,
                              onTap: _selectingCode != null
                                  ? null
                                  : () => _selectCode(
                                      code,
                                      code == value.activeCode,
                                    ),
                            ),
                          ],
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientCodeOptionCard extends ConsumerWidget {
  const _ClientCodeOptionCard({
    required this.code,
    required this.selected,
    required this.loading,
    required this.onTap,
  });
  final String code;
  final bool selected;
  final bool loading;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final design = CargoDesign(context);
    final stats = [
      (
        tr(context, ru: 'Треки', zh: '运单'),
        ref.watch(tracksCountProvider(code)),
      ),
      (
        tr(context, ru: 'Сборки', zh: '集运'),
        ref.watch(assembliesCountProvider(code)),
      ),
      (
        tr(context, ru: 'Счета', zh: '账单'),
        ref.watch(invoicesCountProvider(code)),
      ),
    ];
    final radius = BorderRadius.circular(16);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? (design.palette?.inset ??
                  (design.dark ? const Color(0xFF2D2A25) : design.inset))
            : design.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? design.accent : design.border),
        ),
        clipBehavior: Clip.antiAlias,
        borderOnForeground: false,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                constraints: const BoxConstraints(minHeight: 54),
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        code,
                        style: design.text(23, FontWeight.w800, lineHeight: 28),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (loading)
                      const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else if (selected) ...[
                      Text(
                        tr(context, ru: 'Активен', zh: '当前'),
                        style: design.text(13, FontWeight.w700, lineHeight: 17),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: design.surface,
                          border: Border.all(color: design.border),
                        ),
                        child: Center(
                          child: CargoIcon(
                            'clientCodeCheck',
                            width: 16,
                            color: design.ink,
                          ),
                        ),
                      ),
                    ] else
                      CargoIcon(
                        'clientCodeNext',
                        width: 22,
                        color: design.secondary,
                      ),
                  ],
                ),
              ),
              CargoPerforation(
                background: design.surface,
                height: 10,
                lineInset: 12,
                strokeWidth: 1,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (index, stat) in stats.indexed) ...[
                        if (index > 0)
                          VerticalDivider(
                            width: 1,
                            indent: 3.5,
                            endIndent: 3.5,
                            color: design.border,
                          ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                stat.$1,
                                textAlign: TextAlign.center,
                                style: design.text(
                                  12,
                                  FontWeight.w600,
                                  color: design.dark
                                      ? const Color(0xFFCFC7BB)
                                      : design.secondary,
                                  lineHeight: 15,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                stat.$2.when(
                                  data: NumberFormat.decimalPattern().format,
                                  error: (_, _) => '—',
                                  loading: () => '…',
                                ),
                                textAlign: TextAlign.center,
                                style: design.text(
                                  17,
                                  FontWeight.w800,
                                  lineHeight: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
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
