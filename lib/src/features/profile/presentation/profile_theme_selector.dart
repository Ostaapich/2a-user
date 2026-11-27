import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_theme_mode_provider.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';

class ProfileThemeSelector extends ConsumerStatefulWidget {
  const ProfileThemeSelector({super.key});

  @override
  ConsumerState<ProfileThemeSelector> createState() =>
      _ProfileThemeSelectorState();
}

class _ProfileThemeSelectorState extends ConsumerState<ProfileThemeSelector> {
  bool _saving = false;

  Future<void> _select(ThemeMode mode) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await ref.read(appThemeModeProvider.notifier).setMode(mode);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      AppToast.showFromSnackBar(
        context,
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'Не удалось сохранить тему. Попробуйте ещё раз.',
              zh: '无法保存主题，请重试。',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(appThemeModeProvider);
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Тема оформления', zh: '显示主题');
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(title, style: design.text(15, FontWeight.w800, lineHeight: 19)),
          Semantics(
            container: true,
            label: title,
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text(tr(context, ru: 'День', zh: '浅色')),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text(tr(context, ru: 'Ночь', zh: '深色')),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  label: Text(tr(context, ru: 'Авто', zh: '自动')),
                ),
              ],
              selected: {mode},
              showSelectedIcon: false,
              onSelectionChanged: _saving
                  ? null
                  : (value) => _select(value.single),
              style: design
                  .outline(radius: 10, height: 44)
                  .copyWith(
                    visualDensity: VisualDensity.standard,
                    side: WidgetStatePropertyAll(
                      BorderSide(color: design.border),
                    ),
                    foregroundColor: WidgetStatePropertyAll(design.ink),
                    backgroundColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? design.muted
                          : design.surface,
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
