import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_theme_mode_provider.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'profile_appearance_segments.dart';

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
    final segments = [
      (ThemeMode.light, tr(context, ru: 'День', zh: '浅色')),
      (ThemeMode.dark, tr(context, ru: 'Ночь', zh: '深色')),
      (ThemeMode.system, tr(context, ru: 'Авто', zh: '自动')),
    ];
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(title, style: design.text(15, FontWeight.w800, lineHeight: 19)),
          if (AppInterfaceStyle.isBubble(context))
            ProfileAppearanceSegments<ThemeMode>(
              label: title,
              segments: segments,
              selected: mode,
              onSelected: _saving ? null : _select,
            )
          else
            Semantics(
              container: true,
              label: title,
              child: SegmentedButton<ThemeMode>(
                segments: [
                  for (final (value, label) in segments)
                    ButtonSegment(value: value, label: Text(label)),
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
