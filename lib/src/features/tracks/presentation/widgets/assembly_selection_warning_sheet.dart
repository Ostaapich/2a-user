import 'package:flutter/material.dart';

import '../../../../core/utils/locale_text.dart';
import '../../domain/track_item.dart';
import 'track_sheet_surface.dart';

enum AssemblyTrackRestriction {
  warehouseArrival,
  photoPending,
  photoCooldown,
  returnRequested,
  unavailable;

  bool get canSelectForReview => switch (this) {
    warehouseArrival || photoPending || photoCooldown => true,
    returnRequested || unavailable => false,
  };
}

class AssemblySelectionWarningSheet extends StatefulWidget {
  const AssemblySelectionWarningSheet({
    super.key,
    required this.blockedTracks,
    required this.canContinue,
    required this.cancelPhotoRequest,
  });

  final Map<TrackItem, AssemblyTrackRestriction> blockedTracks;
  final bool canContinue;
  final Future<bool> Function(TrackItem, PhotoRequest) cancelPhotoRequest;

  @override
  State<AssemblySelectionWarningSheet> createState() =>
      _AssemblySelectionWarningSheetState();
}

class _AssemblySelectionWarningSheetState
    extends State<AssemblySelectionWarningSheet> {
  final _cancelledRequests = <int>{};
  int? _cancellingRequest;
  int? _failedRequest;

  Future<void> _cancelPhoto(TrackItem track, PhotoRequest request) async {
    setState(() {
      _cancellingRequest = request.id;
      _failedRequest = null;
    });
    final cancelled = await widget.cancelPhotoRequest(track, request);
    if (!mounted) return;
    setState(() {
      _cancellingRequest = null;
      if (cancelled) {
        _cancelledRequests.add(request.id);
      } else {
        _failedRequest = request.id;
      }
    });
  }

  AssemblyTrackRestriction _currentRestriction(
    TrackItem track,
    AssemblyTrackRestriction restriction,
  ) {
    if (restriction != AssemblyTrackRestriction.photoPending) {
      return restriction;
    }
    final activeRequests = track.photoRequests.where(
      (request) => request.isActive,
    );
    if (activeRequests.isNotEmpty &&
        activeRequests.every(
          (request) => _cancelledRequests.contains(request.id),
        )) {
      return AssemblyTrackRestriction.photoCooldown;
    }
    return restriction;
  }

  (String, String?) _sectionText(
    AssemblyTrackRestriction restriction,
  ) => switch (restriction) {
    AssemblyTrackRestriction.warehouseArrival => (
      tr(context, ru: 'Приняты сегодня', zh: '今天入库'),
      tr(
        context,
        ru: 'Можно добавить завтра по времени склада в Китае.',
        zh: '按中国仓库时间，明天可加入打包。',
      ),
    ),
    AssemblyTrackRestriction.photoPending => (
      tr(context, ru: 'Ожидают фотоотчёта', zh: '等待拍照'),
      tr(
        context,
        ru: 'Лучше дождаться фото. Отмена не ускорит отправку. Груз уже в зоне съёмки, и складу понадобится время, чтобы его найти.',
        zh: '建议等待照片。取消申请不会加快发货：货物已在拍照区，仓库需要时间查找。',
      ),
    ),
    AssemblyTrackRestriction.photoCooldown => (
      tr(context, ru: 'Фотоотчёт закрыт сегодня', zh: '拍照申请今天已结束'),
      tr(
        context,
        ru: 'После выполнения или отмены можно добавить трек завтра по времени склада в Китае.',
        zh: '完成或取消拍照后，按中国仓库时间明天可加入打包。',
      ),
    ),
    AssemblyTrackRestriction.returnRequested => (
      tr(context, ru: 'Запрошен возврат', zh: '已申请退货'),
      null,
    ),
    AssemblyTrackRestriction.unavailable => (
      tr(context, ru: 'Статус трека изменился', zh: '运单状态已变更'),
      null,
    ),
  };

  @override
  Widget build(BuildContext context) {
    final sections = <AssemblyTrackRestriction, List<TrackItem>>{};
    for (final entry in widget.blockedTracks.entries) {
      final restriction = _currentRestriction(entry.key, entry.value);
      (sections[restriction] ??= []).add(entry.key);
    }
    final cancelling = _cancellingRequest != null;
    return PopScope(
      canPop: !cancelling,
      child: TrackSheetSurface(
        icon: Icons.info_outline_rounded,
        title: tr(context, ru: 'Треки недоступны', zh: '部分运单暂不可打包'),
        subtitle: tr(
          context,
          ru: 'Эти треки пока нельзя добавить в сборку.',
          zh: '以下运单暂时无法加入打包。',
        ),
        showHandle: false,
        footer: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.canContinue)
              TrackSheetPrimaryButton(
                label: tr(
                  context,
                  ru: 'Продолжить без этих треков',
                  zh: '跳过这些运单并继续',
                ),
                icon: Icons.arrow_forward_rounded,
                onTap: cancelling
                    ? null
                    : () => Navigator.of(context).pop(true),
              ),
            OutlinedButton(
              onPressed: cancelling
                  ? null
                  : () => Navigator.of(context).pop(false),
              child: Text(tr(context, ru: 'Подождать', zh: '等待')),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final restriction in AssemblyTrackRestriction.values)
              if (sections[restriction] case final tracks?)
                _buildSection(restriction, tracks),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(
    AssemblyTrackRestriction restriction,
    List<TrackItem> tracks,
  ) {
    final (title, description) = _sectionText(restriction);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          if (description != null) ...[
            const SizedBox(height: 4),
            Text(description, style: theme.textTheme.bodySmall),
          ],
          for (final track in tracks) ...[
            const SizedBox(height: 8),
            Text(track.code, style: theme.textTheme.bodyMedium),
            if (restriction == AssemblyTrackRestriction.photoPending)
              for (final request in track.photoRequests)
                if (request.canChange &&
                    !_cancelledRequests.contains(request.id)) ...[
                  TextButton(
                    onPressed: _cancellingRequest == null
                        ? () => _cancelPhoto(track, request)
                        : null,
                    child: Text(
                      _cancellingRequest == request.id
                          ? tr(context, ru: 'Отменяем запрос…', zh: '正在取消…')
                          : tr(context, ru: 'Отменить фотоотчёт', zh: '取消拍照申请'),
                    ),
                  ),
                  if (_failedRequest == request.id)
                    Text(
                      tr(
                        context,
                        ru: 'Не удалось отменить фотоотчёт. Возможно, склад уже начал съёмку.',
                        zh: '无法取消拍照申请，仓库可能已开始拍照。',
                      ),
                    ),
                ],
          ],
        ],
      ),
    );
  }
}
