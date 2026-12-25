import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/app_language_service.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/utils/locale_text.dart';
import 'cargo_profile_ui.dart';

class ProfileLanguageSelector extends ConsumerStatefulWidget {
  const ProfileLanguageSelector({super.key});

  @override
  ConsumerState<ProfileLanguageSelector> createState() =>
      _ProfileLanguageSelectorState();
}

class _ProfileLanguageSelectorState
    extends ConsumerState<ProfileLanguageSelector> {
  bool _saving = false;

  // Keep each language recognizable even when the current one is unfamiliar.
  String _label(BuildContext context, AppLanguage language) =>
      switch (language) {
        AppLanguage.system => tr(
          context,
          ru: 'Как на устройстве',
          en: 'Use device language',
          be: 'Як на прыладзе',
          zh: '跟随系统',
        ),
        AppLanguage.ru => 'Русский',
        AppLanguage.be => 'Беларуская',
        AppLanguage.en => 'English',
        AppLanguage.zh => '中文',
      };

  String _title(BuildContext context) => tr(
    context,
    ru: 'Язык приложения',
    en: 'App language',
    be: 'Мова праграмы',
    zh: '应用语言',
  );

  Future<void> _choose() async {
    final current = ref.read(appLanguageProvider);
    final choice = await showCargoProfileSheet<AppLanguage>(context, (sheet) {
      final design = CargoDesign(sheet);
      return CargoProfileSheet(
        title: _title(sheet),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final language in AppLanguage.values)
              ListTile(
                selected: current == language,
                selectedColor: design.ink,
                selectedTileColor: design.muted,
                shape: RoundedRectangleBorder(
                  borderRadius: design.corners(12, 18),
                ),
                title: Text(
                  _label(sheet, language),
                  style: design.text(16, FontWeight.w600, lineHeight: 21),
                ),
                trailing: current == language
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.of(sheet).pop(language),
              ),
          ],
        ),
      );
    });
    if (!mounted || choice == null || choice == current) return;
    setState(() => _saving = true);
    final saved = await ref
        .read(appLanguageProvider.notifier)
        .setLanguage(choice);
    if (!mounted) return;
    setState(() => _saving = false);
    if (!saved) {
      AppToast.showCargo(
        context,
        tr(
          context,
          ru: 'Не удалось сохранить язык. Попробуйте ещё раз.',
          en: 'Could not save your language. Please try again.',
          be: 'Не ўдалося захаваць мову. Паспрабуйце яшчэ раз.',
          zh: '无法保存语言，请重试。',
        ),
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(appLanguageProvider);
    return CargoProfileRow(
      icon: 'helpTranslate',
      rasterizeIcons: true,
      title: _title(context),
      subtitle: _label(context, selected),
      onTap: _saving ? null : _choose,
    );
  }
}
