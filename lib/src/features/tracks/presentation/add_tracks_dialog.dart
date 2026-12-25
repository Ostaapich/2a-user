import '../../add_tracks/presentation/add_track_error.dart';
import '../../../core/services/analytics_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../domain/photo_report_options.dart';
import 'widgets/add_tracks_photo_flow.dart';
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
  final _confirmed = <String>{};
  final _unverified = <String>{};
  bool _ready = false;
  bool _choosingPhotos = false;
  bool _checkFailed = false;
  SharedPreferences? _draftPrefs;
  String? _draftKey;
  String? _draftClientCode;
  int? _draftClientId;
  String? _draftDomain;
  Timer? _draftTimer;
  bool _draftCompleted = false;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authProvider);
    _draftClientCode = ref.read(activeClientCodeProvider);
    _draftClientId = auth.clientId;
    _draftDomain = auth.userDomain;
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
    final text = _reviewDrafts.isNotEmpty || _ready
        ? {..._confirmed, ..._unverified, ..._reviewTrackNumbers()}.join('\n')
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

  final _skipped = <String, SkippedTrack>{};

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

  bool _sameAccount() {
    final auth = ref.read(authProvider);
    return auth.isLoggedIn &&
        ref.read(activeClientCodeProvider) == _draftClientCode &&
        auth.clientId == _draftClientId &&
        auth.userDomain == _draftDomain;
  }

  String _changedCodeMessage() => tr(
    context,
    ru: 'Аккаунт или код клиента изменился. Закройте форму и откройте её для нужного кода.',
    zh: '账号或客户代码已变更，请关闭表单并为正确的客户代码重新打开。',
  );

  Future<void> _submit() async {
    final code = _draftClientCode;
    if (!_sameAccount() || code == null) {
      setState(() => _error = _changedCodeMessage());
      return;
    }
    final trackNumbers = _parseTrackNumbers(_ctrl.text);
    if (trackNumbers.isEmpty || trackNumbers.length > 50) {
      setState(
        () => _error = tr(
          context,
          ru: 'Введите от 1 до 50 трек-номеров.',
          zh: '请输入 1 至 50 个运单号。',
        ),
      );
      return;
    }

    _confirmed.clear();
    _unverified.clear();
    _skipped.clear();
    _result = null;
    await _checkTracks(code, trackNumbers);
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

  Future<void> _checkTracks(String clientCode, List<String> numbers) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _checkFailed = false;
      _error = null;
    });
    try {
      final result = await ref
          .read(trackTrackingCheckRepositoryProvider)
          .check(clientCode: clientCode, trackCodes: numbers);
      if (!mounted) return;
      if (!_sameAccount()) {
        setState(() {
          _submitting = false;
          _error = _changedCodeMessage();
        });
        return;
      }
      final byNumber = {for (final item in result.items) item.code: item};
      final unresolved = <_UnconfirmedTrackDraft>[];
      for (final number in numbers) {
        final item = byNumber[number];
        switch (item?.status) {
          case TrackTrackingStatus.trackable:
            _confirmed.add(number);
          case TrackTrackingStatus.existing:
            _skipped[number] = SkippedTrack(
              code: number,
              reason: '',
              reasonCode: 'already_added',
            );
          case TrackTrackingStatus.unconfirmed:
          case null:
            unresolved.add(
              _UnconfirmedTrackDraft(
                code: number,
                reason: item?.reason ?? TrackTrackingReason.checkUnavailable,
              ),
            );
        }
      }
      _replaceReviewDrafts(unresolved);
      setState(() {
        _submitting = false;
        _ready = unresolved.isEmpty;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _checkFailed = true;
        _error = trackErrorMessage(context, error);
      });
    }
  }

  Future<void> _recheckReview() async {
    final code = _draftClientCode;
    if (!_sameAccount() || code == null) {
      setState(() => _error = _changedCodeMessage());
      return;
    }
    final numbers = _reviewTrackNumbers()
        .where(
          (number) =>
              !_confirmed.contains(number) && !_skipped.containsKey(number),
        )
        .toList(growable: false);
    if (numbers.isEmpty) {
      _continueUnchecked();
      return;
    }
    await _checkTracks(code, numbers);
  }

  void _continueUnchecked() {
    if (!_sameAccount()) {
      setState(() => _error = _changedCodeMessage());
      return;
    }
    final numbers = _reviewDrafts.isEmpty
        ? _parseTrackNumbers(_ctrl.text)
        : _reviewTrackNumbers();
    setState(() {
      _unverified.addAll(
        numbers.where(
          (number) =>
              !_confirmed.contains(number) && !_skipped.containsKey(number),
        ),
      );
      _checkFailed = false;
      _error = null;
      _ready = true;
    });
    _replaceReviewDrafts(const []);
  }

  List<String> get _readyNumbers => [..._confirmed, ..._unverified];

  void _backToInput() {
    _ctrl.text = {
      ..._readyNumbers,
      ..._reviewTrackNumbers(),
      ..._skipped.keys,
    }.join('\n');
    _replaceReviewDrafts(const []);
    setState(() {
      _ready = false;
      _checkFailed = false;
      _error = null;
    });
  }

  Future<void> _sendTracks({
    String? requestId,
    Map<String, PhotoReportSelection> reports = const {},
  }) async {
    if (_submitting) return;
    final code = _draftClientCode;
    if (!_sameAccount() || code == null) {
      if (requestId != null) throw StateError('Track owner changed');
      setState(() => _error = _changedCodeMessage());
      return;
    }
    final numbers = _readyNumbers;
    if (numbers.isEmpty) return;
    final repo = ref.read(addTracksRepositoryProvider);
    FocusScope.of(context).unfocus();
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = requestId == null
          ? await repo.addTracks(clientCode: code, trackCodes: numbers)
          : await (repo as AddTracksWithPhotosRepository).addWithPhotos(
              clientCode: code,
              trackCodes: numbers,
              requestId: requestId,
              reports: reports,
            );
      if (!mounted) return;
      if (!_sameAccount()) {
        setState(() => _error = _changedCodeMessage());
        return;
      }
      ref.invalidate(paginatedTracksProvider(code));
      ref.invalidate(tracksDigestProvider(code));
      ref.invalidate(tracksListProvider(TracksListParams(clientCode: code)));
      final skipped = {
        ..._skipped,
        for (final item in result.skipped) item.code: item,
      };
      final receipt = AddTracksResult(
        added: result.added,
        skipped: skipped.values.toList(growable: false),
        photoReportsCreated: result.photoReportsCreated,
        photoReportsSkipped: result.photoReportsSkipped,
      );
      if (requestId == null && receipt.added > 0) {
        _discardDraft();
        AppToast.showCargo(
          context,
          tr(
            context,
            ru: 'Добавлено треков: ${receipt.added}',
            en: 'Added track: ${receipt.added}',
            be: 'Паведамленні трэкаў: ${receipt.added}',
            zh: '已添加 ${receipt.added} 条运单',
          ),
          message: receipt.skipped.isEmpty
              ? null
              : tr(
                  context,
                  ru: 'Пропущено повторов: ${receipt.skipped.length}.',
                  en: 'Missed repetition: ${receipt.skipped.length}.',
                  be: 'Прапушчана паўтораў: ${receipt.skipped.length}.',
                  zh: '已跳过 ${receipt.skipped.length} 条重复运单。',
                ),
        );
        Navigator.of(context).pop();
      } else {
        _discardDraft();
        setState(() {
          _choosingPhotos = false;
          _result = receipt;
        });
      }
    } catch (error) {
      if (requestId != null) rethrow;
      if (mounted) setState(() => _error = trackErrorMessage(context, error));
    } finally {
      if (mounted) setState(() => _submitting = false);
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
      _ready = _reviewDrafts.isEmpty;
    });
    _scheduleDraft();
  }

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _ctrl,
        builder: (_, value, _) => UnsavedChangesGuard(
          hasChanges:
              !_draftCompleted &&
              (value.text.trim().isNotEmpty || _reviewDrafts.isNotEmpty),
          isBusy: _submitting,
          onDiscard: _discardDraft,
          child: _buildContent(context),
        ),
      );

  Widget _buildContent(BuildContext context) {
    final clientCode = ref.watch(activeClientCodeProvider);
    final auth = ref.watch(
      authProvider.select(
        (state) => (state.isLoggedIn, state.clientId, state.userDomain),
      ),
    );
    final changedAccount =
        !auth.$1 ||
        auth.$2 != _draftClientId ||
        auth.$3 != _draftDomain ||
        clientCode != _draftClientCode;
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
              key: ValueKey((
                changedAccount,
                _choosingPhotos,
                _ready,
                reviewing,
                result != null,
              )),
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
                  if (changedAccount)
                    _AddTracksFeedbackCard(
                      icon: Icons.badge_outlined,
                      title: tr(
                        context,
                        ru: 'Код клиента изменился',
                        zh: '客户代码已变更',
                      ),
                      message: _changedCodeMessage(),
                      color: design.secondary,
                    )
                  else if (_choosingPhotos)
                    AddTracksPhotoFlow(
                      trackNumbers: _readyNumbers,
                      loadOptions: () =>
                          (ref.read(addTracksRepositoryProvider)
                                  as AddTracksWithPhotosRepository)
                              .loadPhotoOptions(_draftClientCode!),
                      onBack: () => setState(() => _choosingPhotos = false),
                      onAddWithoutPhotos: () {
                        setState(() => _choosingPhotos = false);
                        _sendTracks();
                      },
                      onSubmit: (requestId, reports) =>
                          _sendTracks(requestId: requestId, reports: reports),
                    )
                  else ...[
                    AddTracksStepHeader(
                      title: result != null && result.added > 0
                          ? tr(context, ru: 'Треки добавлены', zh: '运单已添加')
                          : _ready && result == null && _readyNumbers.isNotEmpty
                          ? tr(context, ru: 'Треки готовы', zh: '运单已就绪')
                          : tr(context, ru: 'Добавить треки', zh: '添加运单号'),
                      subtitle:
                          _ready && result == null && _readyNumbers.isNotEmpty
                          ? _readySubtitle(context)
                          : tr(
                              context,
                              ru: 'Код клиента ${clientCode ?? '—'}',
                              en: 'Client code ${clientCode ?? '—'}',
                              be: 'Код кліента ${clientCode ?? '—'}',
                              zh: '客户代码 ${clientCode ?? '—'}',
                            ),
                    ),
                    const SizedBox(height: 12),
                    if (clientCode == null)
                      _AddTracksFeedbackCard(
                        icon: Icons.badge_outlined,
                        title: tr(
                          context,
                          ru: 'Код клиента не выбран',
                          zh: '尚未选择客户代码',
                        ),
                        message: tr(
                          context,
                          ru: 'Сначала выберите код клиента в верхнем меню.',
                          zh: '请在顶部菜单选择客户代码。',
                        ),
                        color: context.appSecondaryInk,
                      )
                    else if (result != null)
                      ..._buildResult(context, result)
                    else if (_ready)
                      ..._buildReady(context)
                    else ...[
                      if (reviewing)
                        _UnconfirmedTracksCard(
                          drafts: _reviewDrafts,
                          enabled: !_submitting,
                          onRemove: _removeReviewDraft,
                        )
                      else
                        TrainingTarget(
                          id: 'tracks.add.form',
                          child: _AddTracksInputCard(
                            controller: _ctrl,
                            enabled: !_submitting,
                            onChanged: () {
                              if (_error != null) {
                                setState(() {
                                  _error = null;
                                  _checkFailed = false;
                                });
                              }
                            },
                          ),
                        ),
                      if (_error case final description?) ...[
                        const SizedBox(height: 12),
                        _AddTracksFeedbackCard(
                          icon: Icons.error_outline_rounded,
                          title: tr(
                            context,
                            ru: 'Не удалось проверить треки',
                            zh: '无法检查运单',
                          ),
                          message: description,
                          color: design.dangerInk,
                        ),
                      ],
                      const SizedBox(height: 12),
                      _AddTracksPrimaryButton(
                        loading: _submitting,
                        onTap:
                            _submitting ||
                                (!reviewing && _ctrl.text.trim().isEmpty)
                            ? null
                            : reviewing
                            ? _recheckReview
                            : _submit,
                        label: _submitting
                            ? tr(context, ru: 'Проверяем треки', zh: '正在检查运单')
                            : reviewing
                            ? tr(context, ru: 'Проверить снова', zh: '重新检查')
                            : tr(context, ru: 'Проверить треки', zh: '检查运单'),
                        showRefresh: reviewing,
                      ),
                      if (reviewing || _checkFailed) ...[
                        const SizedBox(height: 7),
                        OutlinedButton(
                          style: design.outline(height: 46, radius: 12),
                          onPressed: _submitting ? null : _continueUnchecked,
                          child: Text(
                            tr(
                              context,
                              ru: 'Продолжить без проверки',
                              zh: '跳过检查继续',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _readySubtitle(BuildContext context) => _unverified.isEmpty
      ? tr(
          context,
          ru: 'Новых треков: ${_confirmed.length}',
          en: 'New parcels: ${_confirmed.length}',
          be: 'Новых трэкаў: ${_confirmed.length}',
          zh: '${_confirmed.length} 条新运单',
        )
      : tr(
          context,
          ru: '${_confirmed.length} подтверждены · ${_unverified.length} без проверки',
          en: '${_confirmed.length} confirmed · ${_unverified.length} without verification',
          be: '${_confirmed.length} пацверджаны · ${_unverified.length} без праверкі',
          zh: '${_confirmed.length} 条已验证 · ${_unverified.length} 条未验证',
        );

  List<Widget> _buildReady(BuildContext context) {
    final design = CargoDesign(context);
    final numbers = _readyNumbers;
    final canChoosePhotos =
        ref.watch(addTracksRepositoryProvider) is AddTracksWithPhotosRepository;
    return [
      if (numbers.isEmpty)
        _AddTracksResultCard(
          result: AddTracksResult(added: 0, skipped: _skipped.values.toList()),
        )
      else ...[
        for (final number in numbers)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              constraints: const BoxConstraints(minHeight: 40),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: design.box(color: design.inset, radius: 11),
              child: Row(
                spacing: 8,
                children: [
                  CargoIcon(
                    'trackReviewCheck',
                    width: 18,
                    height: 18,
                    color: _unverified.contains(number)
                        ? design.secondary
                        : design.statusInk('delivered'),
                  ),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(number, style: design.text(14, FontWeight.w800)),
                        if (_unverified.contains(number))
                          Text(
                            tr(context, ru: 'Без проверки', zh: '未验证'),
                            style: design.text(
                              12,
                              FontWeight.w600,
                              color: design.secondary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (_skipped.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              tr(
                context,
                ru: 'Уже есть в списке и будут пропущены: ${_skipped.length}.',
                en: 'Already listed and will be skipped: ${_skipped.length}.',
                be: 'Ужо ёсць у спісе і будуць прапушчаны: ${_skipped.length}.',
                zh: '${_skipped.length} 条已有运单将被跳过。',
              ),
              style: design.text(13, FontWeight.w600, color: design.secondary),
            ),
          ),
        if (_error case final description?)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              description,
              style: design.text(13, FontWeight.w700, color: design.dangerInk),
            ),
          ),
        _AddTracksPrimaryButton(
          loading: _submitting,
          onTap: _submitting ? null : () => _sendTracks(),
          label: tr(context, ru: 'Просто добавить', zh: '仅添加运单'),
        ),
        if (canChoosePhotos) ...[
          const SizedBox(height: 7),
          OutlinedButton(
            onPressed: _submitting
                ? null
                : () => setState(() => _choosingPhotos = true),
            style: design.outline(height: 46, radius: 12),
            child: Text(
              tr(context, ru: 'Добавить с фотоотчётом', zh: '添加运单和拍照报告'),
            ),
          ),
        ],
      ],
      TextButton(
        onPressed: _submitting ? null : _backToInput,
        child: Text(
          tr(context, ru: 'Назад', zh: '返回'),
          style: design.text(14, FontWeight.w800),
        ),
      ),
    ];
  }

  List<Widget> _buildResult(BuildContext context, AddTracksResult result) {
    final design = CargoDesign(context);
    return [
      _AddTracksResultCard(result: result),
      if (result.photoReportsCreated > 0) ...[
        const SizedBox(height: 10),
        Text(
          tr(
            context,
            ru: 'Запрошено фотоотчётов: ${result.photoReportsCreated}.',
            en: 'Photo reports requested: ${result.photoReportsCreated}.',
            be: 'Запытана фотасправаздач: ${result.photoReportsCreated}.',
            zh: '已请求 ${result.photoReportsCreated} 份报告。',
          ),
          style: design.text(
            14,
            FontWeight.w800,
            color: design.statusInk('delivered'),
          ),
        ),
      ],
      if (result.photoReportsSkipped.isNotEmpty) ...[
        const SizedBox(height: 10),
        _AddTracksFeedbackCard(
          icon: Icons.info_outline_rounded,
          title: tr(context, ru: 'Часть запросов не создана', zh: '部分报告未创建'),
          message: tr(
            context,
            ru: 'Новый фотоотчёт не создан. Проверьте запрос в карточке каждого трека — ${result.photoReportsSkipped.join(', ')}.',
            en: 'The new photo report has not been created. Check the request in each track card ${result.photoReportsSkipped.join(', ')}.',
            be: 'Новая фотасправаздача не створана. Праверце запыт у картцы кожнага трэка — ${result.photoReportsSkipped.join(', ')}.',
            zh: '以下运单未创建新报告，请在运单详情中核对申请。${result.photoReportsSkipped.join('、')}。',
          ),
          color: design.dangerInk,
        ),
      ],
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => Navigator.of(context).pop(),
        style: design.outline(height: 46, radius: 12),
        child: Text(tr(context, ru: 'Готово', zh: '完成')),
      ),
    ];
  }
}

class _AddTracksInputCard extends StatefulWidget {
  const _AddTracksInputCard({
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });
  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onChanged;

  @override
  State<_AddTracksInputCard> createState() => _AddTracksInputCardState();
}

class _AddTracksInputCardState extends State<_AddTracksInputCard> {
  Future<void> _paste() async {
    final ClipboardData? data;
    try {
      data = await Clipboard.getData(Clipboard.kTextPlain);
    } on PlatformException catch (error) {
      if (error.code != 'paste_fail') rethrow;
      if (!mounted || !widget.enabled) return;
      AppToast.showCargo(
        context,
        tr(
          context,
          ru: 'Не удалось прочитать буфер обмена. Вставьте номера в поле вручную.',
          zh: '无法读取剪贴板。请在输入框中手动粘贴运单号。',
        ),
        isError: true,
      );
      return;
    }
    if (!mounted || !widget.enabled) return;
    final value = data?.text?.trim();
    if (value == null || value.isEmpty) return;
    final controller = widget.controller;
    final existing = controller.text.trimRight();
    controller.text = existing.isEmpty ? value : '$existing\n$value';
    controller.selection = TextSelection.collapsed(
      offset: controller.text.length,
    );
    widget.onChanged();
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
                  onPressed: widget.enabled ? _paste : null,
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
                  enabled: widget.enabled,
                  builder: (context, focusNode) => TextField(
                    focusNode: focusNode,
                    controller: widget.controller,
                    minLines: 2,
                    maxLines: 6,
                    enabled: widget.enabled,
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
                    onChanged: (_) => widget.onChanged(),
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

  const _AddTracksResultCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final success = result.added > 0;
    final color = success ? const Color(0xFF27C47A) : Colors.orangeAccent;

    return _AddTracksFeedbackCard(
      icon: success ? Icons.check_circle_rounded : Icons.warning_rounded,
      title: success
          ? tr(
              context,
              ru: 'Добавлено: ${result.added}',
              en: 'Added: ${result.added}',
              be: 'Дададзена: ${result.added}',
              zh: '已添加：${result.added}',
            )
          : tr(context, ru: 'Все треки уже добавлены', zh: '运单均已存在'),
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
            en: '\n... ${result.skipped.length - 3} more',
            be: '\n... больш ${result.skipped.length - 3}',
            zh: '\n…另有 ${result.skipped.length - 3} 条',
          )
        : '';
    final heading = tr(
      context,
      ru: 'Пропущено: ${result.skipped.length}',
      en: 'Skipped: ${result.skipped.length}',
      be: 'Прапушчана: ${result.skipped.length}',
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
          .filled(radius: 12, height: 46)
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
