import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'journey_parcel.dart';
import 'progress.dart';
import 'warehouse_viewport.dart';
import 'native_surface.dart'
    if (dart.library.js_interop) 'web_surface.dart'
    as platform;

ImageProvider modelPreview(String id) => AssetImage('assets/korobysh/$id.png');
Future<bool> openViewer(BuildContext context, Uri link) =>
    platform.openViewer(context, link);

const defaultHit = Rect.fromLTRB(.443, .465, .553, .657);

Rect? parseDragonHit(String event) {
  if (!event.startsWith('hit:')) return null;
  final parts = event.substring(4).split(',');
  if (parts.length != 4) return null;
  final values = parts.map((s) => double.tryParse(s) ?? double.nan).toList();
  if (!values.every((v) => v >= 0 && v <= 1)) return null;
  final rect = Rect.fromLTRB(values[0], values[1], values[2], values[3]);
  return rect.isEmpty ? null : rect;
}

Map<String, Object> dragonState(GameProgress game) => {
  'profession': game.journey.outfit?.name ?? '',
  'dirty': game.level(Need.bath) <= 45,
  'hungry': game.level(Need.food) <= 45,
  'bored': game.level(Need.fun) <= 45,
  'wear': game.activeIn(Department.wear),
  if (game.reaction case final event?) 'reaction': event,
};

// Only the fictional waybill is allowed through this bridge. In particular a
// drill must use its own parcel and never the unfinished delivery underneath.
Map<String, Object> _lessonVisuals(
  GameProgress game,
  Lesson lesson, {
  required bool practice,
  required int practiceIndex,
  required bool parcelOpened,
  required bool replacementArrived,
  required bool rackHint,
  required int sortingRound,
  int? photoFrame,
}) {
  final parcel = JourneyParcel.forGame(
    game,
    practiceIndex: practice ? practiceIndex : null,
  );
  final requested = practice
      ? parcel.practiceRequested
      : game.journey.requested;
  final inspecting = lesson.scene == 'photo';
  final delivered = lesson.scene == 'home';
  final replaced = lesson == Lesson.defect && replacementArrived;
  final substituted =
      (inspecting && !replaced) ||
      (delivered && parcel.wrongAtHome(requested: requested));
  return {
    if (lesson.scene == 'storage' || lesson == Lesson.assembly) ...{
      'cells': parcel.storageLabels,
      if (lesson != Lesson.storage || rackHint) 'cell': parcel.storageIndex,
    },
    if (lesson == Lesson.noCode) ...{
      'claims': [
        for (final label in parcel.claimLabels)
          label.substring(label.length - 4),
      ],
      if (rackHint) 'claim': parcel.claimIndex,
    },
    if ((lesson == Lesson.sorting && rackHint) || lesson == Lesson.cart)
      'row': lesson == Lesson.cart
          ? parcel.row
          : parcel.sortingRows[sortingRound.clamp(0, 2)],
    if (inspecting || delivered || lesson.scene == 'desk') ...{
      'white': substituted && parcel.wrongColor,
      'model': substituted ? parcel.sentModel : parcel.model,
      'size': substituted ? parcel.sentSize : parcel.shoeSize,
    },
    if (inspecting && photoFrame != null) 'photoFrame': photoFrame,
    if (delivered)
      'opened':
          lesson == Lesson.finish || lesson == Lesson.home && parcelOpened,
    if (lesson.index >= Lesson.packing.index) 'extra': parcel.extra.name,
  };
}

/// Send only visual state to the local renderer, never the owner's inventory.
class LiveScene extends StatelessWidget {
  const LiveScene({
    this.lesson,
    this.camera,
    this.practice = false,
    this.practiceIndex = 0,
    this.parcelOpened = false,
    this.replacementArrived = false,
    this.rackHint = false,
    this.sortingRound = 0,
    this.photoFrame,
    super.key,
    required this.guest,
    this.gateOpen,
    required this.onHit,
    required this.motionDisabled,
    required this.helped,
    required this.greetings,
    required this.zone,
    required this.action,
    required this.paused,
    required this.game,
    required this.still,
  });
  final bool? gateOpen;
  final Lesson? lesson;
  final WarehouseCamera? camera;
  final bool practice;
  final int practiceIndex, sortingRound;
  final int? photoFrame;
  final bool parcelOpened, replacementArrived, rackHint;
  final bool guest, helped, paused, motionDisabled;
  final ValueChanged<Rect> onHit;
  final String zone;
  final int greetings, action;
  final GameProgress game;
  final Widget still;

  Map<String, Object?> get visualState => {
    'helped': helped,
    'greetings': greetings,
    'zone': zone,
    'action': action,
    'paused': paused,
    if (!guest) ...{
      if (gateOpen != null) 'gateOpen': gateOpen!,
      'mess': game.level(Need.order) <= 45,
      ...dragonState(game),
      if (!game.isGuest) ...{
        'lesson': lesson?.scene ?? '',
        'warehouseLevel': game.levelNumber,
        'mastered': game.masteredCount,
        if (lesson case final step?) ...{
          'profession': step.role.name,
          'workshop': _lessonVisuals(
            game,
            step,
            practice: practice,
            practiceIndex: practiceIndex,
            parcelOpened: parcelOpened,
            replacementArrived: replacementArrived,
            rackHint: game.skillMode == SkillMode.beginner || rackHint,
            sortingRound: sortingRound,
            photoFrame: photoFrame,
          ),
        },
      },
      'paidDay': game.paidDay,
      'motionDisabled': motionDisabled,
      'lease': game.daysLeft > 0,
      'gear': game.activeIn(Department.upgrades),
      'scanner': game.uses(Goods.scanner),
      'design': game.activeIn(Department.design).firstOrNull ?? -1,
    },
  };

  @override
  Widget build(BuildContext context) => platform.surface(
    guest ? 'visit' : 'warehouse',
    jsonEncode(visualState),
    still,
    camera: camera,
    onEvent: (event) {
      if (event == 'stage-unavailable') onHit(defaultHit);
      final hit = parseDragonHit(event);
      if (hit != null) onHit(hit);
    },
  );
}

class DragonPortrait extends StatelessWidget {
  const DragonPortrait({
    super.key,
    required this.game,
    required this.still,
    required this.paused,
  });
  final GameProgress game;
  final Widget still;
  final bool paused;
  @override
  Widget build(BuildContext context) => platform.surface(
    'dragon',
    jsonEncode({
      ...dragonState(game),
      'paused':
          paused ||
          MediaQuery.disableAnimationsOf(context) ||
          !TickerMode.valuesOf(context).enabled,
    }),
    still,
  );
}
