import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_interface_style.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import '../../profile/presentation/profile_appearance_segments.dart';

class InitialAppearancePicker extends ConsumerStatefulWidget {
  const InitialAppearancePicker({
    super.key,
    required this.initialStyle,
    required this.initialThemeMode,
    required this.onConfirm,
    this.allowKeepCurrent = false,
  });

  final AppInterfaceStyle initialStyle;
  final ThemeMode initialThemeMode;
  final bool allowKeepCurrent;
  final Future<bool> Function(AppInterfaceStyle style, ThemeMode themeMode)
  onConfirm;

  static ValueKey<String> styleKey(AppInterfaceStyle style) =>
      ValueKey('initial-appearance-style-${style.name}');

  static ValueKey<String> themeModeKey(ThemeMode mode) =>
      ValueKey('initial-appearance-mode-${mode.name}');

  static const confirmKey = ValueKey('initial-appearance-confirm');

  @override
  ConsumerState<InitialAppearancePicker> createState() =>
      _InitialAppearancePickerState();
}

class _InitialAppearancePickerState
    extends ConsumerState<InitialAppearancePicker> {
  late AppInterfaceStyle _style = widget.initialStyle;
  late ThemeMode _themeMode = widget.initialThemeMode;
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _confirm({bool keepCurrent = false}) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    var saved = false;
    try {
      saved = await widget.onConfirm(
        keepCurrent ? widget.initialStyle : _style,
        keepCurrent ? widget.initialThemeMode : _themeMode,
      );
    } catch (_) {
      // Keep both selections available to retry a failed write.
    }
    if (!mounted || saved) return;
    setState(() {
      _saving = false;
      _saveFailed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final brand = ref.watch(brandColorsProvider);
    final previewBrightness = switch (_themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => View.of(
        context,
      ).platformDispatcher.platformBrightness,
    };
    final previewTheme = previewBrightness == Brightness.dark
        ? AppTheme.darkWithColors(brand, style: _style)
        : AppTheme.lightWithColors(brand, style: _style);

    return PopScope(
      canPop: false,
      child: Theme(
        data: previewTheme,
        child: Builder(builder: _buildDialog),
      ),
    );
  }

  Widget _buildDialog(BuildContext context) {
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Оформление приложения', zh: '应用外观');
    final styleLabel = tr(context, ru: 'Стиль интерфейса', zh: '界面风格');
    final themeLabel = tr(context, ru: 'Тема оформления', zh: '显示主题');

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      constraints: const BoxConstraints(maxWidth: 408),
      backgroundColor: design.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: design.corners(16, 28)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 5,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: design.text(
                              24,
                              FontWeight.w800,
                              lineHeight: 29,
                            ),
                          ),
                        ),
                        Text(
                          tr(
                            context,
                            ru: 'Стиль и тему можно изменить в профиле.',
                            zh: '可随时在个人资料中更改风格和主题。',
                          ),
                          style: design.text(
                            14,
                            FontWeight.w600,
                            color: design.secondary,
                            lineHeight: 19,
                          ),
                        ),
                      ],
                    ),
                    _section(
                      design,
                      label: styleLabel,
                      control: ProfileAppearanceSegments<AppInterfaceStyle>(
                        label: styleLabel,
                        segments: [
                          (
                            AppInterfaceStyle.strict,
                            tr(context, ru: 'Строгий', zh: '简约'),
                          ),
                          (
                            AppInterfaceStyle.bubble,
                            tr(context, ru: 'Бабл', zh: '气泡'),
                          ),
                        ],
                        selected: _style,
                        segmentKey: InitialAppearancePicker.styleKey,
                        onSelected: _saving
                            ? null
                            : (style) => setState(() => _style = style),
                      ),
                    ),
                    _section(
                      design,
                      label: themeLabel,
                      control: ProfileAppearanceSegments<ThemeMode>(
                        label: themeLabel,
                        segments: [
                          (
                            ThemeMode.light,
                            tr(context, ru: 'Светлая', zh: '浅色'),
                          ),
                          (ThemeMode.dark, tr(context, ru: 'Тёмная', zh: '深色')),
                          (ThemeMode.system, tr(context, ru: 'Авто', zh: '自动')),
                        ],
                        selected: _themeMode,
                        segmentKey: InitialAppearancePicker.themeModeKey,
                        onSelected: _saving
                            ? null
                            : (mode) => setState(() => _themeMode = mode),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_saveFailed) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  tr(
                    context,
                    ru: 'Не удалось сохранить оформление. Попробуйте ещё раз.',
                    zh: '无法保存外观设置，请重试。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w700,
                    color: design.dangerInk,
                    lineHeight: 18,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: InitialAppearancePicker.confirmKey,
              onPressed: _saving ? null : _confirm,
              style: design.filled(),
              child: Text(
                _saving
                    ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                    : tr(context, ru: 'Продолжить', zh: '继续'),
                textAlign: TextAlign.center,
              ),
            ),
            if (widget.allowKeepCurrent)
              TextButton(
                onPressed: _saving ? null : () => _confirm(keepCurrent: true),
                child: Text(
                  tr(context, ru: 'Оставить как есть', zh: '保留当前设置'),
                  textAlign: TextAlign.center,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    CargoDesign design, {
    required String label,
    required Widget control,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(label, style: design.text(15, FontWeight.w800, lineHeight: 19)),
      control,
    ],
  );
}
