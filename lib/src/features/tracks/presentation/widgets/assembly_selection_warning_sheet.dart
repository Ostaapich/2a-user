import 'package:flutter/material.dart';

import '../../../../core/ui/cargo_design.dart';
import '../../../../core/utils/locale_text.dart';
import '../../domain/track_item.dart';
import 'cargo_assembly_sheet.dart';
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
    final design = CargoDesign(context);
    final wait = OutlinedButton(
      onPressed: cancelling ? null : () => Navigator.of(context).pop(false),
      style: design.outline(radius: 12, height: 48),
      child: Text(tr(context, ru: 'Подождать', zh: '等待')),
    );
    return PopScope(
      canPop: !cancelling,
      child: TrackSheetSurface(
        cargo: true,
        icon: Icons.info_outline_rounded,
        title: tr(context, ru: 'Создать сборку', zh: '创建集运单'),
        subtitle: '',
        header: CargoAssemblyHeader(
          step: 1,
          label: tr(context, ru: 'Проверка треков', zh: '检查运单'),
        ),
        sectionGap: 12,
        footerBottom: 22,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        footer: widget.canContinue
            ? CargoAssemblyActions(
                backWidth: 104,
                back: wait,
                next: FilledButton(
                  onPressed: cancelling
                      ? null
                      : () => Navigator.of(context).pop(true),
                  style: cargoAssemblyPrimary(design),
                  child: Text(
                    tr(context, ru: 'Продолжить без них', zh: '跳过并继续'),
                  ),
                ),
              )
            : wait,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            CargoModalNotice(
              icon: Icons.warning_amber_rounded,
              warning: true,
              title: widget.canContinue
                  ? tr(context, ru: 'Часть треков недоступна', zh: '部分运单暂不可打包')
                  : tr(context, ru: 'Треки недоступны', zh: '运单暂不可打包'),
              message: widget.canContinue
                  ? tr(
                      context,
                      ru: 'Можно продолжить с остальными треками.',
                      zh: '可以继续处理其余运单。',
                    )
                  : tr(
                      context,
                      ru: 'Эти треки пока нельзя добавить в сборку.',
                      zh: '以下运单暂时无法加入打包。',
                    ),
            ),
            Text(
              tr(context, ru: 'Пока недоступны', zh: '暂不可选'),
              style: design.text(15, FontWeight.w800, lineHeight: 20),
            ),
            Material(
              color: design.inset,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: design.border),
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
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final track in tracks) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Expanded(
                      child: Text(
                        track.code,
                        style: design.text(14, FontWeight.w800, lineHeight: 18),
                      ),
                    ),
                    Flexible(
                      child: Text(
                        title,
                        textAlign: TextAlign.end,
                        style: design.text(
                          12,
                          FontWeight.w800,
                          color: design.statusInk('return_requested'),
                          lineHeight: 16,
                        ),
                      ),
                    ),
                  ],
                ),
                if (description != null)
                  Text(
                    description,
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
          if (restriction == AssemblyTrackRestriction.photoPending)
            for (final request in track.photoRequests)
              if (request.canChange && !_cancelledRequests.contains(request.id))
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 1, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 4,
                    children: [
                      OutlinedButton(
                        style: design.outline(radius: 12, height: 48),
                        onPressed: _cancellingRequest == null
                            ? () => _cancelPhoto(track, request)
                            : null,
                        child: Text(
                          _cancellingRequest == request.id
                              ? tr(context, ru: 'Отменяем запрос…', zh: '正在取消…')
                              : tr(
                                  context,
                                  ru: 'Отменить запрос на фото',
                                  zh: '取消拍照申请',
                                ),
                        ),
                      ),
                      if (_failedRequest == request.id)
                        Text(
                          tr(
                            context,
                            ru: 'Не удалось отменить фотоотчёт. Возможно, склад уже начал съёмку.',
                            zh: '无法取消拍照申请，仓库可能已开始拍照。',
                          ),
                          style: design.text(
                            13,
                            FontWeight.w700,
                            color: design.statusInk('returned'),
                          ),
                        ),
                    ],
                  ),
                ),
        ],
      ],
    );
  }
}
