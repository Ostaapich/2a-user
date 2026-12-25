import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../../purchase_blanks/presentation/procurement_ui.dart';
import '../../tracks/data/tracks_provider.dart';
import '../data/sp_organizer_provider.dart';
import '../data/sp_organizer_track_import_models.dart';
import '../data/sp_v2_models.dart';
import '../data/sp_v2_provider.dart';
import 'sp_finance_ui.dart';

Future<bool?> showSpOrganizerTrackImportSheet({
  required BuildContext context,
  required int purchaseId,
  SpV2Customer? initialCustomer,
  bool initiallyForOrganizer = false,
}) {
  assert(initialCustomer == null || !initiallyForOrganizer);
  return showSpFinanceModalSheet<bool>(
    context: context,
    builder: (context) => _SpOrganizerTrackImportSheet(
      purchaseId: purchaseId,
      initialCustomer: initialCustomer,
      initiallyForOrganizer: initiallyForOrganizer,
    ),
  );
}

class _SpOrganizerTrackImportSheet extends ConsumerStatefulWidget {
  final int purchaseId;
  final SpV2Customer? initialCustomer;
  final bool initiallyForOrganizer;

  const _SpOrganizerTrackImportSheet({
    required this.purchaseId,
    this.initialCustomer,
    required this.initiallyForOrganizer,
  });

  @override
  ConsumerState<_SpOrganizerTrackImportSheet> createState() =>
      _SpOrganizerTrackImportSheetState();
}

class _SpOrganizerTrackImportSheetState
    extends ConsumerState<_SpOrganizerTrackImportSheet> {
  static const _selfRecipient = 0;
  static const _maxTracks = 50;

  final _searchController = TextEditingController();
  final _selectedTrackIds = <int>{};
  Timer? _searchDebounce;
  List<SpOrganizerTrackImportCandidate> _candidates = const [];
  List<SpOrganizerTrackImportClientCode> _availableCodes = const [];
  SpOrganizerTrackImportClientCode? _clientCode;
  int? _recipient;
  int? _pendingCodeId;
  int _page = 1;
  int _loadRevision = 0;
  bool _hasClientCodeScope = true;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _saving = false;
  Object? _loadError;
  Object? _actionError;

  @override
  void initState() {
    super.initState();
    _recipient = widget.initiallyForOrganizer
        ? _selfRecipient
        : widget.initialCustomer?.id;
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  bool _isLinkedToRecipient(SpOrganizerTrackImportCandidate candidate) =>
      _recipient == _selfRecipient
      ? candidate.linkedToSelf
      : candidate.isLinkedToCustomer(_recipient);

  bool get _hasRecipient =>
      _recipient != null &&
      (_recipient == _selfRecipient ||
          _recipient == widget.initialCustomer?.id ||
          (ref
                  .read(spV2CustomersProvider)
                  .value
                  ?.any((customer) => customer.id == _recipient) ??
              false));

  String _text(String ru, String zh) => tr(context, ru: ru, zh: zh);

  @override
  Widget build(BuildContext context) {
    final selectingCode = _hasClientCodeScope && _clientCode == null;
    final confirmEnabled =
        !_saving &&
        !_loading &&
        _loadError == null &&
        (selectingCode
            ? _pendingCodeId != null
            : _hasRecipient && _selectedTrackIds.isNotEmpty);

    return SpFinanceModalSurface(
      key: const ValueKey('track-import-modal'),
      icon: Icons.qr_code_2_rounded,
      title: _text('Добавить из трека', '从运单添加'),
      showCloseButton: false,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      subtitle: _text(
        'Выберите, кому принадлежат товары, и отметьте нужные треки.',
        '请选择商品归属人并勾选所需的运单。',
      ),
      maxHeightFactor: 0.92,
      keyboardAware: true,
      body: ListView(
        key: const ValueKey('track-import-list'),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.zero,
        children: [
          if (_clientCode != null)
            ..._trackPicker()
          else if (_loadError case final error?)
            _loadFailure(error)
          else if (_loading)
            _loadingIndicator()
          else if (selectingCode)
            ..._codePicker()
          else
            _TrackImportNotice(
              icon: Icons.info_outline_rounded,
              message: _text(
                'Не удалось проверить код закупки. Попробуйте загрузить треки ещё раз.',
                '无法确认采购代码，请重新加载运单。',
              ),
              actionLabel: _text('Повторить', '重试'),
              onAction: _load,
            ),
        ],
      ),
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 9,
        children: [
          if (_actionError case final error?)
            _TrackImportNotice(
              icon: Icons.error_outline_rounded,
              message: _actionMessage(error),
            ),
          ProcurementActions(
            confirmKey: const ValueKey('track-import-submit'),
            cancelLabel: _text('Отмена', '取消'),
            confirmLabel: _confirmLabel(selectingCode),
            onCancel: _saving ? null : () => Navigator.of(context).maybePop(),
            onConfirm: confirmEnabled
                ? (selectingCode ? _saveCode : _saveItems)
                : null,
          ),
        ],
      ),
    );
  }

  String _confirmLabel(bool selectingCode) {
    if (_saving) return _text('Сохраняем…', '正在保存…');
    if (selectingCode) return _text('Сохранить код', '保存代码');
    final count = _selectedTrackIds.length;
    return count > 0
        ? tr(
            context,
            ru: 'Добавить ($count)',
            en: 'Add ($count)',
            be: 'Дадаць ($count)',
            zh: '添加（$count）',
          )
        : _text('Добавить товары', '添加商品');
  }

  List<Widget> _codePicker() {
    if (_availableCodes.isEmpty) {
      return [
        _TrackImportNotice(
          icon: Icons.info_outline_rounded,
          message: _text(
            'У вас нет доступных кодов для этой закупки.',
            '您没有可用于此采购的客户代码。',
          ),
          actionLabel: _text('Повторить', '重试'),
          onAction: _load,
        ),
      ];
    }
    return [
      _TrackImportNotice(
        icon: Icons.qr_code_2_rounded,
        message: _text(
          'У этой закупки ещё нет кода. Укажите код, под которым вы её создали. После сохранения он будет использоваться при каждом импорте.',
          '此采购尚无客户代码。请选择创建采购时所用的代码。保存后，每次导入都会使用此代码。',
        ),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<int>(
        key: const ValueKey('track-import-code-selector'),
        initialValue: _pendingCodeId,
        isExpanded: true,
        decoration: SpFinanceUi.inputDecoration(
          context,
          labelText: _text('Код клиента', '客户代码'),
        ),
        items: [
          for (final code in _availableCodes)
            DropdownMenuItem(value: code.id, child: Text(code.code)),
        ],
        onChanged: _saving
            ? null
            : (value) => setState(() => _pendingCodeId = value),
      ),
    ];
  }

  List<Widget> _trackPicker() {
    final customers = ref.watch(spV2CustomersProvider);
    final initial = widget.initialCustomer;
    final loaded = customers.value ?? const [];
    final recipients =
        initial != null && !loaded.any((customer) => customer.id == initial.id)
        ? [initial, ...loaded]
        : loaded;
    final selected = _hasRecipient ? _recipient : null;
    return [
      _ImportStepTitle(
        number: '1',
        title: _text('Кому принадлежат товары', '商品归属人'),
        subtitle: _text(
          'Позиции появятся у выбранного участника.',
          '商品将显示在所选参与者的订单中。',
        ),
      ),
      const SizedBox(height: 9),
      DropdownButtonFormField<int>(
        key: const ValueKey('track-import-customer-selector'),
        initialValue: selected,
        isExpanded: true,
        decoration: SpFinanceUi.inputDecoration(
          context,
          labelText: _text('Участник закупки', '采购参与者'),
          prefixIcon: Icons.person_outline_rounded,
        ),
        items: [
          DropdownMenuItem(value: _selfRecipient, child: Text(_text('Я', '我'))),
          for (final customer in recipients)
            DropdownMenuItem(
              value: customer.id,
              child: Text(customer.fullName, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: _saving ? null : _changeRecipient,
      ),
      if (customers.isLoading && recipients.isEmpty)
        const AppSkeleton(kind: SkeletonKind.bar, height: 4),
      if (customers.hasError) ...[
        const SizedBox(height: 8),
        _TrackImportNotice(
          icon: Icons.error_outline_rounded,
          message: _text(
            'Не удалось загрузить участников закупки.',
            '无法加载采购参与者。',
          ),
          actionLabel: _text('Повторить', '重试'),
          onAction: () => ref.invalidate(spV2CustomersProvider),
        ),
      ],
      const SizedBox(height: 18),
      _ImportStepTitle(
        number: '2',
        title: _text('Выберите треки', '选择运单'),
        subtitle: tr(
          context,
          ru: 'Код закупки ${_clientCode!.code}. Показаны треки из сборок без подтверждения получения.',
          en: 'The purchase code ${_clientCode!.code}. The shipment parcels are shown without confirmation of receipt.',
          be: 'Код закупкі ${_clientCode!.code}. Паказаны трэкі з зборак без пацверджання атрымання.',
          zh: '采购代码 ${_clientCode!.code}。仅显示尚未确认收货的集运包裹中的运单。',
        ),
      ),
      const SizedBox(height: 9),
      AbsorbPointer(
        absorbing: _saving,
        child: AppSearchField(
          key: const ValueKey('track-import-search'),
          controller: _searchController,
          onChanged: _onSearchChanged,
          textInputAction: TextInputAction.search,
          hintText: _text('Трек-номер или название товара', '运单号或商品名称'),
        ),
      ),
      if (_selectedTrackIds.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _saving
                ? null
                : () => setState(() => _selectedTrackIds.clear()),
            child: Text(_text('Сбросить выбор', '清除选择')),
          ),
        ),
      const SizedBox(height: 12),
      if (_loading)
        _loadingIndicator()
      else if (_candidates.isEmpty)
        if (_loadError case final error?)
          _loadFailure(error)
        else
          _TrackImportNotice(
            icon: Icons.inventory_2_outlined,
            message: _searchController.text.trim().isEmpty
                ? _text(
                    'По этому коду нет треков из сборок без подтверждения получения.',
                    '此代码下没有尚未确认收货的集运包裹运单。',
                  )
                : _text(
                    'Треки не найдены. Попробуйте другой номер или название.',
                    '未找到运单，请尝试其他号码或名称。',
                  ),
          )
      else ...[
        for (final candidate in _candidates) ...[
          _TrackImportCandidateTile(
            key: ValueKey('track-import-candidate-${candidate.id}'),
            candidate: candidate,
            selected: _selectedTrackIds.contains(candidate.id),
            linkedLabel: !_isLinkedToRecipient(candidate)
                ? null
                : _recipient == _selfRecipient
                ? _text('Уже у меня', '已在我的订单中')
                : _text('Уже у участника', '已在参与者订单中'),
            onTap:
                _saving || selected == null || _isLinkedToRecipient(candidate)
                ? null
                : () => _toggleTrack(candidate.id),
          ),
          const SizedBox(height: 9),
        ],
        if (_loadError case final error?) _loadFailure(error, append: true),
        if (_hasMore && _loadError == null)
          OutlinedButton.icon(
            onPressed: _loadingMore || _saving ? null : _loadMore,
            icon: _loadingMore
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.expand_more_rounded),
            label: Text(_text('Показать ещё', '查看更多')),
          ),
      ],
    ];
  }

  Widget _loadingIndicator() => const AppSkeleton(kind: SkeletonKind.row);

  Widget _loadFailure(Object error, {bool append = false}) =>
      _TrackImportNotice(
        icon: Icons.error_outline_rounded,
        message: ErrorUtils.getErrorInfo(error).getMessage(context),
        actionLabel: _text('Повторить', '重试'),
        onAction: append ? _loadMore : _load,
      );

  void _changeRecipient(int? value) {
    if (_recipient == value) return;
    setState(() {
      _recipient = value;
      _selectedTrackIds.clear();
      _actionError = null;
    });
  }

  void _toggleTrack(int id) {
    if (!_selectedTrackIds.contains(id) &&
        _selectedTrackIds.length >= _maxTracks) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              ru: 'За раз можно добавить до $_maxTracks треков.',
              en: 'You can add up to $_maxTracks parcels at a time.',
              be: 'За раз можна дадаць да $_maxTracks трэкаў.',
              zh: '每次最多添加 $_maxTracks 个运单。',
            ),
          ),
        ),
      );
      return;
    }
    setState(() {
      if (!_selectedTrackIds.remove(id)) _selectedTrackIds.add(id);
      _actionError = null;
    });
  }

  void _onSearchChanged(String _) {
    if (_saving) return;
    _searchDebounce?.cancel();
    ++_loadRevision;
    setState(() {
      _loading = true;
      _loadingMore = false;
      _loadError = null;
    });
    _searchDebounce = Timer(const Duration(milliseconds: 350), _load);
  }

  Future<void> _load({bool append = false}) async {
    final requestRevision = ++_loadRevision;
    final requestedQuery = _searchController.text.trim();
    final requestedPage = append ? _page + 1 : 1;
    setState(() {
      _loading = !append;
      _loadingMore = append;
      _loadError = null;
      if (!append) _candidates = const [];
    });
    try {
      final page = await ref
          .read(spOrganizerRepositoryProvider)
          .getTrackImportCandidates(
            purchaseId: widget.purchaseId,
            query: requestedQuery,
            page: requestedPage,
          );
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() {
        _hasClientCodeScope = page.hasClientCodeScope;
        _clientCode = page.clientCode;
        _availableCodes = page.availableClientCodes;
        if (!_availableCodes.any((code) => code.id == _pendingCodeId)) {
          _pendingCodeId = null;
        }
        _page = page.page;
        _hasMore = page.hasMore;
        _candidates = append
            ? _mergeTrackCandidates(_candidates, page.candidates)
            : page.candidates;
        for (final candidate in page.candidates) {
          if (_isLinkedToRecipient(candidate)) {
            _selectedTrackIds.remove(candidate.id);
          }
        }
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || requestRevision != _loadRevision) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _loadError = error;
      });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || _saving || !_hasMore) return;
    await _load(append: true);
  }

  Future<void> _saveCode() async {
    final codeId = _pendingCodeId;
    if (codeId == null || _saving) return;
    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      final code = await ref
          .read(spOrganizerRepositoryProvider)
          .setTrackImportClientCode(
            purchaseId: widget.purchaseId,
            clientCodeId: codeId,
          );
      if (!mounted) return;
      setState(() => _clientCode = code);
      await _load();
    } catch (error) {
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      if (_clientCode?.id != codeId) {
        setState(() => _actionError = error);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveItems() async {
    final recipient = _recipient;
    if (recipient == null ||
        !_hasRecipient ||
        _selectedTrackIds.isEmpty ||
        _saving ||
        _loading ||
        _loadError != null) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final trackIds = _selectedTrackIds.toList(growable: false);
    setState(() {
      _saving = true;
      _actionError = null;
    });
    try {
      await ref
          .read(spOrganizerRepositoryProvider)
          .importTrackItems(
            purchaseId: widget.purchaseId,
            trackIds: trackIds,
            customerId: recipient == _selfRecipient ? null : recipient,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _actionError = error;
      });
      if (_errorCode(error) == 'SP_TRACK_IMPORT_TRACK_UNAVAILABLE') {
        await _load();
      }
    }
  }

  String _actionMessage(Object error) => switch (_errorCode(error)) {
    'SP_TRACK_IMPORT_CLIENT_CODE_LOCKED' => _text(
      'Код закупки уже сохранён. Проверьте его перед добавлением.',
      '采购代码已保存，请在添加前核对。',
    ),
    'SP_TRACK_IMPORT_CLIENT_CODE_UNAVAILABLE' => _text(
      'Этот код больше недоступен. Выберите другой код.',
      '该代码已不可用，请选择其他代码。',
    ),
    'SP_TRACK_IMPORT_TRACK_UNAVAILABLE' => _text(
      'Один из выбранных треков уже недоступен. Сбросьте выбор и отметьте треки заново.',
      '所选运单中有一项已不可用，请清除选择并重新勾选。',
    ),
    _ => ErrorUtils.getErrorInfo(error).getMessage(context),
  };

  Object? _errorCode(Object error) {
    final data = error is DioException ? error.response?.data : null;
    return data is Map ? data['code'] : null;
  }
}

class _ImportStepTitle extends StatelessWidget {
  final String number;
  final String title;
  final String subtitle;

  const _ImportStepTitle({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: context.brandPrimary,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontFamily: 'Gilroy',
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: SpFinanceUi.bodyStyle(context)),
              const SizedBox(height: 2),
              Text(subtitle, style: SpFinanceUi.labelStyle(context)),
            ],
          ),
        ),
      ],
    );
  }
}

class _TrackImportCandidateTile extends ConsumerWidget {
  final SpOrganizerTrackImportCandidate candidate;
  final bool selected;
  final String? linkedLabel;
  final VoidCallback? onTap;

  const _TrackImportCandidateTile({
    super.key,
    required this.candidate,
    required this.selected,
    required this.linkedLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final photoUrl = candidate.primaryPhotoUrl;
    final statuses =
        ref.watch(trackStatusesProvider).asData?.value ?? const <TrackStatus>[];
    final metadata = statuses
        .where((s) => s.code == candidate.status)
        .firstOrNull;
    final statusText = metadata == null
        ? tr(context, ru: 'Статус уточняется', zh: '状态待更新')
        : isZh(context)
        ? metadata.nameZh ?? metadata.nameRu
        : metadata.nameRu;
    final alreadyLinked = linkedLabel != null;
    return Semantics(
      checked: selected || alreadyLinked,
      enabled: onTap != null,
      child: Material(
        color: selected
            ? context.brandPrimary.withValues(alpha: 0.08)
            : context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected
                    ? context.brandPrimary
                    : context.appBorder(const Color(0xFFE1E5ED)),
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SizedBox(
                    width: 66,
                    height: 66,
                    child: photoUrl == null
                        ? Container(
                            color: context.appInset(const Color(0xFFEFF3F8)),
                            child: Icon(
                              Icons.inventory_2_outlined,
                              color: context.appSecondaryInk,
                            ),
                          )
                        : AppCachedMediaImage(
                            url: photoUrl,
                            fit: BoxFit.cover,
                            memCacheWidth: 198,
                            memCacheHeight: 198,
                          ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.title.isEmpty
                            ? tr(context, ru: 'Товар из трека', zh: '运单商品')
                            : candidate.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.appInk,
                          fontFamily: 'Gilroy',
                          fontSize: 15,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.qr_code_2_rounded,
                            size: 15,
                            color: context.brandInk,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              candidate.trackNumber.isEmpty
                                  ? tr(context, ru: 'Трек', zh: '运单')
                                  : candidate.trackNumber,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.brandInk,
                                fontFamily: 'Gilroy',
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: [
                          _TrackMetaChip(
                            label: tr(
                              context,
                              ru: '${candidate.quantity} шт.',
                              be: '${candidate.quantity} шт.',
                              en: '${candidate.quantity} pcs',
                              zh: '${candidate.quantity} 件',
                            ),
                          ),
                          if (candidate.clientCode.isNotEmpty)
                            _TrackMetaChip(label: candidate.clientCode),
                          if (candidate.status.isNotEmpty)
                            _TrackMetaChip(label: statusText),
                          if (linkedLabel case final label?)
                            _TrackMetaChip(label: label, highlighted: true)
                          else if (candidate.linkedCount > 0)
                            _TrackMetaChip(
                              label: tr(
                                context,
                                ru: 'В закупке: ${candidate.linkedCount}',
                                en: 'Procurement: ${candidate.linkedCount}',
                                be: 'У закупцы: ${candidate.linkedCount}',
                                zh: '该采购中有 ${candidate.linkedCount} 件',
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Icon(
                  alreadyLinked
                      ? Icons.check_circle_rounded
                      : selected
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded,
                  color: alreadyLinked
                      ? const Color(0xFF16A34A)
                      : selected
                      ? context.brandPrimary
                      : context.appSecondaryInk,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrackMetaChip extends StatelessWidget {
  final String label;
  final bool highlighted;

  const _TrackMetaChip({required this.label, this.highlighted = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: highlighted
            ? const Color(0xFFDCFCE7)
            : context.appInset(const Color(0xFFEFF3F8)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: highlighted
              ? const Color(0xFF15803D)
              : context.appSecondaryInk,
          fontFamily: 'Gilroy',
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _TrackImportNotice extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _TrackImportNotice({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: SpFinanceUi.softDecoration(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: context.brandInk),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: context.appSecondaryInk,
                fontFamily: 'Gilroy',
                fontSize: 12,
                height: 1.3,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(width: 8),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

List<SpOrganizerTrackImportCandidate> _mergeTrackCandidates(
  List<SpOrganizerTrackImportCandidate> current,
  List<SpOrganizerTrackImportCandidate> next,
) {
  final byId = {
    for (final candidate in current) candidate.id: candidate,
    for (final candidate in next) candidate.id: candidate,
  };
  return byId.values.toList(growable: false);
}
