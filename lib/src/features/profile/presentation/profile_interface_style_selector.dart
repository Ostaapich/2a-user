import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_interface_style_provider.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'profile_appearance_segments.dart';

class ProfileInterfaceStyleSelector extends ConsumerStatefulWidget {
  const ProfileInterfaceStyleSelector({super.key});

  @override
  ConsumerState<ProfileInterfaceStyleSelector> createState() =>
      _ProfileInterfaceStyleSelectorState();
}

class _ProfileInterfaceStyleSelectorState
    extends ConsumerState<ProfileInterfaceStyleSelector> {
  bool _saving = false;

  Future<void> _select(AppInterfaceStyle style) async {
    if (_saving || style == ref.read(appInterfaceStyleProvider)) return;
    setState(() => _saving = true);
    final saved = await ref
        .read(appInterfaceStyleProvider.notifier)
        .setStyle(style);
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved) return;
    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Text(
          tr(
            context,
            ru: 'Не удалось сохранить стиль интерфейса. Попробуйте ещё раз.',
            zh: '无法保存界面风格，请重试。',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(appInterfaceStyleProvider);
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Стиль интерфейса', zh: '界面风格');
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(title, style: design.text(15, FontWeight.w800, lineHeight: 19)),
          ProfileAppearanceSegments<AppInterfaceStyle>(
            label: title,
            segments: [
              (AppInterfaceStyle.strict, tr(context, ru: 'Строгий', zh: '简约')),
              (AppInterfaceStyle.bubble, tr(context, ru: 'Бабл', zh: '气泡')),
            ],
            selected: style,
            onSelected: _saving ? null : _select,
          ),
        ],
      ),
    );
  }
}
