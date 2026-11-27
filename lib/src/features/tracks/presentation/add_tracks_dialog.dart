import '../../add_tracks/presentation/add_track_error.dart';
import '../../../core/services/analytics_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/persistence/shared_preferences_provider.dart';
import '../../auth/data/auth_provider.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/sheet_handle.dart';
import '../../../core/ui/unsaved_changes_guard.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../add_tracks/data/add_tracks_repository.dart';
import '../../add_tracks/data/track_tracking_check_repository.dart';
import '../../add_tracks/domain/add_tracks_result.dart';
import '../data/tracks_provider.dart';
import '../../training/presentation/training_target.dart';
import 'widgets/track_sheet_surface.dart';

/// Модальное окно для добавления треков
Future<void> showAddTracksDialog(BuildContext context, WidgetRef ref) async {
  AnalyticsService.trackFunnel(WorkflowAction.trackAdd, WorkflowStage.viewed);
  return showCargoTrackSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => _AddTracksDialog(),
  );
}

class _AddTracksDialog extends ConsumerStatefulWidget {
  @override
  ConsumerState<_AddTracksDialog> createState() => _AddTracksDialogState();
}

class _AddTracksDialogState extends ConsumerState<_AddTracksDialog> {
  final _ctrl = TextEditingController();
  final List<_UnconfirmedTrackDraft> _reviewDrafts = [];
  AddTracksResult? _result;
  String? _error;
  bool _submitting = false;
  int _addedTotal = 0;
  SharedPreferences? _draftPrefs;
  String? _draftKey;
  String? _draftClientCode;
  int? _draftClientId;
  Timer? _draftTimer;
  bool _draftCompleted = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    _draftClientCode = ref.read(activeClientCodeProvider);
    _draftClientId = auth.clientId;
    if (auth.clientId != null && _draftClientCode != null) {
      _draftKey =
          'track_input_draft:${Uri.encodeComponent(auth.userDomain ?? '')}:${auth.clientId}:${Uri.encodeComponent(_draftClientCode!)}';
      try {
        _draftPrefs = ref.read(sharedPreferencesProvider);
        _ctrl.text = _draftPrefs?.getString(_draftKey!) ?? '';
      } catch (_) {
        /* Closing is still guarded when storage is unavailable. */
      }
    }
    _ctrl.addListener(_scheduleDraft);
  }

  void _scheduleDraft() {
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 300), _persistDraft);
  }

  void _persistDraft() {
    final key = _draftKey;
    final prefs = _draftPrefs;
    if (key == null || prefs == null) return;
    final text = _reviewDrafts.isNotEmpty
        ? _reviewTrackNumbers().join('\n')
        : _ctrl.text;
    final write = _draftCompleted || text.trim().isEmpty
        ? prefs.remove(key)
        : prefs.setString(key, text);
    unawaited(write.catchError((_) => false));
  }

  void _discardDraft() {
    _draftCompleted = true;
    _persistDraft();
  }

  final List<SkippedTrack> _skippedTotal = [];

  @override
  void dispose() {
    _draftTimer?.cancel();
    _persistDraft();
    _ctrl.removeListener(_scheduleDraft);
    _ctrl.dispose();
    for (final draft in _reviewDrafts) {
      draft.controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!mounted) return;

    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode != _draftClientCode ||
        ref.read(authProvider).clientId != _draftClientId) {
      setState(
        () => _error = tr(
          context,
          ru: 'Аккаунт или код клиента изменился. Закройте форму и откройте её для нужного кода.',
          zh: '账号或客户代码已变更，请关闭表单并为正确的客户代码重新打开。',
        ),
      );
      return;
    }
    if (clientCode == null) {
      setState(() {
        _error = 'Выберите код клиента';
      });
      return;
    }

    final txt = _ctrl.text.trim();
    if (txt.isEmpty) {
      setState(() {
        _error = 'Введите трек-номера';
      });
      return;
    }

    final trackNumbers = _parseTrackNumbers(txt);
    if (trackNumbers.isEmpty) {
      setState(() => _error = 'Введите хотя бы один трек-номер');
      return;
    }

    _addedTotal = 0;
    _skippedTotal.clear();
    _result = null;
    await _checkAndAdd(clientCode, trackNumbers);
  }

  List<String> _parseTrackNumbers(String text) {
    return text
        .split(RegExp(r'[,\n;]'))
        .map((value) => value.trim().toUpperCase())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
  }

  List<String> _reviewTrackNumbers() {
    return _reviewDrafts
        .map((draft) => draft.controller.text.trim().toUpperCase())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<void> _checkAndAdd(
    String clientCode,
    List<String> trackNumbers,
  ) async {
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final checkResult = await ref
          .read(trackTrackingCheckRepositoryProvider)
          .check(clientCode: clientCode, trackCodes: trackNumbers);
      if (!mounted) return;

      final trackable = checkResult.items
          .where((item) => item.status == TrackTrackingStatus.trackable)
          .map((item) => item.code)
          .toList();
      final existing = checkResult.items.where(
        (item) => item.status == TrackTrackingStatus.existing,
      );
      final unconfirmed = checkResult.items.where(
        (item) => item.status == TrackTrackingStatus.unconfirmed,
      );

      for (final item in existing) {
        _skippedTotal.add(
          SkippedTrack(
            code: item.code,
            reason: tr(context, ru: 'Уже существует в базе', zh: '已存在于系统中'),
          ),
        );
      }

      if (trackable.isNotEmpty) {
        await _addTracks(clientCode, trackable);
        if (!mounted) return;
      }

      _replaceReviewDrafts(
        unconfirmed
            .map(
              (item) => _UnconfirmedTrackDraft(
                code: item.code,
                reason: item.reason ?? TrackTrackingReason.checkUnavailable,
              ),
            )
            .toList(),
      );

      setState(() {
        _submitting = false;
        _result = AddTracksResult(
          added: _addedTotal,
          skipped: List.unmodifiable(_skippedTotal),
        );
        if (_addedTotal > 0) _ctrl.clear();
      });

      if (_reviewDrafts.isEmpty) {
        await _closeAfterSuccess();
      }
    } catch (error, stackTrace) {
      _handleError(error, stackTrace);
    }
  }

  Future<void> _addTracks(String clientCode, List<String> trackNumbers) async {
    final result = await ref
        .read(addTracksRepositoryProvider)
        .addTracks(clientCode: clientCode, trackCodes: trackNumbers);
    _addedTotal += result.added;
    _skippedTotal.addAll(result.skipped);
    if (result.added > 0) {
      ref.invalidate(paginatedTracksProvider(clientCode));
    }
  }

  Future<void> _recheckReview() async {
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null) return;
    final trackNumbers = _reviewTrackNumbers();
    if (trackNumbers.isEmpty) {
      setState(
        () => _error = tr(
          context,
          ru: 'Оставьте хотя бы один трек-номер или закройте окно',
          zh: '请至少保留一个运单号，或关闭窗口',
        ),
      );
      return;
    }
    await _checkAndAdd(clientCode, trackNumbers);
  }

  Future<void> _confirmReview() async {
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null) return;
    final trackNumbers = _reviewTrackNumbers();
    if (trackNumbers.isEmpty) {
      setState(
        () => _error = tr(
          context,
          ru: 'Нет трек-номеров для добавления',
          zh: '没有可添加的运单号',
        ),
      );
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _addTracks(clientCode, trackNumbers);
      if (!mounted) return;
      _replaceReviewDrafts(const []);
      setState(() {
        _submitting = false;
        _result = AddTracksResult(
          added: _addedTotal,
          skipped: List.unmodifiable(_skippedTotal),
        );
      });
      await _closeAfterSuccess();
    } catch (error, stackTrace) {
      _handleError(error, stackTrace);
    }
  }

  void _replaceReviewDrafts(List<_UnconfirmedTrackDraft> drafts) {
    for (final draft in _reviewDrafts) {
      draft.controller.dispose();
    }
    _reviewDrafts
      ..clear()
      ..addAll(drafts);
    for (final draft in _reviewDrafts) {
      draft.controller.addListener(_scheduleDraft);
    }
    _scheduleDraft();
  }

  void _removeReviewDraft(int index) {
    setState(() {
      _reviewDrafts.removeAt(index).controller.dispose();
      _error = null;
    });
  }

  Future<void> _closeAfterSuccess() async {
    if (_addedTotal <= 0 || !mounted) return;
    _draftCompleted = true;
    _persistDraft();
    final route = ModalRoute.of(context);
    await Future.delayed(const Duration(milliseconds: 1500));
    if (mounted && route != null && route.isCurrent) {
      Navigator.of(context).pop();
    }
  }

  void _handleError(Object error, StackTrace stackTrace) {
    debugPrint('❌ Error adding tracks from dialog: $error');
    debugPrint('Stack trace: $stackTrace');
    if (!mounted) return;

    final errorMessage = trackErrorMessage(context, error);
    setState(() {
      _submitting = false;
      _error = errorMessage;
    });
    AppToast.showFromSnackBar(
      context,
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '${tr(context, ru: 'Ошибка', zh: '错误')}: $errorMessage',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.red.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    try {
      return ValueListenableBuilder<TextEditingValue>(
        valueListenable: _ctrl,
        builder: (_, value, _) => UnsavedChangesGuard(
          hasChanges: value.text.trim().isNotEmpty || _reviewDrafts.isNotEmpty,
          isBusy: _submitting,
          onDiscard: _discardDraft,
          child: _buildContent(context),
        ),
      );
    } catch (e, stackTrace) {
      debugPrint('❌ Error building AddTracksDialog: $e');
      debugPrint('Stack trace: $stackTrace');

      return Container(
        decoration: BoxDecoration(
          color: context.appSurface(Colors.white),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: Colors.red,
              size: 48,
            ),
            const SizedBox(height: 16),
            const Text(
              'Ошибка загрузки',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Произошла ошибка при загрузке формы добавления треков.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF666666), fontSize: 14),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Закрыть'),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildContent(BuildContext context) {
    final clientCode = ref.watch(activeClientCodeProvider);
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final bottomPadding = mediaQuery.padding.bottom;
    final design = CargoDesign(context);
    final reviewing = _reviewDrafts.isNotEmpty;
    final result = _result;

    return Container(
      constraints: BoxConstraints(maxHeight: mediaQuery.size.height * 0.9),
      color: design.surface,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: TrainingTarget(
              id: 'track.sheet.dismiss-handle',
              child: Tooltip(
                message: tr(context, ru: 'Закрыть', zh: '关闭'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _submitting
                      ? null
                      : () => Navigator.of(context).maybePop(),
                  child: SizedBox(
                    width: 42,
                    child: SheetHandle(color: design.border, bottom: 13),
                  ),
                ),
              ),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                bottomPadding > 22 ? bottomPadding : 22,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _AddTracksHeader(clientCode: clientCode),
                  const SizedBox(height: 12),
                  if (clientCode != null) ...[
                    if (!reviewing)
                      TrainingTarget(
                        id: 'tracks.add.form',
                        child: _AddTracksInputCard(
                          controller: _ctrl,
                          enabled: !_submitting,
                          onChanged: () {
                            if (_error != null || _result != null) {
                              setState(() {
                                _error = null;
                                _result = null;
                              });
                            }
                          },
                        ),
                      )
                    else ...[
                      if (_addedTotal > 0) ...[
                        _AddTracksReviewSuccess(count: _addedTotal),
                        const SizedBox(height: 12),
                      ],
                      _UnconfirmedTracksCard(
                        drafts: _reviewDrafts,
                        enabled: !_submitting,
                        onRemove: _removeReviewDraft,
                      ),
                    ],
                    if (result != null &&
                        (!reviewing || result.skipped.isNotEmpty)) ...[
                      const SizedBox(height: 12),
                      _AddTracksResultCard(
                        result: result,
                        skippedOnly: reviewing,
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      _AddTracksFeedbackCard(
                        icon: Icons.error_outline_rounded,
                        title: 'Не удалось добавить',
                        message: _error!,
                        color: Colors.redAccent,
                      ),
                    ],
                    const SizedBox(height: 12),
                    _AddTracksPrimaryButton(
                      loading: _submitting,
                      onTap:
                          _submitting ||
                              (!reviewing && _ctrl.text.trim().isEmpty)
                          ? null
                          : !reviewing
                          ? _submit
                          : _recheckReview,
                      label: !reviewing
                          ? tr(context, ru: 'Проверить и добавить', zh: '检查并添加')
                          : tr(context, ru: 'Проверить снова', zh: '重新检查'),
                      showRefresh: reviewing,
                    ),
                    if (reviewing) ...[
                      const SizedBox(height: 7),
                      _AddTracksSecondaryButton(
                        enabled: !_submitting,
                        onTap: _confirmReview,
                      ),
                    ],
                  ] else ...[
                    _AddTracksFeedbackCard(
                      icon: Icons.badge_outlined,
                      title: 'Код клиента не выбран',
                      message: 'Сначала выберите код клиента в верхнем меню.',
                      color: context.appSecondaryInk,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTracksHeader extends StatelessWidget {
  const _AddTracksHeader({required this.clientCode});
  final String? clientCode;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 45),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              tr(context, ru: 'Добавить треки', zh: '添加运单号'),
              style: design.text(24, FontWeight.w800, lineHeight: 29),
            ),
          ),
          if (clientCode case final code?)
            Container(
              constraints: const BoxConstraints(
                minWidth: 90,
                maxWidth: 140,
                minHeight: 43,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: design.box(color: design.inset, radius: 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(context, ru: 'Код клиента', zh: '客户代码'),
                    style: design.text(
                      11,
                      FontWeight.w600,
                      lineHeight: 14,
                      color: design.secondary,
                    ),
                  ),
                  Text(
                    code,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: design.text(15, FontWeight.w800, lineHeight: 18),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _AddTracksInputCard extends StatelessWidget {
  const _AddTracksInputCard({
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onChanged;

  Future<void> _paste(BuildContext context) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!context.mounted || !enabled) return;
    final value = data?.text?.trim();
    if (value == null || value.isEmpty) return;
    final existing = controller.text.trimRight();
    controller.text = existing.isEmpty ? value : '$existing\n$value';
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: design.inset,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6.5),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, ru: 'Трек-номера', zh: '运单号'),
                        style: design.text(17, FontWeight.w800, lineHeight: 21),
                      ),
                      Text(
                        tr(context, ru: 'До 50 номеров', zh: '最多 50 个'),
                        style: design.text(
                          12,
                          FontWeight.w600,
                          lineHeight: 16,
                          color: design.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: design.outline(radius: 10),
                  onPressed: enabled ? () => _paste(context) : null,
                  icon: CargoIcon(
                    'copy',
                    width: 16,
                    height: 16,
                    color: design.ink,
                  ),
                  label: Text(tr(context, ru: 'Вставить', zh: '粘贴')),
                ),
              ],
            ),
          ),
          CargoPerforation(
            background: design.surface,
            height: 10,
            lineInset: 12,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppOutlinedInputFrame(
                  radius: 12,
                  compact: false,
                  fillColor: design.surface,
                  borderColor: design.border,
                  focusedBorderColor: design.accent,
                  enabled: enabled,
                  builder: (context, focusNode) => TextField(
                    focusNode: focusNode,
                    controller: controller,
                    minLines: 2,
                    maxLines: 6,
                    enabled: enabled,
                    textCapitalization: TextCapitalization.characters,
                    style: design.text(15, FontWeight.w600, lineHeight: 20),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      hintText: tr(
                        context,
                        ru: 'Например, ABC123456789',
                        zh: '例如 ABC123456789',
                      ),
                      hintStyle: design.text(
                        15,
                        FontWeight.w600,
                        lineHeight: 20,
                        color: design.secondary,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 16.5,
                      ),
                    ),
                    onChanged: (_) => onChanged(),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    context,
                    ru: 'По одному в строке или через запятую',
                    zh: '每行一个，或用逗号分隔',
                  ),
                  style: design.text(
                    12,
                    FontWeight.w600,
                    lineHeight: 16,
                    color: design.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UnconfirmedTrackDraft {
  final TextEditingController controller;
  final TrackTrackingReason reason;

  _UnconfirmedTrackDraft({required String code, required this.reason})
    : controller = TextEditingController(text: code);
}

class _AddTracksReviewSuccess extends StatelessWidget {
  const _AddTracksReviewSuccess({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final ink = design.statusInk('delivered');
    return Container(
      constraints: const BoxConstraints(minHeight: 43),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: design.dark
            ? ink.withValues(alpha: 0.13)
            : const Color(0xFFDEF1E5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 10,
        children: [
          CargoIcon('trackReviewCheck', width: 21, height: 21, color: ink),
          Expanded(
            child: Text(
              tr(
                context,
                ru: Intl.plural(
                  count,
                  one: '$count трек добавлен',
                  few: '$count трека добавлены',
                  other: '$count треков добавлено',
                  locale: 'ru',
                ),
                zh: '已添加 $count 个运单',
              ),
              style: design.text(
                15,
                FontWeight.w800,
                lineHeight: 20,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnconfirmedTracksCard extends StatelessWidget {
  const _UnconfirmedTracksCard({
    required this.drafts,
    required this.enabled,
    required this.onRemove,
  });

  final List<_UnconfirmedTrackDraft> drafts;
  final bool enabled;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Material(
      color: design.inset,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: design.border),
      ),
      borderOnForeground: false,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(13, 10, 13, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  tr(
                    context,
                    ru: drafts.length == 1
                        ? 'Проверьте трек-номер'
                        : 'Проверьте трек-номера',
                    zh: '请检查运单号',
                  ),
                  style: design.text(17, FontWeight.w800, lineHeight: 22),
                ),
                Text(
                  tr(
                    context,
                    ru: 'Можно исправить номер прямо здесь.',
                    zh: '可在这里修改运单号。',
                  ),
                  style: design.text(
                    13,
                    FontWeight.w600,
                    lineHeight: 17,
                    color: design.secondary,
                  ),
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
          for (final (index, draft) in drafts.indexed)
            _UnconfirmedTrackField(
              key: ValueKey('unconfirmed-track-$index'),
              controller: draft.controller,
              reason: draft.reason,
              enabled: enabled,
              onRemove: () => onRemove(index),
            ),
        ],
      ),
    );
  }
}

class _UnconfirmedTrackField extends StatelessWidget {
  final TextEditingController controller;
  final TrackTrackingReason reason;
  final bool enabled;
  final VoidCallback onRemove;

  const _UnconfirmedTrackField({
    super.key,
    required this.controller,
    required this.reason,
    required this.enabled,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final reasonText = switch (reason) {
      TrackTrackingReason.noTrackingData => tr(
        context,
        ru: 'История доставки пока не найдена',
        zh: '暂未找到物流记录',
      ),
      TrackTrackingReason.carrierNotRecognized => tr(
        context,
        ru: 'Служба доставки не определена',
        zh: '无法识别承运商',
      ),
      TrackTrackingReason.checkUnavailable => tr(
        context,
        ru: 'Не удалось проверить сейчас',
        zh: '暂时无法检查',
      ),
      TrackTrackingReason.alreadyExists => tr(
        context,
        ru: 'Уже существует в базе',
        zh: '已存在于系统中',
      ),
    };

    final design = CargoDesign(context);
    final noticeInk = design.statusInk('return_requested');
    return Padding(
      padding: const EdgeInsets.fromLTRB(11, 8, 11, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: design.box(radius: 10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
              child: Row(
                spacing: 6,
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      enabled: enabled,
                      textCapitalization: TextCapitalization.characters,
                      style: design.text(15, FontWeight.w700, lineHeight: 20),
                      decoration: const InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 8),
                      ),
                    ),
                  ),
                  CargoIcon(
                    'trackReviewEdit',
                    width: 18,
                    height: 18,
                    color: design.secondary,
                  ),
                  IconButton(
                    tooltip: tr(context, ru: 'Убрать номер', zh: '移除运单号'),
                    onPressed: enabled ? onRemove : null,
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 44,
                    ),
                    icon: CargoIcon(
                      'trackDetailTrash',
                      width: 18,
                      height: 18,
                      color: design.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 5.5, 2, 5.5),
            child: Row(
              spacing: 5,
              children: [
                CargoIcon(
                  'trackReviewInfo',
                  width: 16,
                  height: 16,
                  color: noticeInk,
                ),
                Expanded(
                  child: Text(
                    reasonText,
                    style: design.text(
                      13,
                      FontWeight.w700,
                      lineHeight: 17,
                      color: noticeInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTracksResultCard extends StatelessWidget {
  final AddTracksResult result;
  final bool skippedOnly;

  const _AddTracksResultCard({required this.result, required this.skippedOnly});

  @override
  Widget build(BuildContext context) {
    final success = !skippedOnly && result.added > 0;
    final color = success ? const Color(0xFF27C47A) : Colors.orangeAccent;

    return _AddTracksFeedbackCard(
      icon: success ? Icons.check_circle_rounded : Icons.warning_rounded,
      title: skippedOnly
          ? tr(context, ru: 'Некоторые номера пропущены', zh: '已跳过部分运单')
          : success
          ? tr(
              context,
              ru: 'Добавлено: ${result.added}',
              zh: '已添加：${result.added}',
            )
          : tr(context, ru: 'Ничего не добавлено', zh: '未添加运单'),
      message: _message(context),
      color: color,
    );
  }

  String _message(BuildContext context) {
    if (result.skipped.isEmpty) {
      return tr(
        context,
        ru: 'Список треков обновится автоматически.',
        zh: '运单列表将自动刷新。',
      );
    }
    final skippedPreview = result.skipped
        .take(3)
        .map((item) => '${item.code}: ${skippedTrackReason(context, item)}')
        .join('\n');
    final tail = result.skipped.length > 3
        ? tr(
            context,
            ru: '\n... ещё ${result.skipped.length - 3}',
            zh: '\n…另有 ${result.skipped.length - 3} 条',
          )
        : '';
    final heading = tr(
      context,
      ru: 'Пропущено: ${result.skipped.length}',
      zh: '已跳过：${result.skipped.length}',
    );
    return '$heading\n$skippedPreview$tail';
  }
}

class _AddTracksFeedbackCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final Color color;

  const _AddTracksFeedbackCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = color.computeLuminance() > 0.58 ? context.appInk : color;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: textColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: textColor,
                    fontFamily: 'Gilroy',
                    fontSize: 14,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  message,
                  style: TextStyle(
                    color: context.appSecondaryInk,
                    fontFamily: 'Gilroy',
                    fontSize: 12.5,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddTracksPrimaryButton extends StatelessWidget {
  const _AddTracksPrimaryButton({
    required this.loading,
    required this.onTap,
    required this.label,
    this.showRefresh = false,
  });
  final bool loading;
  final VoidCallback? onTap;
  final String label;
  final bool showRefresh;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return FilledButton(
      onPressed: onTap,
      style: design
          .filled(radius: 13, height: 50)
          .copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? design.inset
                  : design.accent,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.disabled)
                  ? design.secondary
                  : design.onAccent,
            ),
            textStyle: WidgetStatePropertyAll(
              design.text(15, FontWeight.w800, lineHeight: 20),
            ),
          ),
      child: loading
          ? SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                color: design.secondary,
                strokeWidth: 2,
              ),
            )
          : showRefresh
          ? Row(
              spacing: 9,
              children: [
                const SizedBox(width: 19),
                Expanded(child: Text(label, textAlign: TextAlign.center)),
                CargoIcon(
                  'trackReviewRefresh',
                  width: 19,
                  height: 19,
                  color: design.onAccent,
                ),
              ],
            )
          : Text(label),
    );
  }
}

class _AddTracksSecondaryButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;

  const _AddTracksSecondaryButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return OutlinedButton(
      onPressed: enabled ? onTap : null,
      style: design
          .outline(radius: 13, height: 50)
          .copyWith(
            textStyle: WidgetStatePropertyAll(
              design.text(15, FontWeight.w800, lineHeight: 20),
            ),
          ),
      child: Text(tr(context, ru: 'Добавить без проверки', zh: '跳过检查并添加')),
    );
  }
}
