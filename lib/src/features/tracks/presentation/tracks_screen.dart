// ignore_for_file: deprecated_member_use
import '../../../app/theme/web_cjk_font.dart';
import '../../../core/ui/app_skeleton.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:dio/dio.dart' show DioException;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/models/cargo_market.dart';
import '../../../core/ui/cargo_market_messages.dart';
import '../../profile/data/profile_provider.dart'
    show clientProfileProvider, ClientProfile;
import '../../../core/ui/app_refresh_indicator.dart';
import '../../../core/ui/modal_route_owner.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:phone_form_field/phone_form_field.dart';
import 'package:twoalogisticcabineuser/src/core/ui/blurred_modal_bottom_sheet.dart';
import '../../../core/network/api_client.dart' show apiClientProvider;
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_cached_media_image.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/services/analytics_service.dart';
import '../../../core/services/demo_mode_provider.dart';
import '../../../core/ui/app_input_decoration.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/phone_input_field.dart';

import '../../../core/ui/app_layout.dart';
import '../../../core/ui/scroll_to_top_button.dart';
import '../../../core/ui/empty_state.dart';
import '../../../core/ui/status_pill.dart';
import '../../../core/ui/status_timeline_sheet.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/image_compressor.dart';
import '../../../core/utils/locale_text.dart';
import '../../clients/application/client_codes_controller.dart';
import '../../clients/application/initial_client_route.dart';
import '../../auth/data/auth_provider.dart';
import '../../carriers/presentation/client_carrier_tracking_panel.dart';
import '../../search/presentation/search_controller.dart';
import '../../search/presentation/track_search_no_code_screen.dart';
import '../data/tracks_provider.dart';
import '../../training/presentation/training_target.dart';
import '../data/assemblies_provider.dart';
import '../data/assembly_delivery_history.dart';
import '../data/transport_companies.dart';
import '../domain/track_item.dart';
import '../domain/forwarding_policy.dart';
import 'forwarding_text.dart';
import '../domain/product_price.dart';
import '../domain/assembly_form_draft.dart';
import '../domain/assembly_product_check.dart';
import '../domain/tariff_product_rules.dart';
import 'product_requirement_text.dart';
import '../domain/product_info_completeness.dart';
import '../domain/photo_report_options.dart';
import 'widgets/photo_report_selection_sheet.dart';
import '../../loyalty/data/client_loyalty_provider.dart';
import '../../loyalty/presentation/client_loyalty_section.dart';
import 'widgets/cargo_assembly_sheet.dart';
import 'widgets/track_sheet_surface.dart';
import 'widgets/assembly_selection_warning_sheet.dart';
import 'widgets/photo_report_summary.dart';
import '../../assemblies/domain/box.dart';
import '../../photos/presentation/photo_viewer_screen.dart';
import '../../photos/domain/photo_item.dart';
import '../../../core/ui/tutorial_card.dart';
import 'add_tracks_dialog.dart';
import 'widgets/client_track_compact_card.dart';
import 'track_warehouse_delivery_panel.dart';

part 'track_directory_widgets.dart';
part 'track_directory_list.dart';
part 'track_groups.dart';
part 'track_no_code_fallback.dart';
part 'track_direct_link.dart';
part 'assembly_track_picker.dart';
part 'assembly_arrival_market.dart';
part 'assembly_product_fields.dart';
part 'assembly_review_ticket.dart';
part 'assembly_tracks_tab.dart';
part 'cargo_modal_content.dart';
part 'track_product_editor.dart';
part 'assembly_delivery_editor.dart';
part 'assembly_delivery_sheet.dart';
part 'assembly_delivery_history_sheet.dart';
part 'assembly_transport_field.dart';

// Alias для authStateProvider
final authStateProvider = authProvider;

const _unknownTrackQuestionType = 'unknown_track_check';
const _clientCodeTransferQuestionType = 'client_code_transfer';
const _unknownTrackQuestionText =
    'Не знаю что это за трек номер, могли бы проверить и код клиента и трек номер';

bool _isReturnRequested(
  TrackItem track,
  Iterable<String> locallyRequestedReturns,
) =>
    locallyRequestedReturns.contains(track.code) ||
    track.statusCode == 'return_requested' ||
    (track.statusCode.isEmpty &&
        (track.status == 'Оформлен возврат' ||
            track.status == 'Запрошен возврат')) ||
    track.assemblyBlockReason == 'return_requested';

AssemblyTrackRestriction? _assemblyTrackRestriction(
  TrackItem track,
  Iterable<String> locallyRequestedReturns,
) {
  if (_isReturnRequested(track, locallyRequestedReturns)) {
    return AssemblyTrackRestriction.returnRequested;
  }
  if (track.assembly != null ||
      (track.statusCode != 'in_warehouse' && track.status != 'На складе')) {
    return AssemblyTrackRestriction.unavailable;
  }
  return switch (track.assemblyBlockReason) {
    'warehouse_arrival_cooldown' => AssemblyTrackRestriction.warehouseArrival,
    'photo_request_pending' => AssemblyTrackRestriction.photoPending,
    'photo_request_cooldown' => AssemblyTrackRestriction.photoCooldown,
    null when track.photoRequests.any((request) => request.isActive) =>
      AssemblyTrackRestriction.photoPending,
    null when track.isAvailableForAssemblySelection => null,
    _ => AssemblyTrackRestriction.unavailable,
  };
}

bool _canSelectTrackForAssembly(
  TrackItem track,
  Iterable<String> locallyRequestedReturns,
) =>
    _assemblyTrackRestriction(
      track,
      locallyRequestedReturns,
    )?.canSelectForReview ??
    true;

String? _assemblySelectionHint(
  BuildContext context,
  TrackItem track,
  Iterable<String> locallyRequestedReturns,
) {
  if (_isReturnRequested(track, locallyRequestedReturns)) {
    return tr(context, ru: 'По треку запрошен возврат', zh: '此运单已申请退货');
  }
  return switch (track.assemblyBlockReason) {
    'photo_request_pending' => tr(
      context,
      ru: 'По треку есть незавершённый фотоотчёт. Дождитесь выполнения или отмените запрос.',
      zh: '此运单有未完成的拍照申请，请等待完成或取消申请。',
    ),
    'photo_request_cooldown' => tr(
      context,
      ru: 'Фотоотчёт выполнен или отменён сегодня. Добавить в сборку можно завтра по времени склада (Китай).',
      zh: '拍照申请今天已完成或取消，按中国仓库时间明天起可加入打包。',
    ),
    _ => track.assemblySelectionHint,
  };
}

@visibleForTesting
bool shouldAutofillGroupedTracksViewport({
  required bool isGroupedMode,
  required bool hasMore,
  required bool isLoading,
  required bool hasError,
  required bool hasScrollClients,
  required double maxScrollExtent,
}) {
  return isGroupedMode &&
      hasMore &&
      !isLoading &&
      !hasError &&
      hasScrollClients &&
      maxScrollExtent <= 1;
}

/// Парсит HEX цвет из строки (например "#FF5733" или "FF5733")
Color? parseHexColor(String? hexString) {
  if (hexString == null || hexString.isEmpty) return null;
  try {
    String hex = hexString.replaceAll('#', '');
    if (hex.length == 6) {
      hex = 'FF$hex'; // Добавляем альфа-канал
    }
    return Color(int.parse(hex, radix: 16));
  } catch (_) {
    return null;
  }
}

String _fileNameWithExtension(String fileName, String extension) {
  final cleanExtension = extension.startsWith('.')
      ? extension.substring(1)
      : extension;
  if (cleanExtension.isEmpty) return fileName;

  final dotIndex = fileName.lastIndexOf('.');
  final baseName = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
  return '$baseName.$cleanExtension';
}

class _ClientCodeOption {
  final int id;
  final String code;

  const _ClientCodeOption({required this.id, required this.code});
}

void _showStyledSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  AppToast.showCargo(context, message, isError: isError);
}

Future<void> _copyTrackCode(BuildContext context, String code) async {
  final copied = await AppClipboard.copyText(code);
  if (!context.mounted) return;
  if (!copied) {
    _showStyledSnackBar(
      context,
      tr(context, ru: 'Не удалось скопировать', zh: '复制失败'),
      isError: true,
    );
    return;
  }
  HapticFeedback.lightImpact();
  AppToast.showCargo(
    context,
    tr(context, ru: 'Трек скопирован', zh: '运单号已复制'),
    duration: const Duration(seconds: 3),
  );
}

String _formatDecimal(double value) {
  if (value == value.truncateToDouble()) return value.toInt().toString();
  final formatted = value.toStringAsFixed(2);
  return formatted.endsWith('0')
      ? formatted.substring(0, formatted.length - 1)
      : formatted;
}

class TracksScreen extends ConsumerStatefulWidget {
  final int? initialTrackId;
  final String? initialTrackCode;
  final int? initialAssemblyId;
  final String? initialClientCode;
  final ViewMode? initialViewMode;
  final String? initialStatusCode;
  final bool openAssemblyPicker;
  final List<TrackItem>? embeddedTracks;
  final bool embeddedAsAssembly;
  final bool inlineAssemblyDetails;
  final TrackAssembly? embeddedAssembly;
  final VoidCallback? onEmbeddedChanged;
  final bool trackUsage;
  final Widget Function(VoidCallback openDetails)? detailTriggerBuilder;

  const TracksScreen({
    super.key,
    this.initialTrackId,
    this.initialTrackCode,
    this.initialAssemblyId,
    this.initialClientCode,
    this.initialViewMode,
    this.initialStatusCode,
    this.openAssemblyPicker = false,
    this.trackUsage = false,
  }) : embeddedTracks = null,
       embeddedAsAssembly = false,
       inlineAssemblyDetails = false,
       embeddedAssembly = null,
       onEmbeddedChanged = null,
       detailTriggerBuilder = null;

  const TracksScreen.embedded({
    super.key,
    required List<TrackItem> tracks,
    bool asAssembly = false,
    this.inlineAssemblyDetails = false,
    TrackAssembly? assembly,
    this.onEmbeddedChanged,
    this.detailTriggerBuilder,
  }) : initialTrackId = null,
       initialTrackCode = null,
       initialAssemblyId = null,
       initialClientCode = null,
       initialViewMode = null,
       initialStatusCode = null,
       openAssemblyPicker = false,
       embeddedTracks = tracks,
       embeddedAsAssembly = asAssembly,
       embeddedAssembly = assembly,
       trackUsage = false;

  /// Opens a lazy detail view under the same client scope as track cards.
  static VoidCallback detailOpener(WidgetRef ref, WidgetBuilder builder) {
    final routes = ref.watch(_trackDetailRoutesProvider);
    return () {
      if (!ref.context.mounted || !routes.isActive) return;
      _showClientTrackSheet<void>(
        context: ref.context,
        routes: routes,
        builder: builder,
      );
    };
  }

  @override
  ConsumerState<TracksScreen> createState() => _TracksScreenState();
}

// Details can outlive the list (e.g. an embedded search result disappears).
// Keep ownership with the client identity until the last form is closed.
final _trackDetailRoutesProvider = Provider.autoDispose((ref) {
  ref.watch(activeClientCodeProvider);
  ref.watch(authProvider.select((auth) => (auth.clientId, auth.userDomain)));
  final routes = ModalRouteOwner();
  ref.onDispose(routes.dispose);
  return routes;
});

Future<T?> _showClientTrackSheet<T>({
  required BuildContext context,
  required ModalRouteOwner routes,
  required WidgetBuilder builder,
}) => showCargoTrackSheet<T>(
  context: context,
  builder: _bindTrackDetails(routes, builder),
);

WidgetBuilder _bindTrackDetails(
  ModalRouteOwner routes,
  WidgetBuilder builder,
) => routes.bind(
  (context) => Consumer(
    builder: (context, ref, _) {
      final current = ref.watch(_trackDetailRoutesProvider);
      if (current != routes) return const SizedBox.shrink();
      return builder(context);
    },
  ),
);

class _TracksScreenState extends ConsumerState<TracksScreen> {
  final ScrollController _scrollController = ScrollController();
  Key _listKey = UniqueKey();

  void _scrollToStart() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    // A variable-height sliver walks all intervening rows on a long reverse
    // jump. Start with a fresh sliver and animate only the last viewport.
    if (position.pixels > 3 * position.viewportDimension) {
      setState(() => _listKey = UniqueKey());
      position.jumpTo(position.viewportDimension);
    }
    unawaited(
      position.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      ),
    );
  }

  // Local tracking for photo report requests and their notes
  final Set<String> _requestedPhotoReports = <String>{};
  final Map<String, String> _photoRequestNotes = <String, String>{};
  final Map<String, DateTime> _photoRequestCreatedAt = <String, DateTime>{};
  final Map<String, DateTime> _photoRequestUpdatedAt = <String, DateTime>{};

  // Фильтры - теперь используем код статуса из БД
  String? _statusCode; // null = Все
  String? _photoRequestStatusCode;
  String? _questionStatusCode;
  ViewMode _viewMode = ViewMode.singles;
  ProductInfoMode _productInfoMode = ProductInfoMode.all;
  DeliveryInfoMode _deliveryInfoMode = DeliveryInfoMode.all;
  TrackSortMode _sortMode = TrackSortMode.createdAt;
  String _query = '';
  Timer? _searchDebounce;

  // Текущий notifier для отслеживания изменений состояния
  PaginatedTracksNotifier? _currentNotifier;

  final GlobalKey _tracksListKey = GlobalKey();
  final GlobalKey _fabKey = GlobalKey();
  final GlobalKey _filtersKey = GlobalKey();
  final GlobalKey _trackDetailKey = GlobalKey();
  final GlobalKey _actionsRowKey = GlobalKey();
  final GlobalKey _assemblyKey = GlobalKey();

  // Выбранные треки
  final _selectedTracks = <String, TrackItem>{};
  String? _selectedStatus;
  bool _openingAssembly = false;
  _AssemblyReferenceRequests? _assemblyRequests;
  bool _openedInitialAssemblyPicker = false;
  String? _assemblyDraftScope;
  AssemblyFormDraft? _assemblyDraft;
  final Set<String> _selectableStatuses = const {
    'На складе',
    'Отправлен',
    'Прибыл на терминал',
    'Сформирован к выдаче',
  };

  final _returnRequestBaseline = <String, DateTime>{};
  Iterable<String> get _returnRequestedTracks => _returnRequestBaseline.keys;

  // Local data stores
  final Map<String, String> _askedQuestions = <String, String>{};
  final Map<String, String> _questionStatus =
      <String, String>{}; // Новый, В работе, Завершен
  final Map<String, String> _questionAnswers = <String, String>{};
  final Map<String, DateTime> _questionCreatedAt = <String, DateTime>{};
  final Map<String, DateTime> _questionUpdatedAt = <String, DateTime>{};
  final Map<String, String> _overrideComments = <String, String>{};
  final Map<String, _ProductInfo> _productInfos = <String, _ProductInfo>{};
  final Map<String, String> _groupQuestions = <String, String>{};
  final Map<String, DateTime> _groupQuestionCreatedAt = <String, DateTime>{};
  final Map<String, DateTime> _groupQuestionUpdatedAt = <String, DateTime>{};

  bool _isRefreshing = false;
  DateTime? _lastLoadMoreTime;
  bool _groupedViewportAutofillScheduled = false;
  String? _handledInitialTargetKey;
  InitialClientRoute _initialClientRoute = InitialClientRoute();
  String? _filtersInitializedForClientCode;
  InitialClientRoute? _loadingInitialTargetIntoList;
  String? _highlightedGroupKey;
  Timer? _highlightTimer;
  final Map<String, GlobalKey> _targetGroupKeys = <String, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _viewMode = widget.initialViewMode ?? ViewMode.singles;
    _statusCode = widget.initialStatusCode;
    if (widget.initialAssemblyId != null) {
      _viewMode = ViewMode.groups;
    }
  }

  @override
  void didUpdateWidget(covariant TracksScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final embeddedTracks = widget.embeddedTracks;
    if (embeddedTracks != null && embeddedTracks != oldWidget.embeddedTracks) {
      _syncMapsWithServerData(embeddedTracks);
    }
    if (oldWidget.initialStatusCode != widget.initialStatusCode ||
        (oldWidget.initialViewMode != widget.initialViewMode &&
            widget.initialViewMode != null)) {
      _viewMode = widget.initialViewMode ?? _viewMode;
      _statusCode = widget.initialStatusCode;
      _selectedTracks.clear();
      _selectedStatus = null;
      _filtersInitializedForClientCode = null;
    }
    if (oldWidget.initialTrackId != widget.initialTrackId ||
        oldWidget.initialTrackCode != widget.initialTrackCode ||
        oldWidget.initialAssemblyId != widget.initialAssemblyId ||
        oldWidget.initialClientCode != widget.initialClientCode) {
      _handledInitialTargetKey = null;
      _initialClientRoute = InitialClientRoute();
      _highlightTimer?.cancel();
      _highlightedGroupKey = null;
      if (widget.initialAssemblyId != null) {
        _viewMode = ViewMode.groups;
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _searchDebounce?.cancel();
    _highlightTimer?.cancel();
    _currentNotifier?.removeListener(_onNotifierStateChanged);
    super.dispose();
  }

  void _disposeAfterBottomSheetClose(Iterable<VoidCallback> disposers) {
    // showBlurredModalBottomSheet completes when the route is popped, while the sheet
    // subtree can still rebuild during the closing animation. Disposing field
    // controllers immediately may make TextField rebuild with an already
    // disposed controller.
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 500)).then((_) {
        for (final dispose in disposers) {
          dispose();
        }
      }),
    );
  }

  void _onNotifierStateChanged() {
    if (mounted) {
      final tracks = _currentNotifier?.state.tracks ?? const <TrackItem>[];
      if (_syncMapsWithServerData(tracks)) setState(() {});
    }
  }

  void _updateNotifierListener(PaginatedTracksNotifier newNotifier) {
    if (_currentNotifier != newNotifier) {
      _currentNotifier?.removeListener(_onNotifierStateChanged);
      _currentNotifier = newNotifier;
      _currentNotifier?.addListener(_onNotifierStateChanged);
    }
  }

  void _scheduleGroupedViewportAutofill({
    required String clientCode,
    required PaginatedTracksState tracksState,
    required TracksFilterParams currentFilters,
  }) {
    if (_groupedViewportAutofillScheduled ||
        _viewMode != ViewMode.groups ||
        tracksState.filters != currentFilters ||
        tracksState.isLoading ||
        !tracksState.hasMore ||
        tracksState.error != null) {
      return;
    }

    _groupedViewportAutofillScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _groupedViewportAutofillScheduled = false;
      if (!_isActiveClient(clientCode)) return;

      final notifier = ref.read(paginatedTracksProvider(clientCode));
      final latestState = notifier.state;
      final latestFilters = _getFilterParams(clientCode);
      final hasScrollClients = _scrollController.hasClients;
      final maxScrollExtent = hasScrollClients
          ? _scrollController.position.maxScrollExtent
          : double.infinity;

      if (!identical(_currentNotifier, notifier) ||
          latestState.filters != latestFilters) {
        return;
      }

      if (shouldAutofillGroupedTracksViewport(
        isGroupedMode: _viewMode == ViewMode.groups,
        hasMore: latestState.hasMore,
        isLoading: latestState.isLoading,
        hasError: latestState.error != null,
        hasScrollClients: hasScrollClients,
        maxScrollExtent: maxScrollExtent,
      )) {
        unawaited(notifier.loadMore());
      }
    });
  }

  /// Метод для обновления списка треков
  void _refreshTracks() {
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode != null) {
      // Обновляем с актуальными фильтрами из UI
      final filterParams = _getFilterParams(clientCode);
      ref.read(paginatedTracksProvider(clientCode)).updateFilters(filterParams);
    }
    widget.onEmbeddedChanged?.call();
  }

  /// Очищает оптимистичные Map-записи для треков, у которых сервер
  /// уже подтвердил данные после pull-to-refresh или silent refresh.
  bool _syncMapsWithServerData(List<TrackItem> serverTracks) {
    bool changed = false;
    for (final track in serverTracks) {
      final returnBaseline = _returnRequestBaseline[track.code];
      if (returnBaseline != null &&
          (track.updatedAt.isAfter(returnBaseline) ||
              _isReturnRequested(track, const []))) {
        _returnRequestBaseline.remove(track.code);
        changed = true;
      }
      // Если сервер вернул photo request — оптимистика больше не нужна
      if (track.photoRequests.isNotEmpty &&
          _requestedPhotoReports.contains(track.code)) {
        _requestedPhotoReports.remove(track.code);
        _photoRequestNotes.remove(track.code);
        _photoRequestCreatedAt.remove(track.code);
        _photoRequestUpdatedAt.remove(track.code);
        changed = true;
      }
      // Если сервер вернул вопрос — оптимистика больше не нужна
      if (track.questions.isNotEmpty &&
          _askedQuestions.containsKey(track.code)) {
        _askedQuestions.remove(track.code);
        _questionStatus.remove(track.code);
        _questionAnswers.remove(track.code);
        _questionCreatedAt.remove(track.code);
        _questionUpdatedAt.remove(track.code);
        changed = true;
      }
      // Если сервер вернул productInfo — оптимистика больше не нужна
      if (track.productInfo != null && _productInfos.containsKey(track.code)) {
        _productInfos.remove(track.code);
        changed = true;
      }
    }
    return changed;
  }

  Future<bool> _confirmAction(
    BuildContext context, {
    required String title,
    required String message,
    String subtitle = '',
    String? cancelLabel,
    String? confirmLabel,
    bool destructive = false,
  }) async {
    final res = await showCargoTrackSheet<bool>(
      context: context,
      builder: (sheetContext) {
        final design = CargoDesign(sheetContext);
        final cancel = OutlinedButton(
          onPressed: () => Navigator.of(sheetContext).pop(false),
          style: design
              .outline(radius: 12, height: 48)
              .copyWith(
                textStyle: WidgetStatePropertyAll(
                  design.text(14, FontWeight.w800, lineHeight: 18),
                ),
              ),
          child: Text(cancelLabel ?? tr(sheetContext, ru: 'Нет', zh: '取消')),
        );
        final confirm = FilledButton(
          onPressed: () => Navigator.of(sheetContext).pop(true),
          style: destructive
              ? cargoAssemblyPrimary(design).copyWith(
                  backgroundColor: WidgetStatePropertyAll(
                    design.dark
                        ? const Color(0xFF492827)
                        : const Color(0xFFFBE6E3),
                  ),
                  foregroundColor: WidgetStatePropertyAll(
                    design.dark
                        ? const Color(0xFFFFA29A)
                        : const Color(0xFFA03436),
                  ),
                )
              : cargoAssemblyPrimary(design),
          child: Text(
            confirmLabel ?? tr(sheetContext, ru: 'Да', zh: '确认'),
            textAlign: TextAlign.center,
          ),
        );
        return _TrackSheetSurface(
          icon: Icons.check_rounded,
          title: title,
          subtitle: subtitle,
          sectionGap: 12,
          footerBottom: 22,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          footer: destructive
              ? Row(
                  spacing: 8,
                  children: [
                    Expanded(child: cancel),
                    Expanded(child: confirm),
                  ],
                )
              : CargoAssemblyActions(back: cancel, next: confirm),
          child: Text(
            message,
            style: design.text(
              15,
              FontWeight.w600,
              color: design.secondary,
              lineHeight: 20,
            ),
          ),
        );
      },
    );
    return res ?? false;
  }

  Future<void> _showPhotoRequestSheet(
    BuildContext context,
    TrackItem track,
  ) async {
    await _requestPhotoInline(context, track, '');
  }

  Future<PhotoReportSelection?> _selectPhotoReport(
    BuildContext context,
    TrackItem track, {
    PhotoRequest? existing,
  }) {
    return showCargoTrackSheet<PhotoReportSelection>(
      context: context,
      isScrollControlled: true,
      builder: (_) => PhotoReportSelectionSheet(
        trackNumber: track.code,
        loadOptions: ref.read(tracksApiServiceProvider).photoReportOptions,
        loadLoyalty: existing == null
            ? ref.read(clientLoyaltyApiProvider).load
            : null,
        initialType: existing?.reportType,
        initialWish: existing?.wishes,
        savedPriceUsd: existing?.priceUsd,
        allowTypeChange: track.isPending,
      ),
    );
  }

  Future<void> _showAskQuestionSheet(
    BuildContext context,
    TrackItem track,
  ) async {
    final result = await showCargoTrackSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return _TrackSheetSurface(
          icon: Icons.help_rounded,
          title: tr(
            context,
            ru: 'Вопрос складу',
            en: 'The Warehouse Question',
            be: 'Пытанне склада',
            zh: '仓库问题',
          ),
          subtitle: tr(
            context,
            ru: 'Проверим трек ${track.code} и код клиента',
            en: 'Check track ${track.code} and client code',
            be: 'Праверым трэк ${track.code} і код кліента',
            zh: '检查运单${track.code}和客户代码',
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TrackSheetMetaCard(
                icon: Icons.lock_outline_rounded,
                title: tr(
                  context,
                  ru: 'Текст задачи',
                  en: 'Text of the task',
                  be: 'Тэкст задачы',
                  zh: '任务文本',
                ),
                value: _unknownTrackQuestionText,
                valueMaxLines: 4,
              ),
              const SizedBox(height: 12),
              _TrackSheetNoticeCard(
                icon: Icons.task_alt_rounded,
                text: tr(
                  context,
                  ru: 'Склад получит задачу и ответит прямо в карточке трека.',
                  en: 'The warehouse will get a problem and answer right on the track card.',
                  be: 'Склад атрымае задачу і адкажа прама ў картцы трэка.',
                  zh: '仓库会出问题 直接在追踪卡上回答',
                ),
                color: Colors.green.shade700,
              ),
              const SizedBox(height: 14),
              _TrackSheetPrimaryButton(
                label: tr(
                  context,
                  ru: 'Отправить на склад',
                  en: 'Send to warehouse',
                  be: 'Адправіць на склад',
                  zh: '发送到仓库',
                ),
                icon: Icons.send_rounded,
                onTap: () => Navigator.of(sheetContext).pop(true),
              ),
            ],
          ),
        );
      },
    );
    if (result == true) {
      if (!context.mounted) return;
      final now = DateTime.now();
      const question = _unknownTrackQuestionText;

      // Получаем данные для API
      final auth = ref.read(authStateProvider);
      final clientId = auth.clientId;
      // Берём clientCodeId из самого трека (правильный код), fallback на первый код клиента
      int? clientCodeId = track.clientCodeId;
      if (clientCodeId == null) {
        final codes = auth.clientData?['codes'] as List<dynamic>?;
        if (codes != null && codes.isNotEmpty) {
          final firstCode = codes.first;
          if (firstCode is Map<String, dynamic>) {
            clientCodeId = firstCode['id'] as int?;
          }
        }
      }

      if (track.id == null || clientId == null) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка: нет данных для запроса',
            en: 'Missing request details',
            be: 'Бракуе даных для запыту',
            zh: '缺少请求信息',
          ),
          isError: true,
        );
        return;
      }

      // Оптимистичное обновление UI
      final wasEmpty = (_askedQuestions[track.code] ?? '').trim().isEmpty;
      setState(() {
        _askedQuestions[track.code] = question;
        if (wasEmpty) {
          _questionCreatedAt[track.code] = now;
        }
        _questionUpdatedAt[track.code] = now;
      });

      // Отправляем запрос в API
      final apiService = ref.read(tracksApiServiceProvider);
      if (track.id == null) return;
      final success = await apiService.createTrackQuestion(
        clientId: clientId,
        clientCodeId: clientCodeId,
        trackId: track.id!,
        trackNumber: track.code,
        question: question,
        questionType: _unknownTrackQuestionType,
      );

      if (success) {
        if (!context.mounted) return;
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Вопрос отправлен',
            en: 'Question sent',
            be: 'Пытанне адпраўлены',
            zh: '发送的问题',
          ),
        );
        // Обновляем список треков
        _refreshTracks();
      } else {
        // Откатываем изменения при ошибке
        if (!context.mounted) return;
        setState(() {
          if (wasEmpty) {
            _askedQuestions.remove(track.code);
            _questionCreatedAt.remove(track.code);
          }
          _questionUpdatedAt.remove(track.code);
        });
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка отправки вопроса',
            en: 'Error Sending Question',
            be: 'Памылка адпраўкі пытання',
            zh: '发送问题出错',
          ),
          isError: true,
        );
      }
    }
  }

  List<_ClientCodeOption> _clientCodeOptionsFromAuth() {
    final auth = ref.read(authStateProvider);
    final rawCodes = auth.clientData?['codes'] as List<dynamic>?;
    if (rawCodes == null) return const [];

    return rawCodes
        .whereType<Map<String, dynamic>>()
        .map((json) {
          final id = json['id'];
          final code = json['code']?.toString();
          final parsedId = id is int ? id : int.tryParse(id?.toString() ?? '');
          if (parsedId == null || code == null || code.trim().isEmpty) {
            return null;
          }
          return _ClientCodeOption(id: parsedId, code: code.trim());
        })
        .whereType<_ClientCodeOption>()
        .toList(growable: false);
  }

  Future<void> _showClientCodeTransferSheet(
    BuildContext context,
    TrackItem track,
  ) async {
    final trackId = track.id;
    if (trackId == null) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Ошибка: трек не найден',
          en: 'Tracking number not found',
          be: 'Трэк не знойдзены',
          zh: '未找到运单',
        ),
        isError: true,
      );
      return;
    }

    final options = _clientCodeOptionsFromAuth()
        .where((code) => code.id != track.clientCodeId)
        .toList(growable: false);
    if (options.isEmpty) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Нет другого кода клиента для переноса',
          en: 'There\'s no other client code to transfer',
          be: 'Няма іншага кода кліента для пераносу',
          zh: '没有其他客户密码可以调用',
        ),
        isError: true,
      );
      return;
    }

    var selected = options.first;
    final confirmed = await showCargoTrackSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            final codeListHeight = (options.length * 78.0)
                .clamp(78.0, MediaQuery.sizeOf(sheetContext).height * 0.38)
                .toDouble();

            return _TrackSheetSurface(
              icon: Icons.switch_account_rounded,
              title: tr(
                context,
                ru: 'Перенос кода',
                en: 'Transfer of code',
                be: 'Перанос кода',
                zh: '代码传输',
              ),
              subtitle: tr(
                context,
                ru: 'Склад переложит трек ${track.code} после выполнения задачи',
                en: 'Warehouse will move track ${track.code} after the task has been completed',
                be: 'Склад перакладзе трэк ${track.code} пасля выканання задачы',
                zh: '在任务完成后,仓库将移动第${track.code}运单',
              ),
              footer: _TrackSheetPrimaryButton(
                label: tr(
                  context,
                  ru: 'Создать задачу складу',
                  en: 'Create a warehouse task',
                  be: 'Стварыць задачу склада',
                  zh: '创建仓库任务',
                ),
                icon: Icons.task_alt_rounded,
                onTap: () => Navigator.of(sheetContext).pop(true),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TrackSheetMetaCard(
                    icon: Icons.qr_code_rounded,
                    title: tr(
                      context,
                      ru: 'Текущий трек',
                      en: 'Current track',
                      be: 'Бягучы трэк',
                      zh: '当前运单',
                    ),
                    value: track.code,
                  ),
                  const SizedBox(height: 12),
                  _TrackFilterSectionCard(
                    icon: Icons.badge_rounded,
                    title: tr(
                      context,
                      ru: 'Новый код клиента',
                      en: 'New client code',
                      be: 'Новы код кліента',
                      zh: '新客户端代码',
                    ),
                    child: SizedBox(
                      height: codeListHeight,
                      child: ListView.separated(
                        padding: EdgeInsets.zero,
                        itemCount: options.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          return _SheetOptionTile(
                            icon: Icons.badge_outlined,
                            title: options[i].code,
                            subtitle: tr(
                              context,
                              ru: 'Создать задачу на перенос',
                              en: 'Create a migration task',
                              be: 'Стварыць задачу на перанос',
                              zh: '创建迁移任务',
                            ),
                            selected: selected.id == options[i].id,
                            onTap: () =>
                                setSheetState(() => selected = options[i]),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final apiService = ref.read(tracksApiServiceProvider);
    final success = await apiService.requestClientCodeTransfer(
      trackId: trackId,
      targetClientCodeId: selected.id,
    );
    if (!context.mounted) return;

    if (success) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Задача на перенос создана',
          en: 'Postponement objective established',
          be: 'Задача на перанос створана',
          zh: '确定推迟实现的目标',
        ),
      );
      _refreshTracks();
    } else {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Не удалось создать задачу на перенос',
          en: 'Could not create a transfer task',
          be: 'Немагчыма стварыць задачу на перанос',
          zh: '无法创建传输任务',
        ),
        isError: true,
      );
    }
  }

  Future<void> _cancelPhotoRequest(TrackItem track) async {
    if (track.activePhotoRequest?.canChange == false) return;

    final confirmed = await _confirmAction(
      context,
      title: tr(context, ru: 'Отменить запрос фотоотчёта?', zh: '取消拍照申请？'),
      message: tr(
        context,
        ru: 'Запрос фотоотчёта будет отменён. Добавить трек в сборку можно будет завтра по времени склада (Китай).',
        zh: '拍照申请将被取消，按中国仓库时间明天起可将运单加入打包。',
      ),
    );

    if (!confirmed) return;
    if (!mounted) return;

    // Если есть активный запрос из API
    final activeRequest = track.activePhotoRequest;
    if (activeRequest != null) {
      final success = await _cancelPhotoRequestOnServer(track, activeRequest);
      if (!mounted) return;

      if (success) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Запрос отменён. Добавить трек в сборку можно завтра по времени склада (Китай).',
            zh: '申请已取消，按中国仓库时间明天起可加入打包。',
          ),
        );
      } else {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка отмены запроса',
            en: 'Failure to cancel request',
            be: 'Памылка адмены запыту',
            zh: '未取消请求',
          ),
          isError: true,
        );
      }
    } else {
      if (!mounted) return;
      setState(() {
        _requestedPhotoReports.remove(track.code);
        _photoRequestNotes.remove(track.code);
        _photoRequestCreatedAt.remove(track.code);
        _photoRequestUpdatedAt.remove(track.code);
      });
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Запрос фотоотчёта отменён',
          en: 'Photo report request canceled',
          be: 'Запыт фотазвіту адменены',
          zh: '取消照片报告请求',
        ),
      );
    }
  }

  Future<bool> _cancelPhotoRequestOnServer(
    TrackItem track,
    PhotoRequest request,
  ) async {
    if (!request.canChange) return false;
    final api = ref.read(tracksApiServiceProvider);
    final cancelled = await api.cancelPhotoRequest(request.id);
    if (!mounted) return cancelled;
    if (cancelled) {
      setState(() {
        _requestedPhotoReports.remove(track.code);
        _photoRequestNotes.remove(track.code);
        _photoRequestCreatedAt.remove(track.code);
        _photoRequestUpdatedAt.remove(track.code);
      });
      _refreshTracks();
    }
    return cancelled;
  }

  Future<void> _showEditPhotoWishSheet(
    BuildContext context,
    TrackItem track,
  ) async {
    await _updatePhotoWishInline(context, track, '');
  }

  Future<bool> _updatePhotoWishInline(
    BuildContext context,
    TrackItem track,
    String wish,
  ) async {
    final request = track.activePhotoRequest;
    if (request == null ||
        !request.canChange ||
        (!track.isPending && request.reportType != 'custom')) {
      return false;
    }
    final selection = await _selectPhotoReport(
      context,
      track,
      existing: request,
    );
    if (!mounted || !context.mounted || selection == null) return false;
    final api = ref.read(tracksApiServiceProvider);
    final success = await api.updatePhotoWish(
      request.id,
      selection.wish ?? '',
      reportType: selection.reportType,
      expectedPriceUsd: selection.expectedPriceUsd,
    );
    if (!mounted || !context.mounted) return success;
    if (success) {
      setState(() => _photoRequestNotes[track.code] = selection.wish ?? '');
      _refreshTracks();
    }
    _showStyledSnackBar(
      context,
      success
          ? tr(context, ru: 'Фотоотчёт обновлён', zh: '拍照申请已更新')
          : _photoRequestError(context, api.lastPhotoRequestErrorCode),
      isError: !success,
    );
    return success;
  }

  String _photoRequestError(BuildContext context, String? code) =>
      isLoyaltyErrorCode(code)
      ? loyaltyErrorText(context, code)
      : code == 'photo_report_price_changed'
      ? tr(
          context,
          ru: 'Стоимость изменилась. Откройте выбор фотоотчёта заново и подтвердите новую цену.',
          zh: '价格已变更，请重新选择拍照报告并确认新价格。',
        )
      : tr(
          context,
          ru: 'Не удалось сохранить фотоотчёт. Обновите список и повторите.',
          zh: '无法保存拍照申请，请刷新列表后重试。',
        );

  Future<void> _cancelQuestion(TrackItem track) async {
    final confirmed = await _confirmAction(
      context,
      title: tr(
        context,
        ru: 'Отменить вопрос?',
        en: 'Cancel the question?',
        be: 'Скасаваць пытанне?',
        zh: '取消问题?',
      ),
      message: tr(
        context,
        ru: 'Вопрос будет отменён.',
        en: 'The question will be cancelled.',
        be: 'Пытанне будзе адменена.',
        zh: '问题将被取消 。',
      ),
    );

    if (!confirmed) return;
    if (!mounted) return;

    // Если есть активный вопрос из API
    final activeQuestion = track.activeQuestion;
    if (activeQuestion != null) {
      final apiService = ref.read(tracksApiServiceProvider);
      final success = await apiService.cancelTrackQuestion(activeQuestion.id);

      if (success) {
        if (!mounted) return;
        setState(() {
          _askedQuestions.remove(track.code);
          _questionStatus.remove(track.code);
          _questionAnswers.remove(track.code);
          _questionCreatedAt.remove(track.code);
          _questionUpdatedAt.remove(track.code);
        });
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Вопрос отменён',
            en: 'Issue cancelled',
            be: 'Пытанне скасавана',
            zh: '注销已取消',
          ),
        );
      } else {
        if (!mounted) return;
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка отмены вопроса',
            en: 'Error to cancel question',
            be: 'Памылка адмены пытання',
            zh: '取消问题时出错',
          ),
          isError: true,
        );
      }
    } else {
      if (!mounted) return;
      // Удаляем из локального state
      setState(() {
        _askedQuestions.remove(track.code);
        _questionStatus.remove(track.code);
        _questionAnswers.remove(track.code);
        _questionCreatedAt.remove(track.code);
        _questionUpdatedAt.remove(track.code);
      });
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Вопрос отменён',
          en: 'Issue cancelled',
          be: 'Пытанне скасавана',
          zh: '注销已取消',
        ),
      );
    }
  }

  Future<void> _deleteTrack(TrackItem track) async {
    final confirmed = await _confirmAction(
      context,
      title: tr(context, ru: 'Удалить трек?', zh: '删除运单？'),
      subtitle: track.code,
      message: tr(
        context,
        ru: 'Трек будет удалён из списка окончательно.',
        zh: '该运单将从列表中永久删除。',
      ),
      cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
      confirmLabel: tr(context, ru: 'Удалить трек', zh: '删除运单'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    final apiService = ref.read(tracksApiServiceProvider);
    final trackId = track.id;
    if (trackId == null) return;

    final success = await apiService.deleteTrack(trackId);
    if (!mounted) return;

    if (success) {
      // Оптимистично убираем из UI сразу, не ждём перезагрузки
      final clientCode = ref.read(activeClientCodeProvider);
      if (clientCode != null) {
        ref
            .read(paginatedTracksProvider(clientCode))
            .removeTrackOptimistically(trackId);
      }
      _refreshTracks();
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Трек ${track.code} удалён',
          en: 'Track ${track.code} deleted',
          be: 'Трэк ${track.code} выдалены',
          zh: '删除第${track.code}运单',
        ),
      );
    } else {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Ошибка удаления трека',
          en: 'Deleting track failed',
          be: 'Памылка выдалення трэка',
          zh: '删除音轨失败',
        ),
        isError: true,
      );
    }
  }

  Future<void> _showReturnSheet(BuildContext context, TrackItem track) async {
    final returnCodeController = TextEditingController();
    try {
      final result = await showCargoTrackSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) {
          return StatefulBuilder(
            builder: (sheetContext, setSheetState) {
              final canSubmit = returnCodeController.text.trim().isNotEmpty;

              return _TrackSheetSurface(
                icon: Icons.assignment_return_rounded,
                title: tr(
                  context,
                  ru: 'Возврат товара',
                  en: 'Return of goods',
                  be: 'Вяртанне тавару',
                  zh: '退还货物',
                ),
                subtitle: tr(
                  context,
                  ru: 'Оформим возврат по треку ${track.code}',
                  en: 'Let\'s get back on track ${track.code}',
                  be: 'Аформім вяртанне па трэку ${track.code}',
                  zh: '让我们回到${track.code}运单',
                ),
                keyboardAware: true,
                footer: _TrackSheetPrimaryButton(
                  label: tr(
                    context,
                    ru: 'Оформить возврат',
                    en: 'Form the return',
                    be: 'Аформіць вяртанне',
                    zh: '返回的形式',
                  ),
                  icon: Icons.assignment_return_rounded,
                  onTap: canSubmit
                      ? () => Navigator.of(sheetContext).pop(true)
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _TrackSheetNoticeCard(
                      icon: Icons.schedule_rounded,
                      text: tr(
                        context,
                        ru: 'Возврат можно оформить в окно с 13:00 до 15:00 по Китаю. Склад получит задачу и код возврата.',
                        en: 'Request a return between 13:00 and 15:00 China time. The warehouse will receive the task and return code.',
                        be: 'Вяртанне можна аформіць з 13:00 да 15:00 паводле кітайскага часу. Склад атрымае заданне і код вяртання.',
                        zh: '可在中国时间 13:00 至 15:00 申请退货。仓库将收到任务和退货码。',
                      ),
                      color: Colors.orange.shade800,
                    ),
                    const SizedBox(height: 12),
                    _TrackFilterSectionCard(
                      icon: Icons.qr_code_2_rounded,
                      title: tr(
                        context,
                        ru: 'Код возврата',
                        en: 'Return code',
                        be: 'Код вяртання',
                        zh: '返回代码码',
                      ),
                      child: AppGradientInputFrame(
                        child: TextField(
                          controller: returnCodeController,
                          textCapitalization: TextCapitalization.characters,
                          onChanged: (_) => setSheetState(() {}),
                          decoration: InputDecoration(
                            hintText: tr(
                              context,
                              ru: 'Введите код возврата…',
                              en: 'Enter the return code…',
                              be: 'Увядзіце код вяртання...',
                              zh: '输入返回代码...',
                            ),
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF999999),
                              fontWeight: FontWeight.w500,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _TrackSheetMetaCard(
                      icon: Icons.storefront_rounded,
                      title: tr(
                        context,
                        ru: 'Где взять код',
                        en: 'Where do you get the code',
                        be: 'Дзе ўзяць код',
                        zh: '你从哪里得到代码',
                      ),
                      value:
                          'Код возврата можно найти в приложении продавца: Taobao, 1688 или другом магазине.',
                      valueMaxLines: 3,
                    ),
                  ],
                ),
              );
            },
          );
        },
      );

      if (result != true || !context.mounted) return;

      final returnCode = returnCodeController.text.trim();
      if (returnCode.isEmpty) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Введите код возврата',
            en: 'Enter return code',
            be: 'Увядзіце код вяртання',
            zh: '输入返回代码',
          ),
          isError: true,
        );
        return;
      }

      final trackId = track.id;
      if (trackId == null) return;

      setState(() {
        _returnRequestBaseline[track.code] = track.updatedAt;
        _selectedTracks.remove(track.code);
        if (_selectedTracks.isEmpty) _selectedStatus = null;
      });

      final apiService = ref.read(tracksApiServiceProvider);
      final success = await apiService.createTrackReturn(
        trackId: trackId,
        returnCode: returnCode,
      );

      if (!context.mounted) return;

      if (success) {
        _refreshTracks();
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Возврат оформлен. Склад получит уведомление.',
            en: 'The warehouse will be notified.',
            be: 'Вяртанне аформлены. Склад атрымае апавяшчэнне.',
            zh: '仓库会接到通知',
          ),
        );
      } else {
        setState(() => _returnRequestBaseline.remove(track.code));
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка оформления возврата',
            en: 'Failure to process the return',
            be: 'Памылка афармлення вяртання',
            zh: '未处理返回手续',
          ),
          isError: true,
        );
      }
    } finally {
      _disposeAfterBottomSheetClose([returnCodeController.dispose]);
    }
  }

  Future<void> _showCommentSheet(BuildContext context, TrackItem track) async {
    final existing = _overrideComments[track.code] ?? track.comment ?? '';
    final controller = TextEditingController(text: existing);
    var saving = false;
    await showCargoTrackSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          return _TrackSheetSurface(
            icon: Icons.sticky_note_2_rounded,
            title: tr(
              context,
              ru: 'Заметка',
              en: 'Note',
              be: 'Нататка',
              zh: '注 注 注 注注注',
            ),
            subtitle: tr(
              context,
              ru: 'Личный комментарий к треку ${track.code}',
              en: 'Personal comment on track ${track.code}',
              be: 'Асабісты каментар да трэка ${track.code}',
              zh: '${track.code}运单上的个人评论',
            ),
            keyboardAware: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TrackFilterSectionCard(
                  icon: Icons.edit_note_rounded,
                  title: tr(
                    context,
                    ru: 'Текст заметки',
                    en: 'Text of Note',
                    be: 'Тэкст нататкі',
                    zh: '注注全文',
                  ),
                  child: AppGradientInputFrame(
                    child: TextField(
                      controller: controller,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: tr(
                          context,
                          ru: 'Добавьте или отредактируйте заметку…',
                          en: 'Add or edit the note…',
                          be: 'Дадайце або адрэдагаваць нататку...',
                          zh: '添加或编辑注释...',
                        ),
                        hintStyle: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF999999),
                          fontWeight: FontWeight.w500,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _TrackSheetPrimaryButton(
                  label: saving
                      ? tr(context, ru: 'Сохраняем…', zh: '正在保存…')
                      : tr(context, ru: 'Сохранить заметку', zh: '保存备注'),
                  icon: Icons.check_rounded,
                  onTap: saving
                      ? null
                      : () async {
                          setSheetState(() => saving = true);
                          final saved = await _saveTrackComment(
                            context,
                            track,
                            controller.text.trim(),
                          );
                          if (!sheetContext.mounted) return;
                          if (saved) {
                            Navigator.of(sheetContext).pop();
                          } else {
                            setSheetState(() => saving = false);
                          }
                        },
                ),
              ],
            ),
          );
        },
      ),
    );
    _disposeAfterBottomSheetClose([controller.dispose]);
  }

  int? _clientCodeIdForTrack(TrackItem track, dynamic auth) {
    if (track.clientCodeId != null) return track.clientCodeId;
    final codes = auth.clientData?['codes'] as List<dynamic>?;
    if (codes == null || codes.isEmpty) return null;
    final firstCode = codes.first;
    return firstCode is Map<String, dynamic> ? firstCode['id'] as int? : null;
  }

  Future<bool> _requestPhotoInline(
    BuildContext context,
    TrackItem track,
    String wish,
  ) async {
    if (!track.isPending) return false;
    final trackUsage = widget.trackUsage;
    if (trackUsage) {
      AnalyticsService.logPhotoReportRequest(WorkflowStage.viewed);
    }
    final selection = await _selectPhotoReport(context, track);
    if (!mounted || !context.mounted || selection == null) return false;
    wish = selection.wish ?? '';
    final auth = ref.read(authStateProvider);
    final clientId = auth.clientId;
    final clientCodeId = _clientCodeIdForTrack(track, auth);
    if (track.id == null || clientId == null) {
      if (context.mounted) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка: нет данных для запроса',
            en: 'Missing request details',
            be: 'Бракуе даных для запыту',
            zh: '缺少请求信息',
          ),
          isError: true,
        );
      }
      return false;
    }
    final now = DateTime.now();
    setState(() {
      _requestedPhotoReports.add(track.code);
      _photoRequestNotes[track.code] = wish;
      _photoRequestCreatedAt[track.code] = now;
      _photoRequestUpdatedAt[track.code] = now;
    });
    if (trackUsage) {
      AnalyticsService.logPhotoReportRequest(WorkflowStage.started);
    }
    var success = false;
    try {
      success = await ref
          .read(tracksApiServiceProvider)
          .createPhotoRequest(
            clientId: clientId,
            clientCodeId: clientCodeId,
            trackId: track.id!,
            trackNumber: track.code,
            wish: wish.isEmpty ? null : wish,
            reportType: selection.reportType,
            expectedPriceUsd: selection.expectedPriceUsd,
            loyaltyRewardType: selection.loyaltyRewardType,
          );
    } finally {
      if (trackUsage) {
        AnalyticsService.logPhotoReportRequest(
          success ? WorkflowStage.succeeded : WorkflowStage.failed,
        );
      }
    }
    if (!mounted || !context.mounted) return success;
    if (success) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Запрос фотоотчёта отправлен',
          en: 'Photo report request sent',
          be: 'Запыт фота справаздачы адпраўлены',
          zh: '发出提交照片报告请求',
        ),
      );
      _refreshTracks();
    } else {
      setState(() {
        _requestedPhotoReports.remove(track.code);
        _photoRequestNotes.remove(track.code);
        _photoRequestCreatedAt.remove(track.code);
        _photoRequestUpdatedAt.remove(track.code);
      });
      _showStyledSnackBar(
        context,
        _photoRequestError(
          context,
          ref.read(tracksApiServiceProvider).lastPhotoRequestErrorCode,
        ),
        isError: true,
      );
    }
    return success;
  }

  Future<bool> _askQuestionInline(BuildContext context, TrackItem track) async {
    final auth = ref.read(authStateProvider);
    final clientId = auth.clientId;
    final clientCodeId = _clientCodeIdForTrack(track, auth);
    if (track.id == null || clientId == null) {
      if (context.mounted) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Ошибка: нет данных для запроса',
            en: 'Missing request details',
            be: 'Бракуе даных для запыту',
            zh: '缺少请求信息',
          ),
          isError: true,
        );
      }
      return false;
    }
    final now = DateTime.now();
    final wasEmpty = (_askedQuestions[track.code] ?? '').trim().isEmpty;
    setState(() {
      _askedQuestions[track.code] = _unknownTrackQuestionText;
      if (wasEmpty) _questionCreatedAt[track.code] = now;
      _questionUpdatedAt[track.code] = now;
    });
    final success = await ref
        .read(tracksApiServiceProvider)
        .createTrackQuestion(
          clientId: clientId,
          clientCodeId: clientCodeId,
          trackId: track.id!,
          trackNumber: track.code,
          question: _unknownTrackQuestionText,
          questionType: _unknownTrackQuestionType,
        );
    if (!context.mounted) return success;
    if (success) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Вопрос отправлен',
          en: 'Question sent',
          be: 'Пытанне адпраўлены',
          zh: '发送的问题',
        ),
      );
      _refreshTracks();
    } else {
      setState(() {
        if (wasEmpty) {
          _askedQuestions.remove(track.code);
          _questionCreatedAt.remove(track.code);
        }
        _questionUpdatedAt.remove(track.code);
      });
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Ошибка отправки вопроса',
          en: 'Error Sending Question',
          be: 'Памылка адпраўкі пытання',
          zh: '发送问题出错',
        ),
        isError: true,
      );
    }
    return success;
  }

  Future<bool> _requestReturnInline(
    BuildContext context,
    TrackItem track,
    String returnCode,
  ) async {
    if (track.id == null || returnCode.trim().isEmpty) return false;
    setState(() {
      _returnRequestBaseline[track.code] = track.updatedAt;
      _selectedTracks.remove(track.code);
      if (_selectedTracks.isEmpty) _selectedStatus = null;
    });
    final success = await ref
        .read(tracksApiServiceProvider)
        .createTrackReturn(trackId: track.id!, returnCode: returnCode.trim());
    if (!context.mounted) return success;
    if (success) {
      _refreshTracks();
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Возврат оформлен. Склад получит уведомление.',
          en: 'The warehouse will be notified.',
          be: 'Вяртанне аформлены. Склад атрымае апавяшчэнне.',
          zh: '仓库会接到通知',
        ),
      );
    } else {
      setState(() => _returnRequestBaseline.remove(track.code));
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Ошибка оформления возврата',
          en: 'Failure to process the return',
          be: 'Памылка афармлення вяртання',
          zh: '未处理返回手续',
        ),
        isError: true,
      );
    }
    return success;
  }

  Future<bool> _confirmCompletedReturn(
    BuildContext context,
    TrackItem track,
  ) async {
    if (track.id == null) return false;
    final confirmed = await _confirmAction(
      context,
      title: tr(
        context,
        ru: 'Подтвердить выполненный возврат?',
        zh: '确认退货已完成？',
      ),
      message: tr(
        context,
        ru: 'После подтверждения трек ${track.code} будет удалён из системы без возможности восстановления.',
        en: 'Once track ${track.code} is confirmed, it will be removed from the system without the possibility of recovery.',
        be: 'Пасля пацверджання трэк ${track.code} будзе выдалены з сістэмы без магчымасці аднаўлення.',
        zh: '确认后，运单号 ${track.code} 将从系统中删除，且无法恢复。',
      ),
      cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
      confirmLabel: tr(context, ru: 'Подтвердить и удалить', zh: '确认并删除'),
      destructive: true,
    );
    if (!context.mounted || !confirmed) return false;

    final success = await ref
        .read(tracksApiServiceProvider)
        .confirmCompletedTrackReturn(track.id!);
    if (!context.mounted) return success;
    if (success) {
      _currentNotifier?.removeTrackOptimistically(track.id!);
      setState(() {
        _returnRequestBaseline.remove(track.code);
        _selectedTracks.remove(track.code);
        if (_selectedTracks.isEmpty) _selectedStatus = null;
      });
      _refreshTracks();
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Возврат подтверждён. Трек удалён.',
          zh: '退货已确认，运单号已删除。',
        ),
      );
    } else {
      _showStyledSnackBar(
        context,
        tr(context, ru: 'Не удалось подтвердить возврат', zh: '无法确认退货'),
        isError: true,
      );
    }
    return success;
  }

  Future<bool> _saveTrackComment(
    BuildContext context,
    TrackItem track,
    String comment,
  ) async {
    if (track.id == null) {
      if (context.mounted) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Не удалось сохранить заметку. Обновите трек и повторите попытку.',
            zh: '无法保存备注，请刷新货件后重试。',
          ),
          isError: true,
        );
      }
      return false;
    }
    final success = await ref
        .read(tracksApiServiceProvider)
        .addTrackComment(trackId: track.id!, comment: comment);
    if (!mounted || !context.mounted) return success;
    if (success) setState(() => _overrideComments[track.code] = comment);
    _showStyledSnackBar(
      context,
      tr(
        context,
        ru: success
            ? 'Заметка сохранена'
            : 'Не удалось сохранить заметку. Текст остался в форме.',
        zh: success ? '备注已保存' : '无法保存备注，文字已保留在表单中。',
      ),
      isError: !success,
    );
    return success;
  }

  Future<void> _showGroupQuestionSheet(
    BuildContext context,
    TrackAssembly assembly,
  ) async {
    final controller = TextEditingController(
      text: _groupQuestions[assembly.id.toString()] ?? '',
    );
    final result = await showCargoTrackSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return _TrackSheetSurface(
          icon: Icons.help_rounded,
          title: tr(
            context,
            ru: 'Вопрос по сборке',
            en: 'Shipment question',
            be: 'Пытанне па зборцы',
            zh: '装运问题',
          ),
          subtitle: tr(
            context,
            ru: 'Склад ответит по сборке ${assembly.number}',
            en: 'The warehouse will respond to shipment ${assembly.number}',
            be: 'Склад адкажа па зборцы ${assembly.number}',
            zh: '仓库将应付${assembly.number}批货物',
          ),
          keyboardAware: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _TrackFilterSectionCard(
                icon: Icons.edit_note_rounded,
                title: tr(
                  context,
                  ru: 'Текст вопроса',
                  en: 'Text of the question',
                  be: 'Тэкст пытання',
                  zh: '问题案文',
                ),
                child: AppGradientInputFrame(
                  child: TextField(
                    controller: controller,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: tr(
                        context,
                        ru: 'Опишите ваш вопрос по сборке…',
                        en: 'Describe your shipment question…',
                        be: 'Апішыце ваша пытанне па зборцы...',
                        zh: '描述你的货运问题...',
                      ),
                      hintStyle: TextStyle(
                        fontSize: 14,
                        color: Color(0xFF999999),
                        fontWeight: FontWeight.w500,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _TrackSheetPrimaryButton(
                label: tr(
                  context,
                  ru: 'Задать вопрос',
                  en: 'Ask a question',
                  be: 'Задаць пытанне',
                  zh: '提问',
                ),
                icon: Icons.send_rounded,
                onTap: () => Navigator.of(ctx).pop(true),
              ),
            ],
          ),
        );
      },
    );
    if (result == true) {
      if (!context.mounted) return;
      final now = DateTime.now();
      setState(() {
        final wasEmpty = (_groupQuestions[assembly.id.toString()] ?? '')
            .trim()
            .isEmpty;
        _groupQuestions[assembly.id.toString()] = controller.text.trim();
        if (wasEmpty) {
          _groupQuestionCreatedAt[assembly.id.toString()] = now;
        }
        _groupQuestionUpdatedAt[assembly.id.toString()] = now;
      });
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Вопрос по сборке отправлен',
          en: 'The shipment question has been sent',
          be: 'Пытанне па зборцы адпраўлены',
          zh: '货运问题已经发出',
        ),
      );
    }
  }

  Future<void> _showDeliverySheet(
    BuildContext context,
    TrackAssembly assembly,
  ) async {
    if (!assembly.canEditDelivery) {
      _showStyledSnackBar(
        context,
        assembly.status == 'delivered'
            ? tr(
                context,
                ru: 'Доставленная сборка доступна только для просмотра',
                zh: '已送达的集运单仅可查看',
              )
            : _assemblyDeliveryMethodLockedMessage(context),
        isError: true,
      );
      return;
    }

    await showCargoTrackSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => _AssemblyDeliveryEditor(
        standalone: true,
        assembly: assembly,
        deliveryMethod: assembly.deliveryMethod,
        details: _savedDelivery(assembly),
        onSave: (method, details) => _saveAssemblyDeliveryInline(
          sheet,
          assembly,
          deliveryMethod: method,
          previousDeclaredValueKopeks:
              assembly.deliveryMethod == 'transport_company'
              ? assembly.deliveryDeclaredValueKopeks
              : null,
          details: details,
        ),
      ),
    );
  }

  Future<AssemblyDeliveryUpdateResult> _saveAssemblyDeliveryInline(
    BuildContext context,
    TrackAssembly assembly, {
    required String deliveryMethod,
    required int? previousDeclaredValueKopeks,
    required _AssemblyDeliveryDetails details,
  }) async {
    if (!assembly.canSaveDeliveryMethod(deliveryMethod)) {
      return AssemblyDeliveryUpdateResult.methodLocked;
    }

    final container = ProviderScope.containerOf(context, listen: false);
    final routes = container.read(_trackDetailRoutesProvider);
    final declaredValueKopeks = details.declaredValueKopeks;
    final result = await container
        .read(assembliesApiServiceProvider)
        .updateAssemblyDelivery(
          assemblyId: assembly.id,
          expectedTariffId: assembly.expectedTariffId,
          deliveryMethod: deliveryMethod,
          declaredValueUpdate:
              declaredValueKopeks == previousDeclaredValueKopeks
              ? null
              : (kopeks: declaredValueKopeks),
          recipientName: details.recipientName,
          recipientPhone: details.recipientPhone,
          recipientCity: details.recipientCity,
          transportCompanyName: details.transportCompanyName,
        );
    if (!routes.isActive || !context.mounted) return result;
    if (result == AssemblyDeliveryUpdateResult.saved) {
      final methodLabel = deliveryMethod == 'self_pickup'
          ? tr(context, ru: 'Самовывоз', zh: '自提')
          : tr(context, ru: 'Транспортная компания', zh: '物流公司');
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Способ получения: $methodLabel',
          en: 'Method of receipt: $methodLabel',
          be: 'Спосаб атрымання: $methodLabel',
          zh: '收货方式：$methodLabel',
        ),
      );
      if (mounted) _refreshTracks();
    } else if (result == AssemblyDeliveryUpdateResult.methodLocked ||
        result == AssemblyDeliveryUpdateResult.forwardingChanged) {
      if (mounted) _refreshTracks();
    } else {
      _showStyledSnackBar(context, switch (result) {
        AssemblyDeliveryUpdateResult.recipientRequired => tr(
          context,
          ru: 'Проверьте ФИО, телефон и адрес получателя.',
          zh: '请核对收货人姓名、电话和地址。',
        ),
        AssemblyDeliveryUpdateResult.unknown => tr(
          context,
          ru: 'Сохранение не подтверждено. Проверьте связь и откройте сборку заново.',
          zh: '保存结果未确认。请检查网络并重新打开集运单。',
        ),
        _ => tr(
          context,
          ru: 'Ошибка сохранения способа получения',
          zh: '无法保存收货方式',
        ),
      }, isError: true);
    }
    return result;
  }

  Future<bool> _confirmAssemblyReceipt(
    BuildContext context,
    TrackAssembly assembly,
  ) async {
    final confirmed = await _confirmAction(
      context,
      title: tr(context, ru: 'Подтвердить получение?', zh: '确认收货？'),
      subtitle: assembly.number,
      message: tr(
        context,
        ru: assembly.status == 'delivered'
            ? 'Отметка о получении сохранится в истории сборки.'
            : 'После подтверждения статус сборки изменится на «Доставлена».',
        zh: assembly.status == 'delivered'
            ? '确认收货记录将保存在集运单历史中。'
            : '确认后，集运单状态将更改为“已送达”。',
      ),
      cancelLabel: tr(context, ru: 'Отмена', zh: '取消'),
      confirmLabel: tr(context, ru: 'Подтвердить получение', zh: '确认收货'),
    );
    if (!context.mounted || !confirmed) return false;

    final success = await ref
        .read(assembliesApiServiceProvider)
        .confirmAssemblyReceipt(assembly.id);
    if (!context.mounted) return success;
    if (success) {
      _refreshTracks();
      _showStyledSnackBar(
        context,
        tr(context, ru: 'Получение подтверждено', zh: '已确认收货'),
      );
    } else {
      _showStyledSnackBar(
        context,
        tr(context, ru: 'Не удалось подтвердить получение', zh: '无法确认收货'),
        isError: true,
      );
    }
    return success;
  }

  String _currentAssemblyDraftScope() {
    final authScope = ref.read(authProvider);
    return jsonEncode([
      authScope.userDomain,
      authScope.clientId,
      ref.read(activeClientCodeProvider),
      ...(_selectedTracks.keys.toList()..sort()),
    ]);
  }

  List<TrackItem> _selectedAssemblyTracks(List<TrackItem> latestTracks) {
    final byCode = Map<String, TrackItem>.of(_selectedTracks);
    for (final track in latestTracks) {
      if (byCode.containsKey(track.code)) byCode[track.code] = track;
    }
    return byCode.values.toList();
  }

  List<TrackItem>? _resolveSelectedAssemblyTracks() {
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null || _selectedTracks.isEmpty) return null;
    final tracks = _selectedAssemblyTracks(
      ref.read(paginatedTracksProvider(clientCode)).state.tracks,
    );
    if (tracks.any((track) => track.id == null)) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Не удалось проверить все выбранные треки. Обновите список и попробуйте снова.',
          zh: '无法核对全部已选运单，请刷新列表后重试。',
        ),
        isError: true,
      );
      return null;
    }
    return tracks;
  }

  Future<List<TrackItem>?> _reviewAssemblySelection(
    List<TrackItem> selectedTracks, {
    Map<TrackItem, AssemblyTrackRestriction> serverRestrictions = const {},
  }) async {
    final blocked = <TrackItem, AssemblyTrackRestriction>{};
    for (final track in selectedTracks) {
      final restriction =
          serverRestrictions[track] ??
          _assemblyTrackRestriction(track, _returnRequestedTracks);
      if (restriction != null) blocked[track] = restriction;
    }
    if (blocked.isEmpty) return selectedTracks;

    final eligible = selectedTracks
        .where((track) => !blocked.containsKey(track))
        .toList();
    final scope = _currentAssemblyDraftScope();
    final skipBlocked = await showCargoTrackSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => AssemblySelectionWarningSheet(
        blockedTracks: blocked,
        canContinue: eligible.isNotEmpty,
        cancelPhotoRequest: _cancelPhotoRequestOnServer,
      ),
    );
    if (!mounted || scope != _currentAssemblyDraftScope()) return null;
    final excluded = skipBlocked == true
        ? blocked.keys
        : blocked.entries
              .where(
                (entry) =>
                    entry.value == AssemblyTrackRestriction.returnRequested,
              )
              .map((entry) => entry.key);
    setState(() {
      for (final track in excluded) {
        _selectedTracks.remove(track.code);
      }
      if (_selectedTracks.isEmpty) _selectedStatus = null;
    });
    return skipBlocked == true ? eligible : null;
  }

  Future<void> _chooseTracksForAssembly(String clientCode) async {
    final owner = ref.read(authProvider);
    final deselected = <String>{};
    bool sameOwner() {
      if (!mounted || clientCode != ref.read(activeClientCodeProvider)) {
        return false;
      }
      final current = ref.read(authProvider);
      return owner.clientId == current.clientId &&
          owner.userDomain == current.userDomain;
    }

    WidgetBuilder? wizard;
    Completer<bool?>? wizardResult;

    final result = await showCargoTrackSheet<bool>(
      context: context,
      radius: 28,
      builder: (_) => StatefulBuilder(
        builder: (flowContext, setFlowState) {
          if (wizard case final buildWizard?) return buildWizard(flowContext);
          final selected = _selectedTracks.values
              .where(
                (track) =>
                    track.id != null &&
                    _assemblyTrackRestriction(track, _returnRequestedTracks) ==
                        null,
              )
              .toList();
          return _AssemblyTrackPicker(
            clientCode: clientCode,
            returns: _returnRequestedTracks.toSet(),
            selectedTracks: selected,
            onToggle: (code, checked) {
              if (checked) {
                deselected.remove(code);
              } else {
                deselected.add(code);
              }
            },
            onNext: (chosen) async {
              if (!sameOwner()) return;
              deselected.clear();
              setState(() {
                _selectedTracks
                  ..clear()
                  ..addEntries(
                    chosen.map((track) => MapEntry(track.code, track)),
                  );
                _selectedStatus = 'На складе';
              });
              await _openAssemblyForSelection(
                flowContext,
                onBackToTracks: () {
                  setFlowState(() => wizard = null);
                  wizardResult?.complete(false);
                  wizardResult = null;
                },
                presentWizard: (builder) {
                  if (!flowContext.mounted ||
                      ModalRoute.of(flowContext)?.isCurrent != true) {
                    return Future<bool?>.value();
                  }
                  final completion = Completer<bool?>();
                  wizardResult = completion;
                  setFlowState(() => wizard = builder);
                  return completion.future;
                },
              );
            },
          );
        },
      ),
    );
    wizardResult?.complete(result);
    // New picks are committed on Next. On dismissal only apply explicit
    // removals, never infer them from the visible page or search results.
    if (deselected.isNotEmpty && sameOwner()) {
      setState(() {
        _selectedTracks.removeWhere((code, _) => deselected.contains(code));
        if (_selectedTracks.isEmpty) _selectedStatus = null;
      });
    }
  }

  Future<void> _openAssemblyForSelection(
    BuildContext context, {
    VoidCallback? onBackToTracks,
    Future<bool?> Function(WidgetBuilder)? presentWizard,
  }) async {
    if (_openingAssembly) return;
    _openingAssembly = true;
    try {
      final clientCode = ref.read(activeClientCodeProvider);
      if (clientCode == null) return;
      final scope = _currentAssemblyDraftScope();
      // A successful write can make the very same tracks ineligible.
      // Restore a pending review before consulting the updated track list.
      if (!ref.read(assembliesApiServiceProvider).hasPendingAssembly(scope)) {
        await ref
            .read(paginatedTracksProvider(clientCode))
            .loadInitial(silent: true);
        if (!mounted ||
            !context.mounted ||
            scope != _currentAssemblyDraftScope()) {
          return;
        }
        if (presentWizard != null &&
            ModalRoute.of(context)?.isCurrent != true) {
          return;
        }
        final tracks = _resolveSelectedAssemblyTracks();
        if (!mounted || !context.mounted || tracks == null) return;
        final eligible = await _reviewAssemblySelection(tracks);
        if (!mounted || !context.mounted || eligible == null) return;
      }
      if (presentWizard != null && ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      await _showCreateGroupSheet(
        context,
        onBackToTracks: onBackToTracks,
        presentWizard: presentWizard,
      );
    } finally {
      _openingAssembly = false;
    }
  }

  Future<void> _showCreateGroupSheet(
    BuildContext context, {
    VoidCallback? onBackToTracks,
    Future<bool?> Function(WidgetBuilder)? presentWizard,
  }) async {
    AnalyticsService.trackFunnel(
      WorkflowAction.assemblyCreate,
      WorkflowStage.viewed,
    );
    var scope = _currentAssemblyDraftScope();
    final draft = scope == _assemblyDraftScope ? _assemblyDraft : null;
    final selectedPackingIds = <int>{...?draft?.packagingIds};
    bool hasFragileGoods = draft?.fragile ?? false;
    String? placePreference = draft?.placePreference;
    String selectedInsurance = draft?.insured == true ? 'yes' : 'no';
    String? insuranceAmount = draft?.insuranceAmount;
    String goodsDescription = draft?.goodsDescription ?? '';

    final references = await _loadAssemblyReferences(context, scope);
    if (!mounted ||
        !context.mounted ||
        references == null ||
        _assemblyRequests?.scope != scope ||
        scope != _currentAssemblyDraftScope()) {
      return;
    }
    final (tariffs, packagingTypes) = references;

    // Создаём контроллер ДО StatefulBuilder чтобы не терять фокус
    final insuranceAmountController = TextEditingController(
      text: insuranceAmount,
    );
    final goodsDescriptionController = TextEditingController(
      text: goodsDescription,
    );
    final goodsFocus = FocusNode();
    final goodsField = GlobalKey();
    bool correctingReview = false;
    final createAssemblyScrollController = ScrollController();
    int currentStep = draft?.step.clamp(0, 3).toInt() ?? 0;

    final destination = _AssemblyDestination(tariffs, draft);
    final packing = _AssemblyPacking(
      destination,
      packagingTypes,
      selectedPackingIds,
    );
    if (currentStep > 0 && destination.needsPreference) {
      destination.applyPreference(
        ref.read(authProvider).clientId,
        ref.read(clientProfileProvider).value,
      );
    }
    if (!destination.ready ||
        destination.tariff?.id != draft?.tariffId ||
        destination.market?.id != draft?.arrivalMarketId) {
      currentStep = 0;
    }

    if (!context.mounted) return;

    final present =
        presentWizard ??
        (WidgetBuilder builder) => showCargoTrackSheet<bool>(
          context: context,
          radius: 28,
          builder: builder,
        );
    bool savingAssembly = false;
    final apiService = ref.read(assembliesApiServiceProvider);
    AssemblyResolution? submissionCheck = apiService.hasPendingAssembly(scope)
        ? const AssemblyResolution.unavailable()
        : null;
    final productRejections = <int, AssemblyCreateResult>{};
    final updatedRules = <int, TariffProductRules>{};
    bool editingProduct = false;
    AssemblyProductCheck checkProducts(List<TrackItem> tracks) {
      final rejection = productRejections[destination.tariff?.id];
      return AssemblyProductCheck(
        selected: tracks,
        rules:
            updatedRules[destination.tariff?.id] ??
            destination.tariff?.productRules,
        rejection: rejection?.errorCode,
        missingIds: rejection?.blockedTrackIds ?? const {},
      );
    }

    void clearSelectionAndRefresh(String clientCode) {
      _assemblyDraft = null;
      _assemblyDraftScope = null;
      setState(() {
        _selectedTracks.clear();
        _selectedStatus = null;
      });
      _refreshTracks();
      ref.invalidate(assembliesListProvider(clientCode));
    }

    Future<bool> submitAssembly(
      void Function(bool) showProducts,
      Future<void> Function(String?) refreshMarkets,
    ) async {
      final assemblyGoodsDescription = goodsDescriptionController.text.trim();

      if (!context.mounted) return false;
      // Получаем данные для API
      final auth = ref.read(authStateProvider);
      final clientCode = ref.read(activeClientCodeProvider);
      bool sameOwner() {
        final currentAuth = ref.read(authStateProvider);
        return currentAuth.userDomain == auth.userDomain &&
            currentAuth.clientId == auth.clientId &&
            ref.read(activeClientCodeProvider) == clientCode;
      }

      if (clientCode == null) {
        _showStyledSnackBar(
          context,
          tr(context, ru: 'Ошибка: код клиента не найден', zh: '未找到客户代码'),
          isError: true,
        );
        return false;
      }

      final clientId = auth.clientId;

      if (clientId == null) {
        _showStyledSnackBar(
          context,
          tr(context, ru: 'Ошибка: нет данных клиента', zh: '客户信息不可用'),
          isError: true,
        );
        return false;
      }

      if (scope != _currentAssemblyDraftScope()) return false;
      bool stillCurrent() =>
          mounted && context.mounted && scope == _currentAssemblyDraftScope();
      Future<AssemblyResolution?> checkSubmission() async {
        final result = await apiService.resolveAssembly(scope);
        if (!stillCurrent()) return null;
        submissionCheck = result;
        if (createAssemblyScrollController.hasClients) {
          createAssemblyScrollController.jumpTo(0);
        }
        return result;
      }

      final checkedScope = scope;
      AssemblyResolution? verification;
      if (apiService.hasPendingAssembly(scope)) {
        verification = await checkSubmission();
        if (!mounted || !context.mounted || verification?.missing != true) {
          return false;
        }
        submissionCheck = null;
      }
      if (!destination.ready) return false;
      // A pending write is always checked against the original body first.
      // Never send a replacement until the customer has reviewed the changes.
      if (!packing.canSubmit) {
        currentStep = 2;
        return false;
      }
      final resolvedTracks = _resolveSelectedAssemblyTracks();
      if (!mounted || !context.mounted || resolvedTracks == null) return false;
      final selectedTracks = await _reviewAssemblySelection(resolvedTracks);
      if (!mounted || !context.mounted || !sameOwner()) return false;
      scope = _currentAssemblyDraftScope();
      if (selectedTracks == null) return false;
      final products = checkProducts(selectedTracks);
      if (products.needsIndividualItems ||
          (products.needsDescription && assemblyGoodsDescription.isEmpty)) {
        showProducts(products.needsDescription);
        return false;
      }

      final selectedTrackIds = selectedTracks.map((t) => t.id!).toList();

      // Фотоотчёты блокируются серверной проверкой выше. Вопросы можно отменить.
      final tracksWithActiveTasks = selectedTracks
          .where((t) => t.activeQuestion?.isActive == true)
          .toList();

      if (tracksWithActiveTasks.isNotEmpty) {
        if (!context.mounted) return false;
        final proceed = await showCargoTrackSheet<bool>(
          context: context,
          builder: (sheetCtx) {
            return _TrackSheetSurface(
              icon: Icons.task_alt_rounded,
              title: tr(context, ru: 'Незавершённые задачи', zh: '未完成的任务'),
              subtitle: tr(
                context,
                ru: 'Перед созданием сборки нужно подтвердить действие',
                zh: '创建集运单前请确认此操作',
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TrackSheetNoticeCard(
                    icon: Icons.info_outline_rounded,
                    text: tr(
                      context,
                      ru: 'Есть треки (${tracksWithActiveTasks.length} шт.) с неотвеченными вопросами. Если создать сборку, эти вопросы будут отменены.',
                      en: 'There are parcels (${tracksWithActiveTasks.length}) with unanswered questions. If you build a shipment, these questions will be cancelled.',
                      be: 'Ёсць трэкі (${tracksWithActiveTasks.length} шт.) з неадказнымі пытаннямі. Калі стварыць зборку, гэтыя пытанні будуць адмененыя.',
                      zh: '有 ${tracksWithActiveTasks.length} 个运单存在未回答的问题。创建打包单将取消这些问题。',
                    ),
                    color: Colors.orange.shade800,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _TrackSheetSecondaryButton(
                          label: tr(context, ru: 'Отменить', zh: '取消'),
                          onTap: () => Navigator.of(sheetCtx).pop(false),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TrackSheetPrimaryButton(
                          label: tr(context, ru: 'Создать', zh: '创建'),
                          icon: Icons.inventory_2_rounded,
                          onTap: () => Navigator.of(sheetCtx).pop(true),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );

        if (proceed != true) return false;
        if (!context.mounted) return false;

        // The server cancels questions atomically with successful creation.
      }

      if (!mounted ||
          !context.mounted ||
          !sameOwner() ||
          scope != _currentAssemblyDraftScope()) {
        return false;
      }
      // Берём clientCodeId из выбранных треков, а не из dropdown (чтобы не привязать к NOCODE)
      final trackClientCodeId = selectedTracks.firstOrNull?.clientCodeId;
      final clientCodeId =
          trackClientCodeId ?? ref.read(activeClientCodeIdProvider);
      final createResult = await apiService.createAssembly(
        clientId: clientId,
        draftScope: scope,
        verification: scope == checkedScope ? verification : null,
        clientCodeId: clientCodeId,
        clientCode: clientCodeId == null ? clientCode : null,
        tariffId: destination.tariff?.id,
        expectedForwardingRevision: destination.tariff?.forwardingRevision,
        arrivalMarketId: destination.market?.id,
        packagingTypeIds: selectedPackingIds.toList(),
        hasFragileGoods: hasFragileGoods,
        placePreference: placePreference!,
        supportsPackagingRemovalTargets:
            destination.tariff?.supportsPackagingRemovalTargets == true,
        hasInsurance: selectedInsurance == 'yes',
        insuranceAmount: selectedInsurance == 'yes' && insuranceAmount != null
            ? double.tryParse(insuranceAmount!)
            : null,
        goodsDescription:
            products.showDescription && assemblyGoodsDescription.isNotEmpty
            ? assemblyGoodsDescription
            : null,
        trackIds: selectedTrackIds,
        cancelPendingQuestions: tracksWithActiveTasks.isNotEmpty,
      );
      if (!mounted ||
          !context.mounted ||
          scope != _currentAssemblyDraftScope()) {
        return false;
      }

      if (createResult.outcomeUnknown ||
          (createResult.errorCode == 'ASSEMBLY_TRACKS_UNAVAILABLE' &&
              apiService.hasPendingAssembly(scope))) {
        final check = await checkSubmission();
        if (!mounted ||
            !context.mounted ||
            createResult.outcomeUnknown ||
            check?.missing != true) {
          return false;
        }
        submissionCheck = null;
      }
      final assembly = createResult.assembly;
      if (assembly != null) {
        if (!context.mounted) return false;
        _showStyledSnackBar(
          context,
          createResult.assemblies.length > 1
              ? tr(
                  context,
                  ru: 'Созданы сборки: ${createResult.assemblies.map((item) => item.number).join(', ')}',
                  en: 'Shipment: ${createResult.assemblies.map((item) => item.number).join(', ')}',
                  be: 'Створаны зборкі: ${createResult.assemblies.map((item) => item.number).join(', ')}',
                  zh: '已创建打包单：${createResult.assemblies.map((item) => item.number).join(', ')}',
                )
              : tr(
                  context,
                  ru: 'Сборка ${assembly.number} создана',
                  en: 'Shipment ${assembly.number} created',
                  be: 'Зборка ${assembly.number} створана',
                  zh: '打包单 ${assembly.number} 已创建',
                ),
        );
        clearSelectionAndRefresh(clientCode);
        return true;
      } else {
        if (createResult.errorCode?.startsWith('FORWARDING_') == true) {
          _showStyledSnackBar(
            context,
            _forwardingChanged(context),
            isError: true,
          );
          await refreshMarkets(null);
          return false;
        }
        if (cargoMarketErrors.contains(createResult.errorCode)) {
          await refreshMarkets(createResult.errorCode);
          return false;
        }
        // The server may have fresher tariff flags or track contents.
        if (const {
          'ASSEMBLY_PRODUCT_INFO_REQUIRED',
          'TRACK_PRODUCT_PHOTO_REQUIRED',
          'TRACK_PRODUCT_INFO_REQUIRED',
          'TRACK_PRODUCT_PRICE_REQUIRED',
          'ASSEMBLY_GOODS_DESCRIPTION_NOT_ALLOWED',
        }.contains(createResult.errorCode)) {
          final id = destination.tariff!.id;
          if (createResult.productRules case final rules?) {
            updatedRules[id] = rules;
          }
          productRejections[id] = createResult;
          showProducts(checkProducts(selectedTracks).needsDescription);
          return false;
        }
        final rejection = switch (createResult.errorCode) {
          trackWarehouseArrivalCooldownCode =>
            AssemblyTrackRestriction.warehouseArrival,
          'TRACK_PHOTO_REQUEST_PENDING' =>
            AssemblyTrackRestriction.photoPending,
          'TRACK_PHOTO_REQUEST_COOLDOWN' =>
            AssemblyTrackRestriction.photoCooldown,
          'ASSEMBLY_TRACKS_UNAVAILABLE' => AssemblyTrackRestriction.unavailable,
          _ => null,
        };
        if (rejection != null && createResult.blockedTrackIds.isNotEmpty) {
          final restrictions = <TrackItem, AssemblyTrackRestriction>{};
          final tracks = <TrackItem>[];
          final tracksApi = ref.read(tracksApiServiceProvider);
          for (final selectedTrack in selectedTracks) {
            final id = selectedTrack.id!;
            if (createResult.blockedTrackIds.contains(id)) {
              final track = rejection == AssemblyTrackRestriction.photoPending
                  ? (await tracksApi.getTrackById(id)) ?? selectedTrack
                  : selectedTrack;
              if (!mounted ||
                  !context.mounted ||
                  scope != _currentAssemblyDraftScope()) {
                return false;
              }
              restrictions[track] =
                  createResult.returnRequestedTrackIds.contains(id)
                  ? AssemblyTrackRestriction.returnRequested
                  : rejection;
              tracks.add(track);
            } else {
              tracks.add(selectedTrack);
            }
          }
          if (restrictions.isNotEmpty) {
            await _reviewAssemblySelection(
              tracks,
              serverRestrictions: restrictions,
            );
            if (!mounted || !context.mounted || !sameOwner()) return false;
            scope = _currentAssemblyDraftScope();
            return false;
          }
        }
        final message =
            createResult.message ??
            (createResult.errorCode == trackWarehouseArrivalCooldownCode
                ? tr(
                    context,
                    ru: 'Этот трек только поступил на склад. Отправить его можно завтра.',
                    zh: '该运单今天刚入库，明天可申请发货。',
                  )
                : tr(context, ru: 'Ошибка создания сборки', zh: '创建集运单失败'));
        _showStyledSnackBar(
          context,
          '$message\n${tr(context, ru: 'Настройки сохранены в форме. Повторите отправку.', zh: '设置已保留在表单中，请重试。')}',
          isError: true,
        );
      }
      return false;
    }

    Widget buildWizard(BuildContext sheetContext) {
      return _assemblyWizardBuilder(
        destination: destination,
        onTariffStep: () => currentStep == 0,
        builder: (sheetContext, setSheetState) {
          final stepTitles = [
            tr(context, ru: 'Тариф и страховка', zh: '运价与保险'),
            tr(context, ru: 'Груз', zh: '货物'),
            tr(context, ru: 'Упаковка', zh: '包装'),
            tr(context, ru: 'Проверьте сборку', zh: '确认集运单'),
          ];
          final count = _selectedTracks.length;
          final countLabel = cargoTrackCount(context, count);
          final design = CargoDesign(sheetContext);
          packing.reconcile();
          if (!packing.canSubmit &&
              currentStep == 3 &&
              !apiService.hasPendingAssembly(scope) &&
              submissionCheck?.number == null) {
            currentStep = 2;
          }
          final showFragileAddonRecommendation =
              hasFragileGoods && packing.recommendAddon;
          final showFragilePackagingRisk =
              hasFragileGoods && packing.fragileRisk;

          final loadedTracks =
              _currentNotifier?.state.tracks ?? const <TrackItem>[];
          final products = checkProducts(_selectedAssemblyTracks(loadedTracks));
          final hasAssemblyGoodsDescription = goodsDescription
              .trim()
              .isNotEmpty;
          final missingDescription =
              products.needsDescription && !hasAssemblyGoodsDescription;
          final productInfoRequirementSatisfied =
              !products.needsIndividualItems && !missingDescription;
          Future<void> editProduct(MissingProduct item) async {
            if (editingProduct ||
                savingAssembly ||
                destination.refreshing ||
                !mounted ||
                scope != _currentAssemblyDraftScope()) {
              return;
            }
            final id = destination.tariff?.id;
            final policy = products.rules;
            editingProduct = true;
            try {
              FocusScope.of(sheetContext).unfocus();
              final updated = await _editTrackProduct(
                sheetContext,
                item.track,
                productIndex: item.index,
                requireNameQuantity: policy.nameQuantity,
                requirePhoto: policy.photo,
                requirePrice: policy.price,
              );
              if (!mounted ||
                  !sheetContext.mounted ||
                  updated == null ||
                  scope != _currentAssemblyDraftScope()) {
                return;
              }
              setSheetState(() {
                _selectedTracks[updated.code] = updated;
                productRejections.remove(id);
              });
            } finally {
              editingProduct = false;
            }
          }

          void showProducts(bool focusDescription) {
            if (!sheetContext.mounted) return;
            setSheetState(() {
              if (currentStep == 3) correctingReview = true;
              currentStep = 0;
              destination.expanded = false;
            });
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!sheetContext.mounted || currentStep != 0) return;
              final field = goodsField.currentContext;
              if (focusDescription && field != null) {
                goodsFocus.requestFocus();
                Scrollable.ensureVisible(field, alignment: 0.35);
              } else if (createAssemblyScrollController.hasClients) {
                createAssemblyScrollController.jumpTo(0);
              }
            });
          }

          Future<void> refreshMarkets(String? code) async {
            if (!sheetContext.mounted || destination.refreshing || !mounted) {
              return;
            }
            FocusScope.of(sheetContext).unfocus();
            setSheetState(() {
              if (currentStep == 3) correctingReview = true;
              currentStep = 0;
              packing.reject(code);
              destination.startRefresh(code);
            });
            if (createAssemblyScrollController.hasClients) {
              createAssemblyScrollController.jumpTo(0);
            }
            List<Tariff>? updated;
            try {
              updated = await ref.refresh(tariffsProvider.future);
            } catch (_) {
              // Keep the draft and require an explicit retry of this read.
            }
            if (!mounted ||
                !sheetContext.mounted ||
                scope != _currentAssemblyDraftScope()) {
              return;
            }
            setSheetState(() => destination.finishRefresh(updated));
          }

          final canSubmit =
              placePreference != null &&
              packing.canSubmit &&
              destination.ready &&
              productInfoRequirementSatisfied &&
              (selectedInsurance == 'no' ||
                  (selectedInsurance == 'yes' &&
                      insuranceAmount?.isNotEmpty == true));
          final pendingReview =
              currentStep == 3 && apiService.hasPendingAssembly(scope);
          final canContinue = switch (currentStep) {
            0 =>
              destination.ready &&
                  productInfoRequirementSatisfied &&
                  (selectedInsurance == 'no' ||
                      (selectedInsurance == 'yes' &&
                          insuranceAmount?.isNotEmpty == true)),
            1 => placePreference != null,
            2 => packing.canContinue,
            _ => pendingReview || canSubmit,
          };

          void goToStep(int value) {
            setSheetState(() {
              correctingReview = false;
              if (currentStep == 2 && value == 3) packing.confirm();
              currentStep = value.clamp(0, 3).toInt();
            });
            if (createAssemblyScrollController.hasClients) {
              createAssemblyScrollController.animateTo(
                0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
              );
            }
          }

          Widget optionMark(bool selected, {bool square = false}) => Icon(
            square
                ? (selected
                      ? Icons.check_box_rounded
                      : Icons.check_box_outline_blank_rounded)
                : (selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked),
            size: 20,
            color: selected ? design.ink : design.border,
          );

          Widget placeOption(String value, String label) {
            final selected = placePreference == value;
            return TrainingTarget(
              id: 'assembly.places.$value',
              child: TrainingTarget(
                id: selected
                    ? 'assembly.places.selected'
                    : 'assembly.places.$value.unselected',
                child: TrainingTarget(
                  id:
                      selected ||
                          (placePreference == null &&
                              value == 'single_if_possible')
                      ? 'assembly.places'
                      : 'assembly.places.$value.option',
                  child: _CargoModalRow(
                    title: label,
                    height: 40,
                    selected: selected,
                    trailing: optionMark(selected),
                    onTap: () => setSheetState(() => placePreference = value),
                  ),
                ),
              ),
            );
          }

          Widget packagingOptionTile(
            PackagingType packaging, {
            required bool selected,
            required bool primary,
          }) {
            final warning =
                hasFragileGoods && !packaging.suitableForFragileGoods;
            final unit = switch (packaging.unitLabel) {
              'шт.' || 'шт' => tr(
                context,
                ru: packaging.unitLabel,
                zh: '件',
                en: 'pcs',
                be: 'шт.',
              ),
              'кг' => tr(context, ru: 'кг', zh: '公斤', en: 'kg', be: 'кг'),
              'м' => tr(context, ru: 'м', zh: '米', en: 'm', be: 'м'),
              _ => packaging.unitLabel,
            };
            final description = [
              if (warning)
                tr(
                  context,
                  ru: 'Не подходит для хрупких товаров',
                  zh: '不适合易碎品',
                ),
              if (packaging.suitableForFragileGoods)
                tr(context, ru: 'Подходит для хрупких товаров', zh: '适合易碎品'),
              if (packaging.baseCost > 0)
                '\$${packaging.baseCost.toStringAsFixed(2)} / $unit',
            ].join(' · ');
            return _CargoModalRow(
              title: packaging.localizedName(isZh(context)),
              description: description.isEmpty ? null : description,
              selected: selected,
              height: primary ? 54 : 40,
              trailing: optionMark(selected, square: !primary),
              onTap: () => setSheetState(() => packing.toggle(packaging)),
            );
          }

          Widget tariffBody() {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                _AssemblyTariffPanel(
                  destination: destination,
                  products: products,
                  onToggle: () => setSheetState(
                    () => destination.expanded = !destination.expanded,
                  ),
                  onSelect: (option) => setSheetState(() {
                    if (destination.tariff?.id != option.id) {
                      correctingReview = false;
                    }
                    destination.select(option, keepId: destination.explicitId);
                  }),
                ),
                if (destination.markets != null ||
                    destination.forwardingUnavailable ||
                    destination.problem != null ||
                    destination.failed ||
                    destination.refreshing ||
                    destination.tariffs.isEmpty)
                  _AssemblyMarketPicker(
                    destination: destination,
                    onChoose: (market) =>
                        setSheetState(() => destination.choose(market)),
                    onRefresh: () => refreshMarkets(null),
                  ),
                if (productRejections[destination.tariff?.id]?.errorCode ==
                    'ASSEMBLY_GOODS_DESCRIPTION_NOT_ALLOWED')
                  _TrackSheetNoticeCard(
                    icon: Icons.info_outline_rounded,
                    text: tr(
                      context,
                      ru: 'Условия тарифа изменились. Общий список не отправится. Проверьте товары в треках.',
                      zh: '运价要求已更新，不会提交整单清单。请核对各运单的商品信息。',
                    ),
                    color: design.statusInk('return_requested'),
                  ),
                if (products.showDescription)
                  TrainingTarget(
                    key: goodsField,
                    id: 'assembly.goods-description',
                    child: TrainingTarget(
                      id: hasAssemblyGoodsDescription
                          ? 'assembly.goods-description.filled'
                          : 'assembly.required.goods-description',
                      child: _CargoLabeledField(
                        label: products.needsDescription
                            ? tr(context, ru: 'Описание товаров', zh: '商品描述')
                            : tr(
                                context,
                                ru: 'Общий список товаров (необязательно)',
                                zh: '整单商品清单（选填）',
                              ),
                        hint: tr(
                          context,
                          ru: 'Например: 3 футболки по 50 ¥, 2 пары джинсов по 120 ¥',
                          zh: '例如：T恤3件，每件50元；牛仔裤2条，每条120元',
                        ),
                        controller: goodsDescriptionController,
                        focusNode: goodsFocus,
                        requiredEmpty: missingDescription,
                        onChanged: (value) => setSheetState(
                          () => goodsDescription = value.trim(),
                        ),
                      ),
                    ),
                  ),
                if (products.needsIndividualItems ||
                    (!products.rules.legacy && missingDescription))
                  _AssemblyMissingProducts(
                    check: products,
                    onEdit: editProduct,
                  ),
                _CargoPanel(
                  children: [
                    _CargoModalRow(
                      title: tr(context, ru: 'Добавить страховку', zh: '添加保险'),
                      description: tr(
                        context,
                        ru: 'Для страхования укажите стоимость груза в юанях.',
                        zh: '投保时请填写货物的人民币价值。',
                      ),
                      height: 70,
                      trailing: TrainingTarget(
                        id: 'assembly.insurance',
                        child: _CargoModalSwitch(
                          label: tr(
                            context,
                            ru: 'Добавить страховку',
                            zh: '添加保险',
                          ),
                          value: selectedInsurance == 'yes',
                          onChanged: (value) => setSheetState(
                            () => selectedInsurance = value ? 'yes' : 'no',
                          ),
                        ),
                      ),
                    ),
                    if (selectedInsurance == 'yes')
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                        child: TrainingTarget(
                          id: 'assembly.insurance-amount',
                          child: TrainingTarget(
                            id: insuranceAmount?.isNotEmpty == true
                                ? 'assembly.insurance-amount.filled'
                                : 'assembly.required.insurance-amount',
                            child: _CargoLabeledField(
                              label: tr(
                                context,
                                ru: 'Стоимость груза в юанях',
                                zh: '货物价值（人民币）',
                              ),
                              hint: tr(
                                context,
                                ru: 'Например, 1500',
                                zh: '例如 1500',
                              ),
                              controller: insuranceAmountController,
                              numeric: true,
                              onChanged: (value) =>
                                  setSheetState(() => insuranceAmount = value),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          }

          Widget heading(String label) => Text(
            label,
            style: design.text(15, FontWeight.w800, lineHeight: 20),
          );

          Widget cargoBody() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              _CargoPanel(
                children: [
                  _CargoModalRow(
                    title: tr(context, ru: 'Есть хрупкие товары', zh: '包含易碎品'),
                    description: tr(
                      context,
                      ru: 'Склад учтёт это при упаковке.',
                      zh: '仓库将在打包时考虑。',
                    ),
                    height: 53,
                    trailing: _CargoModalSwitch(
                      label: tr(
                        context,
                        ru: 'Есть хрупкие товары',
                        zh: '包含易碎品',
                      ),
                      value: hasFragileGoods,
                      onChanged: (value) =>
                          setSheetState(() => hasFragileGoods = value),
                    ),
                  ),
                ],
              ),
              heading(tr(context, ru: 'Количество мест', zh: '件数')),
              _CargoPanel(
                children: [
                  TrainingTarget(
                    id: placePreference == null
                        ? 'assembly.required.places'
                        : 'assembly.places.chosen',
                    child: placeOption(
                      'single_if_possible',
                      tr(context, ru: 'По возможности 1 место', zh: '尽量合为1件'),
                    ),
                  ),
                  const _CargoDivider(),
                  placeOption(
                    'split_allowed',
                    tr(context, ru: 'Можно разделить', zh: '允许分件'),
                  ),
                ],
              ),
              Text(
                tr(
                  context,
                  ru: 'Склад определит итоговое количество мест с учётом состава груза.',
                  zh: '最终件数由仓库根据货物组成决定。',
                ),
                style: design.text(
                  13,
                  FontWeight.w600,
                  color: design.secondary,
                  lineHeight: 17,
                ),
              ),
            ],
          );

          Widget packingChoices(
            List<PackagingType> choices, {
            required bool primary,
          }) => _CargoPanel(
            children: [
              if (choices.isEmpty)
                _CargoModalRow(
                  title: primary
                      ? tr(context, ru: 'Нет доступной упаковки', zh: '暂无可用包装')
                      : tr(
                          context,
                          ru: 'Дополнительная защита недоступна',
                          zh: '暂无额外防护材料',
                        ),
                ),
              for (var i = 0; i < choices.length; i++) ...[
                if (i > 0) const _CargoDivider(),
                if (!primary)
                  packagingOptionTile(
                    choices[i],
                    selected: selectedPackingIds.contains(choices[i].id),
                    primary: false,
                  )
                else
                  TrainingTarget(
                    id: i == 0
                        ? 'assembly.packaging'
                        : 'assembly.packaging.${choices[i].id}',
                    child: TrainingTarget(
                      id: selectedPackingIds.contains(choices[i].id)
                          ? 'assembly.packaging.selected'
                          : 'assembly.packaging.${choices[i].id}.unselected',
                      child: TrainingTarget(
                        id: !packing.hasPrimary && i == 0
                            ? 'assembly.required.packaging'
                            : 'assembly.packaging.${choices[i].id}.choice',
                        child: packagingOptionTile(
                          choices[i],
                          selected: selectedPackingIds.contains(choices[i].id),
                          primary: true,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          );

          Widget packingBody() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [
              if (cargoMarketMessage(context, packing.reviewReason)
                  case final message?)
                _TrackSheetNoticeCard(
                  icon: Icons.info_outline_rounded,
                  text: message,
                  color: design.statusInk('return_requested'),
                ),
              heading(tr(context, ru: 'Основная упаковка', zh: '主要包装')),
              packingChoices(packing.primary, primary: true),
              heading(tr(context, ru: 'Дополнительная защита', zh: '额外防护')),
              packingChoices(packing.addons, primary: false),
              CargoModalNotice(
                icon: Icons.info_outline_rounded,
                title: tr(context, ru: 'Вес и габариты', zh: '重量和尺寸'),
                message: tr(
                  context,
                  ru: 'Упаковка влияет на фактический вес и размер груза.',
                  zh: '包装会影响货物的实际重量和尺寸。',
                ),
              ),
              if (showFragileAddonRecommendation)
                _TrackSheetNoticeCard(
                  icon: Icons.health_and_safety_outlined,
                  text: tr(
                    context,
                    ru: 'Для хрупкого груза лучше добавить подходящую защиту.',
                    zh: '建议为易碎品添加适当防护。',
                  ),
                  color: design.statusInk('return_requested'),
                ),
            ],
          );

          Widget reviewBody() {
            final facts = [
              (
                tr(context, ru: 'Тариф', zh: '运价'),
                destination.tariff?.localizedName(isZh(context)) ?? '—',
              ),
              if (destination.tariff?.forwardingPolicy case final policy?)
                (
                  tr(context, ru: 'Получение', zh: '收货方式'),
                  forwardingText(context, policy),
                ),
              if (destination.market case final market?)
                (_arrivalLabel(context), _marketName(context, market)),
              (
                tr(context, ru: 'Товары', zh: '商品'),
                products.showDescription && hasAssemblyGoodsDescription
                    ? goodsDescription
                    : tr(context, ru: 'По данным треков', zh: '根据运单信息'),
              ),
              (
                tr(context, ru: 'Упаковка', zh: '包装'),
                packing.names(isZh(context)),
              ),
              (
                tr(context, ru: 'Места', zh: '件数'),
                switch (placePreference) {
                  'single_if_possible' => tr(
                    context,
                    ru: 'По возможности 1',
                    zh: '尽量合为1件',
                  ),
                  'split_allowed' => tr(
                    context,
                    ru: 'Можно разделить',
                    zh: '允许分件',
                  ),
                  _ => '—',
                },
              ),
              (
                tr(context, ru: 'Хрупкий груз', zh: '易碎货物'),
                hasFragileGoods
                    ? tr(context, ru: 'Да', zh: '是')
                    : tr(context, ru: 'Нет', zh: '否'),
              ),
              (
                tr(context, ru: 'Страховка', zh: '保险'),
                selectedInsurance == 'yes'
                    ? '${insuranceAmount ?? ''} ¥'
                    : tr(context, ru: 'Нет', zh: '否'),
              ),
            ];
            return _AssemblyReviewTicket(
              countLabel: countLabel,
              codes: _selectedTracks.keys,
              facts: facts,
              check: submissionCheck,
              checking: savingAssembly && submissionCheck != null,
            );
          }

          Widget buildWizardFooter() {
            if (submissionCheck?.number != null) {
              return _TrackSheetPrimaryButton(
                label: tr(sheetContext, ru: 'Закрыть', zh: '关闭'),
                icon: Icons.close,
                showIcon: false,
                onTap: () => Navigator.of(sheetContext).pop(true),
              );
            }
            void back() {
              if (savingAssembly) return;
              if (currentStep > 0) {
                goToStep(currentStep - 1);
              } else if (onBackToTracks case final showPicker?) {
                showPicker();
              } else {
                Navigator.of(sheetContext).pop(false);
              }
            }

            final needsProducts =
                !pendingReview &&
                !productInfoRequirementSatisfied &&
                (currentStep == 0 || currentStep == 3);
            final resumeReview =
                currentStep == 0 && correctingReview && canSubmit;
            final nextStep = resumeReview ? 3 : currentStep + 1;
            String actionLabel() {
              if (savingAssembly) {
                if (submissionCheck != null) {
                  return tr(context, ru: 'Проверяем сборку…', zh: '正在核对集运单…');
                }
                return tr(context, ru: 'Создаём сборку…', zh: '正在创建打包单…');
              }
              if (needsProducts) {
                if (missingDescription) {
                  return tr(context, ru: 'Описать товары', zh: '填写商品描述');
                }
                return currentStep == 0
                    ? tr(context, ru: 'Заполнить данные', zh: '填写商品信息')
                    : tr(context, ru: 'Проверить товары', zh: '核对商品');
              }
              if (resumeReview) {
                return tr(context, ru: 'К проверке сборки', zh: '返回确认集运单');
              }
              return currentStep < 3
                  ? tr(context, ru: 'Далее', zh: '下一步')
                  : tr(context, ru: 'Отправить на сборку', zh: '提交打包');
            }

            Widget? notice;
            if (currentStep == 3 && showFragilePackagingRisk) {
              notice = _TrackSheetNoticeCard(
                icon: Icons.warning_amber_rounded,
                text: tr(
                  context,
                  ru: 'Некоторые выбранные материалы не подходят для хрупких товаров. Рекомендуем выбрать более надежную упаковку или добавить защиту.',
                  zh: '部分所选材料不适合易碎品，建议选择更可靠的包装或增加防护。',
                ),
                color: Colors.deepOrange.shade700,
              );
            } else if (currentStep == 3 && showFragileAddonRecommendation) {
              notice = _TrackSheetNoticeCard(
                icon: Icons.info_outline_rounded,
                text: tr(
                  context,
                  ru: 'Для хрупкого груза лучше добавить подходящую защиту, чтобы снизить риск повреждений.',
                  zh: '建议为易碎货物增加适当防护，以降低损坏风险。',
                ),
                color: Colors.orange.shade800,
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (notice != null) ...[notice, const SizedBox(height: 10)],
                CargoAssemblyActions(
                  back: TrainingTarget(
                    id: 'assembly.wizard.back-to-tariff',
                    onActivate: back,
                    child: TrainingTarget(
                      id: currentStep == 3
                          ? 'assembly.wizard.back-to-packaging'
                          : 'assembly.wizard.back',
                      onActivate: back,
                      child: _TrackSheetSecondaryButton(
                        label: currentStep > 0 || onBackToTracks != null
                            ? tr(context, ru: 'Назад', zh: '上一步')
                            : tr(context, ru: 'Закрыть', zh: '关闭'),
                        onTap: back,
                      ),
                    ),
                  ),
                  next: TrainingTarget(
                    id: currentStep == 3
                        ? 'assembly.review'
                        : 'assembly.wizard.next',
                    child: TrainingTarget(
                      id: 'assembly.wizard.next.$currentStep',
                      child: TrainingTarget(
                        id: canContinue
                            ? 'assembly.wizard.ready.$currentStep'
                            : 'assembly.wizard.waiting.$currentStep',
                        onActivate: canContinue && currentStep < 3
                            ? () => goToStep(nextStep)
                            : null,
                        child: _TrackSheetPrimaryButton(
                          label: actionLabel(),
                          icon: currentStep < 3
                              ? Icons.arrow_forward_rounded
                              : Icons.inventory_2_rounded,
                          showIcon: false,
                          onTap: needsProducts && !savingAssembly
                              ? () {
                                  if (products.needsIndividualItems &&
                                      currentStep == 0) {
                                    editProduct(products.missing.first);
                                  } else {
                                    showProducts(missingDescription);
                                  }
                                }
                              : canContinue && !savingAssembly
                              ? () async {
                                  if (savingAssembly ||
                                      destination.refreshing) {
                                    return;
                                  }
                                  if (currentStep < 3) {
                                    goToStep(nextStep);
                                    return;
                                  }
                                  setSheetState(() => savingAssembly = true);
                                  try {
                                    final created = await submitAssembly(
                                      showProducts,
                                      refreshMarkets,
                                    );
                                    if (!sheetContext.mounted) return;
                                    if (created) {
                                      Navigator.of(sheetContext).pop(true);
                                    }
                                  } catch (_) {
                                    if (!sheetContext.mounted) return;
                                    _showStyledSnackBar(
                                      sheetContext,
                                      tr(
                                        sheetContext,
                                        ru: 'Не удалось создать сборку. Данные остались в форме.',
                                        zh: '无法创建打包单，数据已保留在表单中。',
                                      ),
                                      isError: true,
                                    );
                                  } finally {
                                    if (sheetContext.mounted) {
                                      setSheetState(
                                        () => savingAssembly = false,
                                      );
                                    }
                                  }
                                }
                              : null,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }

          return PopScope(
            canPop: !savingAssembly,
            child: _TrackSheetSurface(
              icon: Icons.inventory_2_rounded,
              title: submissionCheck?.number == null
                  ? tr(context, ru: 'Создать сборку', zh: '创建集运单')
                  : tr(context, ru: 'Готово', zh: '已完成'),
              subtitle: '',
              keyboardAware: true,
              scrollController: createAssemblyScrollController,
              sectionGap: 12,
              footerBottom: 22,
              header: submissionCheck?.number != null
                  ? null
                  : CargoAssemblyHeader(
                      label: stepTitles[currentStep],
                      step: currentStep + 2,
                      count: currentStep == 3 ? null : count,
                    ),
              footer: buildWizardFooter(),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              child: switch (currentStep) {
                0 => tariffBody(),
                1 => cargoBody(),
                2 => packingBody(),
                _ => reviewBody(),
              },
            ),
          );
        },
      );
    }

    final result = await present(
      (sheetContext) => NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          // The sheet consumes the keyboard inset. Follow its actual viewport
          // after resize, keeping the entire input above the pinned actions.
          final field = goodsField.currentContext;
          if (notification.depth == 0 && goodsFocus.hasFocus && field != null) {
            Scrollable.ensureVisible(
              field,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            );
          }
          return false;
        },
        child: buildWizard(sheetContext),
      ),
    );

    final assemblyGoodsDescription = goodsDescriptionController.text.trim();
    if (submissionCheck?.number != null &&
        mounted &&
        scope == _currentAssemblyDraftScope()) {
      final code = ref.read(activeClientCodeProvider);
      if (code != null) clearSelectionAndRefresh(code);
    } else if (result != true &&
        mounted &&
        scope == _currentAssemblyDraftScope()) {
      _assemblyDraftScope = scope;
      _assemblyDraft = AssemblyFormDraft(
        tariffId: destination.tariff?.id,
        arrivalMarketId: destination.market?.id,
        explicitArrivalMarket: destination.explicitId != null,
        packagingIds: selectedPackingIds,
        fragile: hasFragileGoods,
        placePreference: placePreference,
        insured: selectedInsurance == 'yes',
        insuranceAmount: insuranceAmountController.text,
        goodsDescription: assemblyGoodsDescription,
        step: currentStep,
      );
    }
    _disposeAfterBottomSheetClose([
      insuranceAmountController.dispose,
      goodsDescriptionController.dispose,
      goodsFocus.dispose,
      createAssemblyScrollController.dispose,
    ]);
  }

  Future<TrackItem?> _editTrackProduct(
    BuildContext context,
    TrackItem track, {
    int productIndex = 0,
    bool requireNameQuantity = false,
    bool requirePhoto = false,
    bool requirePrice = false,
  }) {
    final container = ProviderScope.containerOf(context, listen: false);
    final routes = container.read(_trackDetailRoutesProvider);
    final products = track.allProductInfos;
    final local = _productInfos[track.code];
    final product =
        products.elementAtOrNull(productIndex) ?? local?.toProduct();
    // Фото сохраняется отдельным запросом. При повторе после отказа PUT
    // уже загруженный файл повторно не отправляем.
    XFile? uploadedFile;
    String? uploadedUrl;
    if (!routes.isActive ||
        productIndex < 0 ||
        (productIndex != 0 && product == null) ||
        (products.length > 1 && product?.id == null)) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Обновите трек и откройте товар ещё раз.',
          zh: '请刷新运单后重新打开商品。',
        ),
        isError: true,
      );
      return Future.value(null);
    }
    return _showClientTrackSheet<TrackItem>(
      context: context,
      routes: routes,
      builder: (sheet) => _CargoTrackProductEditor(
        trackCode: products.length > 1
            ? '${track.code} · ${productIndex + 1}/${products.length}'
            : track.code,
        product: product,
        requireNameQuantity: requireNameQuantity,
        requirePhoto: requirePhoto,
        requirePrice: requirePrice,
        onSave: (name, quantity, price, image) async {
          if (!routes.isActive || !sheet.mounted) return null;
          if (image != null &&
              track.id != null &&
              !identical(image, uploadedFile)) {
            try {
              uploadedUrl = await _uploadTrackProductPhoto(
                container,
                routes,
                track.id!,
                product?.id,
                image,
              );
            } on DioException catch (error) {
              if (routes.isActive && sheet.mounted) {
                _showStyledSnackBar(
                  sheet,
                  _productSaveError(sheet, error),
                  isError: true,
                );
              }
              return null;
            } catch (_) {
              uploadedUrl = null;
            }
            if (!routes.isActive || !sheet.mounted) return null;
            if (uploadedUrl == null) {
              _showStyledSnackBar(
                sheet,
                tr(
                  sheet,
                  ru: 'Не удалось загрузить фото товара',
                  zh: '无法上传商品照片',
                ),
                isError: true,
              );
              return null;
            }
            uploadedFile = image;
          }
          return _saveProductInfo(
            sheet,
            track,
            product: product,
            productName: name,
            quantity: quantity,
            priceCny: price,
            uploadedImageUrl: uploadedUrl,
          );
        },
      ),
    );
  }

  Future<String?> _uploadTrackProductPhoto(
    ProviderContainer container,
    ModalRouteOwner routes,
    int trackId,
    int? productInfoId,
    XFile newImage,
  ) async {
    final sourceBytes = await newImage.readAsBytes();
    const maxMultipartSafeBytes = 9 * 1024 * 1024;
    var compressed = await ImageCompressor.compressForUpload(
      sourceBytes,
      sourceName: newImage.name,
    );
    if (compressed.bytes.lengthInBytes > maxMultipartSafeBytes) {
      compressed = await ImageCompressor.compressForUpload(
        sourceBytes,
        sourceName: newImage.name,
        maxSide: 1600,
        quality: 75,
      );
    }
    if (compressed.bytes.lengthInBytes > maxMultipartSafeBytes) {
      throw Exception('фото не удалось сжать до 10 MB');
    }
    if (!routes.isActive) return null;
    final uploadedImageUrl = await container
        .read(tracksApiServiceProvider)
        .uploadProductInfoImageFromBytes(
          trackId,
          compressed.bytes,
          _fileNameWithExtension(newImage.name, compressed.extension),
          mimeType: compressed.mimeType,
          productInfoId: productInfoId,
        );
    return uploadedImageUrl;
  }

  Future<TrackItem?> _saveProductInfo(
    BuildContext context,
    TrackItem track, {
    required ProductInfo? product,
    required String productName,
    required int quantity,
    required String? priceCny,
    required String? uploadedImageUrl,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final routes = container.read(_trackDetailRoutesProvider);
    if (!routes.isActive) return null;
    final id = track.id;
    if (id != null) {
      final products = await container
          .read(tracksApiServiceProvider)
          .updateProductInfo(
            trackId: id,
            productInfoId: product?.id,
            productName: productName,
            quantity: quantity,
            priceCny: priceCny,
            clearPriceCny: product?.priceCny != null && priceCny == null,
            imageUrl: uploadedImageUrl,
          );
      if (!routes.isActive || !context.mounted) return null;
      if (products == null) {
        _showStyledSnackBar(
          context,
          tr(
            context,
            ru: 'Сохранение не подтверждено. Данные остались в форме.',
            zh: '未能确认保存，所填内容已保留。',
          ),
          isError: true,
        );
        return null;
      }
      final clientCode = container.read(activeClientCodeProvider);
      if (clientCode != null &&
          container.exists(paginatedTracksProvider(clientCode))) {
        container
            .read(paginatedTracksProvider(clientCode))
            .applySavedProducts(id, products);
      }
      if (mounted) widget.onEmbeddedChanged?.call();
      if (context.mounted) {
        _showStyledSnackBar(
          context,
          tr(context, ru: 'Информация о товаре сохранена', zh: '商品信息已保存'),
        );
      }
      return track.withProducts(products);
    }

    final local = _ProductInfo(
      name: productName,
      quantity: quantity,
      priceCny: priceCny,
      images: [if (product?.imageUrl case final url?) url],
    );
    if (mounted) setState(() => _productInfos[track.code] = local);
    if (context.mounted) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Информация о товаре сохранена локально',
          zh: '商品信息已保存在本机',
        ),
      );
    }
    return track.withProducts([local.toProduct()]);
  }

  /// Получить текущие параметры фильтрации
  TracksFilterParams _getFilterParams(String clientCode) {
    final isAssemblyMode = _viewMode == ViewMode.groups;
    return TracksFilterParams(
      clientCode: clientCode,
      statusCode: isAssemblyMode ? null : _statusCode,
      assemblyStatusCode: isAssemblyMode ? _statusCode : null,
      search: _query.isNotEmpty ? _query : null,
      viewMode: _viewMode == ViewMode.all
          ? 'all'
          : _viewMode == ViewMode.groups
          ? 'groups'
          : 'singles',
      productInfo: isAssemblyMode
          ? null
          : switch (_productInfoMode) {
              ProductInfoMode.all => null,
              ProductInfoMode.filled => 'filled',
              ProductInfoMode.empty => 'empty',
            },
      photoRequestStatus: isAssemblyMode ? null : _photoRequestStatusCode,
      questionStatus: isAssemblyMode ? null : _questionStatusCode,
      assemblyDeliveryInfo: !isAssemblyMode
          ? null
          : switch (_deliveryInfoMode) {
              DeliveryInfoMode.all => null,
              DeliveryInfoMode.filled => 'filled',
              DeliveryInfoMode.empty => 'empty',
            },
      sortBy: _sortMode.queryValue,
    );
  }

  /// Обработчик изменения поиска с debounce
  void _onSearchChanged(String value, String clientCode) {
    setState(() => _query = value);

    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () {
      if (!_isActiveClient(clientCode)) return;
      final params = _getFilterParams(clientCode);
      if (widget.trackUsage && (params.search ?? '').trim().isNotEmpty) {
        AnalyticsService.logTrackSearch(
          assemblies: params.viewMode == 'groups',
        );
      }
      ref.read(paginatedTracksProvider(clientCode)).updateFilters(params);
    });
  }

  void _onSortModeChanged(TrackSortMode mode, String clientCode) {
    setState(() => _sortMode = mode);

    final params = _getFilterParams(clientCode);
    ref.read(paginatedTracksProvider(clientCode)).updateFilters(params);
  }

  void _onDisplayModeChanged(ViewMode mode, String clientCode) {
    if (_viewMode == mode) return;
    setState(() {
      _viewMode = mode;
      // Статусы у треков и сборок разные, поэтому при переключении вкладки
      // сбрасываем выбранный статус, чтобы не применить нерелевантный код.
      _statusCode = null;
    });

    final params = _getFilterParams(clientCode);
    ref.read(paginatedTracksProvider(clientCode)).updateFilters(params);
  }

  String? _initialTargetKey() {
    final hasTarget =
        widget.initialTrackId != null ||
        (widget.initialTrackCode?.isNotEmpty ?? false) ||
        widget.initialAssemblyId != null;
    if (!hasTarget) return null;
    return [
      widget.initialClientCode ?? '',
      widget.initialTrackId?.toString() ?? '',
      widget.initialTrackCode ?? '',
      widget.initialAssemblyId?.toString() ?? '',
    ].join('|');
  }

  bool _isActiveClient(String clientCode) =>
      mounted && ref.read(activeClientCodeProvider) == clientCode;

  void _scheduleInitialClientSwitch(String sourceCode, String targetCode) {
    final route = _initialClientRoute;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          !identical(_initialClientRoute, route) ||
          !route.matches(targetCode)) {
        return;
      }
      if (!_isActiveClient(sourceCode)) {
        if (!_isActiveClient(targetCode)) route.abandon();
        return;
      }
      await ref
          .read(clientCodesControllerProvider.notifier)
          .selectClient(targetCode);
    });
  }

  bool _isInitialTargetActive(InitialClientRoute route, String clientCode) =>
      identical(route, _initialClientRoute) &&
      route.matches(clientCode) &&
      _isActiveClient(clientCode);

  int? _findInitialBucketIndex(List<_GroupBucket> groups) {
    if (widget.initialAssemblyId != null) {
      for (var i = 0; i < groups.length; i++) {
        final group = groups[i];
        if (group.assembly?.id == widget.initialAssemblyId) {
          return i;
        }
      }
      return null;
    }

    for (var i = 0; i < groups.length; i++) {
      final group = groups[i];
      final hasTrack = group.tracks.any((track) {
        final idMatches =
            widget.initialTrackId != null && track.id == widget.initialTrackId;
        final codeMatches =
            widget.initialTrackCode != null &&
            track.code.toLowerCase() == widget.initialTrackCode!.toLowerCase();
        return idMatches || codeMatches;
      });
      if (hasTrack) return i;
    }
    return null;
  }

  String _groupTargetKey(_GroupBucket bucket) {
    final assemblyId = bucket.assembly?.id;
    if (assemblyId != null) return 'assembly:$assemblyId';
    final track = bucket.tracks.firstOrNull;
    return 'track:${track?.id ?? track?.code ?? bucket.hashCode}';
  }

  GlobalKey _keyForGroup(_GroupBucket bucket) {
    final key = _groupTargetKey(bucket);
    return _targetGroupKeys.putIfAbsent(key, GlobalKey.new);
  }

  void _maybeOpenInitialTarget(
    List<_GroupBucket> groups,
    String clientCode, {
    required bool isLoading,
  }) {
    final targetKey = _initialTargetKey();
    if (targetKey == null) return;
    if (_handledInitialTargetKey == targetKey) return;

    final route = _initialClientRoute;
    if (!route.matches(clientCode)) return;
    final bucketIndex = _findInitialBucketIndex(groups);
    if (bucketIndex == null) {
      if (!isLoading) _loadInitialTargetIntoList(targetKey, clientCode);
      return;
    }

    final bucket = groups[bucketIndex];
    _handledInitialTargetKey = targetKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isInitialTargetActive(route, clientCode)) return;
      _focusInitialTarget(bucket, bucketIndex, route, clientCode);
    });
  }

  void _focusInitialTarget(
    _GroupBucket bucket,
    int index,
    InitialClientRoute route,
    String clientCode,
  ) {
    final groupKey = _groupTargetKey(bucket);
    _highlightTimer?.cancel();
    setState(() => _highlightedGroupKey = groupKey);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!_isInitialTargetActive(route, clientCode)) return;

      if (_scrollController.hasClients) {
        final maxScroll = _scrollController.position.maxScrollExtent;
        // Approximation first brings virtualized sliver item close enough to
        // build, then ensureVisible below aligns it precisely.
        final estimatedOffset = (260.0 + index * 180.0)
            .clamp(0.0, maxScroll)
            .toDouble();
        await _scrollController.animateTo(
          estimatedOffset,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      }

      if (!_isInitialTargetActive(route, clientCode)) return;
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (!_isInitialTargetActive(route, clientCode)) return;

      final contextForTarget = _keyForGroup(bucket).currentContext;
      if (contextForTarget != null) {
        await Scrollable.ensureVisible(
          // ignore: use_build_context_synchronously
          contextForTarget,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          alignment: 0.18,
        );
      }

      if (!_isInitialTargetActive(route, clientCode)) return;
      _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
        if (!_isInitialTargetActive(route, clientCode)) return;
        setState(() => _highlightedGroupKey = null);
      });
    });
  }

  void _loadInitialTargetIntoList(String targetKey, String clientCode) {
    final route = _initialClientRoute;
    if (identical(_loadingInitialTargetIntoList, route)) return;
    _loadingInitialTargetIntoList = route;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        if (!_isInitialTargetActive(route, clientCode)) return;
        final notifier = ref.read(paginatedTracksProvider(clientCode));
        var iterations = 0;
        const maxIterations = 60;

        while (_isInitialTargetActive(route, clientCode) &&
            notifier.state.hasMore &&
            !notifier.state.isLoading &&
            _findInitialBucketIndex(_groupTracks(notifier.state)) == null &&
            iterations < maxIterations) {
          await notifier.loadMore();
          iterations++;
        }

        if (!_isInitialTargetActive(route, clientCode)) return;
        final groups = _groupTracks(notifier.state);
        final index = _findInitialBucketIndex(groups);
        if (index != null) {
          _handledInitialTargetKey = targetKey;
          _focusInitialTarget(groups[index], index, route, clientCode);
          return;
        }

        _handledInitialTargetKey = targetKey;
      } finally {
        if (identical(_loadingInitialTargetIntoList, route)) {
          _loadingInitialTargetIntoList = null;
        }
      }
    });
  }

  Future<void> _showWarehouseDeliverySheet(
    BuildContext context,
    TrackItem track,
  ) async {
    await showCargoTrackSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _TrackSheetSurface(
        icon: Icons.local_shipping_outlined,
        title: tr(sheetContext, ru: 'Доставка до склада', zh: '到仓物流'),
        subtitle: tr(
          sheetContext,
          ru: 'Трек ${track.code}',
          en: 'Track ${track.code}',
          be: 'Трэк ${track.code}',
          zh: '单号 ${track.code}',
        ),
        child: TrackWarehouseDeliveryPanel(track: track),
      ),
    );
  }

  _TrackGroupCard _buildTrackGroupCard(
    _GroupBucket group, {
    String assemblyTrackSearch = '',
    GlobalKey? tutorialActionsKey,
    GlobalKey? tutorialAssemblyKey,
    Set<String> trainingTargets = const {},
    List<TrackStatus>? trackStatuses,
    List<TrackStatus>? assemblyStatuses,
    Widget Function(VoidCallback openDetails)? directLink,
  }) {
    final routes = ref.read(_trackDetailRoutesProvider);
    return _TrackGroupCard(
      routes: routes,
      inlineAssemblyDetails: widget.inlineAssemblyDetails,
      detailTriggerBuilder: directLink ?? widget.detailTriggerBuilder,
      fullScreen: directLink != null,
      trackUsage: widget.trackUsage,
      trainingTargets: trainingTargets,
      assembly: group.assembly,
      tracks: group.tracks,
      assemblyTrackSearch: assemblyTrackSearch,
      trackStatuses:
          trackStatuses ??
          ref.read(trackStatusesProvider).asData?.value ??
          const [],
      assemblyStatuses:
          assemblyStatuses ??
          ref.read(assemblyStatusesProvider).asData?.value ??
          const [],
      isTrackSelected: _selectedTracks.containsKey,
      selectedStatus: _selectedStatus,
      allowSelection: widget.embeddedTracks == null,
      onToggle: _toggleTrack,
      requestedPhotoReports: _requestedPhotoReports,
      onPhotoRequest: (track) => _showPhotoRequestSheet(context, track),
      onRequestPhotoInline: (track, wish) =>
          _requestPhotoInline(context, track, wish),
      onCancelPhotoRequest: (track) => _cancelPhotoRequest(track),
      onEditPhotoWish: (track) => _showEditPhotoWishSheet(context, track),
      onUpdatePhotoWishInline: (track, wish) =>
          _updatePhotoWishInline(context, track, wish),
      photoRequestCreatedAt: _photoRequestCreatedAt,
      photoRequestUpdatedAt: _photoRequestUpdatedAt,
      photoRequestNotes: _photoRequestNotes,
      overrideComments: _overrideComments,
      onAskQuestion: (track) => _showAskQuestionSheet(context, track),
      onAskQuestionInline: (track) => _askQuestionInline(context, track),
      onTransferClientCode: (track) =>
          _showClientCodeTransferSheet(context, track),
      onCancelQuestion: (track) => _cancelQuestion(track),
      onEditComment: (track) => _showCommentSheet(context, track),
      onSaveComment: (track, comment) =>
          _saveTrackComment(context, track, comment),
      onEditProduct: _editTrackProduct,
      askedQuestions: _askedQuestions,
      questionCreatedAt: _questionCreatedAt,
      questionUpdatedAt: _questionUpdatedAt,
      questionStatus: _questionStatus,
      questionAnswers: _questionAnswers,
      productInfos: _productInfos,
      groupQuestions: _groupQuestions,
      groupQuestionCreatedAt: _groupQuestionCreatedAt,
      groupQuestionUpdatedAt: _groupQuestionUpdatedAt,
      onAskGroupQuestion: (assembly) =>
          _showGroupQuestionSheet(context, assembly),
      onSelectDelivery: (assembly) => _showDeliverySheet(context, assembly),
      onSaveDelivery:
          (
            context,
            assembly, {
            required deliveryMethod,
            required previousDeclaredValueKopeks,
            required details,
          }) {
            if (!routes.isActive || !context.mounted) {
              return Future.value(AssemblyDeliveryUpdateResult.failed);
            }
            return _saveAssemblyDeliveryInline(
              context,
              assembly,
              deliveryMethod: deliveryMethod,
              previousDeclaredValueKopeks: previousDeclaredValueKopeks,
              details: details,
            );
          },
      onConfirmAssemblyReceipt: (assembly) =>
          _confirmAssemblyReceipt(context, assembly),
      onDeleteTrack: (track) => _deleteTrack(track),
      onReturnRequest: (track) => _showReturnSheet(context, track),
      onRequestReturnInline: (track, code) =>
          _requestReturnInline(context, track, code),
      onWarehouseDelivery: (track) =>
          _showWarehouseDeliverySheet(context, track),
      onLoadReturn: (trackId) =>
          ref.read(tracksApiServiceProvider).getTrackReturn(trackId),
      onUpdateReturnCode: (trackId, returnCode) => ref
          .read(tracksApiServiceProvider)
          .updateTrackReturnCode(trackId: trackId, returnCode: returnCode),
      onConfirmCompletedReturn: (track) =>
          _confirmCompletedReturn(context, track),
      returnRequestedTracks: _returnRequestedTracks,
      tutorialActionsKey: tutorialActionsKey,
      tutorialAssemblyKey: tutorialAssemblyKey,
    );
  }

  Widget _buildHeaderSection(
    BuildContext context, {
    required String clientCode,
    required PaginatedTracksState tracksState,
    required List<TrackStatus> trackStatuses,
    required List<TrackStatus> assemblyStatuses,
    required List<TrackStatus> photoRequestStatuses,
    required List<TrackStatus> questionStatuses,
  }) {
    final assemblies = _viewMode == ViewMode.groups;
    final chips = <({String label, VoidCallback clear})>[];
    final status = _statusCode;
    String statusLabel(List<TrackStatus> options, String code) {
      final option = options.where((item) => item.code == code).firstOrNull;
      return option == null
          ? _fallbackTrackFilterLabel(context, code, assemblies)
          : _trackFilterStatusLabel(context, option);
    }

    void addChip(String label, VoidCallback change) {
      chips.add((
        label: label,
        clear: () => _changeDirectoryFilters(clientCode, change),
      ));
    }

    if (status != null) {
      addChip(
        statusLabel(assemblies ? assemblyStatuses : trackStatuses, status),
        () => _statusCode = null,
      );
    }
    if (assemblies) {
      if (_deliveryInfoMode != DeliveryInfoMode.all) {
        addChip(
          _deliveryInfoMode == DeliveryInfoMode.filled
              ? tr(context, ru: 'Доставка выбрана', zh: '已选择配送')
              : tr(context, ru: 'Доставка не выбрана', zh: '未选择配送'),
          () => _deliveryInfoMode = DeliveryInfoMode.all,
        );
      }
    } else {
      if (_productInfoMode != ProductInfoMode.all) {
        addChip(
          _productInfoMode == ProductInfoMode.filled
              ? tr(context, ru: 'Товар заполнен', zh: '已填写商品')
              : tr(context, ru: 'Товар не заполнен', zh: '未填写商品'),
          () => _productInfoMode = ProductInfoMode.all,
        );
      }
      if (_photoRequestStatusCode case final code?) {
        addChip(
          code == 'none'
              ? tr(context, ru: 'Фотоотчёт не запрошен', zh: '未申请照片报告')
              : statusLabel(photoRequestStatuses, code),
          () => _photoRequestStatusCode = null,
        );
      }
      if (_questionStatusCode case final code?) {
        addChip(
          code == 'none'
              ? tr(context, ru: 'Без вопросов', zh: '无提问')
              : statusLabel(questionStatuses, code),
          () => _questionStatusCode = null,
        );
      }
    }

    return _TrackDirectoryHeader(
      assemblies: assemblies,
      onModeChanged: (mode) => _onDisplayModeChanged(mode, clientCode),
      onCreate: assemblies
          ? () => _chooseTracksForAssembly(clientCode)
          : () => showAddTracksDialog(context, ref),
      onFilter: () => _showTrackFiltersSheet(
        clientCode,
        tracksState.tracks,
        trackStatuses: trackStatuses,
        assemblyStatuses: assemblyStatuses,
        photoRequestStatuses: photoRequestStatuses,
        questionStatuses: questionStatuses,
      ),
      onSort: () => _showSortSheet(clientCode),
      filterKey: _filtersKey,
      createKey: _fabKey,
      query: _query,
      onSearch: (value) => _onSearchChanged(value, clientCode),
      filtered: chips.isNotEmpty,
      sorted: _sortMode != TrackSortMode.createdAt,
      chips: chips,
    );
  }

  void _changeDirectoryFilters(String clientCode, VoidCallback update) {
    setState(update);
    unawaited(
      ref
          .read(paginatedTracksProvider(clientCode))
          .updateFilters(_getFilterParams(clientCode)),
    );
  }

  void _resetDirectoryFilters(String clientCode) {
    _searchDebounce?.cancel();
    _changeDirectoryFilters(clientCode, () {
      _query = '';
      _statusCode = null;
      _productInfoMode = ProductInfoMode.all;
      _deliveryInfoMode = DeliveryInfoMode.all;
      _photoRequestStatusCode = null;
      _questionStatusCode = null;
    });
  }

  Future<void> _showSortSheet(String clientCode) async {
    final selected = await showCargoTrackSheet<TrackSortMode>(
      context: context,
      radius: 26,
      builder: (sheetContext) => _TrackSortSheet(selected: _sortMode),
    );
    if (selected == null || selected == _sortMode || !mounted) return;
    _onSortModeChanged(selected, clientCode);
  }

  Future<void> _showTrackFiltersSheet(
    String clientCode,
    List<TrackItem> tracks, {
    required List<TrackStatus> trackStatuses,
    required List<TrackStatus> assemblyStatuses,
    required List<TrackStatus> photoRequestStatuses,
    required List<TrackStatus> questionStatuses,
  }) async {
    final result = await showCargoTrackSheet<_TrackFiltersResult>(
      context: context,
      isScrollControlled: true,
      radius: 26,
      builder: (sheetContext) => _TrackFiltersSheet(
        statusCode: _statusCode,
        viewMode: _viewMode,
        tracks: tracks,
        trackStatuses: trackStatuses,
        assemblyStatuses: assemblyStatuses,
        photoRequestStatuses: photoRequestStatuses,
        questionStatuses: questionStatuses,
        productInfoMode: _productInfoMode,
        photoRequestStatusCode: _photoRequestStatusCode,
        questionStatusCode: _questionStatusCode,
        deliveryInfoMode: _deliveryInfoMode,
      ),
    );
    if (result == null || !mounted) return;

    setState(() {
      _statusCode = result.statusCode;
      _productInfoMode = result.productInfoMode;
      _photoRequestStatusCode = result.photoRequestStatusCode;
      _questionStatusCode = result.questionStatusCode;
      _deliveryInfoMode = result.deliveryInfoMode;
    });
    final params = _getFilterParams(clientCode);
    ref.read(paginatedTracksProvider(clientCode)).updateFilters(params);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(_trackDetailRoutesProvider);
    final clientCode = ref.watch(activeClientCodeProvider);
    ref.listen(activeClientCodeProvider, (previous, next) {
      _initialClientRoute.onClientChanged(previous, next);
      _searchDebounce?.cancel();
      _highlightTimer?.cancel();
      _highlightedGroupKey = null;
      _clearTrackSelection();
    });
    ref.listen(
      authProvider.select((auth) => (auth.clientId, auth.userDomain)),
      (_, _) => _clearTrackSelection(),
    );
    if (clientCode == null) {
      return EmptyState(
        icon: Icons.badge_outlined,
        title: tr(
          context,
          ru: 'Выберите код клиента',
          en: 'Select client code',
          be: 'Выберыце код кліента',
          zh: '选择客户端代码',
        ),
        message: tr(
          context,
          ru: 'Чтобы увидеть треки, сначала выберите или добавьте код клиента.',
          en: 'To see the parcels, select or add the client code first.',
          be: 'Каб убачыць трэкі, спачатку выберыце або дадайце код кліента.',
          zh: '要查看包裹, 请先选择或添加客户代码 。',
        ),
      );
    }

    final embeddedTracks = widget.embeddedTracks;
    if (embeddedTracks != null) {
      final embeddedAssembly =
          widget.embeddedAssembly ??
          (widget.embeddedAsAssembly
              ? embeddedTracks.firstOrNull?.assembly
              : null);
      if (embeddedTracks.isEmpty && embeddedAssembly == null) {
        return const SizedBox.shrink();
      }
      final trackStatuses =
          ref.watch(trackStatusesProvider).asData?.value ??
          const <TrackStatus>[];
      final assemblyStatuses =
          ref.watch(assemblyStatusesProvider).asData?.value ??
          const <TrackStatus>[];
      return _buildTrackGroupCard(
        _GroupBucket(assembly: embeddedAssembly, tracks: embeddedTracks),
        trackStatuses: trackStatuses,
        assemblyStatuses: assemblyStatuses,
      );
    }

    if (!_initialClientRoute.isResolved) {
      final switchTarget = _initialClientRoute.resolve(
        activeCode: clientCode,
        requestedCode: widget.initialClientCode,
        codes:
            ref.watch(clientCodesControllerProvider).asData?.value.codes ??
            const [],
      );
      if (switchTarget != null) {
        _scheduleInitialClientSwitch(clientCode, switchTarget);
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            AppLayout.useSideNavigation(context)
                ? 16
                : AppLayout.topBarTotalHeight(context),
            16,
            0,
          ),
          child: const AppSkeleton(),
        );
      }
    }

    if (_initialClientRoute.matches(clientCode) &&
        widget.initialAssemblyId == null &&
        (widget.initialTrackId != null ||
            widget.initialTrackCode?.trim().isNotEmpty == true)) {
      return _buildDirectTrackLink(clientCode);
    }

    if (widget.openAssemblyPicker && !_openedInitialAssemblyPicker) {
      _openedInitialAssemblyPicker = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || clientCode != ref.read(activeClientCodeProvider)) {
          return;
        }
        unawaited(_chooseTracksForAssembly(clientCode));
      });
    }

    final tracksNotifier = ref.watch(paginatedTracksProvider(clientCode));
    final currentFilters = _getFilterParams(clientCode);
    if (_currentNotifier != tracksNotifier ||
        _filtersInitializedForClientCode != clientCode) {
      _filtersInitializedForClientCode = clientCode;
      tracksNotifier.seedInitialFilters(currentFilters);
      _updateNotifierListener(tracksNotifier);
      if (tracksNotifier.state.filters != currentFilters) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!_isActiveClient(clientCode) ||
              _currentNotifier != tracksNotifier ||
              _getFilterParams(clientCode) != currentFilters) {
            return;
          }
          unawaited(tracksNotifier.updateFilters(currentFilters));
        });
      }
    }
    final trackStatuses =
        ref.watch(trackStatusesProvider).asData?.value ?? const <TrackStatus>[];
    final assemblyStatuses =
        ref.watch(assemblyStatusesProvider).asData?.value ??
        const <TrackStatus>[];
    final photoRequestStatuses =
        ref.watch(photoRequestStatusesProvider).asData?.value ??
        const <TrackStatus>[];
    final questionStatuses =
        ref.watch(questionStatusesProvider).asData?.value ??
        const <TrackStatus>[];
    // A page notification alone leaves local actions, selection and filters intact.
    final rowRevision = Object();
    return ListenableBuilder(
      listenable: tracksNotifier,
      builder: (context, _) => _buildDirectory(
        context,
        clientCode,
        currentFilters,
        tracksNotifier.state,
        rowRevision,
        trackStatuses: trackStatuses,
        assemblyStatuses: assemblyStatuses,
        photoRequestStatuses: photoRequestStatuses,
        questionStatuses: questionStatuses,
      ),
    );
  }

  Widget _buildDirectory(
    BuildContext context,
    String clientCode,
    TracksFilterParams currentFilters,
    PaginatedTracksState tracksState,
    Object rowRevision, {
    required List<TrackStatus> trackStatuses,
    required List<TrackStatus> assemblyStatuses,
    required List<TrackStatus> photoRequestStatuses,
    required List<TrackStatus> questionStatuses,
  }) {
    final bottomObstruction = AppLayout.bottomBarObstruction(context);
    final topPad = AppLayout.useSideNavigation(context)
        ? 16.0
        : AppLayout.topBarTotalHeight(context) - 3;
    const bulkButtonHeight = 48.0;
    const bulkButtonGap = 12.0;
    // DesktopSideNav uses bottom safe-area + 14px padding around its surface.
    // Keep the selected-tracks action bar visually aligned with that bottom
    // edge on iPad/desktop, while preserving the mobile bottom-nav offset.
    const sideNavSurfaceBottomMargin = 14.0;
    final bulkActionsBottomOffset = AppLayout.useSideNavigation(context)
        ? MediaQuery.paddingOf(context).bottom + sideNavSurfaceBottomMargin
        : bottomObstruction + bulkButtonGap;
    final showBulkActions =
        _viewMode != ViewMode.groups && _selectedTracks.isNotEmpty;

    final groups = _groupTracks(tracksState);
    if (tracksState.filters == currentFilters) {
      _maybeOpenInitialTarget(
        groups,
        clientCode,
        isLoading: tracksState.isLoading,
      );
      _scheduleGroupedViewportAutofill(
        clientCode: clientCode,
        tracksState: tracksState,
        currentFilters: currentFilters,
      );
    }
    final bottomScrollPad = showBulkActions
        ? bulkActionsBottomOffset + bulkButtonHeight
        : bottomObstruction + 2;

    return TutorialScreenWrapper(
      screenKey: 'tracks',
      steps: [
        TutorialStep(
          icon: Icons.local_shipping_rounded,
          title: tr(
            context,
            ru: 'Список треков',
            en: 'Track List',
            be: 'Спіс трэкаў',
            zh: '音轨列表',
          ),
          description: tr(
            context,
            ru: 'Каждая строка — одна посылка. Цветной статус показывает этап: склад в Китае, в пути, склад в России или получено клиентом.',
            en: 'Each line is one package. Color status shows the stage: a warehouse in China, on the way, a warehouse in Russia, or a customer.',
            be: 'Кожны радок - адна спасылка. Каляровы статус паказвае этап: склад у Кітаі, у шляху, склад у Расіі або атрымана кліентам.',
            zh: '每条线都是一个包。颜色状态显示舞台:中国的仓库、行进途中的仓库、俄罗斯的仓库或顾客。',
          ),
          targetKey: _tracksListKey,
        ),
        TutorialStep(
          icon: Icons.add_circle_rounded,
          title: tr(
            context,
            ru: 'Добавить трек',
            en: 'Add tracking number',
            be: 'Дадаць трэк',
            zh: '添加跟踪编号',
          ),
          description: tr(
            context,
            ru: 'Нажмите кнопку «+» в верхней панели, чтобы добавить трек-номер новой посылки. Мы начнём её отслеживать.',
            en: 'Press the "+" button in the top panel to add a new package tracking number. We\'ll start tracking it.',
            be: 'Націсніце кнопку «+» у верхняй панэлі, каб дадаць трэк-нумар новай пасылкі. Мы пачнем яе адсочваць.',
            zh: '按顶部面板中的“+”按钮添加一个新的软件包跟踪编号。 我们将开始跟踪它。',
          ),
          targetKey: _fabKey,
        ),
        TutorialStep(
          icon: Icons.filter_list_rounded,
          title: tr(
            context,
            ru: 'Фильтр по статусу',
            en: 'Status Filter',
            be: 'Фільтр па статусе',
            zh: '状态过滤器',
          ),
          description: tr(
            context,
            ru: 'Нажмите на статус в верхней панели, чтобы показать только посылки на этом этапе. Удобно при большом количестве треков.',
            en: 'Press the top panel status to show only packages at this stage. It is convenient for a lot of parcels.',
            be: 'Націсніце на статус у верхняй панэлі, каб паказаць толькі пасылкі на гэтым этапе. Зручна пры вялікай колькасці трэкаў.',
            zh: '按住顶部面板状态, 只在目前阶段显示软件包 。 方便许多包裹 。',
          ),
          targetKey: _filtersKey,
        ),
        TutorialStep(
          icon: Icons.touch_app_rounded,
          title: tr(
            context,
            ru: 'Детали посылки',
            en: 'Package Details',
            be: 'Дэталі пасылкі',
            zh: '套件详细细节',
          ),
          description: tr(
            context,
            ru: 'Нажмите на трек, чтобы развернуть карточку с подробностями: вес, тариф, история статусов и кнопки действий.',
            en: 'Press the track to open the card with details: weight, rate, status history and action buttons.',
            be: 'Націсніце на трэк, каб разгарнуць картку з падрабязнасцямі: вага, тарыф, гісторыя статусаў і кнопкі дзеянняў.',
            zh: '按下音轨打开卡片, 详细信息为: 重量、 速率、 状态历史和动作按钮 。',
          ),
          targetKey: _trackDetailKey,
        ),
        TutorialStep(
          icon: Icons.photo_camera_rounded,
          title: tr(
            context,
            ru: 'Запросить фотоотчёт',
            en: 'Request Photo Report',
            be: 'Запытаць фотазвіт',
            zh: '请求照片报告',
          ),
          description: tr(
            context,
            ru: 'Кнопка «Запросить фотоотчёт» внутри карточки отправляет запрос на склад. Мы сфотографируем посылку и пришлём снимки. Услуга может быть платной.',
            en: 'The "Ask a Photo Report" button inside the card sends a request to the warehouse. We\'ll take a picture of the package and send a photo. The service can be paid.',
            be: 'Кнопка «Запытаць фотазвіт» ўнутры карткі адпраўляе запыт на склад. Мы сфатаграфуем пасылку і прышлем здымкі. Паслуга можа быць платнай.',
            zh: '卡片里的"问照片报告"按钮 向仓库发出请求 我们会拍下包裹的照片 发照片 服务费用可以支付',
          ),
          targetKey: _actionsRowKey,
        ),
        TutorialStep(
          icon: Icons.help_outline_rounded,
          title: tr(
            context,
            ru: 'Задать вопрос',
            en: 'Ask a question',
            be: 'Задаць пытанне',
            zh: '提问',
          ),
          description: tr(
            context,
            ru: 'Кнопка «Задать вопрос» открывает форму для обращения к менеджеру по конкретному треку. Ответ придёт в этой же карточке.',
            en: 'The question button opens the form to address the track manager. The answer will come from the same card.',
            be: 'Кнопка «Задаць пытанне» адкрывае форму для звароту да мэнэджэра па канкрэтным трэку. Адказ прыйдзе ў гэтай жа картцы.',
            zh: '问题按钮打开了要给音轨管理器地址的表格。 答案将来自同一卡片 。',
          ),
          targetKey: _actionsRowKey,
        ),
        TutorialStep(
          icon: Icons.sticky_note_2_rounded,
          title: tr(
            context,
            ru: 'Комментарий к треку',
            en: 'Comment to the track',
            be: 'Каментар да трэка',
            zh: '注释到音轨',
          ),
          description: tr(
            context,
            ru: 'В карточке трека есть поле для заметки. Введите текст и нажмите «Сохранить заметку» — заметка видна только вам.',
            en: 'The track card has a note field. Enter the text and click "Save Note", a note that is only visible to you.',
            be: 'У картцы трэка ёсць поле для нататкі. Увядзіце тэкст і націсніце «Захаваць нататку» - нататка бачная толькі вам.',
            zh: '音轨卡有一个备注字段。输入文本并单击“保存备注”,一个只为您可见的备注。',
          ),
          targetKey: _actionsRowKey,
        ),
        TutorialStep(
          icon: Icons.assignment_return_rounded,
          title: tr(
            context,
            ru: 'Оформить возврат',
            en: 'Form the return',
            be: 'Аформіць вяртанне',
            zh: '返回的形式',
          ),
          description: tr(
            context,
            ru: '«Оформить возврат» — открывает форму возврата товара. Укажите причину и код — заявка уйдёт на склад в Китае.',
            en: '"Return" opens the form of return. Please specify the reason and the code: the request will go to a warehouse in China.',
            be: '«Аформіць вяртанне» - адкрывае форму вяртання тавару. Пакажыце прычыну і код - заяўка сыдзе на склад у Кітаі.',
            zh: '“ 返回” 打开返回的形式。 请具体说明原因和代码: 请求将转到中国的仓库 。',
          ),
          targetKey: _actionsRowKey,
        ),
        TutorialStep(
          icon: Icons.inventory_2_rounded,
          title: tr(
            context,
            ru: 'Сборка и доставка по РФ',
            en: 'Collection and delivery for the Russian Federation',
            be: 'Зборка і дастаўка па РФ',
            zh: '俄罗斯联邦的收集和交付',
          ),
          description: tr(
            context,
            ru: 'Блок сборки показывает транспортную компанию, коробки с весами, тариф и упаковку. Нажмите «Выбрать ТК» для настройки доставки.',
            en: 'The shipment block shows the carrier, the weight boxes, the rate and the package. Press "Shoot TC" for delivery settings.',
            be: 'Блок зборкі паказвае транспартную кампанію, скрынкі з вагамі, тарыф і ўпакоўку. Націсніце «Выбраць ТК» для налады дастаўкі.',
            zh: '装运区块显示承运人、重量箱、费率和包件。 按“ shout TC” 键进行交付设置 。',
          ),
          targetKey: _assemblyKey,
        ),
      ],
      child: Stack(
        children: [
          AppRefreshIndicator(
            onRefresh: () async {
              if (_isRefreshing) return;
              _isRefreshing = true;
              try {
                // Обновляем с актуальными фильтрами из UI
                final filterParams = _getFilterParams(clientCode);
                await ref
                    .read(paginatedTracksProvider(clientCode))
                    .updateFilters(filterParams);
                if (!mounted) return;
                ref.invalidate(assembliesListProvider(clientCode));
                // Очищаем оптимистичные Map-записи для треков у которых
                // сервер уже подтвердил данные (вопросы, фото-запросы)
                final changed = _syncMapsWithServerData(
                  ref.read(paginatedTracksProvider(clientCode)).state.tracks,
                );
                if (changed && mounted) setState(() {});
              } finally {
                _isRefreshing = false;
              }
            },
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                // Проверяем нужна ли подгрузка при скролле
                if (notification is ScrollUpdateNotification) {
                  final metrics = notification.metrics;
                  final maxScroll = metrics.maxScrollExtent;
                  final currentScroll = metrics.pixels;
                  // Загружаем ещё когда до конца осталось ~10% списка.
                  // Throttle: не чаще 1 раза в 300мс, не пробуем если уже грузим или нет страниц.
                  final now = DateTime.now();
                  final canLoad =
                      _lastLoadMoreTime == null ||
                      now.difference(_lastLoadMoreTime!).inMilliseconds > 300;
                  if (maxScroll > 0 &&
                      currentScroll >= maxScroll * 0.9 &&
                      !tracksState.isLoading &&
                      tracksState.hasMore &&
                      tracksState.error == null &&
                      canLoad) {
                    _lastLoadMoreTime = now;
                    ref.read(paginatedTracksProvider(clientCode)).loadMore();
                  }
                }
                return false;
              },
              child: CustomScrollView(
                controller: _scrollController,
                key: _tracksListKey,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Заголовок + фильтры
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16, topPad, 16, 0),
                    sliver: SliverToBoxAdapter(
                      child: _buildHeaderSection(
                        context,
                        clientCode: clientCode,
                        tracksState: tracksState,
                        trackStatuses: trackStatuses,
                        assemblyStatuses: assemblyStatuses,
                        photoRequestStatuses: photoRequestStatuses,
                        questionStatuses: questionStatuses,
                      ),
                    ),
                  ),
                  // Список треков или состояние (загрузка/ошибка/пусто)
                  ..._buildTracksList(
                    tracksState,
                    clientCode,
                    groups,
                    bottomScrollPad,
                    rowRevision,
                  ),
                ],
              ),
            ),
          ),
          // Нижние кнопки выбора и отправки показываются только когда выбраны треки.
          if (showBulkActions)
            Positioned(
              left: 16,
              right: 16,
              bottom: bulkActionsBottomOffset,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 86,
                    child: _TrackSheetSecondaryButton(
                      label: tr(
                        context,
                        ru: 'Все',
                        en: 'All',
                        be: 'Усе',
                        zh: '全部',
                      ),
                      onTap: _selectAll,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: TrainingTarget(
                      id: _selectedStatus == 'На складе'
                          ? 'assembly.submit'
                          : 'tracks.bulkAction',
                      onActivate: _selectedStatus == 'На складе'
                          ? () => _bulkAction(context)
                          : null,
                      child: TrainingTarget(
                        id: _selectedTracks.length >= 2
                            ? 'assembly.selection.multiple'
                            : 'assembly.selection.single',
                        child: _TrackSheetPrimaryButton(
                          label: _actionLabel(),
                          icon: Icons.inventory_2_rounded,
                          onTap: _selectedStatus == null
                              ? null
                              : () => _bulkAction(context),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Positioned.fill(
            child: Offstage(
              offstage: showBulkActions,
              child: Stack(
                children: [
                  ScrollToTopButton(
                    controller: _scrollController,
                    onTap: _scrollToStart,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Построить список треков как slivers (ленивый рендеринг через SliverList.builder)
  List<Widget> _buildTracksList(
    PaginatedTracksState tracksState,
    String clientCode,
    List<_GroupBucket> groups,
    double bottomPad,
    Object rowRevision,
  ) {
    final assemblies = _viewMode == ViewMode.groups;
    final assemblyTrackSearch = assemblies ? _query.trim().toLowerCase() : '';
    if (groups.isEmpty) {
      Widget state;
      if (tracksState.isLoading) {
        state = AppSkeleton(
          height: assemblies ? 486 : 394,
          label: assemblies
              ? tr(context, ru: 'Загружаем сборки…', zh: '正在加载集运单…')
              : tr(context, ru: 'Загружаем треки…', zh: '正在加载运单…'),
        );
      } else if (tracksState.error case final error?) {
        final info = ErrorUtils.getErrorInfo(error);
        final offline = info.icon == Icons.wifi_off_rounded;
        final timeout = info.icon == Icons.access_time_rounded;
        final authError = info.icon == Icons.lock_outline_rounded;
        final (title, message) = switch ((offline, timeout, authError)) {
          (true, _, _) => (
            tr(context, ru: 'Нет подключения к интернету', zh: '无网络连接'),
            tr(
              context,
              ru: 'Проверьте сеть и попробуйте снова.',
              zh: '请检查网络后重试。',
            ),
          ),
          (_, true, _) => (
            tr(context, ru: 'Сервер не ответил вовремя', zh: '服务器响应超时'),
            tr(
              context,
              ru: 'Попробуйте загрузить список ещё раз.',
              zh: '请重新加载列表。',
            ),
          ),
          (_, _, true) => (info.getTitle(context), info.getMessage(context)),
          _ => (
            assemblies
                ? tr(context, ru: 'Не удалось загрузить сборки', zh: '无法加载集运单')
                : tr(context, ru: 'Не удалось загрузить треки', zh: '无法加载运单'),
            tr(context, ru: 'Попробуйте ещё раз чуть позже.', zh: '请稍后重试。'),
          ),
        };
        state = _DirectoryState(
          icon: info.icon,
          title: title,
          message: message,
          error: true,
          action: tr(context, ru: 'Повторить', zh: '重试'),
          onAction: () => ref
              .read(paginatedTracksProvider(clientCode))
              .updateFilters(_getFilterParams(clientCode)),
        );
      } else {
        final params = _getFilterParams(clientCode);
        final filtered =
            params.search != null ||
            params.statusCode != null ||
            params.assemblyStatusCode != null ||
            params.productInfo != null ||
            params.assemblyDeliveryInfo != null ||
            params.photoRequestStatus != null ||
            params.questionStatus != null;
        state = _DirectoryState(
          icon: filtered ? Icons.search_rounded : Icons.inventory_2_outlined,
          title: filtered
              ? tr(context, ru: 'Ничего не найдено', zh: '没有找到结果')
              : assemblies
              ? tr(context, ru: 'Пока нет сборок', zh: '暂无集运单')
              : tr(context, ru: 'Пока нет треков', zh: '暂无运单'),
          message: filtered
              ? tr(
                  context,
                  ru: 'Проверьте запрос или измените фильтры.',
                  zh: '请检查搜索词或修改筛选条件。',
                )
              : assemblies
              ? tr(
                  context,
                  ru: 'Выберите треки на складе, чтобы оформить сборку.',
                  zh: '请选择在仓运单创建集运单。',
                )
              : tr(
                  context,
                  ru: 'Добавьте трек-номер, чтобы следить за посылкой.',
                  zh: '添加运单号以跟踪包裹。',
                ),
          action: filtered
              ? tr(context, ru: 'Сбросить поиск и фильтры', zh: '重置搜索和筛选')
              : assemblies
              ? tr(context, ru: 'Выбрать треки', zh: '选择运单')
              : tr(context, ru: 'Добавить трек', zh: '添加运单'),
          onAction: filtered
              ? () => _resetDirectoryFilters(clientCode)
              : assemblies
              ? () => _chooseTracksForAssembly(clientCode)
              : () => showAddTracksDialog(context, ref),
        );
      }
      return [
        Consumer(
          builder: (context, ref, _) =>
              _buildNoCodeFallbackSliver(
                ref,
                tracksState,
                clientCode,
                bottomPad,
              ) ??
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
                sliver: SliverToBoxAdapter(child: state),
              ),
        ),
      ];
    }

    return [
      _buildTrackRows(
        groups,
        tracksState,
        rowRevision,
        assemblyTrackSearch,
        bottomPad,
      ),
    ];
  }

  final _grouping = _TrackGrouping();

  List<_GroupBucket> _groupTracks(PaginatedTracksState state) =>
      _grouping.groups(state, _viewMode, _sortMode);

  void _clearTrackSelection() {
    _assemblyRequests = null;
    if (_selectedTracks.isEmpty) return;
    setState(() {
      _selectedTracks.clear();
      _selectedStatus = null;
    });
  }

  void _toggleTrack(TrackItem track) {
    final status = track.status;
    final alreadySelected = _selectedTracks.containsKey(track.code);
    if (!alreadySelected &&
        (!_selectableStatuses.contains(status) ||
            _isReturnRequested(track, _returnRequestedTracks) ||
            (status == 'На складе' &&
                !_canSelectTrackForAssembly(track, _returnRequestedTracks)))) {
      final hint = _assemblySelectionHint(
        context,
        track,
        _returnRequestedTracks,
      );
      if (hint != null) _showStyledSnackBar(context, hint, isError: true);
      return;
    }

    setState(() {
      if (alreadySelected) {
        _selectedTracks.remove(track.code);
        if (_selectedTracks.isEmpty) _selectedStatus = null;
      } else {
        if (_selectedStatus == null) {
          _selectedStatus = status;
        } else if (_selectedStatus != status) {
          return;
        }
        _selectedTracks[track.code] = track;
      }
    });
  }

  Future<void> _selectAll() async {
    final selectedStatus = _selectedStatus;
    if (selectedStatus == null) return;
    final clientCode = ref.read(activeClientCodeProvider);
    if (clientCode == null) return;

    final notifier = ref.read(paginatedTracksProvider(clientCode));

    // Load all remaining pages so we select every track, not just the loaded page
    if (notifier.state.hasMore) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: AppParcelLoadingIndicator()),
      );
      var iterations = 0;
      const maxIterations = 100;
      while (notifier.state.hasMore &&
          !notifier.state.isLoading &&
          iterations < maxIterations) {
        await notifier.loadMore(pageSize: 200);
        iterations++;
        if (!mounted) return;
        if (notifier.state.error != null) break;
      }
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }

    if (!mounted ||
        clientCode != ref.read(activeClientCodeProvider) ||
        selectedStatus != _selectedStatus) {
      return;
    }
    if (notifier.state.hasMore || notifier.state.error != null) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Не удалось загрузить все треки. Выделение не изменено — повторите действие.',
          zh: '无法加载全部运单，原有选择未改变，请重试。',
        ),
        isError: true,
      );
      return;
    }

    final allWithStatus = notifier.state.tracks
        .where(
          (t) =>
              t.status == selectedStatus &&
              !_isReturnRequested(t, _returnRequestedTracks) &&
              (selectedStatus != 'На складе' ||
                  _canSelectTrackForAssembly(t, _returnRequestedTracks)),
        )
        .toList();

    if (allWithStatus.isEmpty) return;

    final allAlreadySelected = allWithStatus.every(
      (track) => _selectedTracks.containsKey(track.code),
    );
    setState(() {
      if (allAlreadySelected) {
        _selectedTracks.clear();
        _selectedStatus = null;
      } else {
        for (final track in allWithStatus) {
          _selectedTracks[track.code] = track;
        }
      }
    });
    if (allAlreadySelected) {
      _showStyledSnackBar(
        context,
        tr(
          context,
          ru: 'Выделение треков снято',
          en: 'Selecting parcels off',
          be: 'Вылучэнне трэкаў знята',
          zh: '选择关闭的包裹',
        ),
      );
      return;
    }
    _showStyledSnackBar(
      context,
      tr(
        context,
        ru:
            'Рекомендуем проверить все трек-номера перед передачей на сборку, '
            'так как будут отправлены именно те трек-номера которые были выбраны.',
        en: 'Check your tracking numbers before requesting consolidation. Only the selected parcels will ship.',
        be: 'Праверце трэк-нумары перад зборкай. Будуць адпраўлены толькі выбраныя пасылкі.',
        zh: '请在提交集运前核对所有运单号，只有选中的包裹会被发出。',
      ),
    );
  }

  String _actionLabel() {
    final count = _selectedTracks.length;
    return switch (_selectedStatus) {
      'На складе' => 'Отправка на сборку ($count)',
      'Прибыл на терминал' => 'Сформировать к выдаче ($count)',
      'Сформирован к выдаче' => 'Груз получен ($count)',
      _ => 'Действие ($count)',
    };
  }

  void _bulkAction(BuildContext context) {
    final status = _selectedStatus;
    if (status == null) return;

    if (status == 'На складе') {
      unawaited(_openAssemblyForSelection(context));
    } else {
      final text = switch (status) {
        'Прибыл на терминал' =>
          'Перевод в «Сформирован к выдаче» добавим следующим шагом.',
        'Сформирован к выдаче' =>
          'Подтверждение «Получен» добавим следующим шагом.',
        _ => 'Действие добавим следующим шагом.',
      };
      AppToast.showFromSnackBar(context, SnackBar(content: Text(text)));
    }
  }
}

class _TracksEndCard extends StatelessWidget {
  final String text;
  final IconData icon;

  const _TracksEndCard({required this.text, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: context.appSurface(Colors.white).withValues(alpha: 0.88),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.black.withValues(alpha: 0.04)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: context.brandInk, size: 16),
            const SizedBox(width: 7),
            Flexible(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: context.appSecondaryInk,
                  fontFamily: 'Gilroy',
                  fontWeight: FontWeight.w800,
                  fontSize: 12.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

BoxDecoration _tracksPremiumCardDecoration(
  BuildContext context, {
  double radius = 22,
  bool selected = false,
}) {
  return BoxDecoration(
    color: context.appSurface(Colors.white),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: selected
          ? context.brandPrimary.withValues(alpha: 0.32)
          : Colors.black.withValues(alpha: 0.045),
      width: selected ? 1.3 : 1,
    ),
    boxShadow: [
      BoxShadow(
        color: selected
            ? context.brandPrimary.withValues(alpha: 0.13)
            : Colors.black.withValues(alpha: 0.045),
        blurRadius: selected ? 24 : 18,
        spreadRadius: -9,
        offset: const Offset(0, 12),
      ),
    ],
  );
}

class _TargetHighlightFrame extends StatelessWidget {
  final bool highlighted;
  final Widget child;

  const _TargetHighlightFrame({required this.highlighted, required this.child});

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      padding: highlighted ? const EdgeInsets.all(3) : EdgeInsets.zero,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        border: highlighted
            ? Border.all(color: accent.withValues(alpha: 0.38), width: 1.4)
            : null,
        boxShadow: highlighted
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: 0.20),
                  blurRadius: 26,
                  spreadRadius: -8,
                  offset: const Offset(0, 14),
                ),
              ]
            : null,
      ),
      child: child,
    );
  }
}

enum ViewMode { all, groups, singles }

enum ProductInfoMode { all, filled, empty }

enum DeliveryInfoMode { all, filled, empty }

enum TrackSortMode { createdAt, updatedAt }

extension TrackSortModeX on TrackSortMode {
  String get queryValue => switch (this) {
    TrackSortMode.createdAt => 'createdAt',
    TrackSortMode.updatedAt => 'updatedAt',
  };

  String get label => switch (this) {
    TrackSortMode.createdAt => 'По дате добавления',
    TrackSortMode.updatedAt => 'По дате изменения',
  };
}

class _TrackSheetSurface extends TrackSheetSurface {
  const _TrackSheetSurface({
    required super.icon,
    required super.title,
    required super.subtitle,
    required super.child,
    super.pinnedChild,
    super.childScrolls,
    super.header,
    super.footer,
    super.contentPadding = const EdgeInsets.fromLTRB(16, 0, 16, 16),
    super.keyboardAware = false,
    super.scrollController,
    super.sectionGap,
    super.footerBottom,
    super.animateHeight,
    super.showHandle,
    super.useMaxHeight,
    super.fullScreen,
  }) : super(cargo: true);
}

class _TrackSortSheet extends StatelessWidget {
  final TrackSortMode selected;

  const _TrackSortSheet({required this.selected});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final title = tr(context, ru: 'Сортировка', zh: '排序');
    return _TrackSheetSurface(
      icon: Icons.swap_vert_rounded,
      title: title,
      subtitle: '',
      header: _DirectorySheetHeader(title),
      sectionGap: 13,
      contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Material(
        color: design.inset,
        clipBehavior: Clip.antiAlias,
        borderOnForeground: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(17),
          side: BorderSide(color: design.border),
        ),
        child: Column(
          children: [
            for (final mode in TrackSortMode.values) ...[
              if (mode != TrackSortMode.values.first)
                CargoPerforation(
                  background: design.surface,
                  height: 10,
                  lineInset: 12,
                ),
              Padding(
                padding: mode == TrackSortMode.createdAt
                    ? const EdgeInsets.fromLTRB(7, 7, 7, 5)
                    : const EdgeInsets.fromLTRB(7, 5, 7, 7),
                child: Semantics(
                  selected: mode == selected,
                  child: Material(
                    color: mode == selected ? design.muted : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(11),
                      onTap: () => Navigator.pop(context, mode),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 66),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            spacing: 10,
                            children: [
                              CargoIcon(
                                mode == TrackSortMode.createdAt
                                    ? 'trackSortCalendar'
                                    : 'trackSortClock',
                                width: 22,
                                height: 22,
                                color: design.ink,
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  spacing: 3,
                                  children: [
                                    Text(
                                      mode == TrackSortMode.createdAt
                                          ? tr(
                                              context,
                                              ru: 'По добавлению',
                                              zh: '按添加时间',
                                            )
                                          : tr(
                                              context,
                                              ru: 'По обновлению',
                                              zh: '按更新时间',
                                            ),
                                      style: design.text(
                                        15,
                                        mode == selected
                                            ? FontWeight.w800
                                            : FontWeight.w700,
                                        lineHeight: 20,
                                      ),
                                    ),
                                    Text(
                                      mode == TrackSortMode.createdAt
                                          ? tr(
                                              context,
                                              ru: 'Сначала недавно добавленные',
                                              zh: '最近添加的排在前面',
                                            )
                                          : tr(
                                              context,
                                              ru: 'Сначала с недавними изменениями',
                                              zh: '最近更新的排在前面',
                                            ),
                                      style: design.text(
                                        13,
                                        FontWeight.w600,
                                        lineHeight: 18,
                                        color: design.secondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                mode == selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked,
                                size: 22,
                                color: mode == selected
                                    ? design.ink
                                    : design.secondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrackFiltersResult {
  final String? statusCode;
  final ProductInfoMode productInfoMode;
  final String? photoRequestStatusCode;
  final String? questionStatusCode;
  final DeliveryInfoMode deliveryInfoMode;

  const _TrackFiltersResult({
    required this.statusCode,
    required this.productInfoMode,
    required this.photoRequestStatusCode,
    required this.questionStatusCode,
    required this.deliveryInfoMode,
  });
}

class _StatusOption {
  final String? code;
  final String label;

  const _StatusOption({required this.code, required this.label});
}

class _TrackFiltersSheet extends StatefulWidget {
  final String? statusCode;
  final ViewMode viewMode;
  final List<TrackItem> tracks;
  final List<TrackStatus> trackStatuses;
  final List<TrackStatus> assemblyStatuses;
  final List<TrackStatus> photoRequestStatuses;
  final List<TrackStatus> questionStatuses;
  final ProductInfoMode productInfoMode;
  final String? photoRequestStatusCode;
  final String? questionStatusCode;
  final DeliveryInfoMode deliveryInfoMode;

  const _TrackFiltersSheet({
    required this.statusCode,
    required this.viewMode,
    required this.tracks,
    required this.trackStatuses,
    required this.assemblyStatuses,
    required this.photoRequestStatuses,
    required this.questionStatuses,
    required this.productInfoMode,
    required this.photoRequestStatusCode,
    required this.questionStatusCode,
    required this.deliveryInfoMode,
  });

  @override
  State<_TrackFiltersSheet> createState() => _TrackFiltersSheetState();
}

class _TrackFiltersSheetState extends State<_TrackFiltersSheet> {
  static const _noneStatusCode = 'none';

  late String? _statusCode = widget.statusCode;
  late ProductInfoMode _productInfoMode = widget.productInfoMode;
  late String? _photoRequestStatusCode = widget.photoRequestStatusCode;
  late String? _questionStatusCode = widget.questionStatusCode;
  late DeliveryInfoMode _deliveryInfoMode = widget.deliveryInfoMode;
  bool _showingOptions = false;

  Widget _filterRow<T extends Object>({
    required String title,
    required T chosen,
    required List<(T, String)> entries,
    required ValueChanged<T> change,
    List<IconData>? icons,
    String? unfiltered,
    String? asset,
    double height = 47,
  }) {
    final selected = entries.firstWhere(
      (option) => option.$1 == chosen,
      orElse: () => entries.first,
    );
    return _DirectoryFilterRow(
      title: title,
      asset: asset,
      height: height,
      value: selected == entries.first && unfiltered != null
          ? unfiltered
          : selected.$2,
      onTap: () async {
        if (_showingOptions) return;
        _showingOptions = true;
        final value = await showCargoTrackSheet<T>(
          context: context,
          radius: 26,
          builder: (sheetContext) => _DirectoryFilterOptions<T>(
            title: title,
            selected: selected.$1,
            entries: entries,
            icons: icons,
          ),
        );
        if (!mounted) return;
        _showingOptions = false;
        if (value != null) setState(() => change(value));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final assemblies = widget.viewMode == ViewMode.groups;
    final title = assemblies
        ? tr(context, ru: 'Фильтры сборок', zh: '筛选集运单')
        : tr(context, ru: 'Фильтры треков', zh: '筛选运单');
    final statuses = _buildStatusOptions();
    final quick =
        (assemblies
                ? const ['in_warehouse', 'shipped']
                : const ['in_warehouse', 'pending'])
            .map(
              (code) =>
                  statuses.where((option) => option.code == code).firstOrNull ??
                  _StatusOption(
                    code: code,
                    label: _fallbackTrackFilterLabel(context, code, assemblies),
                  ),
            )
            .toList();
    final photo = _buildTaskStatusOptions(
      widget.photoRequestStatuses,
      _fallbackPhotoRequestStatuses(),
      noneLabel: tr(context, ru: 'Без запроса', zh: '未申请'),
    );
    final questions = _buildTaskStatusOptions(
      widget.questionStatuses,
      _fallbackQuestionStatuses(),
      noneLabel: tr(context, ru: 'Без вопроса', zh: '无问题'),
    );
    final hasFilters =
        _statusCode != null ||
        (assemblies
            ? _deliveryInfoMode != DeliveryInfoMode.all
            : _photoRequestStatusCode != null ||
                  _questionStatusCode != null ||
                  _productInfoMode != ProductInfoMode.all);

    void apply() => Navigator.pop(
      context,
      _TrackFiltersResult(
        statusCode: _statusCode,
        productInfoMode: _productInfoMode,
        photoRequestStatusCode: _photoRequestStatusCode,
        questionStatusCode: _questionStatusCode,
        deliveryInfoMode: _deliveryInfoMode,
      ),
    );
    Widget card(Widget child) => Material(
      color: design.inset,
      clipBehavior: Clip.antiAlias,
      borderOnForeground: false,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(17),
        side: BorderSide(color: design.border),
      ),
      child: child,
    );
    return _TrackSheetSurface(
      icon: Icons.filter_alt_rounded,
      title: title,
      subtitle: '',
      sectionGap: 13,
      footerBottom: 24,
      header: _DirectorySheetHeader(
        title,
        action: hasFilters
            ? TextButton(
                onPressed: () => setState(() {
                  _statusCode = null;
                  if (assemblies) {
                    _deliveryInfoMode = DeliveryInfoMode.all;
                  } else {
                    _productInfoMode = ProductInfoMode.all;
                    _photoRequestStatusCode = null;
                    _questionStatusCode = null;
                  }
                }),
                child: Text(tr(context, ru: 'Сбросить', zh: '重置')),
              )
            : null,
      ),
      contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 1),
      footer: _TrackSheetPrimaryButton(
        label: assemblies
            ? tr(context, ru: 'Показать сборки', zh: '显示集运单')
            : tr(context, ru: 'Показать треки', zh: '显示运单'),
        icon: Icons.check_rounded,
        showIcon: false,
        onTap: apply,
      ),
      child: Column(
        spacing: 13,
        children: [
          TrainingTarget(
            id: 'tracks.statuses',
            child: card(
              Column(
                children: [
                  _filterRow<String>(
                    title: assemblies
                        ? tr(context, ru: 'Статус сборки', zh: '集运单状态')
                        : tr(context, ru: 'Статус трека', zh: '运单状态'),
                    height: 45,
                    unfiltered: tr(context, ru: 'Все статусы', zh: '全部状态'),
                    chosen: _statusCode ?? '',
                    entries: [
                      ('', tr(context, ru: 'Любой статус', zh: '任意状态')),
                      for (final option in statuses.where(
                        (item) => item.code != null,
                      ))
                        (option.code!, option.label),
                      for (final option in quick.where(
                        (item) =>
                            statuses.every((known) => known.code != item.code),
                      ))
                        (option.code!, option.label),
                    ],
                    change: (value) =>
                        _statusCode = value.isEmpty ? null : value,
                  ),
                  CargoPerforation(
                    background: design.surface,
                    height: 10,
                    lineInset: 12,
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 7,
                    ),
                    child: Row(
                      spacing: 8,
                      children: [
                        for (final (index, option) in quick.indexed) ...[
                          if (index > 0)
                            SizedBox(
                              width: 1,
                              height: 42,
                              child: ColoredBox(color: design.border),
                            ),
                          Expanded(
                            child: _DirectoryQuickStatus(
                              label: option.label,
                              asset: index == 0
                                  ? 'trackFilterWarehouse'
                                  : 'trackFilterTransit',
                              selected: _statusCode == option.code,
                              onTap: () => setState(
                                () => _statusCode = _statusCode == option.code
                                    ? null
                                    : option.code,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          card(
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Column(
                children: [
                  if (assemblies)
                    _filterRow<DeliveryInfoMode>(
                      title: tr(context, ru: 'Доставка', zh: '配送'),
                      asset: 'assemblyDetailTruck',
                      unfiltered: '',
                      chosen: _deliveryInfoMode,
                      entries: [
                        (
                          DeliveryInfoMode.all,
                          tr(context, ru: 'Любая', zh: '不限'),
                        ),
                        (
                          DeliveryInfoMode.filled,
                          tr(context, ru: 'Доставка указана', zh: '已填写配送'),
                        ),
                        (
                          DeliveryInfoMode.empty,
                          tr(context, ru: 'Доставка не указана', zh: '未填写配送'),
                        ),
                      ],
                      change: (value) => _deliveryInfoMode = value,
                    )
                  else ...[
                    _filterRow<ProductInfoMode>(
                      title: tr(context, ru: 'Данные о товаре', zh: '商品信息'),
                      chosen: _productInfoMode,
                      unfiltered: '',
                      asset: 'trackFilterProduct',
                      icons: const [
                        Icons.inventory_2_outlined,
                        Icons.fact_check_outlined,
                        Icons.assignment_outlined,
                      ],
                      entries: [
                        (
                          ProductInfoMode.all,
                          tr(context, ru: 'Любые данные', zh: '任意信息'),
                        ),
                        (
                          ProductInfoMode.filled,
                          tr(context, ru: 'Данные заполнены', zh: '已填写'),
                        ),
                        (
                          ProductInfoMode.empty,
                          tr(context, ru: 'Данные не заполнены', zh: '未填写'),
                        ),
                      ],
                      change: (value) => _productInfoMode = value,
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 10,
                      endIndent: 10,
                      color: design.border,
                    ),
                    _filterRow<String>(
                      title: tr(context, ru: 'Фотоотчёт', zh: '照片报告'),
                      unfiltered: '',
                      asset: 'trackPhoto',
                      chosen: _photoRequestStatusCode ?? '',
                      entries: [
                        for (final option in photo)
                          (option.code ?? '', option.label),
                      ],
                      change: (value) => _photoRequestStatusCode = value.isEmpty
                          ? null
                          : value,
                    ),
                    Divider(
                      height: 1,
                      thickness: 1,
                      indent: 10,
                      endIndent: 10,
                      color: design.border,
                    ),
                    _filterRow<String>(
                      title: tr(context, ru: 'Вопросы', zh: '问题'),
                      unfiltered: '',
                      asset: 'trackQuestion',
                      chosen: _questionStatusCode ?? '',
                      entries: [
                        for (final option in questions)
                          (option.code ?? '', option.label),
                      ],
                      change: (value) =>
                          _questionStatusCode = value.isEmpty ? null : value,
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

  List<_StatusOption> _buildStatusOptions() {
    final options = <_StatusOption>[
      _StatusOption(
        code: null,
        label: tr(context, ru: 'Все', en: 'All', be: 'Усе', zh: '全部'),
      ),
    ];
    final added = <String>{};
    final isAssemblyMode = widget.viewMode == ViewMode.groups;
    final statuses = isAssemblyMode
        ? widget.assemblyStatuses
        : widget.trackStatuses;

    for (final status in statuses) {
      if (status.code.isEmpty || added.contains(status.code)) continue;
      added.add(status.code);
      options.add(
        _StatusOption(
          code: status.code,
          label: _trackFilterStatusLabel(context, status),
        ),
      );
    }

    for (final track in widget.tracks) {
      if (isAssemblyMode) {
        final assembly = track.assembly;
        if (assembly == null ||
            assembly.status.isEmpty ||
            added.contains(assembly.status)) {
          continue;
        }
        added.add(assembly.status);
        options.add(
          _StatusOption(
            code: assembly.status,
            label: assembly.statusName?.isNotEmpty == true
                ? localizedStatusName(context, assembly.statusName!)
                : assembly.status,
          ),
        );
      } else {
        if (track.statusCode.isEmpty || added.contains(track.statusCode)) {
          continue;
        }
        added.add(track.statusCode);
        options.add(
          _StatusOption(
            code: track.statusCode,
            label: localizedStatusName(context, track.status),
          ),
        );
      }
    }

    return options;
  }

  List<_StatusOption> _buildTaskStatusOptions(
    List<TrackStatus> statuses,
    Map<String, String> fallbackStatuses, {
    required String noneLabel,
  }) {
    final options = <_StatusOption>[
      _StatusOption(
        code: null,
        label: tr(context, ru: 'Все', en: 'All', be: 'Усе', zh: '全部'),
      ),
      _StatusOption(code: _noneStatusCode, label: noneLabel),
    ];
    final added = <String>{_noneStatusCode};

    for (final status in statuses) {
      if (status.code.isEmpty || added.contains(status.code)) continue;
      added.add(status.code);
      options.add(
        _StatusOption(
          code: status.code,
          label: _trackFilterStatusLabel(context, status),
        ),
      );
    }

    for (final entry in fallbackStatuses.entries) {
      if (entry.key.isEmpty || added.contains(entry.key)) continue;
      added.add(entry.key);
      options.add(_StatusOption(code: entry.key, label: entry.value));
    }

    return options;
  }

  Map<String, String> _fallbackPhotoRequestStatuses() {
    final statuses = <String, String>{
      'new': 'Новый',
      'at_warehouse': 'На складе',
      'in_progress': 'Передан в работу',
      'assigned': 'Назначен ответственный',
      'completed': 'Выполнен',
      'cancelled': 'Отменён',
    };
    for (final track in widget.tracks) {
      for (final request in track.photoRequests) {
        statuses[request.status] = request.statusLabel;
      }
    }
    return statuses;
  }

  Map<String, String> _fallbackQuestionStatuses() {
    final statuses = <String, String>{
      'new': 'Новый',
      'at_warehouse': 'На складе',
      'in_progress': 'Передан в работу',
      'assigned': 'Назначен ответственный',
      'completed': 'Отвечен',
      'cancelled': 'Отменён',
    };
    for (final track in widget.tracks) {
      for (final question in track.questions) {
        statuses[question.status] = question.statusLabel;
      }
    }
    return statuses;
  }
}

class _TrackFilterSectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Widget child;

  const _TrackFilterSectionCard({
    required this.icon,
    required this.title,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: design.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: design.muted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: design.ink, size: 17),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: design.ink,
                    fontFamily: 'Gilroy',
                    fontSize: 14.5,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.05,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _TrackDetailEmptyState extends StatelessWidget {
  final IconData icon;
  final String text;

  const _TrackDetailEmptyState({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 132),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: design.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: design.muted,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: design.ink, size: 23),
          ),
          const SizedBox(height: 11),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: design.secondary,
              fontFamily: 'Gilroy',
              fontSize: 13.5,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackSheetNoticeCard extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _TrackSheetNoticeCard({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: context.appSurface(Colors.white).withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: color.withValues(alpha: 0.92),
                fontFamily: 'Gilroy',
                fontSize: 12.8,
                height: 1.22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackSheetMetaCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final int valueMaxLines;

  const _TrackSheetMetaCard({
    required this.icon,
    required this.title,
    required this.value,
    this.valueMaxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: design.inset,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: design.border),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: design.muted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: design.ink, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: design.secondary,
                    fontFamily: 'Gilroy',
                    fontSize: 12.2,
                    height: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  value,
                  maxLines: valueMaxLines,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: design.ink,
                    fontFamily: 'Gilroy',
                    fontSize: 15.5,
                    height: 1.05,
                    fontWeight: FontWeight.w900,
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

class _SheetOptionTile extends TrackSheetOptionTile {
  const _SheetOptionTile({
    required super.icon,
    required super.title,
    required super.subtitle,
    required super.selected,
    required super.onTap,
  });
}

class _TrackSheetPrimaryButton extends TrackSheetPrimaryButton {
  const _TrackSheetPrimaryButton({
    required super.label,
    required super.icon,
    required super.onTap,
    super.showIcon,
  }) : super(cargo: true);
}

class _TrackSheetSecondaryButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _TrackSheetSecondaryButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onTap,
        style: design.outline(radius: 12, height: 48),
        child: Text(
          label,
          style: design.text(14, FontWeight.w800, lineHeight: 18),
        ),
      ),
    );
  }
}

class _AssemblyCompactCard extends StatelessWidget {
  final String number;
  final Set<String> trainingTargets;
  final String? name;
  final String status;
  final String statusCode;
  final Color? statusColor;
  final int trackCount;
  final int boxCount;
  final bool hasDelivery;
  final bool cargoStyle;
  final String deliveryLabel;
  final bool canEditDelivery;
  final ValueChanged<int> onOpen;
  final VoidCallback onDelivery;
  final VoidCallback onOpenStatus;

  const _AssemblyCompactCard({
    this.trainingTargets = const {},
    required this.number,
    required this.name,
    required this.status,
    required this.statusCode,
    required this.statusColor,
    required this.trackCount,
    required this.boxCount,
    required this.hasDelivery,
    required this.cargoStyle,
    required this.deliveryLabel,
    required this.canEditDelivery,
    required this.onOpen,
    required this.onDelivery,
    required this.onOpenStatus,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;
    String? target(String id) => trainingTargets.contains(id) ? id : null;
    return ClientTrackCompactCard(
      cargoStyle: cargoStyle,
      cargoAssembly: cargoStyle,
      onOpenStatus: onOpenStatus,
      trainingOpenId: target('assembly.open'),
      trainingStatusId: target('assembly.status'),
      trackNumber: number,
      status: status,
      statusCode: statusCode,
      statusColor: statusColor ?? accent,
      productName: name ?? '',
      selectable: false,
      selected: false,
      onToggleSelection: null,
      onCopyTrack: () {},
      onOpenDetails: onOpen,
      entityLabel: 'Сборка',
      leadingIcon: Icons.inventory_2_rounded,
      showCopyAction: false,
      indicators: [
        ClientTrackIndicator(
          icon: Icons.local_shipping_outlined,
          trainingTargetId: target('assembly.tracks'),
          title: tr(context, ru: 'Треки', en: 'Parcels', be: 'Трэкі', zh: '运单'),
          value: '$trackCount',
          label: tr(context, ru: 'Треки', en: 'Parcels', be: 'Трэкі', zh: '运单'),
          color: trackCount > 0 ? accent : context.appSecondaryInk,
          tabIndex: 4,
        ),
        ClientTrackIndicator(
          icon: Icons.inventory_2_outlined,
          trainingTargetId: target('assembly.places'),
          title: tr(
            context,
            ru: 'Места',
            en: 'Packages',
            be: 'Месцы',
            zh: '软件包包包',
          ),
          value: '$boxCount',
          label: tr(
            context,
            ru: 'Места',
            en: 'Packages',
            be: 'Месцы',
            zh: '软件包包包',
          ),
          color: boxCount > 0 ? Colors.green : context.appSecondaryInk,
          tabIndex: 3,
        ),
        ClientTrackIndicator(
          icon: Icons.local_shipping_rounded,
          trainingTargetId: target('assembly.delivery'),
          title: tr(
            context,
            ru: 'Доставка',
            en: 'Delivery',
            be: 'Дастаўка',
            zh: '交付交付',
          ),
          value: cargoStyle
              ? deliveryLabel.isEmpty && canEditDelivery
                    ? tr(context, ru: 'Выбрать', zh: '选择')
                    : deliveryLabel
              : hasDelivery
              ? 'Выбрана'
              : '',
          label: tr(
            context,
            ru: 'Доставка',
            en: 'Delivery',
            be: 'Дастаўка',
            zh: '交付交付',
          ),
          color: hasDelivery ? Colors.green : context.appSecondaryInk,
          tabIndex: 2,
        ),
      ],
      actions: [
        if (canEditDelivery)
          ClientTrackQuickAction(
            icon: Icons.local_shipping_outlined,
            label: tr(
              context,
              ru: 'Доставка',
              en: 'Delivery',
              be: 'Дастаўка',
              zh: '交付交付',
            ),
            onTap: onDelivery,
          ),
      ],
    );
  }
}

class _AssemblyDetailTabs extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const _AssemblyDetailTabs({
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (0, 'main', tr(context, ru: 'Основное', zh: '基本')),
      (2, 'delivery', tr(context, ru: 'Доставка', zh: '配送')),
      (3, 'places', tr(context, ru: 'Места', zh: '件数')),
      (4, 'tracks', tr(context, ru: 'Треки', zh: '运单')),
    ];
    return CargoTrackTabs(
      tabs: [
        for (final (index, name, label) in tabs)
          (index: index, label: label, key: null, target: 'assembly.tab.$name'),
      ],
      selected: selectedIndex,
      onSelected: onSelected,
    );
  }
}

class _Filters extends StatefulWidget {
  final String status;
  final List<String> statuses;
  final ViewMode viewMode;
  final String query;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<ViewMode> onViewModeChanged;
  final ValueChanged<String> onQueryChanged;

  const _Filters({
    required this.status,
    required this.statuses,
    required this.viewMode,
    required this.query,
    required this.onStatusChanged,
    required this.onViewModeChanged,
    required this.onQueryChanged,
  });

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant _Filters oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query &&
        _searchController.text != widget.query) {
      _searchController.text = widget.query;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppSearchField(
          controller: _searchController,
          hintText: tr(
            context,
            ru: 'Трек, товар, сборка, заметка',
            zh: '单号、商品、打包、备注',
          ),
          onChanged: (value) {
            setState(() {});
            widget.onQueryChanged(value);
          },
          onClear: () {
            _searchController.selection = const TextSelection.collapsed(
              offset: 0,
            );
            widget.onQueryChanged('');
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TrainingTarget(
                id: 'tracks.view.selector',
                child: _CustomDropdown<ViewMode>(
                  value: widget.viewMode,
                  label: tr(
                    context,
                    ru: 'Вид',
                    en: 'View',
                    be: 'Выгляд',
                    zh: '视图',
                  ),
                  items: [
                    _DropdownItem(
                      value: ViewMode.all,
                      label: tr(
                        context,
                        ru: 'Все',
                        en: 'All',
                        be: 'Усе',
                        zh: '全部',
                      ),
                    ),
                    _DropdownItem(
                      value: ViewMode.groups,
                      label: tr(
                        context,
                        ru: 'Сборки',
                        en: 'Shipments',
                        be: 'Зборкі',
                        zh: '装运',
                      ),
                    ),
                    _DropdownItem(
                      value: ViewMode.singles,
                      label: tr(
                        context,
                        ru: 'Одиночные',
                        en: 'Single',
                        be: 'Адзіночныя',
                        zh: '单身',
                      ),
                    ),
                  ],
                  onChanged: (v) =>
                      v != null ? widget.onViewModeChanged(v) : null,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _CustomDropdown<String>(
                value: widget.status,
                label: tr(
                  context,
                  ru: 'Статус',
                  en: 'Status',
                  be: 'Статус',
                  zh: '状况现状状况状况',
                ),
                items: widget.statuses
                    .map(
                      (s) => _DropdownItem(
                        value: s,
                        label: localizedStatusName(context, s),
                      ),
                    )
                    .toList(),
                onChanged: (v) => v != null ? widget.onStatusChanged(v) : null,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Новый виджет фильтров со статусами из БД
class _FiltersNew extends StatefulWidget {
  final String? statusCode; // null = Все
  final List<TrackItem> tracks; // Извлекаем статусы из треков
  final ViewMode viewMode;
  final ProductInfoMode productInfoMode;
  final String query;
  final ValueChanged<String?> onStatusChanged;
  final ValueChanged<ViewMode> onViewModeChanged;
  final ValueChanged<ProductInfoMode> onProductInfoModeChanged;
  final ValueChanged<String> onQueryChanged;
  const _FiltersNew({
    required this.statusCode,
    required this.tracks,
    required this.viewMode,
    required this.productInfoMode,
    required this.query,
    required this.onStatusChanged,
    required this.onViewModeChanged,
    required this.onProductInfoModeChanged,
    required this.onQueryChanged,
  });

  @override
  State<_FiltersNew> createState() => _FiltersNewState();
}

class _FiltersNewState extends State<_FiltersNew> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant _FiltersNew oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query &&
        _searchController.text != widget.query) {
      _searchController.text = widget.query;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Извлекаем уникальные статусы из загруженных треков
    final uniqueStatuses = <String, String>{};
    for (final track in widget.tracks) {
      if (track.statusCode.isNotEmpty &&
          !uniqueStatuses.containsKey(track.statusCode)) {
        uniqueStatuses[track.statusCode] = track.status;
      }
    }

    // Формируем список статусов для dropdown
    final statusItems = <_DropdownItem<String?>>[
      _DropdownItem(
        value: null,
        label: tr(context, ru: 'Все', en: 'All', be: 'Усе', zh: '全部'),
      ),
      ...uniqueStatuses.entries.map(
        (e) => _DropdownItem(
          value: e.key,
          label: localizedStatusName(context, e.value),
        ),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Поиск — занимает оставшееся место
        AppSearchField(
          controller: _searchController,
          hintText: tr(
            context,
            ru: 'Трек, товар, сборка, заметка',
            zh: '单号、商品、打包、备注',
          ),
          onChanged: (value) {
            setState(() {});
            widget.onQueryChanged(value);
          },
          onClear: () {
            _searchController.selection = const TextSelection.collapsed(
              offset: 0,
            );
            widget.onQueryChanged('');
          },
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Вид
              TrainingTarget(
                id: 'tracks.view.selector',
                child: _MiniDropdown<ViewMode>(
                  value: widget.viewMode,
                  items: [
                    _DropdownItem(
                      value: ViewMode.all,
                      label: tr(
                        context,
                        ru: 'Все',
                        en: 'All',
                        be: 'Усе',
                        zh: '全部',
                      ),
                    ),
                    _DropdownItem(
                      value: ViewMode.groups,
                      label: tr(
                        context,
                        ru: 'Сборки',
                        en: 'Shipments',
                        be: 'Зборкі',
                        zh: '装运',
                      ),
                    ),
                    _DropdownItem(
                      value: ViewMode.singles,
                      label: tr(
                        context,
                        ru: 'Одиночные',
                        en: 'Single',
                        be: 'Адзіночныя',
                        zh: '单身',
                      ),
                    ),
                  ],
                  onChanged: (v) =>
                      v != null ? widget.onViewModeChanged(v) : null,
                ),
              ),
              const SizedBox(width: 6),
              // Статус
              _MiniDropdown<String?>(
                value: widget.statusCode,
                items: statusItems,
                onChanged: (v) => widget.onStatusChanged(v),
              ),
              const SizedBox(width: 6),
              _MiniDropdown<ProductInfoMode>(
                value: widget.productInfoMode,
                items: [
                  _DropdownItem(
                    value: ProductInfoMode.all,
                    label: tr(
                      context,
                      ru: 'О товаре: все',
                      en: 'Goods: all',
                      be: 'Пра тавар: усе',
                      zh: '货物:所有货物',
                    ),
                  ),
                  _DropdownItem(
                    value: ProductInfoMode.filled,
                    label: tr(
                      context,
                      ru: 'О товаре: заполнено',
                      en: 'Goods: Completed',
                      be: 'Пра тавар: запоўнена',
                      zh: '货物: 货物:已完成',
                    ),
                  ),
                  _DropdownItem(
                    value: ProductInfoMode.empty,
                    label: tr(
                      context,
                      ru: 'О товаре: пусто',
                      en: 'Goods: empty',
                      be: 'Пра тавар: пуста',
                      zh: '货物:空',
                    ),
                  ),
                ],
                onChanged: (v) =>
                    v != null ? widget.onProductInfoModeChanged(v) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

typedef _AssemblyDeliverySaver =
    Future<AssemblyDeliveryUpdateResult> Function(
      BuildContext context,
      TrackAssembly assembly, {
      required String deliveryMethod,
      required int? previousDeclaredValueKopeks,
      required _AssemblyDeliveryDetails details,
    });

class _TrackGroupCard extends StatefulWidget {
  final bool inlineAssemblyDetails;
  final ModalRouteOwner routes;
  final bool trackUsage;
  final bool fullScreen;
  final Widget Function(VoidCallback openDetails)? detailTriggerBuilder;
  final TrackAssembly? assembly;
  final List<TrackItem> tracks;
  final String assemblyTrackSearch;
  final List<TrackStatus> trackStatuses;
  final List<TrackStatus> assemblyStatuses;
  final bool Function(String) isTrackSelected;
  final String? selectedStatus;
  final bool allowSelection;
  final ValueChanged<TrackItem> onToggle;
  final Set<String> requestedPhotoReports;
  final ValueChanged<TrackItem> onPhotoRequest;
  final Future<bool> Function(TrackItem track, String wish)
  onRequestPhotoInline;
  final ValueChanged<TrackItem> onCancelPhotoRequest;
  final ValueChanged<TrackItem> onEditPhotoWish;
  final Future<bool> Function(TrackItem track, String wish)
  onUpdatePhotoWishInline;
  final Map<String, DateTime> photoRequestCreatedAt;
  final Map<String, DateTime> photoRequestUpdatedAt;
  final Map<String, String> photoRequestNotes;
  final Map<String, String> overrideComments;
  final ValueChanged<TrackItem> onAskQuestion;
  final Future<bool> Function(TrackItem track) onAskQuestionInline;
  final ValueChanged<TrackItem> onTransferClientCode;
  final ValueChanged<TrackItem> onCancelQuestion;
  final ValueChanged<TrackItem> onEditComment;
  final Future<bool> Function(TrackItem track, String comment) onSaveComment;
  final Future<TrackItem?> Function(
    BuildContext context,
    TrackItem track, {
    int productIndex,
  })
  onEditProduct;
  final Map<String, String> askedQuestions;
  final Map<String, DateTime> questionCreatedAt;
  final Map<String, DateTime> questionUpdatedAt;
  final Map<String, String> questionStatus;
  final Map<String, String> questionAnswers;
  final Map<String, _ProductInfo> productInfos;
  final Map<String, String> groupQuestions;
  final Map<String, DateTime> groupQuestionCreatedAt;
  final Map<String, DateTime> groupQuestionUpdatedAt;
  final ValueChanged<TrackAssembly> onAskGroupQuestion;
  final ValueChanged<TrackAssembly> onSelectDelivery;
  final _AssemblyDeliverySaver onSaveDelivery;
  final Future<bool> Function(TrackAssembly assembly) onConfirmAssemblyReceipt;
  final ValueChanged<TrackItem> onDeleteTrack;
  final ValueChanged<TrackItem> onReturnRequest;
  final Future<bool> Function(TrackItem track, String returnCode)
  onRequestReturnInline;
  final ValueChanged<TrackItem> onWarehouseDelivery;
  final Future<TrackReturnInfo?> Function(int trackId) onLoadReturn;
  final Future<TrackReturnInfo?> Function(int trackId, String returnCode)
  onUpdateReturnCode;
  final Future<bool> Function(TrackItem track) onConfirmCompletedReturn;
  final Iterable<String> returnRequestedTracks;
  final GlobalKey? tutorialActionsKey;
  final GlobalKey? tutorialAssemblyKey;
  final Set<String> trainingTargets;

  const _TrackGroupCard({
    required this.inlineAssemblyDetails,
    required this.routes,
    required this.trackUsage,
    this.fullScreen = false,
    this.detailTriggerBuilder,
    this.trainingTargets = const {},
    required this.assembly,
    required this.tracks,
    required this.assemblyTrackSearch,
    required this.trackStatuses,
    required this.assemblyStatuses,
    required this.isTrackSelected,
    required this.selectedStatus,
    required this.allowSelection,
    required this.onToggle,
    required this.requestedPhotoReports,
    required this.onPhotoRequest,
    required this.onRequestPhotoInline,
    required this.onCancelPhotoRequest,
    required this.onEditPhotoWish,
    required this.onUpdatePhotoWishInline,
    required this.photoRequestCreatedAt,
    required this.photoRequestUpdatedAt,
    required this.photoRequestNotes,
    required this.overrideComments,
    required this.onAskQuestion,
    required this.onAskQuestionInline,
    required this.onTransferClientCode,
    required this.onCancelQuestion,
    required this.onEditComment,
    required this.onSaveComment,
    required this.onEditProduct,
    required this.askedQuestions,
    required this.questionCreatedAt,
    required this.questionUpdatedAt,
    required this.questionStatus,
    required this.questionAnswers,
    required this.productInfos,
    required this.groupQuestions,
    required this.groupQuestionCreatedAt,
    required this.groupQuestionUpdatedAt,
    required this.onAskGroupQuestion,
    required this.onSelectDelivery,
    required this.onSaveDelivery,
    required this.onConfirmAssemblyReceipt,
    required this.onDeleteTrack,
    required this.onReturnRequest,
    required this.onRequestReturnInline,
    required this.onWarehouseDelivery,
    required this.onLoadReturn,
    required this.onUpdateReturnCode,
    required this.onConfirmCompletedReturn,
    required this.returnRequestedTracks,
    this.tutorialActionsKey,
    this.tutorialAssemblyKey,
  });

  @override
  State<_TrackGroupCard> createState() => _TrackGroupCardState();
}

class _TrackGroupCardState extends State<_TrackGroupCard> {
  bool _showBoxes = false;
  bool _showTracks = false;
  bool _showAssemblyDetails = false;

  void _disposeControllersAfterSheetClose(
    Iterable<TextEditingController> controllers,
  ) {
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 500)).then((_) {
        for (final controller in controllers) {
          controller.dispose();
        }
      }),
    );
  }

  List<StatusTimelineStatus> _timelineStatuses(List<TrackStatus> statuses) {
    return statuses
        .map(
          (status) => StatusTimelineStatus(
            code: status.code,
            name: status.nameRu.isNotEmpty ? status.nameRu : status.code,
            color: parseHexColor(status.color),
            sortOrder: status.sortOrder,
          ),
        )
        .toList(growable: false);
  }

  void _showTrackStatusTimeline(BuildContext context, TrackItem track) {
    showStatusTimelineSheet(
      context: context,
      title: tr(context, ru: 'История статусов', zh: '状态记录'),
      cargoSubtitle: track.code,
      currentStatusCode: track.statusCode,
      currentStatusName: track.status,
      currentStatusColor: parseHexColor(track.statusColor),
      history: track.statusHistory,
      statuses: _timelineStatuses(widget.trackStatuses),
    );
  }

  void _showAssemblyStatusTimeline(
    BuildContext context,
    TrackAssembly assembly,
  ) {
    showStatusTimelineSheet(
      context: context,
      title: tr(context, ru: 'История статусов', zh: '状态记录'),
      cargoSubtitle: assembly.number,
      assembly: true,
      currentStatusCode: assembly.status,
      currentStatusName: assembly.statusName?.isNotEmpty == true
          ? localizedStatusName(context, assembly.statusName!)
          : assembly.status,
      currentStatusColor: parseHexColor(assembly.statusColor),
      history: assembly.statusHistory,
      statuses: _timelineStatuses(widget.assemblyStatuses),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.inlineAssemblyDetails && widget.assembly != null) {
      return _inlineDetails ??= _assemblyDetailSheet(widget.assembly!);
    }
    final detailTriggerBuilder = widget.detailTriggerBuilder;
    if (detailTriggerBuilder != null) {
      final assembly = widget.assembly;
      return detailTriggerBuilder(
        assembly != null
            ? () => _showAssemblyDetailSheet(context, assembly)
            : () => _showTrackDetailSheet(
                context,
                track: widget.tracks.first,
                embeddedInAssembly:
                    widget.fullScreen && widget.tracks.first.assembly != null,
                fullScreen: widget.fullScreen,
              ),
      );
    }

    if (widget.assembly == null && widget.tracks.length == 1) {
      final card = _buildTrackCard(context, widget.tracks.first);
      if (widget.tutorialActionsKey == null) return card;
      return TrainingTarget(
        id: 'tracks.card',
        child: KeyedSubtree(key: widget.tutorialActionsKey, child: card),
      );
    }
    if (widget.assembly != null) {
      final card = _buildAssemblyCard(context);
      if (widget.tutorialAssemblyKey == null) return card;
      return TrainingTarget(
        id: 'assembly.card',
        child: KeyedSubtree(key: widget.tutorialAssemblyKey, child: card),
      );
    }

    final df = DateFormat(
      'dd MMM yyyy',
      Localizations.localeOf(context).languageCode,
    );
    final groupQuestion = widget.assembly != null
        ? (widget.groupQuestions[widget.assembly!.id.toString()] ?? '')
        : '';
    final groupQuestionCreated = widget.assembly != null
        ? widget.groupQuestionCreatedAt[widget.assembly!.id.toString()]
        : null;
    final groupQuestionUpdated = widget.assembly != null
        ? widget.groupQuestionUpdatedAt[widget.assembly!.id.toString()]
        : null;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _tracksPremiumCardDecoration(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.assembly != null) ...[
            Padding(
              key: widget.tutorialAssemblyKey,
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tr(
                            context,
                            ru: 'Сборка ${widget.assembly!.number}',
                            en: 'Shipment ${widget.assembly!.number}',
                            be: 'Зборка ${widget.assembly!.number}',
                            zh: '${widget.assembly!.number}船运',
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _showAssemblyStatusTimeline(
                          context,
                          widget.assembly!,
                        ),
                        child: StatusPill(
                          text: localizedStatusName(
                            context,
                            widget.assembly!.statusName ??
                                widget.assembly!.status,
                          ),
                          color: parseHexColor(widget.assembly!.statusColor),
                          truncate: false,
                          textStyle: const TextStyle(
                            fontFamily: 'Gilroy',
                            fontFamilyFallback: webCjkFallback,
                            fontSize: 14,
                            height: 16 / 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (widget.assembly!.name != null &&
                      widget.assembly!.name!.isNotEmpty)
                    Text(
                      widget.assembly!.name!,
                      style: TextStyle(
                        color: context.appForeground(Colors.black54),
                      ),
                    ),
                  // Отображение тарифа, упаковки, страховки и доставки
                  if (widget.assembly!.tariffName != null ||
                      widget.assembly!.packagingTypes.isNotEmpty ||
                      widget.assembly!.hasFragileGoods ||
                      widget.assembly!.placePreference != 'unspecified' ||
                      widget.assembly!.hasInsurance ||
                      widget.assembly!.deliveryMethod != null) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _showAssemblyDetails = !_showAssemblyDetails;
                        });
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.settings_outlined,
                                size: 16,
                                color: context.appForeground(Colors.black54),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                tr(
                                  context,
                                  ru: 'Детали сборки',
                                  en: 'Shipment Details',
                                  be: 'Дэталі зборкі',
                                  zh: '装运细节',
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                _showAssemblyDetails
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 20,
                                color: context.appForeground(Colors.black54),
                              ),
                            ],
                          ),
                          AnimatedSize(
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeInOut,
                            alignment: Alignment.topCenter,
                            child: _showAssemblyDetails
                                ? Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const SizedBox(height: 8),
                                      if (widget.assembly!.tariffName !=
                                          null) ...[
                                        Row(
                                          children: [
                                            Icon(
                                              Icons.local_shipping_outlined,
                                              size: 16,
                                              color: context.appForeground(
                                                Colors.black54,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              tr(
                                                context,
                                                ru: 'Тариф: ',
                                                en: 'Rate:',
                                                be: 'Тарыф:',
                                                zh: '速率:',
                                              ),
                                              style: TextStyle(
                                                color: context.appForeground(
                                                  Colors.black54,
                                                ),
                                                fontSize: 13,
                                              ),
                                            ),
                                            Flexible(
                                              child: Text(
                                                widget.assembly!.tariffName!,
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (widget
                                          .assembly!
                                          .packagingTypes
                                          .isNotEmpty) ...[
                                        if (widget.assembly!.tariffName != null)
                                          const SizedBox(height: 8),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Icons.inventory_2_outlined,
                                              size: 16,
                                              color: context.appForeground(
                                                Colors.black54,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              tr(
                                                context,
                                                ru: 'Упаковка: ',
                                                en: 'Packaging:',
                                                be: 'Упакоўка:',
                                                zh: '容器 :',
                                              ),
                                              style: TextStyle(
                                                color: context.appForeground(
                                                  Colors.black54,
                                                ),
                                                fontSize: 13,
                                              ),
                                            ),
                                            Expanded(
                                              child: Text.rich(
                                                TextSpan(
                                                  children: [
                                                    TextSpan(
                                                      text: widget
                                                          .assembly!
                                                          .packagingTypes
                                                          .join(', '),
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        fontSize: 13,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (widget.assembly!.hasFragileGoods ||
                                          widget.assembly!.placePreference !=
                                              'unspecified') ...[
                                        if (widget.assembly!.tariffName !=
                                                null ||
                                            widget
                                                .assembly!
                                                .packagingTypes
                                                .isNotEmpty)
                                          const SizedBox(height: 8),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              Icons.inventory_2_outlined,
                                              size: 16,
                                              color: context.brandInk,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                [
                                                  if (widget
                                                      .assembly!
                                                      .hasFragileGoods)
                                                    'Хрупкий груз',
                                                  if (widget
                                                          .assembly!
                                                          .placePreference ==
                                                      'single_if_possible')
                                                    'По возможности 1 место',
                                                  if (widget
                                                          .assembly!
                                                          .placePreference ==
                                                      'split_allowed')
                                                    'Можно разделить',
                                                ].join(' • '),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (widget.assembly!.hasInsurance) ...[
                                        if (widget.assembly!.tariffName !=
                                                null ||
                                            widget
                                                .assembly!
                                                .packagingTypes
                                                .isNotEmpty ||
                                            widget.assembly!.hasFragileGoods ||
                                            widget.assembly!.placePreference !=
                                                'unspecified')
                                          const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.verified_user_outlined,
                                              size: 16,
                                              color: Colors.blue,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              tr(
                                                context,
                                                ru: 'Страховка: ',
                                                en: 'Insurance:',
                                                be: 'Страхаванне:',
                                                zh: '保险:',
                                              ),
                                              style: TextStyle(
                                                color: context.appForeground(
                                                  Colors.black54,
                                                ),
                                                fontSize: 13,
                                              ),
                                            ),
                                            Text(
                                              widget
                                                          .assembly!
                                                          .insuranceAmount !=
                                                      null
                                                  ? 'от ${_formatDecimal(widget.assembly!.insuranceAmount!)} ¥'
                                                  : 'Да',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w600,
                                                fontSize: 13,
                                                color: Colors.blue,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      // Доставка
                                      if (widget.assembly!.deliveryMethod !=
                                          null) ...[
                                        const SizedBox(height: 8),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Icon(
                                              widget.assembly!.deliveryMethod ==
                                                      'self_pickup'
                                                  ? Icons.store_outlined
                                                  : Icons
                                                        .local_shipping_outlined,
                                              size: 16,
                                              color: Colors.orange,
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    widget
                                                                .assembly!
                                                                .deliveryMethod ==
                                                            'self_pickup'
                                                        ? 'Самовывоз'
                                                        : widget
                                                                      .assembly!
                                                                      .transportCompanyName !=
                                                                  null &&
                                                              widget
                                                                  .assembly!
                                                                  .transportCompanyName!
                                                                  .isNotEmpty
                                                        ? 'ТК: ${widget.assembly!.transportCompanyName}'
                                                        : 'Транспортная компания',
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      fontSize: 13,
                                                      color: Colors.orange,
                                                    ),
                                                  ),
                                                  if (widget
                                                              .assembly!
                                                              .deliveryMethod ==
                                                          'transport_company' &&
                                                      widget
                                                              .assembly!
                                                              .recipientName !=
                                                          null) ...[
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${widget.assembly!.recipientName}',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: context
                                                            .appForeground(
                                                              Colors.black87,
                                                            ),
                                                      ),
                                                    ),
                                                    if (widget
                                                            .assembly!
                                                            .recipientPhone !=
                                                        null)
                                                      Text(
                                                        widget
                                                            .assembly!
                                                            .recipientPhone!,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: context
                                                              .appForeground(
                                                                Colors.black54,
                                                              ),
                                                        ),
                                                      ),
                                                    if (widget
                                                            .assembly!
                                                            .recipientCity !=
                                                        null)
                                                      Text(
                                                        widget
                                                            .assembly!
                                                            .recipientCity!,
                                                        style: TextStyle(
                                                          fontSize: 12,
                                                          color: context
                                                              .appForeground(
                                                                Colors.black54,
                                                              ),
                                                        ),
                                                      ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (groupQuestion.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: const Color(0x0F000000),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (groupQuestion.trim().isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: context
                                    .appSurface(Colors.white)
                                    .withValues(alpha: 0.96),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: Colors.orange.withValues(alpha: 0.22),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x0A000000),
                                    offset: Offset(0, 3),
                                    blurRadius: 10,
                                  ),
                                ],
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const _QuestionBadge(
                                        color: Colors.orange,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tr(
                                                context,
                                                ru: 'Вопрос по сборке',
                                                en: 'Shipment question',
                                                be: 'Пытанне па зборцы',
                                                zh: '装运问题',
                                              ),
                                              style: TextStyle(
                                                fontFamily: 'Gilroy',
                                                fontWeight: FontWeight.w800,
                                                fontSize: 14,
                                                color: context.appForeground(
                                                  const Color(0xFF2F2F2F),
                                                ),
                                              ),
                                            ),
                                            if (groupQuestionCreated !=
                                                null) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                tr(
                                                  context,
                                                  ru: 'Создан: ${df.format(groupQuestionCreated)}',
                                                  en: 'Established: ${df.format(groupQuestionCreated)}',
                                                  be: 'Створаны: ${df.format(groupQuestionCreated)}',
                                                  zh: '设立:${df.format(groupQuestionCreated)}人',
                                                ),
                                                style: TextStyle(
                                                  fontFamily: 'Gilroy',
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: context.appForeground(
                                                    Colors.black45,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _TaskStatusBadge(
                                        text: tr(
                                          context,
                                          ru: 'Новый',
                                          en: 'New',
                                          be: 'Новы',
                                          zh: '新建',
                                        ),
                                        color: Colors.orange,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  _QuestionTextPanel(
                                    title: tr(
                                      context,
                                      ru: 'Вопрос',
                                      en: 'Question',
                                      be: 'Пытанне',
                                      zh: '问 问 问题',
                                    ),
                                    text: groupQuestion,
                                  ),
                                  if (groupQuestionUpdated != null) ...[
                                    const SizedBox(height: 8),
                                    _QuestionMetaPill(
                                      icon: CupertinoIcons.clock,
                                      text: tr(
                                        context,
                                        ru: 'Обновлён: ${df.format(groupQuestionUpdated)}',
                                        en: 'Updated: ${df.format(groupQuestionUpdated)}',
                                        be: 'Абноўлена: ${df.format(groupQuestionUpdated)}',
                                        zh: '更新日期:${df.format(groupQuestionUpdated)}',
                                      ),
                                      color: Colors.black54,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  // Коробки
                  if (widget.assembly!.boxes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _showBoxes = !_showBoxes;
                        });
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 16,
                                  color: context.appForeground(Colors.black54),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tr(
                                    context,
                                    ru: 'Коробки (${widget.assembly!.boxes.length})',
                                    en: 'Boxes (${widget.assembly!.boxes.length})',
                                    be: 'Скрынкі (${widget.assembly!.boxes.length})',
                                    zh: '箱子 (${widget.assembly!.boxes.length})',
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                const Spacer(),
                                Icon(
                                  _showBoxes
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  size: 20,
                                  color: context.appForeground(Colors.black54),
                                ),
                              ],
                            ),
                          ),
                          // Отображаем каждую коробку
                          if (_showBoxes)
                            ...widget.assembly!.boxes.map(
                              (box) => _buildBoxCard(context, box),
                            ),
                        ],
                      ),
                    ),
                  ],
                  if (widget.assembly!.canEditDelivery) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _ActionChipButton(
                        icon: Icons.local_shipping_outlined,
                        label: tr(
                          context,
                          ru: 'Доставка',
                          en: 'Delivery',
                          be: 'Дастаўка',
                          zh: '交付交付',
                        ),
                        onPressed: () =>
                            widget.onSelectDelivery(widget.assembly!),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
            // Заголовок «Треки (N)» — сворачиваемый
            GestureDetector(
              onTap: () => setState(() => _showTracks = !_showTracks),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 16,
                      color: context.appForeground(Colors.black54),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      // Используем реальное количество треков в сборке с бэка
                      // (не зависит от пагинации и загруженной страницы).
                      tr(
                        context,
                        ru: 'Треки (${widget.assembly?.trackCount ?? widget.tracks.length})',
                        en: 'Parcels (${widget.assembly?.trackCount ?? widget.tracks.length})',
                        be: 'Трэці (${widget.assembly?.trackCount ?? widget.tracks.length})',
                        zh: '石棺(${widget.assembly?.trackCount ?? widget.tracks.length})',
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      _showTracks ? Icons.expand_less : Icons.expand_more,
                      size: 20,
                      color: context.appForeground(Colors.black54),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_showTracks || widget.assembly == null)
            ...widget.tracks.asMap().entries.map((entry) {
              final index = entry.key;
              final track = entry.value;
              final canSelect =
                  track.status == 'На складе' &&
                  _canSelectTrackForAssembly(
                    track,
                    widget.returnRequestedTracks,
                  );
              final allowedByStatus =
                  widget.selectedStatus == null ||
                  widget.selectedStatus == track.status;
              final isSelected = widget.isTrackSelected(track.code);

              final canAskQuestion =
                  track.status == 'В ожидании' || track.status == 'На складе';
              final canRequestReturn =
                  track.status == 'На складе' &&
                  track.statusCode == 'in_warehouse' &&
                  !_isReturnRequested(track, widget.returnRequestedTracks);
              final availableFillInfo =
                  track.status == 'В ожидании' ||
                  track.status == 'На складе' ||
                  track.status == 'На сборке' ||
                  track.status == 'Отправлен';
              final activePhoto = track.activePhotoRequest;
              final visibleQuestions = track.questions
                  .where((q) => q.status != 'cancelled')
                  .toList();
              final hasActiveTransferRequest = visibleQuestions.any(
                (q) =>
                    q.questionType == _clientCodeTransferQuestionType &&
                    q.isActive,
              );
              final canTransferClientCode =
                  widget.assembly == null &&
                  track.assembly == null &&
                  !hasActiveTransferRequest &&
                  (track.statusCode == 'pending' ||
                      track.statusCode == 'in_warehouse');
              final isPhotoRequested =
                  activePhoto != null ||
                  widget.requestedPhotoReports.contains(track.code);
              // Запросить можно только если трек в статусе «В ожидании» и ещё не запрошен
              final canRequestPhoto = track.isPending && !isPhotoRequested;
              final commentText =
                  widget.overrideComments[track.code] ?? track.comment;
              final pendingLocalQuestion =
                  (widget.askedQuestions[track.code] ?? '').trim();
              final hasQuestion =
                  visibleQuestions.isNotEmpty ||
                  pendingLocalQuestion.isNotEmpty;
              // Используем productInfo из API или локальной карты
              final apiProductInfo = track.productInfo;
              final localProductInfo = widget.productInfos[track.code];
              // Объединяем данные: приоритет у API, затем локальные данные
              final productInfoName =
                  apiProductInfo?.name ?? localProductInfo?.name ?? '';
              final productInfoQuantity =
                  apiProductInfo?.quantity ?? localProductInfo?.quantity;
              // Локальные изображения (после загрузки, до обновления страницы)
              // После обновления страницы — используем imageUrl из API как fallback
              final productInfoImages =
                  (localProductInfo?.images.isNotEmpty == true)
                  ? localProductInfo!.images
                  : (apiProductInfo?.imageUrl?.isNotEmpty == true
                        ? [apiProductInfo!.imageUrl!]
                        : <String>[]);
              final hasProductInfo =
                  productInfoName.isNotEmpty ||
                  productInfoQuantity != null ||
                  productInfoImages.isNotEmpty;

              final List<Widget> infoSections = [];
              final commentValue = (commentText ?? '').trim();
              if (commentValue.isNotEmpty) {
                infoSections.add(
                  _CollapsibleNote(
                    text: commentValue,
                    onEdit: () => widget.onEditComment(track),
                  ),
                );
              }

              if (hasQuestion) {
                // Показываем все видимые вопросы (из API)
                for (var i = 0; i < visibleQuestions.length; i++) {
                  final q = visibleQuestions[i];
                  final statusColor = q.hasResponse
                      ? Colors.green
                      : q.status == 'cancelled'
                      ? Colors.red
                      : Colors.orange;
                  infoSections.add(
                    _CollapsibleQuestion(
                      title: visibleQuestions.length > 1
                          ? 'Вопрос ${i + 1}'
                          : 'Вопрос',
                      statusLabel: q.statusLabel,
                      statusColor: statusColor,
                      question: q.question,
                      answer: q.hasAnswer ? q.answer : null,
                      answerPhotoUrls: q.answerPhotoUrls,
                      trackCode: track.code,
                      createdAt: df.format(q.createdAt),
                      answeredAt: q.answeredAt != null
                          ? df.format(q.answeredAt!)
                          : null,
                      canCancel: q.isActive,
                      onCancel: () => widget.onCancelQuestion(track),
                    ),
                  );
                }
                // Показываем локально добавленный вопрос (ещё не сохранён в API)
                if (pendingLocalQuestion.isNotEmpty &&
                    visibleQuestions.isEmpty) {
                  infoSections.add(
                    _CollapsibleQuestion(
                      title: tr(
                        context,
                        ru: 'Вопрос',
                        en: 'Question',
                        be: 'Пытанне',
                        zh: '问 问 问题',
                      ),
                      statusLabel: widget.questionStatus[track.code] ?? 'Новый',
                      statusColor: Colors.orange,
                      question: pendingLocalQuestion,
                      answer: null,
                      answerPhotoUrls: const [],
                      trackCode: track.code,
                      createdAt: df.format(DateTime.now()),
                      answeredAt: null,
                      canCancel: true,
                      onCancel: () => widget.onCancelQuestion(track),
                    ),
                  );
                }
              }

              return Column(
                children: [
                  if (index > 0)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      color: Color(0x11000000),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (canSelect && allowedByStatus) ...[
                              Transform.translate(
                                offset: const Offset(-5, 0),
                                child: Checkbox(
                                  value: isSelected,
                                  onChanged: (_) => widget.onToggle(track),
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              const SizedBox(width: 2),
                            ],
                            Expanded(
                              child: GestureDetector(
                                onTap: () => _showTrackDetailSheet(
                                  context,
                                  track: track,
                                  embeddedInAssembly: widget.assembly != null,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Text(
                                    track.code,
                                    style: const TextStyle(
                                      fontFamily: 'Gilroy',
                                      fontSize: 16,
                                      height: 24 / 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                  ),
                                ),
                              ),
                            ),
                            if (track.status != 'На сборке')
                              GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () =>
                                    _showTrackStatusTimeline(context, track),
                                child: StatusPill(
                                  text: localizedStatusName(
                                    context,
                                    track.status,
                                  ),
                                  color: parseHexColor(track.statusColor),
                                  truncate: false,
                                  textStyle: const TextStyle(
                                    fontFamily: 'Gilroy',
                                    fontFamilyFallback: webCjkFallback,
                                    fontSize: 14,
                                    height: 16 / 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          df.format(track.date),
                          style: TextStyle(
                            color: context.appForeground(Colors.black54),
                          ),
                        ),
                        if (hasProductInfo) ...[
                          const SizedBox(height: 8),
                          _ProductInfoInline(
                            name: productInfoName,
                            quantity: productInfoQuantity,
                            priceCny:
                                apiProductInfo?.priceCny ??
                                localProductInfo?.priceCny,
                            imageUrls: productInfoImages,
                            trackCode: track.code,
                            onEdit: () => widget.onEditProduct(context, track),
                          ),
                        ],
                        if (track.spItems.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _TrackSpItemsBlock(items: track.spItems),
                        ],
                        if (infoSections.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _TrackInfoSectionsSurface(children: infoSections),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          key: index == 0 ? widget.tutorialActionsKey : null,
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (canRequestPhoto)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'Фотоотчёт',
                                  en: 'Photo report',
                                  be: 'Фотазвіт',
                                  zh: '照片报告',
                                ),
                                icon: Icons.photo_camera_outlined,
                                onPressed: () => widget.onPhotoRequest(track),
                              ),
                            if (canAskQuestion && !hasQuestion)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'Вопрос',
                                  en: 'Question',
                                  be: 'Пытанне',
                                  zh: '问 问 问题',
                                ),
                                icon: Icons.help_outline_rounded,
                                onPressed: () => widget.onAskQuestion(track),
                              ),
                            if (canTransferClientCode)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'Перенести',
                                  en: 'Move',
                                  be: 'Перанесці',
                                  zh: '移动',
                                ),
                                icon: Icons.swap_horiz_rounded,
                                onPressed: () =>
                                    widget.onTransferClientCode(track),
                              ),
                            if (commentValue.isEmpty)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'Заметка',
                                  en: 'Note',
                                  be: 'Нататка',
                                  zh: '注 注 注 注注注',
                                ),
                                icon: Icons.edit_note_rounded,
                                onPressed: () => widget.onEditComment(track),
                              ),
                            if (availableFillInfo && !hasProductInfo)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'О товаре',
                                  en: 'The commodity',
                                  be: 'Пра тавар',
                                  zh: '初级商品',
                                ),
                                icon: Icons.inventory_2_outlined,
                                onPressed: () =>
                                    widget.onEditProduct(context, track),
                              ),
                            if (canRequestReturn)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'Возврат',
                                  en: 'Return',
                                  be: 'Вяртанне',
                                  zh: '返回',
                                ),
                                icon: Icons.assignment_return_outlined,
                                onPressed: () => widget.onReturnRequest(track),
                              ),
                            if (track.isPending)
                              _ActionChipButton(
                                label: tr(
                                  context,
                                  ru: 'Удалить',
                                  en: 'Delete',
                                  be: 'Выдаліць',
                                  zh: '删除',
                                ),
                                icon: Icons.delete_outline_rounded,
                                isDestructive: true,
                                onPressed: () => widget.onDeleteTrack(track),
                              ),
                          ],
                        ),
                        if (widget.assembly == null &&
                            canShowTrackWarehouseDelivery(track)) ...[
                          const SizedBox(height: 10),
                          TrackWarehouseDeliveryButton(
                            onPressed: () => widget.onWarehouseDelivery(track),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            }),
        ],
      ),
    );
  }

  bool _canEditTrackProduct(TrackItem track, {required bool embedded}) =>
      embedded ||
      track.status == 'В ожидании' ||
      track.status == 'На складе' ||
      track.status == 'На сборке' ||
      track.status == 'Отправлен';

  Widget _buildTrackCard(
    BuildContext context,
    TrackItem track, {
    bool embeddedInAssembly = false,
  }) {
    final canSelect =
        track.status == 'На складе' &&
        _canSelectTrackForAssembly(track, widget.returnRequestedTracks);
    final allowedByStatus =
        widget.selectedStatus == null || widget.selectedStatus == track.status;
    final canShowCheckbox =
        widget.allowSelection &&
        !embeddedInAssembly &&
        canSelect &&
        allowedByStatus;
    final isSelected = widget.isTrackSelected(track.code);

    final canRequestReturn =
        track.status == 'На складе' &&
        track.statusCode == 'in_warehouse' &&
        !_isReturnRequested(track, widget.returnRequestedTracks);

    final activePhoto = track.activePhotoRequest;
    final visibleQuestions = track.questions
        .where((q) => q.status != 'cancelled')
        .toList();
    final hasActiveTransferRequest = visibleQuestions.any(
      (q) => q.questionType == _clientCodeTransferQuestionType && q.isActive,
    );
    final canTransferClientCode =
        !embeddedInAssembly &&
        track.assembly == null &&
        !hasActiveTransferRequest &&
        (track.statusCode == 'pending' || track.statusCode == 'in_warehouse');
    final commentText = widget.overrideComments[track.code] ?? track.comment;
    final commentValue = (commentText ?? '').trim();
    final pendingLocalQuestion = (widget.askedQuestions[track.code] ?? '')
        .trim();

    final photoStatusLabel = activePhoto?.statusLabel ?? 'Новый';

    final apiProductInfo = track.productInfo;
    final localProductInfo = widget.productInfos[track.code];
    final productInfoName =
        apiProductInfo?.name ?? localProductInfo?.name ?? '';
    final productInfoQuantity =
        apiProductInfo?.quantity ?? localProductInfo?.quantity;
    final productInfoImages = (localProductInfo?.images.isNotEmpty == true)
        ? localProductInfo!.images
        : (apiProductInfo?.imageUrl?.isNotEmpty == true
              ? [apiProductInfo!.imageUrl!]
              : <String>[]);
    final hasProductInfo =
        productInfoName.isNotEmpty ||
        productInfoQuantity != null ||
        productInfoImages.isNotEmpty;

    final activeQuestion = visibleQuestions.firstOrNull;
    final questionDone =
        activeQuestion?.hasResponse == true ||
        activeQuestion?.status == 'completed';
    final questionPending = activeQuestion != null && !questionDone;
    final photoDone =
        activePhoto?.status == 'completed' ||
        activePhoto?.mediaUrls.isNotEmpty == true ||
        track.photoReportUrls.isNotEmpty;
    final photoPending = activePhoto != null && !photoDone;
    final returnRequested = _isReturnRequested(
      track,
      widget.returnRequestedTracks,
    );
    final statusColor =
        parseHexColor(track.statusColor) ?? context.brandPrimary;
    final indicatorMuted = context.appSecondaryInk;
    final successColor = const Color(0xFF168A5B);
    final warningColor = const Color(0xFFD97706);
    String? target(String id) =>
        !embeddedInAssembly && widget.trainingTargets.contains(id) ? id : null;
    final indicators = <ClientTrackIndicator>[
      ClientTrackIndicator(
        icon: hasProductInfo
            ? Icons.inventory_2_rounded
            : Icons.inventory_2_outlined,
        trainingTargetId: target('track.product'),
        title: tr(context, ru: 'Товар', en: 'Item', be: 'Тавар', zh: '商品'),
        value: hasProductInfo ? 'Заполнено' : 'Не заполнено',
        label: hasProductInfo ? 'Товар заполнен' : 'Товар не заполнен',
        color: hasProductInfo ? successColor : warningColor,
        tabIndex: 0,
        onTap: _canEditTrackProduct(track, embedded: embeddedInAssembly)
            ? () {
                if (track.allProductInfos.length > 1) {
                  _showTrackDetailSheet(
                    context,
                    track: track,
                    embeddedInAssembly: embeddedInAssembly,
                    initialTab: 0,
                  );
                } else {
                  widget.onEditProduct(context, track);
                }
              }
            : null,
      ),
      ClientTrackIndicator(
        icon: photoDone
            ? Icons.photo_library_rounded
            : Icons.photo_library_outlined,
        photoState: photoDone
            ? ClientTrackPhotoState.ready
            : photoPending
            ? ClientTrackPhotoState.requested
            : null,
        trainingTargetId: target('track.photos'),
        title: tr(context, ru: 'Фото', en: 'Photo', be: 'Фота', zh: '相片'),
        value: photoDone
            ? 'Готово'
            : photoPending
            ? photoStatusLabel
            : 'Нет',
        label: photoDone
            ? 'Фотоотчёт готов'
            : photoPending
            ? photoStatusLabel
            : 'Фотоотчёта нет',
        color: photoDone
            ? successColor
            : photoPending
            ? warningColor
            : indicatorMuted,
        tabIndex: 2,
      ),
      ClientTrackIndicator(
        trainingTargetId: target('track.question'),
        icon: questionDone
            ? Icons.mark_chat_read_rounded
            : Icons.help_outline_rounded,
        title: tr(
          context,
          ru: 'Вопросы',
          en: 'Questions',
          be: 'Пытанні',
          zh: '问 问 提问 问 问题',
        ),
        value: visibleQuestions.isEmpty && pendingLocalQuestion.isEmpty
            ? 'Нет'
            : questionDone
            ? 'Есть ответ'
            : 'Ждёт ответа',
        label: visibleQuestions.isEmpty && pendingLocalQuestion.isEmpty
            ? 'Вопросов нет'
            : questionDone
            ? '${visibleQuestions.length} · есть ответ'
            : '${visibleQuestions.length + (pendingLocalQuestion.isEmpty ? 0 : 1)} · ждёт ответа',
        color: questionDone
            ? successColor
            : questionPending || pendingLocalQuestion.isNotEmpty
            ? warningColor
            : indicatorMuted,
        tabIndex: 3,
      ),
      if (returnRequested)
        ClientTrackIndicator(
          icon: Icons.assignment_return_rounded,
          title: tr(
            context,
            ru: 'Возврат',
            en: 'Return',
            be: 'Вяртанне',
            zh: '返回',
          ),
          value: 'Оформлен',
          label: tr(
            context,
            ru: 'Возврат оформлен',
            en: 'Returns processed',
            be: 'Зварот аформлены',
            zh: '处理的回返',
          ),
          color: warningColor,
          tabIndex: 4,
        ),
    ];

    final quickActions = <ClientTrackQuickAction>[
      if (canTransferClientCode)
        ClientTrackQuickAction(
          icon: Icons.swap_horiz_rounded,
          trainingTargetId: target('track.transfer'),
          label: tr(
            context,
            ru: 'Перенести',
            en: 'Move',
            be: 'Перанесці',
            zh: '移动',
          ),
          onTap: () => widget.onTransferClientCode(track),
        ),
      ClientTrackQuickAction(
        icon: commentValue.isEmpty
            ? Icons.edit_note_rounded
            : Icons.sticky_note_2_outlined,
        label: tr(
          context,
          ru: 'Заметка',
          en: 'Note',
          be: 'Нататка',
          zh: '注 注 注 注注注',
        ),
        onTap: () => widget.onEditComment(track),
      ),
      if (!embeddedInAssembly && canRequestReturn)
        ClientTrackQuickAction(
          icon: Icons.assignment_return_outlined,
          trainingTargetId: target('track.return'),
          label: tr(
            context,
            ru: 'Возврат',
            en: 'Return',
            be: 'Вяртанне',
            zh: '返回',
          ),
          onTap: () => widget.onReturnRequest(track),
        ),
      if (track.isPending && !embeddedInAssembly)
        ClientTrackQuickAction(
          icon: Icons.delete_outline_rounded,
          label: tr(
            context,
            ru: 'Удалить',
            en: 'Delete',
            be: 'Выдаліць',
            zh: '删除',
          ),
          onTap: () => widget.onDeleteTrack(track),
          destructive: true,
        ),
    ];

    return ClientTrackCompactCard(
      cargoStyle: widget.allowSelection && !embeddedInAssembly,
      onOpenStatus: () => _showTrackStatusTimeline(context, track),
      trainingOpenId: target('track.open'),
      trainingStatusId: target('track.status'),
      trainingSelectionId: target('tracks.selection'),
      trackNumber: track.code,
      status: localizedStatusName(context, track.status),
      statusCode: track.statusCode,
      statusColor: widget.allowSelection && !embeddedInAssembly
          ? CargoDesign(
              context,
            ).statusInk(track.statusCode, fallback: statusColor)
          : statusColor,
      productName: productInfoName,
      productComplete: hasProductInfo,
      selectable: canShowCheckbox,
      selected: isSelected,
      onToggleSelection: canShowCheckbox ? () => widget.onToggle(track) : null,
      onCopyTrack: () => _copyTrackCode(context, track.code),
      showCopyAction: false,
      onOpenDetails: (tab) => _showTrackDetailSheet(
        context,
        track: track,
        embeddedInAssembly: embeddedInAssembly,
        initialTab: tab,
      ),
      indicators: indicators,
      actions: quickActions,
    );
  }

  Widget _buildAssemblyCard(BuildContext context) {
    final assembly = widget.assembly!;
    final statusColor = parseHexColor(assembly.statusColor);
    return _AssemblyCompactCard(
      trainingTargets: widget.trainingTargets,
      number: assembly.number,
      name: assembly.name,
      statusCode: assembly.status,
      status: assembly.statusName?.isNotEmpty == true
          ? localizedStatusName(context, assembly.statusName!)
          : assembly.status,
      statusColor: widget.allowSelection
          ? CargoDesign(
              context,
            ).statusInk(assembly.status, fallback: statusColor)
          : statusColor,
      trackCount: assembly.trackCount ?? widget.tracks.length,
      boxCount: assembly.boxes.length,
      hasDelivery: assembly.deliveryMethod != null,
      cargoStyle: widget.allowSelection,
      deliveryLabel: switch (assembly.deliveryMethod) {
        'self_pickup' => tr(context, ru: 'Самовывоз', zh: '自提'),
        'transport_company' => tr(
          context,
          ru: 'Транспортная компания',
          zh: '物流公司',
        ),
        _ => '',
      },
      onOpenStatus: () => _showAssemblyStatusTimeline(context, assembly),
      canEditDelivery: assembly.canEditDelivery,
      onOpen: (tab) =>
          _showAssemblyDetailSheet(context, assembly, initialTab: tab),
      onDelivery: () => widget.onSelectDelivery(assembly),
    );
  }

  // Keep the active tab and in-progress edits when status lookups resolve.
  Widget? _inlineDetails;

  Future<void> _showAssemblyDetailSheet(
    BuildContext context,
    TrackAssembly assembly, {
    int initialTab = 0,
  }) {
    final sheet = _assemblyDetailSheet(assembly, initialTab: initialTab);
    return _showClientTrackSheet<void>(
      context: context,
      routes: widget.routes,
      builder: (_) => sheet,
    );
  }

  Widget _assemblyDetailSheet(TrackAssembly assembly, {int initialTab = 0}) {
    var selectedTab = initialTab.clamp(0, 4);
    final trackSearch = widget.assemblyTrackSearch;
    final tracks = widget.tracks;
    final products = widget.productInfos;
    final createdAt = _assemblyCreatedAt();
    final updatedAt = _assemblyUpdatedAt();
    final dateFormat = DateFormat('dd.MM.yyyy', 'ru');
    var isConfirmingReceipt = false;
    final saveDelivery = widget.onSaveDelivery;
    var savedDeliveryMethod = assembly.deliveryMethod;
    var savedDelivery = _savedDelivery(assembly);

    return Builder(
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          // This root modal can outlive the card that opened it.
          final context = sheetContext;
          final design = CargoDesign(context);
          Widget carrierTracking() => ClientCarrierTrackingPanel(
            target: (assemblyId: assembly.id, invoiceId: null),
            boxes: assembly.boxes,
            margin: const EdgeInsets.only(bottom: 12),
          );
          Widget mainTab() => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TrainingTarget(
                id: 'assembly.status.details',
                child: _TrackDetailOverview(
                  assembly: true,
                  statusCode: assembly.status,
                  status: assembly.statusName?.isNotEmpty == true
                      ? localizedStatusName(context, assembly.statusName!)
                      : assembly.status,
                  statusColor: CargoDesign(context).statusInk(
                    assembly.status,
                    fallback: parseHexColor(assembly.statusColor),
                  ),
                  added: createdAt == null ? '—' : dateFormat.format(createdAt),
                  updated: updatedAt == null
                      ? '—'
                      : dateFormat.format(updatedAt),
                  onHistory: () =>
                      _showAssemblyStatusTimeline(context, assembly),
                ),
              ),
              const SizedBox(height: 12),
              carrierTracking(),
              _buildAssemblyPackingBlock(context, assembly),
            ],
          );

          Widget deliveryTab() => _AssemblyDeliveryEditor(
            assembly: assembly,
            deliveryMethod: savedDeliveryMethod,
            details: savedDelivery,
            onSave: (method, details) async {
              final result = await saveDelivery(
                sheetContext,
                assembly,
                deliveryMethod: method,
                previousDeclaredValueKopeks:
                    savedDeliveryMethod == 'transport_company'
                    ? savedDelivery.declaredValueKopeks
                    : null,
                details: details,
              );
              if (result == AssemblyDeliveryUpdateResult.saved &&
                  sheetContext.mounted) {
                setSheetState(() {
                  savedDeliveryMethod = method;
                  savedDelivery = details;
                });
              }
              return result;
            },
          );

          Widget boxesTab() => assembly.boxes.isEmpty
              ? _TrackDetailEmptyState(
                  icon: Icons.inventory_2_outlined,
                  text: tr(
                    context,
                    ru: 'Места сборки ещё не добавлены',
                    en: 'Shipment locations not yet added',
                    be: 'Месцы зборкі яшчэ не дададзеныя',
                    zh: '尚未增加的装运地点',
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < assembly.boxes.length; i++) ...[
                      if (i > 0) const SizedBox(height: 14),
                      _buildAssemblyBoxRow(
                        context,
                        assembly,
                        assembly.boxes[i],
                        i,
                      ),
                    ],
                  ],
                );

          Widget tracksTab() => tracks.isEmpty
              ? _TrackDetailEmptyState(
                  icon: Icons.local_shipping_outlined,
                  text: (assembly.trackCount ?? 0) > 0
                      ? tr(
                          sheetContext,
                          ru: 'Не удалось загрузить трек-номера сборки',
                          zh: '无法加载集运包裹的运单号',
                        )
                      : tr(
                          sheetContext,
                          ru: 'В сборке пока нет трек-номеров',
                          zh: '集运包裹暂时没有运单号',
                        ),
                )
              : _AssemblyTracksTab(
                  tracks: tracks,
                  products: products,
                  search: trackSearch,
                  onOpen: (track) => _showTrackDetailSheet(
                    context,
                    track: track,
                    embeddedInAssembly: true,
                  ),
                );

          final child = switch (selectedTab) {
            2 => deliveryTab(),
            3 => boxesTab(),
            4 => tracksTab(),
            _ => mainTab(),
          };

          return _TrackSheetSurface(
            icon: Icons.inventory_2_rounded,
            title: assembly.number,
            subtitle: '',
            childScrolls: selectedTab == 4 && tracks.isNotEmpty,
            sectionGap: 12,
            animateHeight: true,
            contentPadding: EdgeInsets.fromLTRB(
              16,
              0,
              16,
              selectedTab == 0 && assembly.canConfirmReceipt ? 0 : 22,
            ),
            footerBottom: 22,
            header: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 42),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  assembly.number,
                  style: design.text(25, FontWeight.w800, lineHeight: 30),
                ),
              ),
            ),
            pinnedChild: _AssemblyDetailTabs(
              selectedIndex: selectedTab,
              onSelected: (value) => setSheetState(() => selectedTab = value),
            ),
            footer: selectedTab == 0 && assembly.canConfirmReceipt
                ? _TrackSheetPrimaryButton(
                    label: isConfirmingReceipt
                        ? tr(context, ru: 'Подтверждаем…', zh: '确认中…')
                        : tr(context, ru: 'Подтвердить получение', zh: '确认收货'),
                    icon: Icons.inventory_2_outlined,
                    showIcon: false,
                    onTap: isConfirmingReceipt
                        ? null
                        : () async {
                            setSheetState(() => isConfirmingReceipt = true);
                            final success = await widget
                                .onConfirmAssemblyReceipt(assembly);
                            if (!sheetContext.mounted) return;
                            if (success) {
                              Navigator.of(sheetContext).pop();
                              return;
                            }
                            setSheetState(() => isConfirmingReceipt = false);
                          },
                  )
                : null,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              layoutBuilder: (current, _) => current ?? const SizedBox.shrink(),
              child: KeyedSubtree(key: ValueKey(selectedTab), child: child),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAssemblyPackingBlock(
    BuildContext context,
    TrackAssembly assembly,
  ) {
    final goodsDescription = assembly.goodsDescription?.trim() ?? '';
    final facts = [
      (
        tr(context, ru: 'Название', zh: '名称'),
        assembly.name?.trim().isNotEmpty == true ? assembly.name!.trim() : '—',
      ),
      (tr(context, ru: 'Тариф', zh: '运价'), assembly.tariffName ?? '—'),
      if (assembly.arrivalMarket case final name? when name.trim().isNotEmpty)
        (
          _arrivalLabel(context),
          isZh(context) && assembly.arrivalMarketZh?.trim().isNotEmpty == true
              ? assembly.arrivalMarketZh!.trim()
              : name.trim(),
        ),
      if (assembly.packagingTypes.isNotEmpty)
        (
          tr(context, ru: 'Упаковка', zh: '包装'),
          assembly.packagingTypes.join(', '),
        ),
      if (assembly.hasFragileGoods)
        (
          tr(context, ru: 'Хрупкий груз', zh: '易碎货物'),
          tr(context, ru: 'Да', zh: '是'),
        ),
      if (assembly.placePreference != 'unspecified')
        (
          tr(context, ru: 'Места', zh: '件数'),
          assembly.placePreference == 'single_if_possible'
              ? tr(context, ru: 'По возможности 1 место', zh: '尽量合为1件')
              : tr(context, ru: 'Можно разделить', zh: '允许分件'),
        ),
    ];
    return _CargoPanel(
      inset: true,
      children: [
        for (var i = 0; i < facts.length; i++) ...[
          if (i > 0) const _CargoDivider(),
          _CargoFactRow(facts[i].$1, facts[i].$2),
        ],
        if (goodsDescription.isNotEmpty) ...[
          const _CargoDivider(),
          _CargoModalRow(
            height: 58,
            title: tr(context, ru: 'Информация о товарах', zh: '商品信息'),
            description: goodsDescription,
            leading: const CargoIcon('trackDetailNote', width: 34, height: 34),
          ),
        ],
      ],
    );
  }

  Widget _buildAssemblyBoxRow(
    BuildContext context,
    TrackAssembly assembly,
    Box box,
    int index,
  ) {
    final design = CargoDesign(context);
    final photos = box.photos
        .map((photo) => photo.url)
        .where((url) => url.trim().isNotEmpty);
    final thumbnail = photos.firstOrNull;
    final dimensions = [
      box.height,
      box.width,
      box.length,
    ].map((value) => value.toStringAsFixed(0)).join(' × ');
    final weight = _formatDecimal(box.weight);
    final volume = box.volume.toStringAsFixed(4);
    final order = box.orderNumber?.trim();
    Widget metric(String label, String value) => Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            Text(
              label,
              style: design.text(
                12,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 16,
              ),
            ),
            Text(
              value,
              style: design.text(14, FontWeight.w800, lineHeight: 18),
            ),
          ],
        ),
      ),
    );
    return _CargoPanel(
      inset: true,
      children: [
        _CargoModalRow(
          title: tr(
            context,
            ru: 'Место ${index + 1}',
            en: 'Place ${index + 1}',
            be: 'Месца ${index + 1}',
            zh: '第 ${index + 1} 件',
          ),
          height: 53,
          trailing: order == null || order.isEmpty
              ? null
              : Flexible(
                  child: Text(
                    order,
                    textAlign: TextAlign.end,
                    style: design.text(
                      13,
                      FontWeight.w700,
                      color: design.secondary,
                    ),
                  ),
                ),
        ),
        CargoPerforation(background: design.surface, height: 10, lineInset: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Row(
            children: [
              metric(
                tr(context, ru: 'Вес', zh: '重量'),
                tr(
                  context,
                  ru: '$weight кг',
                  be: '$weight кг',
                  en: '$weight kg',
                  zh: '$weight 公斤',
                ),
              ),
              SizedBox(
                width: 1,
                height: 30,
                child: ColoredBox(color: design.border),
              ),
              metric(
                tr(context, ru: 'Габариты', zh: '尺寸'),
                tr(
                  context,
                  ru: '$dimensions см',
                  be: '$dimensions см',
                  en: '$dimensions cm',
                  zh: '$dimensions 厘米',
                ),
              ),
            ],
          ),
        ),
        const _CargoDivider(),
        _CargoFactRow(
          tr(context, ru: 'Объём', zh: '体积'),
          tr(
            context,
            ru: '${volume.replaceAll(".", ",")} куб. м',
            be: '${volume.replaceAll(".", ",")} куб. м',
            en: '${volume.replaceAll(".", ",")} cubic metres',
            zh: '$volume 立方米',
          ),
        ),
        if (thumbnail == null)
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 0, 11, 10),
            child: Text(
              tr(context, ru: 'Фото места пока нет', zh: '暂无货件照片'),
              style: design.text(
                13,
                FontWeight.w600,
                color: design.secondary,
                lineHeight: 17,
              ),
            ),
          )
        else
          _CargoModalRow(
            title: tr(context, ru: 'Фото места', zh: '货件照片'),
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: SizedBox.square(
                dimension: 46,
                child: _cargoPreview(context, thumbnail),
              ),
            ),
            trailing: Icon(
              Icons.chevron_right_rounded,
              color: design.ink,
              size: 18,
            ),
            onTap: () => _openAssemblyMediaViewer(
              context,
              photos.toList(growable: false),
            ),
          ),
        if (box.tariffName != null &&
            box.tariffName != assembly.tariffName) ...[
          const _CargoDivider(),
          _CargoFactRow(tr(context, ru: 'Тариф', zh: '运价'), box.tariffName!),
        ],
        if (box.packagingUsages.isNotEmpty ||
            box.packagingTypes.isNotEmpty) ...[
          const _CargoDivider(),
          _CargoFactRow(
            tr(context, ru: 'Упаковка', zh: '包装'),
            _boxPackagingForDesign(box, assembly),
          ),
        ],
      ],
    );
  }

  String _boxPackagingForDesign(Box box, TrackAssembly assembly) {
    if (box.packagingUsages.isNotEmpty) {
      return box.packagingUsages.map((usage) => usage.displayValue).join(', ');
    }
    final values = box.packagingTypes.isNotEmpty
        ? box.packagingTypes
        : assembly.packagingTypes;
    return values.isEmpty ? '—' : values.join(', ');
  }

  DateTime? _assemblyCreatedAt() {
    DateTime? result;
    for (final track in widget.tracks) {
      final value = track.createdAt;
      if (result == null || value.isBefore(result)) result = value;
    }
    return result ?? widget.assembly?.createdAt;
  }

  DateTime? _assemblyUpdatedAt() {
    DateTime? result;
    for (final track in widget.tracks) {
      final value = track.updatedAt;
      if (result == null || value.isAfter(result)) result = value;
    }
    return result ?? widget.assembly?.updatedAt;
  }

  void _openAssemblyMediaViewer(
    BuildContext context,
    List<String> mediaUrls, {
    int initialIndex = 0,
  }) {
    if (mediaUrls.isEmpty) return;
    final safeInitialIndex = initialIndex
        .clamp(0, mediaUrls.length - 1)
        .toInt();
    final photos = mediaUrls
        .map((url) => PhotoItem(url: url, date: DateTime.now()))
        .toList();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PhotoViewerScreen(
          item: photos[safeInitialIndex],
          allPhotos: photos,
          initialIndex: safeInitialIndex,
        ),
      ),
    );
  }

  Future<void> _showTrackDetailSheet(
    BuildContext context, {
    required TrackItem track,
    required bool embeddedInAssembly,
    int initialTab = 0,
    bool fullScreen = false,
  }) async {
    final dateFormat = DateFormat('dd.MM.yyyy', 'ru');
    final showWarehouseDeliveryTab = canShowTrackWarehouseDelivery(track);
    var selectedTab = initialTab.clamp(0, 4);
    if (!showWarehouseDeliveryTab && selectedTab == 1) selectedTab = 0;
    Future<TrackReturnInfo?>? returnFuture;

    final activePhoto = track.activePhotoRequest;
    final photoMediaUrls = _collectPhotoMediaUrls(track, activePhoto);
    final photoCreated =
        activePhoto?.createdAt ?? widget.photoRequestCreatedAt[track.code];
    final photoUpdated =
        activePhoto?.completedAt ?? widget.photoRequestUpdatedAt[track.code];
    final photoStatus = activePhoto == null && photoMediaUrls.isNotEmpty
        ? 'Выполнен'
        : activePhoto?.statusLabel ?? 'Не запрошен';
    final photoNote = activePhoto?.wishes?.trim().isNotEmpty == true
        ? activePhoto!.wishes!.trim()
        : widget.photoRequestNotes[track.code]?.trim() ?? '';
    final isPhotoRequested =
        activePhoto != null ||
        widget.requestedPhotoReports.contains(track.code) ||
        photoMediaUrls.isNotEmpty;
    final canRequestPhoto = track.isPending && !isPhotoRequested;
    final canEditPhoto =
        activePhoto?.canChange == true &&
        (track.isPending || activePhoto?.reportType == 'custom');

    final localProduct = widget.productInfos[track.code];
    var productTrack = track.allProductInfos.isEmpty && localProduct != null
        ? track.withProducts([localProduct.toProduct()])
        : track;
    final canEditProductInfo = _canEditTrackProduct(
      track,
      embedded: embeddedInAssembly,
    );
    final routes = widget.routes;
    final editProduct = widget.onEditProduct;

    final visibleQuestions = track.questions
        .where((question) => question.status != 'cancelled')
        .toList(growable: false);
    var pendingLocalQuestion = (widget.askedQuestions[track.code] ?? '').trim();
    final canAskQuestion =
        track.status == 'В ожидании' || track.status == 'На складе';
    final hasActiveTransferRequest = visibleQuestions.any(
      (question) =>
          question.questionType == _clientCodeTransferQuestionType &&
          question.isActive,
    );
    final canTransferClientCode =
        !embeddedInAssembly &&
        track.assembly == null &&
        !hasActiveTransferRequest &&
        (track.statusCode == 'pending' || track.statusCode == 'in_warehouse');
    var canRequestReturn =
        !embeddedInAssembly &&
        track.id != null &&
        track.status == 'На складе' &&
        track.statusCode == 'in_warehouse' &&
        !_isReturnRequested(track, widget.returnRequestedTracks);
    var comment = (widget.overrideComments[track.code] ?? track.comment ?? '')
        .trim();
    final commentController = TextEditingController(text: comment);
    var isEditingComment = false;
    var isSavingComment = false;
    final returnCodeController = TextEditingController();
    var isEditingReturn = false;
    var isSavingReturn = false;
    var isConfirmingReturn = false;
    var isCreatingQuestion = false;
    var isSavingQuestion = false;

    void closeAndRun(BuildContext sheetContext, VoidCallback callback) {
      Navigator.of(sheetContext).pop();
      WidgetsBinding.instance.addPostFrameCallback((_) => callback());
    }

    if (widget.trackUsage) {
      AnalyticsService.logTrackDetailsOpened(inAssembly: embeddedInAssembly);
    }
    final present = fullScreen ? _showFullTrackPage : showCargoTrackSheet<void>;
    await present(
      context: context,
      builder: _bindTrackDetails(routes, (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            // All tabs and their callbacks belong to the modal, not the card.
            final context = sheetContext;
            Widget buildMainTab() {
              final design = CargoDesign(context);
              final products = productTrack.allProductInfos;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  _TrackDetailOverview(
                    status: localizedStatusName(context, track.status),
                    statusCode: track.statusCode,
                    statusColor: design.statusInk(
                      track.statusCode,
                      fallback: parseHexColor(track.statusColor),
                    ),
                    added: dateFormat.format(track.createdAt),
                    updated: dateFormat.format(track.updatedAt),
                    onHistory: () => _showTrackStatusTimeline(context, track),
                  ),
                  _CargoPanel(
                    children: [
                      for (var i = 0; i == 0 || i < products.length; i++) ...[
                        _CargoProductRow(
                          product: products.elementAtOrNull(i),
                          index: i,
                          count: products.length,
                          onPreview: (url) =>
                              _openMediaViewer(context, [url], track),
                          onEdit: !canEditProductInfo
                              ? null
                              : () async {
                                  final saved = await editProduct(
                                    sheetContext,
                                    productTrack,
                                    productIndex: i,
                                  );
                                  if (!sheetContext.mounted || saved == null) {
                                    return;
                                  }
                                  setSheetState(() => productTrack = saved);
                                },
                        ),
                        const _CargoDivider(),
                      ],
                      if (isEditingComment)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              AppGradientInputFrame(
                                child: TextField(
                                  controller: commentController,
                                  maxLines: 4,
                                  scrollPadding: const EdgeInsets.only(
                                    bottom: 180,
                                  ),
                                  onTapOutside: (_) => FocusManager
                                      .instance
                                      .primaryFocus
                                      ?.unfocus(),
                                  decoration: InputDecoration(
                                    hintText: tr(
                                      context,
                                      ru: 'Введите комментарий…',
                                      en: 'Enter comment…',
                                      be: 'Увядзіце каментар...',
                                      zh: '输入注释...',
                                    ),
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: _TrackSheetSecondaryButton(
                                      label: tr(
                                        context,
                                        ru: 'Отмена',
                                        en: 'Cancel',
                                        be: 'Скасаваць',
                                        zh: '取消',
                                      ),
                                      onTap: isSavingComment
                                          ? () {}
                                          : () => setSheetState(() {
                                              commentController.text = comment;
                                              isEditingComment = false;
                                            }),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _TrackSheetPrimaryButton(
                                      label: isSavingComment
                                          ? 'Сохраняем…'
                                          : 'Сохранить',
                                      icon: Icons.check_rounded,
                                      onTap: isSavingComment
                                          ? null
                                          : () async {
                                              final value = commentController
                                                  .text
                                                  .trim();
                                              setSheetState(
                                                () => isSavingComment = true,
                                              );
                                              final saved = await widget
                                                  .onSaveComment(track, value);
                                              if (!sheetContext.mounted) return;
                                              setSheetState(() {
                                                isSavingComment = false;
                                                if (saved) {
                                                  comment = value;
                                                  isEditingComment = false;
                                                }
                                              });
                                            },
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        )
                      else
                        _CargoModalRow(
                          height: 58,
                          title: tr(context, ru: 'Заметка', zh: '备注'),
                          description: comment.isEmpty
                              ? tr(
                                  context,
                                  ru: 'Добавить личную заметку',
                                  zh: '添加个人备注',
                                )
                              : comment,
                          leading: const CargoIcon(
                            'trackDetailNote',
                            width: 34,
                            height: 34,
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: design.ink,
                          ),
                          onTap: () =>
                              setSheetState(() => isEditingComment = true),
                        ),
                    ],
                  ),
                  if (canTransferClientCode ||
                      (track.isPending && !embeddedInAssembly))
                    _CargoPanel(
                      children: [
                        if (canTransferClientCode)
                          _CargoModalRow(
                            title: tr(
                              context,
                              ru: 'Перенести на другой код',
                              zh: '转至其他代码',
                            ),
                            leading: CargoIcon(
                              'trackDetailTransfer',
                              width: 20,
                              height: 20,
                              color: design.ink,
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              size: 16,
                              color: design.ink,
                            ),
                            onTap: () => closeAndRun(
                              sheetContext,
                              () => widget.onTransferClientCode(track),
                            ),
                          ),
                        if (canTransferClientCode &&
                            track.isPending &&
                            !embeddedInAssembly)
                          const _CargoDivider(),
                        if (track.isPending && !embeddedInAssembly)
                          _CargoModalRow(
                            danger: true,
                            title: tr(context, ru: 'Удалить трек', zh: '删除运单'),
                            leading: CargoIcon(
                              'trackDetailTrash',
                              width: 20,
                              height: 20,
                              color: design.statusInk('returned'),
                            ),
                            onTap: () => closeAndRun(
                              sheetContext,
                              () => widget.onDeleteTrack(track),
                            ),
                          ),
                      ],
                    ),
                  if (track.spItems.isNotEmpty) ...[
                    _TrackSpItemsBlock(items: track.spItems),
                  ],
                ],
              );
            }

            Widget buildPhotoTab() {
              final design = CargoDesign(sheetContext);
              if (!isPhotoRequested) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    _TrackPhotoNotice(
                      title: canRequestPhoto
                          ? tr(
                              sheetContext,
                              ru: 'Фотоотчёт ещё не запрошен',
                              zh: '尚未申请照片报告',
                            )
                          : tr(
                              sheetContext,
                              ru: 'Фотоотчёт недоступен',
                              zh: '无法申请照片报告',
                            ),
                      description: canRequestPhoto
                          ? tr(
                              sheetContext,
                              ru: 'Склад может сфотографировать посылку по вашему заданию.',
                              zh: '仓库可以按您的要求拍摄包裹。',
                            )
                          : tr(
                              sheetContext,
                              ru: 'Для текущего статуса трека заказать снимки нельзя.',
                              zh: '当前运单状态无法申请拍照。',
                            ),
                    ),
                    if (canRequestPhoto)
                      _TrackSheetPrimaryButton(
                        label: tr(
                          sheetContext,
                          ru: 'Выбрать фотоотчёт',
                          zh: '选择拍照报告',
                        ),
                        icon: Icons.photo_camera_outlined,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          widget.onRequestPhotoInline(track, '');
                        },
                      ),
                  ],
                );
              }
              if (activePhoto == null && photoMediaUrls.isEmpty) {
                return _TrackPhotoNotice(
                  title: tr(sheetContext, ru: 'Запрос отправлен', zh: '申请已提交'),
                  description: tr(
                    sheetContext,
                    ru: 'Снимки появятся здесь, когда склад подготовит фотоотчёт.',
                    zh: '仓库完成拍照后，照片将显示在这里。',
                  ),
                );
              }
              final statusText = switch (activePhoto?.status) {
                'in_progress' ||
                'assigned' => tr(sheetContext, ru: 'В работе', zh: '处理中'),
                'at_warehouse' => tr(sheetContext, ru: 'На складе', zh: '已入库'),
                'new' => tr(sheetContext, ru: 'Новый', zh: '新申请'),
                'completed' => tr(sheetContext, ru: 'Выполнен', zh: '已完成'),
                _ => photoStatus,
              };
              final warehouseComment =
                  activePhoto?.warehouseComment?.trim() ?? '';
              final showRequestDate =
                  photoCreated != null && photoMediaUrls.isEmpty;
              final hasPhotoNotes =
                  photoNote.isNotEmpty ||
                  warehouseComment.isNotEmpty ||
                  showRequestDate;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  if (photoMediaUrls.isNotEmpty)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 7,
                      children: [
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: Text(
                                tr(
                                  sheetContext,
                                  ru: 'Снимки склада',
                                  zh: '仓库照片',
                                ),
                                style: design.text(
                                  17,
                                  FontWeight.w800,
                                  lineHeight: 22,
                                ),
                              ),
                            ),
                            if (photoUpdated != null)
                              Text(
                                dateFormat.format(photoUpdated),
                                style: design.text(
                                  12,
                                  FontWeight.w700,
                                  color: design.secondary,
                                ),
                              ),
                          ],
                        ),
                        _TrackPhotoGrid(
                          mediaUrls: photoMediaUrls,
                          track: track,
                          maxTileSize: 116,
                          onTap: (index) => _openMediaViewer(
                            context,
                            photoMediaUrls,
                            track,
                            index,
                          ),
                        ),
                      ],
                    ),
                  Material(
                    color: design.inset,
                    clipBehavior: Clip.antiAlias,
                    borderOnForeground: false,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                      side: BorderSide(color: design.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 5,
                            children: [
                              _CargoTaskStatus(
                                text: statusText,
                                status: activePhoto?.status ?? 'completed',
                              ),
                              if (activePhoto != null)
                                PhotoReportSummary(
                                  request: activePhoto,
                                  cargo: true,
                                ),
                            ],
                          ),
                        ),
                        if (hasPhotoNotes) ...[
                          CargoPerforation(
                            background: design.surface,
                            height: 10,
                            lineInset: 12,
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 4,
                              children: [
                                if (photoNote.isNotEmpty) ...[
                                  Text(
                                    tr(
                                      sheetContext,
                                      ru: 'Пожелание',
                                      zh: '拍摄要求',
                                    ),
                                    style: design.text(
                                      12,
                                      FontWeight.w700,
                                      color: design.secondary,
                                      lineHeight: 16,
                                    ),
                                  ),
                                  Text(
                                    photoNote,
                                    style: design.text(
                                      14,
                                      FontWeight.w600,
                                      lineHeight: 19,
                                    ),
                                  ),
                                ],
                                if (warehouseComment.isNotEmpty) ...[
                                  Text(
                                    tr(
                                      sheetContext,
                                      ru: 'Комментарий склада',
                                      zh: '仓库备注',
                                    ),
                                    style: design.text(
                                      12,
                                      FontWeight.w700,
                                      color: design.secondary,
                                      lineHeight: 16,
                                    ),
                                  ),
                                  Text(
                                    warehouseComment,
                                    style: design.text(
                                      14,
                                      FontWeight.w600,
                                      lineHeight: 19,
                                    ),
                                  ),
                                ],
                                if (showRequestDate)
                                  Text(
                                    tr(
                                      sheetContext,
                                      ru: 'Запрошен ${dateFormat.format(photoCreated)}',
                                      en: 'Requested ${dateFormat.format(photoCreated)}',
                                      be: 'Запытана ${dateFormat.format(photoCreated)}',
                                      zh: '申请于 ${dateFormat.format(photoCreated)}',
                                    ),
                                    style: design.text(
                                      12,
                                      FontWeight.w600,
                                      color: design.secondary,
                                      lineHeight: 16,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (activePhoto?.canChange == true) ...[
                    if (canEditPhoto)
                      _TrackSheetSecondaryButton(
                        label: tr(
                          sheetContext,
                          ru: track.isPending
                              ? 'Изменить фотоотчёт'
                              : 'Изменить пожелания',
                          zh: track.isPending ? '修改拍照申请' : '修改检查要求',
                        ),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          widget.onEditPhotoWish(track);
                        },
                      ),
                    OutlinedButton(
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        widget.onCancelPhotoRequest(track);
                      },
                      style: design
                          .outline(
                            radius: 12,
                            height: 48,
                            fill: design.dark
                                ? const Color(0xFF492827)
                                : const Color(0xFFFBE6E3),
                          )
                          .copyWith(
                            side: WidgetStatePropertyAll(
                              BorderSide(color: design.statusInk('returned')),
                            ),
                          ),
                      child: Text(
                        tr(sheetContext, ru: 'Отменить запрос', zh: '取消申请'),
                        style: design.text(
                          14,
                          FontWeight.w800,
                          color: design.statusInk('returned'),
                          lineHeight: 18,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            }

            Widget buildQuestionsTab() {
              final items = <_QuestionDetailsItem>[
                for (var i = 0; i < visibleQuestions.length; i++)
                  _QuestionDetailsItem.fromQuestion(
                    visibleQuestions[i],
                    visibleQuestions[i].questionType ==
                            _clientCodeTransferQuestionType
                        ? 'Перенос кода клиента'
                        : visibleQuestions.length > 1
                        ? 'Вопрос ${i + 1}'
                        : 'Вопрос',
                    track.code,
                  ),
                if (pendingLocalQuestion.isNotEmpty && visibleQuestions.isEmpty)
                  _QuestionDetailsItem(
                    title: tr(
                      context,
                      ru: 'Вопрос',
                      en: 'Question',
                      be: 'Пытанне',
                      zh: '问 问 问题',
                    ),
                    statusLabel: widget.questionStatus[track.code] ?? 'Новый',
                    statusColor: Colors.orange,
                    question: pendingLocalQuestion,
                    answer: null,
                    answerPhotoUrls: const [],
                    trackCode: track.code,
                    createdAt:
                        widget.questionCreatedAt[track.code] ?? DateTime.now(),
                    answeredAt: null,
                    canCancel: true,
                  ),
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (items.isEmpty)
                    CargoModalNotice(
                      icon: Icons.reply_rounded,
                      title: tr(context, ru: 'Вопросов пока нет', zh: '暂无问题'),
                      message: tr(
                        context,
                        ru: 'Склад может проверить трек-номер и код клиента.',
                        zh: '仓库可以核对运单号和客户代码。',
                      ),
                    )
                  else
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _QuestionDetailsCard(
                        item: items[i],
                        dateFormat: dateFormat,
                      ),
                    ],
                  if (canAskQuestion) ...[
                    const SizedBox(height: 12),
                    if (isCreatingQuestion) ...[
                      _TrackSheetMetaCard(
                        icon: Icons.lock_outline_rounded,
                        title: tr(
                          context,
                          ru: 'Текст задачи',
                          en: 'Text of the task',
                          be: 'Тэкст задачы',
                          zh: '任务文本',
                        ),
                        value: _unknownTrackQuestionText,
                        valueMaxLines: 4,
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _TrackSheetSecondaryButton(
                              label: tr(
                                context,
                                ru: 'Отмена',
                                en: 'Cancel',
                                be: 'Скасаваць',
                                zh: '取消',
                              ),
                              onTap: isSavingQuestion
                                  ? () {}
                                  : () => setSheetState(
                                      () => isCreatingQuestion = false,
                                    ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _TrackSheetPrimaryButton(
                              label: isSavingQuestion
                                  ? 'Отправляем…'
                                  : 'Отправить',
                              icon: Icons.send_rounded,
                              onTap: isSavingQuestion
                                  ? null
                                  : () async {
                                      setSheetState(
                                        () => isSavingQuestion = true,
                                      );
                                      final saved = await widget
                                          .onAskQuestionInline(track);
                                      if (!sheetContext.mounted) return;
                                      setSheetState(() {
                                        isSavingQuestion = false;
                                        if (saved) {
                                          pendingLocalQuestion =
                                              _unknownTrackQuestionText;
                                          isCreatingQuestion = false;
                                        }
                                      });
                                    },
                            ),
                          ),
                        ],
                      ),
                    ] else
                      FilledButton.icon(
                        style: cargoAssemblyPrimary(CargoDesign(context)),
                        label: Text(tr(context, ru: 'Задать вопрос', zh: '提问')),
                        icon: CargoIcon(
                          'trackDetailReply',
                          width: 18,
                          height: 18,
                          color: CargoDesign(context).onAccent,
                        ),
                        onPressed: () =>
                            setSheetState(() => isCreatingQuestion = true),
                      ),
                  ],
                ],
              );
            }

            Widget buildReturnTab() {
              if (track.id == null || embeddedInAssembly) {
                return _TrackDetailEmptyState(
                  icon: Icons.assignment_return_outlined,
                  text: tr(
                    context,
                    ru: 'Возврат недоступен в этом представлении',
                    en: 'Return is not available in this submission',
                    be: 'Зварот недаступны ў гэтым прадстаўленні',
                    zh: '本呈件中无法提供返回信息',
                  ),
                );
              }
              final future = returnFuture ??= track.id == null
                  ? null
                  : widget.onLoadReturn(track.id!);
              if (future == null) {
                return _TrackDetailEmptyState(
                  icon: Icons.assignment_return_outlined,
                  text: tr(
                    context,
                    ru: 'Информация о возврате недоступна',
                    en: 'Return information is not available',
                    be: 'Інфармацыя аб вяртанні недаступная',
                    zh: '没有返回信息',
                  ),
                );
              }
              return FutureBuilder<TrackReturnInfo?>(
                future: future,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return AppSkeleton(
                      kind: SkeletonKind.summary,
                      label: tr(
                        context,
                        ru: 'Загружаем данные возврата',
                        zh: '正在加载退货信息',
                      ),
                    );
                  }
                  if (snapshot.hasError) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TrackDetailEmptyState(
                          icon: Icons.cloud_off_outlined,
                          text: tr(
                            context,
                            ru: 'Не удалось загрузить информацию о возврате',
                            en: 'Could not download return information',
                            be: 'Немагчыма загрузіць інфармацыю аб вяртанні',
                            zh: '无法下载返回信息',
                          ),
                        ),
                        const SizedBox(height: 12),
                        _TrackSheetSecondaryButton(
                          label: tr(
                            context,
                            ru: 'Повторить',
                            en: 'Retry',
                            be: 'Паўтарыць',
                            zh: '重试',
                          ),
                          onTap: () => setSheetState(() {
                            returnFuture = widget.onLoadReturn(track.id!);
                          }),
                        ),
                      ],
                    );
                  }
                  final info = snapshot.data;
                  if (info == null) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TrackDetailEmptyState(
                          icon: Icons.assignment_return_outlined,
                          text: tr(
                            context,
                            ru: 'Возврат по этому треку ещё не оформлен',
                            en: 'The return on this track is still pending',
                            be: 'Вяртанне па гэтым трэку яшчэ не аформлены',
                            zh: '这一运单的返回仍有待于返回',
                          ),
                        ),
                        if (canRequestReturn) ...[
                          const SizedBox(height: 12),
                          if (isEditingReturn) ...[
                            _TrackSheetNoticeCard(
                              icon: Icons.schedule_rounded,
                              text: tr(
                                context,
                                ru: 'Возврат можно оформить в окно с 13:00 до 15:00 по Китаю.',
                                en: 'Request a return between 13:00 and 15:00 China time.',
                                be: 'Вяртанне можна аформіць з 13:00 да 15:00 паводле кітайскага часу.',
                                zh: '可在中国时间 13:00 至 15:00 申请退货。',
                              ),
                              color: Colors.orange.shade800,
                            ),
                            const SizedBox(height: 10),
                            AppGradientInputFrame(
                              child: TextField(
                                controller: returnCodeController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                scrollPadding: const EdgeInsets.only(
                                  bottom: 160,
                                ),
                                onTapOutside: (_) => FocusManager
                                    .instance
                                    .primaryFocus
                                    ?.unfocus(),
                                decoration: InputDecoration(
                                  hintText: tr(
                                    context,
                                    ru: 'Введите код возврата…',
                                    en: 'Enter the return code…',
                                    be: 'Увядзіце код вяртання...',
                                    zh: '输入返回代码...',
                                  ),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: _TrackSheetSecondaryButton(
                                    label: tr(
                                      context,
                                      ru: 'Отмена',
                                      en: 'Cancel',
                                      be: 'Скасаваць',
                                      zh: '取消',
                                    ),
                                    onTap: isSavingReturn
                                        ? () {}
                                        : () => setSheetState(
                                            () => isEditingReturn = false,
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _TrackSheetPrimaryButton(
                                    label: isSavingReturn
                                        ? 'Отправляем…'
                                        : 'Оформить',
                                    icon: Icons.assignment_return_rounded,
                                    onTap: isSavingReturn
                                        ? null
                                        : () async {
                                            final code = returnCodeController
                                                .text
                                                .trim();
                                            if (code.isEmpty) return;
                                            setSheetState(
                                              () => isSavingReturn = true,
                                            );
                                            final saved = await widget
                                                .onRequestReturnInline(
                                                  track,
                                                  code,
                                                );
                                            if (!sheetContext.mounted) return;
                                            setSheetState(() {
                                              isSavingReturn = false;
                                              if (saved) {
                                                canRequestReturn = false;
                                                isEditingReturn = false;
                                                returnFuture = widget
                                                    .onLoadReturn(track.id!);
                                              }
                                            });
                                          },
                                  ),
                                ),
                              ],
                            ),
                          ] else
                            _TrackSheetPrimaryButton(
                              label: tr(
                                context,
                                ru: 'Запросить возврат',
                                en: 'Request return',
                                be: 'Запытаць вяртанне',
                                zh: '请求返回',
                              ),
                              icon: Icons.assignment_return_outlined,
                              onTap: () =>
                                  setSheetState(() => isEditingReturn = true),
                            ),
                        ],
                      ],
                    );
                  }
                  final canEditCode =
                      info.status == 'pending' ||
                      info.status == 'in_progress' ||
                      info.status == 'completed';
                  final design = CargoDesign(context);
                  final codeEmpty = info.returnCode.trim().isEmpty;

                  Future<void> editCode() async {
                    final code = await _showReturnCodeEditor(
                      context,
                      currentCode: info.returnCode,
                      trackCode: track.code,
                    );
                    if (!sheetContext.mounted ||
                        code == null ||
                        code == info.returnCode) {
                      return;
                    }
                    final updated = await widget.onUpdateReturnCode(
                      track.id!,
                      code,
                    );
                    if (!sheetContext.mounted) return;
                    if (updated == null) {
                      _showStyledSnackBar(
                        context,
                        tr(
                          context,
                          ru: 'Не удалось изменить код возврата',
                          zh: '无法更改退货代码',
                        ),
                        isError: true,
                      );
                      return;
                    }
                    setSheetState(() => returnFuture = Future.value(updated));
                    _showStyledSnackBar(
                      context,
                      tr(context, ru: 'Код возврата обновлён', zh: '退货代码已更新'),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _CargoPanel(
                        inset: true,
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              spacing: 5,
                              children: [
                                Text(
                                  tr(
                                    context,
                                    ru: 'Запрос на возврат',
                                    zh: '退货申请',
                                  ),
                                  style: design.text(
                                    17,
                                    FontWeight.w800,
                                    lineHeight: 22,
                                  ),
                                ),
                                _CargoTaskStatus(
                                  text: info.statusLabel,
                                  status: info.status,
                                  verticalPadding: 6,
                                ),
                              ],
                            ),
                          ),
                          CargoPerforation(
                            background: design.surface,
                            height: 10,
                            lineInset: 12,
                          ),
                          _CargoModalRow(
                            title: tr(context, ru: 'Код возврата', zh: '退货代码'),
                            description: codeEmpty
                                ? tr(context, ru: 'Пока не указан', zh: '尚未填写')
                                : info.returnCode,
                            leading: DecoratedBox(
                              decoration: BoxDecoration(
                                color: design.muted,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: SizedBox.square(
                                dimension: 34,
                                child: Center(
                                  child: CargoIcon(
                                    'trackDetailReturn',
                                    width: 19,
                                    height: 19,
                                    color: design.ink,
                                  ),
                                ),
                              ),
                            ),
                            height: 66,
                            trailing: canEditCode
                                ? OutlinedButton(
                                    style: design.outline(radius: 10),
                                    onPressed: editCode,
                                    child: Text(
                                      codeEmpty
                                          ? tr(context, ru: 'Указать', zh: '填写')
                                          : tr(
                                              context,
                                              ru: 'Изменить',
                                              zh: '编辑',
                                            ),
                                    ),
                                  )
                                : null,
                          ),
                        ],
                      ),
                      if (info.note?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 10),
                        _TaskDetailBlock(
                          title: tr(
                            context,
                            ru: 'Комментарий',
                            en: 'Comment',
                            be: 'Каментар',
                            zh: '注释',
                          ),
                          text: info.note!.trim(),
                        ),
                      ],
                      if (info.screenshotUrl?.trim().isNotEmpty == true) ...[
                        const SizedBox(height: 12),
                        _TrackFilterSectionCard(
                          icon: Icons.image_outlined,
                          title: tr(
                            context,
                            ru: 'Подтверждение',
                            en: 'Confirmation',
                            be: 'Пацверджанне',
                            zh: '确认',
                          ),
                          child: _TrackPhotoGrid(
                            mediaUrls: [info.screenshotUrl!],
                            track: track,
                            onTap: (_) => _openMediaViewer(context, [
                              info.screenshotUrl!,
                            ], track),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          _TaskDateLabel(
                            label: tr(
                              context,
                              ru: 'Создан',
                              en: 'Created',
                              be: 'Створаны',
                              zh: '已创建',
                            ),
                            value: dateFormat.format(info.createdAt),
                          ),
                          if (info.updatedAt != null)
                            _TaskDateLabel(
                              label: tr(
                                context,
                                ru: 'Обновлён',
                                en: 'Update',
                                be: 'Абноўлены',
                                zh: '更新',
                              ),
                              value: dateFormat.format(info.updatedAt!),
                            ),
                        ],
                      ),
                      if (info.canConfirmCompletion) ...[
                        const SizedBox(height: 14),
                        _TrackSheetPrimaryButton(
                          label: isConfirmingReturn
                              ? tr(context, ru: 'Подтверждаем…', zh: '确认中…')
                              : tr(
                                  context,
                                  ru: 'Подтвердить возврат',
                                  zh: '确认退货',
                                ),
                          icon: Icons.delete_forever_outlined,
                          onTap: isConfirmingReturn
                              ? null
                              : () async {
                                  setSheetState(
                                    () => isConfirmingReturn = true,
                                  );
                                  final success = await widget
                                      .onConfirmCompletedReturn(track);
                                  if (!sheetContext.mounted) return;
                                  if (success) {
                                    Navigator.of(sheetContext).pop();
                                    return;
                                  }
                                  setSheetState(
                                    () => isConfirmingReturn = false,
                                  );
                                },
                        ),
                      ],
                    ],
                  );
                },
              );
            }

            Widget buildWarehouseDeliveryTab() {
              if (canShowTrackWarehouseDelivery(track)) {
                return TrackWarehouseDeliveryPanel(track: track);
              }
              return _TrackDetailEmptyState(
                icon: Icons.local_shipping_outlined,
                text: tr(
                  context,
                  ru: 'Информация о доставке до склада для этого трека недоступна',
                  en: 'Information on delivery to the warehouse is not available for this track',
                  be: 'Інфармацыя аб дастаўцы ў склад для гэтага трэка недаступная',
                  zh: '本运单没有关于向仓库交付货物的信息',
                ),
              );
            }

            final child = switch (selectedTab) {
              1 => buildWarehouseDeliveryTab(),
              2 => buildPhotoTab(),
              3 => buildQuestionsTab(),
              4 => buildReturnTab(),
              _ => buildMainTab(),
            };
            return _TrackSheetSurface(
              icon: Icons.local_shipping_rounded,
              title: track.code,
              subtitle: '',
              sectionGap: 12,
              animateHeight: !fullScreen,
              showHandle: !fullScreen,
              useMaxHeight: fullScreen,
              fullScreen: fullScreen,
              contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
              header: Row(
                spacing: 8,
                children: [
                  if (fullScreen)
                    BackButton(onPressed: () => Navigator.of(context).pop()),
                  Expanded(
                    child: Text(
                      track.code,
                      style: CargoDesign(
                        context,
                      ).text(24, FontWeight.w800, lineHeight: 30),
                    ),
                  ),
                  IconButton(
                    tooltip: tr(
                      context,
                      ru: 'Копировать трек-номер',
                      zh: '复制运单号',
                    ),
                    style: IconButton.styleFrom(
                      fixedSize: const Size.square(44),
                    ),
                    onPressed: () => _copyTrackCode(context, track.code),
                    icon: CargoIcon(
                      'copy',
                      width: 21,
                      height: 21,
                      color: CargoDesign(context).ink,
                    ),
                  ),
                ],
              ),
              keyboardAware: true,
              pinnedChild: ClientTrackDetailTabs(
                selectedIndex: selectedTab,
                visibleIndices: showWarehouseDeliveryTab
                    ? const [0, 1, 2, 3, 4]
                    : const [0, 2, 3, 4],
                onSelected: (value) => setSheetState(() => selectedTab = value),
              ),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                layoutBuilder: (current, _) =>
                    current ?? const SizedBox.shrink(),
                child: KeyedSubtree(key: ValueKey(selectedTab), child: child),
              ),
            );
          },
        );
      }),
    );
    _disposeControllersAfterSheetClose([
      commentController,
      returnCodeController,
    ]);
  }

  Future<String?> _showReturnCodeEditor(
    BuildContext context, {
    required String currentCode,
    required String trackCode,
  }) async {
    var value = currentCode;
    return showCargoTrackSheet<String>(
      context: context,
      builder: (sheetContext) {
        final design = CargoDesign(sheetContext);
        final label = tr(sheetContext, ru: 'Новый код', zh: '新代码');
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) => _TrackSheetSurface(
            icon: Icons.pin_outlined,
            title: tr(sheetContext, ru: 'Код возврата', zh: '退货代码'),
            subtitle: trackCode,
            sectionGap: 12,
            footerBottom: 22,
            keyboardAware: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            footer: _TrackSheetPrimaryButton(
              label: tr(sheetContext, ru: 'Сохранить код', zh: '保存代码'),
              icon: Icons.check_rounded,
              showIcon: false,
              onTap: value.trim().isEmpty || value.trim() == currentCode
                  ? null
                  : () => Navigator.of(sheetContext).pop(value.trim()),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Text(
                  label,
                  style: design.text(14, FontWeight.w700, lineHeight: 18),
                ),
                Semantics(
                  label: label,
                  child: TextFormField(
                    initialValue: currentCode,
                    onChanged: (text) => setSheetState(() => value = text),
                    textInputAction: TextInputAction.done,
                    style: design.text(14, FontWeight.w700, lineHeight: 18),
                    decoration:
                        cargoModalInputDecoration(
                          design,
                          tr(sheetContext, ru: 'Введите код', zh: '输入代码'),
                        ).copyWith(
                          constraints: const BoxConstraints(minHeight: 46),
                        ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Legacy sheet entry point kept temporarily while the compact modal rolls out.
  // ignore: unused_element
  void _handlePhotoMarkerTap(
    BuildContext context, {
    required TrackItem track,
    required PhotoRequest? activePhoto,
    required List<String> mediaUrls,
    required String statusLabel,
    required DateTime? createdAt,
    required DateTime? updatedAt,
    required bool canRequestPhoto,
    required bool canCancelPhoto,
  }) {
    HapticFeedback.selectionClick();
    final hasRequestedPhoto =
        activePhoto != null ||
        widget.requestedPhotoReports.contains(track.code) ||
        mediaUrls.isNotEmpty;
    if (hasRequestedPhoto) {
      final note = activePhoto?.wishes?.trim().isNotEmpty == true
          ? activePhoto!.wishes!.trim()
          : widget.photoRequestNotes[track.code]?.trim() ?? '';
      _showPhotoRequestDetailsSheet(
        context,
        track: track,
        statusLabel: activePhoto == null && mediaUrls.isNotEmpty
            ? 'Выполнен'
            : statusLabel,
        note: note,
        warehouseComment: activePhoto?.warehouseComment,
        createdAt: createdAt,
        updatedAt: updatedAt,
        mediaUrls: mediaUrls,
        canEdit:
            canCancelPhoto &&
            activePhoto?.canChange == true &&
            (track.isPending || activePhoto?.reportType == 'custom'),
        canCancel: canCancelPhoto && activePhoto?.canChange == true,
      );
      return;
    }

    if (canRequestPhoto) {
      widget.onPhotoRequest(track);
      return;
    }

    _showStyledSnackBar(
      context,
      tr(
        context,
        ru: 'Фотоотчёт недоступен для этого статуса',
        en: 'Photo report is not available for this status',
        be: 'Фотазвіт недаступны для гэтага статусу',
        zh: '此状态的相片报告不可用',
      ),
      isError: true,
    );
  }

  // ignore: unused_element
  void _handleProductMarkerTap(
    BuildContext context, {
    required TrackItem track,
    required bool canEdit,
  }) {
    HapticFeedback.selectionClick();
    if (canEdit) {
      widget.onEditProduct(context, track);
      return;
    }

    _showStyledSnackBar(
      context,
      tr(
        context,
        ru: 'Информация о товаре недоступна для этого статуса',
        en: 'Item details are unavailable at this stage',
        be: 'Звесткі пра тавар недаступныя пры гэтым статусе',
        zh: '当前状态下无法查看商品详情',
      ),
      isError: true,
    );
  }

  // ignore: unused_element
  void _handleQuestionMarkerTap(
    BuildContext context, {
    required TrackItem track,
    required bool canAskQuestion,
    required List<TrackQuestion> visibleQuestions,
    required String pendingLocalQuestion,
  }) {
    HapticFeedback.selectionClick();
    if (visibleQuestions.isNotEmpty || pendingLocalQuestion.isNotEmpty) {
      _showQuestionDetailsSheet(
        context,
        track: track,
        visibleQuestions: visibleQuestions,
        pendingLocalQuestion: pendingLocalQuestion,
      );
      return;
    }

    if (canAskQuestion) {
      widget.onAskQuestion(track);
      return;
    }

    _showStyledSnackBar(
      context,
      tr(
        context,
        ru: 'Вопрос недоступен для этого статуса',
        en: 'Questions are unavailable at this stage',
        be: 'Пытанне недаступнае пры гэтым статусе',
        zh: '当前状态下无法提问',
      ),
      isError: true,
    );
  }

  Future<void> _showPhotoRequestDetailsSheet(
    BuildContext context, {
    required TrackItem track,
    required String statusLabel,
    required String note,
    required String? warehouseComment,
    required DateTime? createdAt,
    required DateTime? updatedAt,
    required List<String> mediaUrls,
    required bool canEdit,
    required bool canCancel,
  }) async {
    final df = DateFormat('dd.MM.yyyy', 'ru');
    final statusColor = _taskStatusColor(context, statusLabel);
    await showCargoTrackSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _TrackSheetSurface(
        icon: Icons.photo_library_rounded,
        title: tr(
          context,
          ru: 'Фотоотчёт',
          en: 'Photo report',
          be: 'Фотазвіт',
          zh: '照片报告',
        ),
        subtitle: track.code,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _TaskStatusBadge(text: statusLabel, color: statusColor),
            ),
            const SizedBox(height: 12),
            if (track.activePhotoRequest != null)
              PhotoReportSummary(request: track.activePhotoRequest!),
            if (note.isNotEmpty)
              _TaskDetailBlock(
                title: tr(
                  context,
                  ru: 'Пожелание',
                  en: 'Desire',
                  be: 'Пажаданне',
                  zh: '欲望',
                ),
                text: note.isNotEmpty ? note : 'Пожелание не указано',
                muted: note.isEmpty,
              ),
            if (warehouseComment?.trim().isNotEmpty == true) ...[
              const SizedBox(height: 10),
              _TaskDetailBlock(
                title: tr(
                  context,
                  ru: 'Комментарий склада',
                  en: 'Warehouse Comment',
                  be: 'Каментар склада',
                  zh: '仓库注释',
                ),
                text: warehouseComment!.trim(),
              ),
            ],
            if (mediaUrls.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                tr(
                  context,
                  ru: 'Фото и видео',
                  en: 'Photo and video',
                  be: 'Фота і відэа',
                  zh: '照片和录像',
                ),
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              GridView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                addAutomaticKeepAlives: false,
                addSemanticIndexes: false,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: 1,
                ),
                itemCount: mediaUrls.length,
                itemBuilder: (itemContext, index) {
                  final fullUrl = ApiConfig.getMediaUrl(mediaUrls[index]);
                  final isVideo = _isVideoUrl(fullUrl);
                  return GestureDetector(
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _openMediaViewer(context, mediaUrls, track, index);
                    },
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (isVideo)
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    Colors.black.withValues(alpha: 0.45),
                                    Colors.black.withValues(alpha: 0.18),
                                  ],
                                ),
                              ),
                            )
                          else
                            AppCachedMediaImage(
                              url: mediaUrls[index],
                              thumbnailSize: 360,
                              memCacheWidth: 160,
                              memCacheHeight: 160,
                              maxWidthDiskCache: 320,
                              maxHeightDiskCache: 320,
                              imageBuilder: (_, imageProvider) => DecoratedBox(
                                decoration: BoxDecoration(
                                  image: DecorationImage(
                                    image: imageProvider,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              errorWidget: (_, _, _) => const Center(
                                child: Icon(
                                  Icons.broken_image_outlined,
                                  size: 20,
                                ),
                              ),
                            ),
                          if (isVideo)
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
            if (createdAt != null || updatedAt != null) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                runSpacing: 6,
                children: [
                  if (createdAt != null)
                    _TaskDateLabel(
                      label: tr(
                        context,
                        ru: 'Создан',
                        en: 'Created',
                        be: 'Створаны',
                        zh: '已创建',
                      ),
                      value: df.format(createdAt),
                    ),
                  if (updatedAt != null)
                    _TaskDateLabel(
                      label: tr(
                        context,
                        ru: 'Обновлён',
                        en: 'Update',
                        be: 'Абноўлены',
                        zh: '更新',
                      ),
                      value: df.format(updatedAt),
                    ),
                ],
              ),
            ],
            if (canEdit || canCancel) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  if (canEdit)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          widget.onEditPhotoWish(track);
                        },
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: Text(
                          tr(
                            context,
                            ru: 'Изменить',
                            en: 'Edit',
                            be: 'Змяніць',
                            zh: '编辑编辑',
                          ),
                        ),
                      ),
                    ),
                  if (canEdit && canCancel) const SizedBox(width: 10),
                  if (canCancel)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(sheetContext).pop();
                          widget.onCancelPhotoRequest(track);
                        },
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: Text(
                          tr(
                            context,
                            ru: 'Отменить',
                            en: 'Cancel',
                            be: 'Скасаваць',
                            zh: '取消',
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.redAccent,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showQuestionDetailsSheet(
    BuildContext context, {
    required TrackItem track,
    required List<TrackQuestion> visibleQuestions,
    required String pendingLocalQuestion,
  }) async {
    final df = DateFormat('dd.MM.yyyy', 'ru');
    final items = <_QuestionDetailsItem>[
      for (var i = 0; i < visibleQuestions.length; i++)
        _QuestionDetailsItem.fromQuestion(
          visibleQuestions[i],
          visibleQuestions.length > 1 ? 'Вопрос ${i + 1}' : 'Вопрос',
          track.code,
        ),
      if (pendingLocalQuestion.isNotEmpty && visibleQuestions.isEmpty)
        _QuestionDetailsItem(
          title: tr(
            context,
            ru: 'Вопрос',
            en: 'Question',
            be: 'Пытанне',
            zh: '问 问 问题',
          ),
          statusLabel: widget.questionStatus[track.code] ?? 'Новый',
          statusColor: Colors.orange,
          question: pendingLocalQuestion,
          answer: null,
          answerPhotoUrls: const [],
          trackCode: track.code,
          createdAt: widget.questionCreatedAt[track.code] ?? DateTime.now(),
          answeredAt: null,
          canCancel: true,
        ),
    ];
    if (items.isEmpty) return;
    final canCancelAny = items.any((item) => item.canCancel);

    await showCargoTrackSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _TrackSheetSurface(
        icon: Icons.help_rounded,
        title: tr(
          context,
          ru: 'Вопрос по треку',
          en: 'Question on the track',
          be: 'Пытанне па трэку',
          zh: '赛道上的问题',
        ),
        subtitle: track.code,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              _QuestionDetailsCard(item: items[i], dateFormat: df),
            ],
            if (canCancelAny) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  widget.onCancelQuestion(track);
                },
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(
                  tr(
                    context,
                    ru: 'Отменить вопрос',
                    en: 'Cancel question',
                    be: 'Адклікаць пытанне',
                    zh: '撤回问题',
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // A root modal can outlive this card; use its live context when rebuilding.
  Color _taskStatusColor(BuildContext context, String statusLabel) {
    final normalized = statusLabel.toLowerCase();
    if (normalized.contains('выполн') || normalized.contains('отвеч')) {
      return const Color(0xFF27C47A);
    }
    if (normalized.contains('отмен')) return Colors.redAccent;
    return context.brandPrimary;
  }

  // Legacy expanded-card renderer kept for rollback safety during rollout.
  // ignore: unused_element
  Widget _buildTrackCardHeader(
    BuildContext context, {
    required TrackItem track,
    required bool canShowCheckbox,
    required bool isSelected,
    required Color? statusColor,
    required bool photoDone,
    required bool photoPending,
    required bool questionDone,
    required bool questionPending,
    required bool hasProductInfo,
    required List<_TrackCardAction> actions,
    required bool canDelete,
    required VoidCallback onPhotoMarkerTap,
    required VoidCallback onProductMarkerTap,
    required VoidCallback onQuestionMarkerTap,
    required bool showStatusAndMarkers,
  }) {
    final dateFormat = DateFormat('dd.MM.yy', 'ru');
    final accent = context.brandPrimary;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 76),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (canShowCheckbox) ...[
                          _TrackCheckbox(
                            value: isSelected,
                            accent: accent,
                            onTap: () => widget.onToggle(track),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Flexible(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _showTrackDetailSheet(
                              context,
                              track: track,
                              embeddedInAssembly: widget.assembly != null,
                            ),
                            child: Text(
                              track.code,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appForeground(
                                  const Color(0xFF2F2F2F),
                                ),
                                fontFamily: 'Gilroy',
                                fontSize: 16,
                                height: 24 / 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _TrackDateMeta(
                          icon: CupertinoIcons.plus_circle,
                          value: dateFormat.format(track.createdAt),
                        ),
                        _TrackDateMeta(
                          icon: CupertinoIcons.arrow_2_circlepath_circle,
                          value: dateFormat.format(track.updatedAt),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (showStatusAndMarkers) ...[
                const SizedBox(width: 10),
                IntrinsicWidth(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _showTrackStatusTimeline(context, track),
                        child: _TrackCardStatusPill(
                          text: localizedStatusName(context, track.status),
                          color: statusColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 44,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _TrackMarkerIcon(
                              icon: CupertinoIcons.camera_circle,
                              color: _trackMarkerColor(
                                context,
                                done: photoDone,
                                pending: photoPending,
                              ),
                              tooltip: tr(
                                context,
                                ru: 'Фотоотчёт',
                                en: 'Photo report',
                                be: 'Фотазвіт',
                                zh: '照片报告',
                              ),
                              onTap: onPhotoMarkerTap,
                            ),
                            const SizedBox(width: 5),
                            _TrackMarkerIcon(
                              icon: CupertinoIcons.info_circle,
                              color: _trackMarkerColor(
                                context,
                                done: hasProductInfo,
                                pending: false,
                              ),
                              tooltip: tr(
                                context,
                                ru: 'О товаре',
                                en: 'The commodity',
                                be: 'Пра тавар',
                                zh: '初级商品',
                              ),
                              onTap: onProductMarkerTap,
                            ),
                            const SizedBox(width: 5),
                            _TrackMarkerIcon(
                              icon: CupertinoIcons.question_circle,
                              color: _trackMarkerColor(
                                context,
                                done: questionDone,
                                pending: questionPending,
                              ),
                              tooltip: tr(
                                context,
                                ru: 'Вопрос',
                                en: 'Question',
                                be: 'Пытанне',
                                zh: '问 问 问题',
                              ),
                              onTap: onQuestionMarkerTap,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          if (actions.isNotEmpty || canDelete) ...[
            const SizedBox(height: 10),
            SizedBox(
              height: 48,
              child: Row(
                children: [
                  Expanded(
                    child: _HorizontalScrollHint(
                      child: Row(
                        children: [
                          for (var i = 0; i < actions.length; i++) ...[
                            if (i > 0) const SizedBox(width: 5),
                            _TrackCardActionChip(
                              action: actions[i],
                              accent: accent,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (canDelete) ...[
                    const SizedBox(width: 10),
                    _TrackDeleteButton(
                      onTap: () => widget.onDeleteTrack(track),
                    ),
                  ],
                ],
              ),
            ),
            if (actions.length > 2)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  tr(
                    context,
                    ru: 'Прокрутите действия влево →',
                    zh: '向左滑动查看更多操作 →',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: context.appSecondaryInk,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildTrackCardMediaSection(
    BuildContext context, {
    required TrackItem track,
    required String productName,
    required int? productQuantity,
    required List<String> productImageUrls,
    required List<String> photoMediaUrls,
    required bool hasProductInfo,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canUseRow =
            hasProductInfo &&
            photoMediaUrls.isNotEmpty &&
            constraints.maxWidth >= 330;
        if (canUseRow) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _TrackProductPreview(
                name: productName,
                quantity: productQuantity,
                imageUrls: productImageUrls,
                trackCode: track.code,
                onEdit: () => widget.onEditProduct(context, track),
                onTap: productImageUrls.isNotEmpty
                    ? () => _openMediaViewer(context, productImageUrls, track)
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TrackPhotoGrid(
                  mediaUrls: photoMediaUrls,
                  track: track,
                  onTap: (index) =>
                      _openMediaViewer(context, photoMediaUrls, track, index),
                ),
              ),
            ],
          );
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasProductInfo)
              _TrackProductPreview(
                name: productName,
                quantity: productQuantity,
                imageUrls: productImageUrls,
                trackCode: track.code,
                onEdit: () => widget.onEditProduct(context, track),
                onTap: productImageUrls.isNotEmpty
                    ? () => _openMediaViewer(context, productImageUrls, track)
                    : null,
              ),
            if (hasProductInfo && photoMediaUrls.isNotEmpty)
              const SizedBox(height: 10),
            if (photoMediaUrls.isNotEmpty)
              _TrackPhotoGrid(
                mediaUrls: photoMediaUrls,
                track: track,
                onTap: (index) =>
                    _openMediaViewer(context, photoMediaUrls, track, index),
              ),
          ],
        );
      },
    );
  }

  List<String> _collectPhotoMediaUrls(
    TrackItem track,
    PhotoRequest? activePhoto,
  ) {
    final urls = <String>[];
    final seen = <String>{};
    if (activePhoto?.mediaUrls.isNotEmpty == true) {
      for (final url in activePhoto!.mediaUrls) {
        if (seen.add(url)) urls.add(url);
      }
    }
    for (final url in track.photoReportUrls) {
      if (seen.add(url)) urls.add(url);
    }
    return urls;
  }

  Color _trackMarkerColor(
    BuildContext context, {
    required bool done,
    required bool pending,
  }) {
    if (done) return const Color(0xFF27C47A);
    if (pending) return context.brandPrimary;
    return context
        .appForeground(const Color(0xFF2F2F2F))
        .withValues(alpha: 0.28);
  }

  void _openMediaViewer(
    BuildContext context,
    List<String> mediaUrls,
    TrackItem track, [
    int initialIndex = 0,
  ]) {
    if (mediaUrls.isEmpty) return;
    final safeInitialIndex = initialIndex
        .clamp(0, mediaUrls.length - 1)
        .toInt();
    final photos = mediaUrls
        .map(
          (url) => PhotoItem(
            url: url,
            date: DateTime.now(),
            trackingNumber: track.code,
          ),
        )
        .toList();
    PhotoViewerScreen.openFullscreen(
      context,
      item: photos[safeInitialIndex],
      gallery: photos,
      initialIndex: safeInitialIndex,
    );
  }

  Widget _buildBoxCard(BuildContext context, Box box) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Заголовок с номером коробки
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: context.brandPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Center(
                  child: Text(
                    '#${box.number}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: context.brandInk,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                box.displayName(context),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Параметры коробки
          _buildBoxParam(
            context,
            icon: Icons.straighten,
            label: tr(context, ru: 'Габариты', zh: '尺寸'),
            value: box.dimensionsDisplay,
          ),
          const SizedBox(height: 6),
          _buildBoxParam(
            context,
            icon: Icons.scale,
            label: tr(context, ru: 'Вес', zh: '重量'),
            value: box.weightDisplay,
          ),
          const SizedBox(height: 6),
          _buildBoxParam(
            context,
            icon: Icons.inventory_2_outlined,
            label: tr(context, ru: 'Объём', zh: '体积'),
            value: box.volumeDisplay,
          ),
          const SizedBox(height: 6),
          _buildBoxParam(
            context,
            icon: Icons.compress,
            label: tr(context, ru: 'Плотность', zh: '密度'),
            value: box.densityDisplay,
          ),

          // Тариф и упаковка коробки (если отличаются от сборки)
          if (box.tariffName != null ||
              box.packagingTypes.isNotEmpty ||
              box.packagingUsages.isNotEmpty ||
              box.orderNumber != null) ...[
            const SizedBox(height: 8),
            if (box.orderNumber != null && box.orderNumber!.isNotEmpty)
              _buildBoxParam(
                context,
                icon: Icons.tag,
                label: tr(context, ru: 'Заказ', zh: '单号'),
                value: box.orderNumber!,
              ),
            if (box.orderNumber != null &&
                box.orderNumber!.isNotEmpty &&
                (box.tariffName != null ||
                    box.packagingTypes.isNotEmpty ||
                    box.packagingUsages.isNotEmpty))
              const SizedBox(height: 6),
            if (box.tariffName != null)
              _buildBoxParam(
                context,
                icon: Icons.local_shipping_outlined,
                label: tr(context, ru: 'Тариф', zh: '费率'),
                value: box.tariffName!,
              ),
            if (box.tariffName != null &&
                (box.packagingTypes.isNotEmpty ||
                    box.packagingUsages.isNotEmpty))
              const SizedBox(height: 6),
            if (box.packagingTypes.isNotEmpty || box.packagingUsages.isNotEmpty)
              _buildBoxParam(
                context,
                icon: Icons.inventory_2_outlined,
                label: tr(context, ru: 'Упаковка', zh: '包装'),
                value: box.packagingUsages.isNotEmpty
                    ? box.packagingUsages
                          .map((usage) => usage.displayValue)
                          .join(', ')
                    : box.packagingTypes.join(', '),
              ),
          ],
          // Фото на весах — одно большое
          if (box.photos.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () {
                final allPhotos = box.photos
                    .map((p) => PhotoItem(url: p.url, date: DateTime.now()))
                    .toList();
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute<void>(
                    fullscreenDialog: true,
                    builder: (_) => PhotoViewerScreen(
                      item: allPhotos.first,
                      allPhotos: allPhotos,
                      initialIndex: 0,
                    ),
                  ),
                );
              },
              child: Container(
                width: double.infinity,
                height: 140,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: AppCachedMediaImage(
                  url: box.photos.first.url,
                  thumbnailSize: 720,
                  memCacheWidth: 360,
                  memCacheHeight: 240,
                  maxWidthDiskCache: 720,
                  maxHeightDiskCache: 480,
                  fadeInDuration: Duration.zero,
                  fadeOutDuration: Duration.zero,
                  useOldImageOnUrlChange: false,
                  filterQuality: FilterQuality.low,
                  imageBuilder: (_, imageProvider) => DecoratedBox(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: imageProvider,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  errorWidget: (_, _, _) => const Center(
                    child: Icon(Icons.broken_image_outlined, size: 24),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBoxParam(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: context.appForeground(Colors.black45)),
        const SizedBox(width: 8),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 13,
            color: context.appForeground(Colors.black54),
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: context.appForeground(Colors.black87),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _TrackCardAction {
  final String label;
  final VoidCallback onTap;

  const _TrackCardAction({required this.label, required this.onTap});
}

class _TrackCheckbox extends StatelessWidget {
  final bool value;
  final Color accent;
  final VoidCallback onTap;

  const _TrackCheckbox({
    required this.value,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          color: value ? accent : Colors.white,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: value ? accent : Colors.black.withValues(alpha: 0.18),
          ),
          boxShadow: value
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.18),
                    blurRadius: 10,
                    spreadRadius: -6,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: value
            ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
            : null,
      ),
    );
  }
}

class _TrackDateMeta extends StatelessWidget {
  final IconData icon;
  final String value;

  const _TrackDateMeta({required this.icon, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const SizedBox(width: 1),
        Icon(icon, size: 14, color: context.appSecondaryInk),
        const SizedBox(width: 4),
        Text(
          value,
          style: TextStyle(
            color: context.appSecondaryInk,
            fontFamily: 'Gilroy',
            fontSize: 12,
            height: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _TrackCardStatusPill extends StatelessWidget {
  final String text;
  final Color? color;

  const _TrackCardStatusPill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    final accent = color ?? context.brandPrimary;
    final isLight = accent.computeLuminance() > 0.58;
    final bg = isLight
        ? accent.withValues(alpha: 0.42)
        : accent.withValues(alpha: 0.12);
    final textColor = isLight ? context.appInk : accent;

    return Container(
      constraints: const BoxConstraints(minHeight: 28, maxWidth: 150),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withValues(alpha: 0.20)),
      ),
      alignment: Alignment.center,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: textColor,
          fontFamily: 'Gilroy',
          fontSize: 12.5,
          height: 1,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class _TrackMarkerIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback? onTap;

  const _TrackMarkerIcon({
    required this.icon,
    required this.color,
    required this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final child = Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(child: Icon(icon, size: 17, color: color)),
    );
    if (onTap == null) return child;

    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: child,
      ),
    );
  }
}

class _TaskStatusBadge extends StatelessWidget {
  final String text;
  final Color color;

  const _TaskStatusBadge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    final textColor = _taskReadableColor(color);
    return Container(
      constraints: const BoxConstraints(minHeight: 28),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: textColor,
          fontFamily: 'Gilroy',
          fontSize: 12.2,
          height: 1,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

Color _taskReadableColor(Color color) {
  return color.computeLuminance() > 0.58 ? AppColors.textPrimary : color;
}

class _TrackTaskIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const _TrackTaskIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: color.withValues(alpha: 0.12)),
          ),
          child: Icon(icon, size: 17, color: color),
        ),
      ),
    );
  }
}

class _TrackTaskChevronButton extends StatelessWidget {
  final bool expanded;

  const _TrackTaskChevronButton({required this.expanded});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
      ),
      child: Icon(
        expanded ? CupertinoIcons.chevron_up : CupertinoIcons.chevron_down,
        size: 15,
        color: context.appSecondaryInk,
      ),
    );
  }
}

class _TaskDetailBlock extends StatelessWidget {
  final String title;
  final String text;
  final bool muted;

  const _TaskDetailBlock({
    required this.title,
    required this.text,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0x0A000000),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.appForeground(Colors.black54),
              fontFamily: 'Gilroy',
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            text,
            style: TextStyle(
              color: muted
                  ? Colors.black38
                  : context.appForeground(const Color(0xFF2F2F2F)),
              fontFamily: 'Gilroy',
              fontSize: 14,
              height: 18 / 14,
              fontWeight: muted ? FontWeight.w500 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskDateLabel extends StatelessWidget {
  final String label;
  final String value;

  const _TaskDateLabel({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label: $value',
      style: TextStyle(
        color: context.appForeground(Colors.black45),
        fontFamily: 'Gilroy',
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _QuestionDetailsItem {
  final String title;
  final String statusLabel;
  final Color statusColor;
  final String question;
  final String? answer;
  final List<String> answerPhotoUrls;
  final String trackCode;
  final DateTime createdAt;
  final DateTime? answeredAt;
  final bool canCancel;

  const _QuestionDetailsItem({
    required this.title,
    required this.statusLabel,
    required this.statusColor,
    required this.question,
    required this.answer,
    required this.answerPhotoUrls,
    required this.trackCode,
    required this.createdAt,
    required this.answeredAt,
    required this.canCancel,
  });

  factory _QuestionDetailsItem.fromQuestion(
    TrackQuestion question,
    String title,
    String trackCode,
  ) {
    return _QuestionDetailsItem(
      title: title,
      statusLabel: question.statusLabel,
      statusColor: question.hasResponse
          ? const Color(0xFF27C47A)
          : question.status == 'cancelled'
          ? Colors.redAccent
          : Colors.orange,
      question: question.question,
      answer: question.hasAnswer ? question.answer : null,
      answerPhotoUrls: question.answerPhotoUrls,
      trackCode: trackCode,
      createdAt: question.createdAt,
      answeredAt: question.answeredAt,
      canCancel: question.isActive,
    );
  }
}

class _QuestionDetailsCard extends StatelessWidget {
  final _QuestionDetailsItem item;
  final DateFormat dateFormat;

  const _QuestionDetailsCard({required this.item, required this.dateFormat});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: item.statusColor.withValues(alpha: 0.24)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0F000000),
            offset: Offset(0, 4),
            blurRadius: 14,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _QuestionBadge(color: item.statusColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: TextStyle(
                        color: context.appForeground(const Color(0xFF2F2F2F)),
                        fontFamily: 'Gilroy',
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    _TaskDateLabel(
                      label: tr(
                        context,
                        ru: 'Создан',
                        en: 'Created',
                        be: 'Створаны',
                        zh: '已创建',
                      ),
                      value: dateFormat.format(item.createdAt),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 132),
                child: _TaskStatusBadge(
                  text: item.statusLabel,
                  color: item.statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _TaskDetailBlock(
            title: tr(
              context,
              ru: 'Вопрос',
              en: 'Question',
              be: 'Пытанне',
              zh: '问 问 问题',
            ),
            text: item.question,
          ),
          if (item.answer?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 10),
            _TaskDetailBlock(
              title: tr(
                context,
                ru: 'Ответ',
                en: 'Response',
                be: 'Адказ',
                zh: '答复回应回应答复回应答复回应答复回应',
              ),
              text: item.answer!.trim(),
            ),
          ],
          if (item.answerPhotoUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            _QuestionAnswerPhotoGrid(
              urls: item.answerPhotoUrls,
              trackCode: item.trackCode,
            ),
          ],
          if (item.answeredAt != null) ...[
            const SizedBox(height: 10),
            _QuestionMetaPill(
              icon: CupertinoIcons.checkmark_alt_circle,
              text: tr(
                context,
                ru: 'Отвечен: ${dateFormat.format(item.answeredAt!)}',
                en: 'Answered: ${dateFormat.format(item.answeredAt!)}',
                be: 'Адказ атрыманы: ${dateFormat.format(item.answeredAt!)}',
                zh: '已回复：${dateFormat.format(item.answeredAt!)}',
              ),
              color: const Color(0xFF27C47A),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionBadge extends StatelessWidget {
  final Color color;

  const _QuestionBadge({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.16)),
      ),
      alignment: Alignment.center,
      child: Icon(CupertinoIcons.question_circle_fill, size: 18, color: color),
    );
  }
}

class _QuestionMetaPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _QuestionMetaPill({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = _taskReadableColor(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: textColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontFamily: 'Gilroy',
                fontSize: 11.5,
                height: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuestionAnswerPhotoGrid extends StatelessWidget {
  final List<String> urls;
  final String trackCode;

  const _QuestionAnswerPhotoGrid({required this.urls, required this.trackCode});

  void _open(BuildContext context, int index) {
    final photos = urls
        .map(
          (url) => PhotoItem(
            url: url,
            date: DateTime.now(),
            trackingNumber: trackCode,
          ),
        )
        .toList();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => PhotoViewerScreen(
          item: photos[index],
          allPhotos: photos,
          initialIndex: index,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr(
            context,
            ru: 'Фото склада',
            en: 'Photo of the warehouse',
            be: 'Фота склада',
            zh: '仓库照片',
          ),
          style: TextStyle(
            color: context.appInk,
            fontFamily: 'Gilroy',
            fontSize: 12.5,
            height: 1,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 8),
        GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 6,
            mainAxisSpacing: 6,
            childAspectRatio: 1,
          ),
          itemCount: urls.length,
          itemBuilder: (context, index) {
            return GestureDetector(
              onTap: () => _open(context, index),
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: context.appInset(const Color(0xFFF8FAFC)),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: Colors.black.withValues(alpha: 0.035),
                  ),
                ),
                child: AppCachedMediaImage(
                  url: urls[index],
                  thumbnailSize: 360,
                  fit: BoxFit.cover,
                  memCacheWidth: 180,
                  memCacheHeight: 180,
                  maxWidthDiskCache: 360,
                  maxHeightDiskCache: 360,
                  fadeInDuration: Duration.zero,
                  fadeOutDuration: Duration.zero,
                  errorWidget: (_, _, _) => Container(
                    color: Colors.black.withValues(alpha: 0.06),
                    child: const Icon(Icons.broken_image_outlined, size: 20),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class _QuestionTextPanel extends StatelessWidget {
  final String title;
  final String text;
  final bool muted;

  const _QuestionTextPanel({
    required this.title,
    required this.text,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: muted
            ? const Color(0xFFF6FBF8)
            : context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: context.appSecondaryInk,
              fontFamily: 'Gilroy',
              fontSize: 12.2,
              height: 1,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            text,
            style: TextStyle(
              color: muted ? context.appSecondaryInk : context.appInk,
              fontFamily: 'Gilroy',
              fontSize: 13.5,
              height: 1.28,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackCardActionChip extends StatelessWidget {
  final _TrackCardAction action;
  final Color accent;

  const _TrackCardActionChip({required this.action, required this.accent});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: action.onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: accent.withValues(alpha: 0.16)),
          ),
          alignment: Alignment.center,
          child: Text(
            action.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: accent,
              fontFamily: 'Gilroy',
              fontSize: 12.5,
              height: 1,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }
}

class _HorizontalScrollHint extends StatefulWidget {
  final Widget child;

  const _HorizontalScrollHint({required this.child});

  @override
  State<_HorizontalScrollHint> createState() => _HorizontalScrollHintState();
}

class _HorizontalScrollHintState extends State<_HorizontalScrollHint> {
  final ScrollController _controller = ScrollController();
  bool _showLeadingHint = false;
  bool _showTrailingHint = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_updateHints);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateHints());
  }

  @override
  void didUpdateWidget(covariant _HorizontalScrollHint oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateHints());
  }

  @override
  void dispose() {
    _controller.removeListener(_updateHints);
    _controller.dispose();
    super.dispose();
  }

  void _updateHints() {
    if (!mounted || !_controller.hasClients) return;
    final position = _controller.position;
    if (!position.hasContentDimensions) return;

    final canScroll = position.maxScrollExtent > 1;
    final showLeading = canScroll && position.pixels > 1;
    final showTrailing =
        canScroll && position.pixels < position.maxScrollExtent - 1;

    if (_showLeadingHint == showLeading && _showTrailingHint == showTrailing) {
      return;
    }

    setState(() {
      _showLeadingHint = showLeading;
      _showTrailingHint = showTrailing;
    });
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateHints());

    return Stack(
      fit: StackFit.expand,
      children: [
        SingleChildScrollView(
          controller: _controller,
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: widget.child,
        ),
        if (_showLeadingHint)
          Positioned.fill(
            right: null,
            child: _HorizontalScrollEdgeHint(
              alignment: Alignment.centerLeft,
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              icon: CupertinoIcons.chevron_left,
            ),
          ),
        if (_showTrailingHint)
          Positioned.fill(
            left: null,
            child: _HorizontalScrollEdgeHint(
              alignment: Alignment.centerRight,
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              icon: CupertinoIcons.chevron_right,
            ),
          ),
      ],
    );
  }
}

class _HorizontalScrollEdgeHint extends StatelessWidget {
  final Alignment alignment;
  final Alignment begin;
  final Alignment end;
  final IconData icon;

  const _HorizontalScrollEdgeHint({
    required this.alignment,
    required this.begin,
    required this.end,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: 34,
        alignment: alignment,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: begin,
            end: end,
            colors: const [Colors.white, Color(0x00FFFFFF)],
          ),
        ),
        child: Icon(
          icon,
          size: 14,
          color: context.brandInk.withValues(alpha: 0.75),
        ),
      ),
    );
  }
}

class _TrackDeleteButton extends StatelessWidget {
  final VoidCallback onTap;

  const _TrackDeleteButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tr(context, ru: 'Удалить трек', zh: '删除运单'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFFFE1A1A),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: const Icon(
            CupertinoIcons.trash,
            size: 12,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _TrackProductPreview extends StatelessWidget {
  final String name;
  final int? quantity;
  final List<String> imageUrls;
  final String trackCode;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;

  const _TrackProductPreview({
    required this.name,
    required this.quantity,
    required this.imageUrls,
    required this.trackCode,
    this.onTap,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrls.isNotEmpty;
    final title = name.trim().isNotEmpty ? name.trim() : 'О товаре';
    final countText = quantity != null ? 'Количество: $quantity шт' : null;

    return SizedBox(
      width: 124,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: onTap,
            child: Container(
              width: 124,
              height: 115,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: const Color(0xFFC4C4C4),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x1A000000),
                    offset: Offset(3, 4),
                    blurRadius: 25,
                  ),
                ],
              ),
              child: hasImage
                  ? AppCachedMediaImage(
                      url: imageUrls.first,
                      thumbnailSize: 480,
                      memCacheWidth: 220,
                      memCacheHeight: 220,
                      maxWidthDiskCache: 440,
                      maxHeightDiskCache: 440,
                      fadeInDuration: Duration.zero,
                      fadeOutDuration: Duration.zero,
                      useOldImageOnUrlChange: false,
                      filterQuality: FilterQuality.low,
                      imageBuilder: (context, imageProvider) => DecoratedBox(
                        decoration: BoxDecoration(
                          image: DecorationImage(
                            image: imageProvider,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      errorWidget: (_, _, _) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 24),
                      ),
                    )
                  : const Center(
                      child: Icon(
                        Icons.inventory_2_outlined,
                        size: 28,
                        color: Colors.white,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onEdit,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.appForeground(const Color(0xFF2F2F2F)),
                fontFamily: 'Gilroy',
                fontSize: 16,
                height: 19 / 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (countText != null)
            Text(
              countText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: context.appForeground(const Color(0xFF2F2F2F)),
                fontFamily: 'Gilroy',
                fontSize: 14,
                height: 16 / 14,
                fontWeight: FontWeight.w400,
              ),
            ),
        ],
      ),
    );
  }
}

class _TrackPhotoGrid extends StatelessWidget {
  final List<String> mediaUrls;
  final TrackItem track;
  final ValueChanged<int> onTap;
  final double maxTileSize;

  const _TrackPhotoGrid({
    required this.mediaUrls,
    required this.track,
    required this.onTap,
    this.maxTileSize = 75.5,
  });

  @override
  Widget build(BuildContext context) {
    final visibleUrls = mediaUrls.take(6).toList(growable: false);
    return LayoutBuilder(
      builder: (context, constraints) {
        final gridWidth = constraints.maxWidth.clamp(0.0, maxTileSize * 3 + 20);
        final tileSize = ((gridWidth - 20) / 3).clamp(0.0, maxTileSize);
        return SizedBox(
          width: gridWidth,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < visibleUrls.length; i++)
                GestureDetector(
                  onTap: () => onTap(i),
                  child: Container(
                    width: tileSize,
                    height: tileSize,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: const Color(0xFFC4C4C4),
                      borderRadius: BorderRadius.circular(10),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1A000000),
                          offset: Offset(3, 4),
                          blurRadius: 25,
                        ),
                      ],
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_isVideoUrl(ApiConfig.getMediaUrl(visibleUrls[i])))
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Colors.black.withValues(alpha: 0.45),
                                  Colors.black.withValues(alpha: 0.18),
                                ],
                              ),
                            ),
                          )
                        else
                          AppCachedMediaImage(
                            url: visibleUrls[i],
                            thumbnailSize: 360,
                            memCacheWidth: 180,
                            memCacheHeight: 180,
                            maxWidthDiskCache: 360,
                            maxHeightDiskCache: 360,
                            imageBuilder: (context, imageProvider) =>
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    image: DecorationImage(
                                      image: imageProvider,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                            errorWidget: (_, _, _) => const Center(
                              child: Icon(
                                Icons.broken_image_outlined,
                                size: 20,
                              ),
                            ),
                          ),
                        if (_isVideoUrl(ApiConfig.getMediaUrl(visibleUrls[i])))
                          Center(
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _DropdownItem<T> {
  final T value;
  final String label;

  const _DropdownItem({required this.value, required this.label});
}

/// Компактный dropdown-чип для фильтров в одну строку
class _MiniDropdown<T> extends StatelessWidget {
  final T value;
  final List<_DropdownItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _MiniDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final selected = items.firstWhere(
      (i) => i.value == value,
      orElse: () => items.first,
    );
    return GestureDetector(
      onTap: () {
        showBlurredModalBottomSheet<T>(
          context: context,
          useRootNavigator: true,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: ctx.appBorder(Colors.black12),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 12),
                for (final item in items)
                  TrainingTarget(
                    id: item.value == ViewMode.groups
                        ? 'tracks.view.groups'
                        : 'tracks.view.option.${item.value}',
                    child: ListTile(
                      dense: true,
                      title: Text(
                        item.label,
                        style: TextStyle(
                          fontWeight: item.value == value
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: item.value == value
                              ? context.brandPrimary
                              : Colors.black87,
                          fontSize: 14,
                        ),
                      ),
                      trailing: item.value == value
                          ? Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: context.brandInk,
                            )
                          : null,
                      onTap: () {
                        Navigator.pop(ctx);
                        onChanged(item.value);
                      },
                    ),
                  ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: const Color(0x0A000000),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selected.label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: context.appForeground(Colors.black54),
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.expand_more,
              size: 16,
              color: context.appForeground(Colors.black38),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomDropdown<T> extends StatefulWidget {
  final T value;
  final String label;
  final List<_DropdownItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _CustomDropdown({
    required this.value,
    required this.label,
    required this.items,
    required this.onChanged,
  });

  @override
  State<_CustomDropdown<T>> createState() => _CustomDropdownState<T>();
}

class _CustomDropdownState<T> extends State<_CustomDropdown<T>> {
  late T _selectedValue;
  OverlayEntry? _overlayEntry;
  final LayerLink _layerLink = LayerLink();
  final GlobalKey _targetKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _selectedValue = widget.value;
  }

  @override
  void didUpdateWidget(_CustomDropdown<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _selectedValue = widget.value;
    }
  }

  void _showMenu() {
    final targetContainer = ProviderScope.containerOf(context, listen: false);
    final renderBox =
        _targetKey.currentContext?.findRenderObject() as RenderBox?;
    final double menuWidth = renderBox?.size.width ?? 200;
    _overlayEntry = OverlayEntry(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _hideMenu,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              child: CompositedTransformFollower(
                link: _layerLink,
                showWhenUnlinked: false,
                offset: const Offset(0, 50),
                child: GestureDetector(
                  onTap: () {},
                  child: Material(
                    elevation: 8,
                    borderRadius: BorderRadius.circular(14),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: menuWidth,
                        constraints: BoxConstraints(
                          maxHeight:
                              MediaQuery.of(context).size.height *
                              0.4, // 40% of screen height
                        ),
                        decoration: BoxDecoration(
                          color: context.appSurface(Colors.white),
                        ),
                        child: ListView(
                          padding: EdgeInsets.zero,
                          shrinkWrap: true,
                          physics: const ClampingScrollPhysics(),
                          children: widget.items.asMap().entries.map((entry) {
                            final index = entry.key;
                            final item = entry.value;
                            final isFirst = index == 0;
                            final isLast = index == widget.items.length - 1;

                            final option = InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedValue = item.value;
                                });
                                widget.onChanged(item.value);
                                _overlayEntry?.remove();
                                _overlayEntry = null;
                              },
                              // Добавляем borderRadius для InkWell эффекта
                              borderRadius: BorderRadius.vertical(
                                top: isFirst
                                    ? const Radius.circular(14)
                                    : Radius.zero,
                                bottom: isLast
                                    ? const Radius.circular(14)
                                    : Radius.zero,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: _selectedValue == item.value
                                      ? context.brandPrimary.withValues(
                                          alpha: 0.1,
                                        )
                                      : Colors.transparent,
                                  // Добавляем borderRadius для первого/последнего элемента
                                  borderRadius: BorderRadius.vertical(
                                    top: isFirst
                                        ? const Radius.circular(14)
                                        : Radius.zero,
                                    bottom: isLast
                                        ? const Radius.circular(14)
                                        : Radius.zero,
                                  ),
                                ),
                                child: Text(
                                  item.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: _selectedValue == item.value
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: _selectedValue == item.value
                                        ? context.brandPrimary
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                            );
                            return item.value == ViewMode.groups
                                ? UncontrolledProviderScope(
                                    container: targetContainer,
                                    child: TrainingTarget(
                                      id: 'tracks.view.groups',
                                      child: option,
                                    ),
                                  )
                                : option;
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    Overlay.of(context).insert(_overlayEntry!);
  }

  void _hideMenu() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  @override
  void dispose() {
    _hideMenu();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedLabel = widget.items
        .firstWhere(
          (item) => item.value == _selectedValue,
          orElse: () => _DropdownItem(value: _selectedValue, label: 'N/A'),
        )
        .label;

    return CompositedTransformTarget(
      link: _layerLink,
      child: GestureDetector(
        onTap: () {
          if (_overlayEntry == null) {
            _showMenu();
          } else {
            _hideMenu();
          }
        },
        child: Container(
          key: _targetKey,
          decoration: BoxDecoration(
            color: context.appSurface(Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.grey.shade300, width: 1),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.label,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF999999),
                        fontWeight: FontWeight.w500,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      selectedLabel,
                      style: TextStyle(
                        fontSize: 14,
                        color: context.appForeground(Colors.black87),
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ],
                ),
              ),
              Icon(
                _overlayEntry != null
                    ? Icons.keyboard_arrow_up_rounded
                    : Icons.keyboard_arrow_down_rounded,
                color: context.brandInk,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionChipButton extends StatelessWidget {
  final IconData? icon;
  final String? label;
  final VoidCallback? onPressed;
  final bool isDestructive;

  const _ActionChipButton({
    this.icon,
    this.label,
    required this.onPressed,
    this.isDestructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final gradient = context.brandGradient;
    final destructiveGradient = const LinearGradient(
      colors: [Color(0xFFFF5252), Color(0xFFD32F2F)],
    );
    final activeGradient = isDestructive ? destructiveGradient : gradient;
    final activeColor = isDestructive
        ? const Color(0xFFD32F2F)
        : context.brandPrimary;
    final isDisabled = onPressed == null;

    // Icon-only button (circular) — fallback if no label
    if (label == null && icon != null) {
      return Opacity(
        opacity: isDisabled ? 0.45 : 1,
        child: Container(
          decoration: BoxDecoration(
            gradient: activeGradient,
            shape: BoxShape.circle,
          ),
          padding: const EdgeInsets.all(1.5),
          child: Material(
            color: context.appSurface(Colors.white),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onPressed,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Icon(icon, size: 18, color: activeColor),
              ),
            ),
          ),
        ),
      );
    }

    // Text-only or text+icon button — compact chip style
    return Opacity(
      opacity: isDisabled ? 0.45 : 1,
      child: Material(
        color: isDestructive
            ? const Color(0x14FF5252)
            : const Color(0x0A000000),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 14, color: activeColor.withOpacity(0.7)),
                  const SizedBox(width: 4),
                ],
                if (label != null)
                  Text(
                    label!,
                    style: TextStyle(
                      color: isDestructive ? activeColor : Colors.black54,
                      fontWeight: FontWeight.w500,
                      fontSize: 14,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupBucket {
  final TrackAssembly? assembly;
  final List<TrackItem> tracks;

  _GroupBucket({required this.assembly, required this.tracks});

  DateTime get latestDate {
    var latest = DateTime.fromMillisecondsSinceEpoch(0);
    for (final t in tracks) {
      if (t.date.isAfter(latest)) latest = t.date;
    }
    return latest;
  }
}

Widget _outlinedInput(
  BuildContext context,
  TextEditingController controller, {
  String? hint,
  FocusNode? focusNode,
  Widget? suffixIcon,
  bool enabled = true,
  TextInputType? keyboardType,
  List<TextInputFormatter>? inputFormatters,
  ValueChanged<String>? onChanged,
  TextInputAction? textInputAction,
  int maxLines = 1,
}) {
  return AppGradientInputFrame(
    child: TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      textInputAction: textInputAction,
      maxLines: maxLines,
      decoration: InputDecoration(
        hintText: hint,
        suffixIcon: suffixIcon,
        hintStyle: const TextStyle(
          fontSize: 14,
          color: Color(0xFF999999),
          fontWeight: FontWeight.w500,
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
      ),
    ),
  );
}

class _ProductInfo {
  final String name;
  final int? quantity;
  final String? priceCny;
  final List<String> images;

  _ProductInfo({
    required this.name,
    required this.quantity,
    required this.priceCny,
    required this.images,
  });

  ProductInfo toProduct() => ProductInfo(
    name: name,
    quantity: quantity ?? 1,
    priceCny: priceCny,
    imageUrl: images.firstOrNull,
  );
}

class _DeliveryOptionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _DeliveryOptionCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected
                ? accent.withValues(alpha: 0.10)
                : const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected
                  ? accent.withValues(alpha: 0.24)
                  : Colors.black.withValues(alpha: 0.045),
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.12),
                      blurRadius: 14,
                      spreadRadius: -8,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isSelected
                      ? accent.withValues(alpha: 0.14)
                      : context.appInset(const Color(0xFFF8FAFC)),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(
                  icon,
                  color: isSelected ? accent : context.appSecondaryInk,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isSelected ? accent : context.appInk,
                        fontFamily: 'Gilroy',
                        fontSize: 15,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontFamily: 'Gilroy',
                        fontSize: 12.5,
                        height: 1.15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: isSelected ? accent : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected
                        ? accent
                        : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 18,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Определяет, является ли URL видео-файлом
bool _isVideoUrl(String url) {
  final lower = (Uri.tryParse(url)?.path ?? url).toLowerCase();
  return lower.endsWith('.mp4') ||
      lower.endsWith('.m4v') ||
      lower.endsWith('.webm') ||
      lower.endsWith('.mov');
}

class _TrackInfoSectionsSurface extends StatelessWidget {
  final List<Widget> children;

  const _TrackInfoSectionsSurface({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// Сворачиваемый блок «Заметка»
class _CollapsibleNote extends StatefulWidget {
  final String text;
  final VoidCallback? onEdit;

  const _CollapsibleNote({required this.text, this.onEdit});

  @override
  State<_CollapsibleNote> createState() => _CollapsibleNoteState();
}

class _CollapsibleNoteState extends State<_CollapsibleNote> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 14,
            spreadRadius: -8,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            behavior: HitTestBehavior.opaque,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: accent.withValues(alpha: 0.14)),
                  ),
                  child: Icon(
                    Icons.sticky_note_2_rounded,
                    size: 18,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          context,
                          ru: 'Заметка',
                          en: 'Note',
                          be: 'Нататка',
                          zh: '注 注 注 注注注',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.appInk,
                          fontFamily: 'Gilroy',
                          fontWeight: FontWeight.w900,
                          fontSize: 14.5,
                          height: 1.05,
                          letterSpacing: -0.05,
                        ),
                      ),
                      if (!_expanded) ...[
                        const SizedBox(height: 4),
                        Text(
                          widget.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appSecondaryInk,
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.onEdit != null) ...[
                  const SizedBox(width: 8),
                  _TrackTaskIconButton(
                    icon: Icons.edit_outlined,
                    color: accent,
                    onTap: widget.onEdit!,
                  ),
                ],
                const SizedBox(width: 6),
                _TrackTaskChevronButton(expanded: _expanded),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.appInset(const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.black.withValues(alpha: 0.035),
                        ),
                      ),
                      child: Text(
                        widget.text,
                        style: TextStyle(
                          color: context.appInk,
                          fontFamily: 'Gilroy',
                          fontSize: 13.5,
                          height: 1.28,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _TrackSpItemsBlock extends StatelessWidget {
  final List<TrackSpItem> items;

  const _TrackSpItemsBlock({required this.items});

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;
    final visibleItems = items.take(3).toList();
    final firstPurchase = items
        .map((item) => item.purchase?.title.trim())
        .whereType<String>()
        .where((title) => title.isNotEmpty)
        .firstOrNull;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.14)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: context
                      .appSurface(Colors.white)
                      .withValues(alpha: 0.86),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: accent.withValues(alpha: 0.12)),
                ),
                child: Icon(Icons.groups_2_rounded, color: accent, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      firstPurchase ?? 'Совместная покупка',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.appInk,
                        fontFamily: 'Gilroy',
                        fontSize: 14.5,
                        height: 1.05,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      items.length == 1
                          ? 'Трек привязан к товару СП'
                          : 'Трек привязан к товарам СП: ${items.length}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: context.appSecondaryInk,
                        fontFamily: 'Gilroy',
                        fontSize: 12.5,
                        height: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < visibleItems.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _TrackSpItemRow(item: visibleItems[i]),
          ],
          if (items.length > visibleItems.length) ...[
            const SizedBox(height: 8),
            Text(
              tr(
                context,
                ru: '+ ещё ${items.length - visibleItems.length} товар(а)',
                en: '+ ${items.length - visibleItems.length} goods(s)',
                be: '+ яшчэ ${items.length - visibleItems.length} тавар(а)',
                zh: '+${items.length - visibleItems.length}货物',
              ),
              style: TextStyle(
                color: accent,
                fontFamily: 'Gilroy',
                fontSize: 12.5,
                height: 1.1,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TrackSpItemRow extends StatelessWidget {
  final TrackSpItem item;

  const _TrackSpItemRow({required this.item});

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;
    final thumbnailUrl = item.media
        .map(
          (media) => (media.thumbnailUrl?.isNotEmpty == true)
              ? media.thumbnailUrl!
              : media.url,
        )
        .where((url) => url.trim().isNotEmpty)
        .firstOrNull;
    final customerName = item.customer?.fullName.trim();
    final priceLabel = _formatSpItemMoney(item);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TrackSpItemPreview(url: thumbnailUrl, trackTitle: item.title),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.appInk,
                    fontFamily: 'Gilroy',
                    fontSize: 13.5,
                    height: 1.12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    if (customerName != null && customerName.isNotEmpty)
                      _TrackSpMiniPill(
                        icon: Icons.person_outline_rounded,
                        label: customerName,
                      ),
                    _TrackSpMiniPill(
                      icon: Icons.inventory_2_outlined,
                      label: tr(
                        context,
                        ru: '${item.quantity} шт',
                        en: '${item.quantity} pcs',
                        be: '${item.quantity} шт',
                        zh: '${item.quantity} 件',
                      ),
                    ),
                    _TrackSpMiniPill(
                      icon: Icons.verified_outlined,
                      label: _spItemStatusLabel(item.status),
                    ),
                    if (priceLabel != null)
                      _TrackSpMiniPill(
                        icon: Icons.payments_outlined,
                        label: priceLabel,
                        highlighted: true,
                      ),
                  ],
                ),
                if ((item.linkComment ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    item.linkComment!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.appSecondaryInk,
                      fontFamily: 'Gilroy',
                      fontSize: 12,
                      height: 1.18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if ((item.sourceUrl ?? '').trim().isNotEmpty) ...[
            const SizedBox(width: 8),
            Icon(
              Icons.link_rounded,
              color: accent.withValues(alpha: 0.72),
              size: 18,
            ),
          ],
        ],
      ),
    );
  }
}

class _TrackSpItemPreview extends StatelessWidget {
  final String? url;
  final String trackTitle;

  const _TrackSpItemPreview({this.url, required this.trackTitle});

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;
    final imageUrl = url?.trim();
    if (imageUrl == null || imageUrl.isEmpty) {
      return Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(Icons.shopping_bag_outlined, color: accent, size: 22),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        final photo = PhotoItem(
          url: imageUrl,
          date: DateTime.now(),
          trackingNumber: trackTitle,
        );
        Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(
            fullscreenDialog: true,
            builder: (_) => PhotoViewerScreen(
              item: photo,
              allPhotos: [photo],
              initialIndex: 0,
            ),
          ),
        );
      },
      child: Container(
        width: 48,
        height: 48,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(15),
        ),
        child: AppCachedMediaImage(
          url: imageUrl,
          thumbnailSize: 240,
          memCacheWidth: 120,
          memCacheHeight: 120,
          maxWidthDiskCache: 240,
          maxHeightDiskCache: 240,
          fadeInDuration: Duration.zero,
          fadeOutDuration: Duration.zero,
          filterQuality: FilterQuality.low,
          imageBuilder: (_, imageProvider) => DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(image: imageProvider, fit: BoxFit.cover),
            ),
          ),
          placeholder: (_, _) => Center(
            child: Icon(Icons.shopping_bag_outlined, color: accent, size: 20),
          ),
          errorWidget: (_, _, _) => Center(
            child: Icon(Icons.broken_image_outlined, color: accent, size: 20),
          ),
        ),
      ),
    );
  }
}

class _TrackSpMiniPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlighted;

  const _TrackSpMiniPill({
    required this.icon,
    required this.label,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    final accent = context.brandPrimary;
    final color = highlighted ? accent : context.appSecondaryInk;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
      decoration: BoxDecoration(
        color: highlighted
            ? accent.withValues(alpha: 0.10)
            : context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlighted
              ? accent.withValues(alpha: 0.14)
              : Colors.black.withValues(alpha: 0.035),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontFamily: 'Gilroy',
                fontSize: 11.5,
                height: 1,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String? _formatSpItemMoney(TrackSpItem item) {
  final rubTotal =
      (item.clientPriceRub ?? 0) +
      (item.shippingCostRub ?? 0) +
      (item.additionalExpensesRub ?? 0);
  if (rubTotal > 0) {
    return '${_compactAmount(rubTotal)} ₽';
  }
  if ((item.clientPriceYuan ?? 0) > 0) {
    return '¥${_compactAmount(item.clientPriceYuan!)}';
  }
  return null;
}

String _compactAmount(double value) {
  final formatter = value % 1 == 0
      ? NumberFormat('#,##0', 'ru')
      : NumberFormat('#,##0.##', 'ru');
  return formatter.format(value);
}

String _spItemStatusLabel(String status) {
  switch (status) {
    case 'requested':
      return 'Запрошен';
    case 'need_info':
      return 'Нужны данные';
    case 'approved':
      return 'Подтверждён';
    case 'purchased':
      return 'Выкуплен';
    case 'not_purchased':
      return 'Не выкуплен';
    case 'cancelled':
      return 'Отменён';
    case 'in_transit':
      return 'В пути';
    case 'arrived':
      return 'Прибыл';
    case 'sorted':
      return 'Разобран';
    case 'ready_to_ship':
      return 'Готов к отправке';
    case 'sent_to_customer':
      return 'Отправлен клиенту';
    case 'delivered':
      return 'Доставлен';
    default:
      return status.isEmpty ? 'СП' : status;
  }
}

/// Инлайн блок «О товаре» — всегда развёрнут, под датой трека
class _ProductInfoInline extends StatelessWidget {
  final String name;
  final int? quantity;
  final String? priceCny;
  final List<String> imageUrls;
  final String trackCode;
  final VoidCallback? onEdit;

  const _ProductInfoInline({
    required this.name,
    this.quantity,
    this.priceCny,
    required this.imageUrls,
    required this.trackCode,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final hasImages = imageUrls.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Название + количество + карандаш
        Row(
          children: [
            if (name.isNotEmpty)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onEdit,
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: context.appForeground(Colors.black87),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            if (quantity != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  tr(
                    context,
                    ru: '$quantity шт',
                    en: '$quantity pcs',
                    be: '$quantity шт',
                    zh: '$quantity 件',
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.blue,
                  ),
                ),
              ),
            ],
            if (onEdit != null) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: onEdit,
                child: Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: context.appForeground(Colors.black45),
                ),
              ),
            ],
          ],
        ),
        if (priceCny case final price?) Text(_productUnitPrice(context, price)),
        if (hasImages) ...[
          const SizedBox(height: 6),
          GestureDetector(
            onTap: () {
              final photo = PhotoItem(
                url: imageUrls.first,
                date: DateTime.now(),
                trackingNumber: trackCode,
              );
              Navigator.of(context, rootNavigator: true).push(
                MaterialPageRoute<void>(
                  fullscreenDialog: true,
                  builder: (_) => PhotoViewerScreen(
                    item: photo,
                    allPhotos: [photo],
                    initialIndex: 0,
                  ),
                ),
              );
            },
            child: Container(
              width: double.infinity,
              height: 120,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: AppCachedMediaImage(
                url: imageUrls.first,
                thumbnailSize: 480,
                memCacheWidth: 320,
                memCacheHeight: 240,
                maxWidthDiskCache: 640,
                maxHeightDiskCache: 480,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                useOldImageOnUrlChange: false,
                filterQuality: FilterQuality.low,
                imageBuilder: (_, imageProvider) => DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(
                      image: imageProvider,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                errorWidget: (_, _, _) => const Center(
                  child: Icon(Icons.broken_image_outlined, size: 24),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// Сворачиваемый блок вопроса по треку
class _CollapsibleQuestion extends StatefulWidget {
  final String title;
  final String statusLabel;
  final Color statusColor;
  final String question;
  final String? answer;
  final List<String> answerPhotoUrls;
  final String trackCode;
  final String createdAt;
  final String? answeredAt;
  final bool canCancel;
  final VoidCallback? onCancel;

  const _CollapsibleQuestion({
    required this.title,
    required this.statusLabel,
    required this.statusColor,
    required this.question,
    this.answer,
    this.answerPhotoUrls = const [],
    required this.trackCode,
    required this.createdAt,
    this.answeredAt,
    this.canCancel = false,
    this.onCancel,
  });

  @override
  State<_CollapsibleQuestion> createState() => _CollapsibleQuestionState();
}

class _CollapsibleQuestionState extends State<_CollapsibleQuestion>
    with SingleTickerProviderStateMixin {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final accent = widget.statusColor;
    final preview = widget.question.trim();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.appSurface(Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.035),
            blurRadius: 14,
            spreadRadius: -8,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => setState(() => _expanded = !_expanded),
            behavior: HitTestBehavior.opaque,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _QuestionBadge(color: accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: context.appInk,
                                fontFamily: 'Gilroy',
                                fontWeight: FontWeight.w900,
                                fontSize: 14.5,
                                height: 1.05,
                                letterSpacing: -0.05,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 116),
                            child: _TaskStatusBadge(
                              text: widget.statusLabel,
                              color: accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _QuestionMetaPill(
                            icon: CupertinoIcons.clock,
                            text: widget.createdAt,
                            color: context.appSecondaryInk,
                          ),
                          if (widget.answeredAt != null)
                            _QuestionMetaPill(
                              icon: CupertinoIcons.checkmark_alt_circle,
                              text: widget.answeredAt!,
                              color: const Color(0xFF27C47A),
                            ),
                        ],
                      ),
                      if (!_expanded && preview.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Text(
                          preview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appSecondaryInk,
                            fontFamily: 'Gilroy',
                            fontWeight: FontWeight.w600,
                            fontSize: 12.5,
                            height: 1.18,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (widget.canCancel) ...[
                  const SizedBox(width: 8),
                  _TrackTaskIconButton(
                    icon: Icons.delete_outline_rounded,
                    color: Colors.redAccent,
                    onTap: widget.onCancel,
                  ),
                ],
                const SizedBox(width: 6),
                _TrackTaskChevronButton(expanded: _expanded),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.question.isNotEmpty)
                          _QuestionTextPanel(
                            title: tr(
                              context,
                              ru: 'Вопрос',
                              en: 'Question',
                              be: 'Пытанне',
                              zh: '问 问 问题',
                            ),
                            text: widget.question,
                          ),
                        if (widget.answer?.trim().isNotEmpty == true) ...[
                          const SizedBox(height: 8),
                          _QuestionTextPanel(
                            title: tr(
                              context,
                              ru: 'Ответ склада',
                              en: 'Warehouse reply',
                              be: 'Адказ склада',
                              zh: '仓库回复',
                            ),
                            text: widget.answer!.trim(),
                            muted: true,
                          ),
                        ],
                        if (widget.answerPhotoUrls.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          _QuestionAnswerPhotoGrid(
                            urls: widget.answerPhotoUrls,
                            trackCode: widget.trackCode,
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
