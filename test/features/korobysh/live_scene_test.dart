import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/journey_parcel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';

void main() {
  late GameProgress owner;
  setUp(() => owner = GameProgress());

  Map<String, Object?> scene(
    Lesson lesson, {
    GameProgress? game,
    bool dock = false,
    bool replacementArrived = false,
    bool rackHint = false,
    int? drill,
    bool open = false,
    int round = 0,
    int? frame,
  }) => LiveScene(
    game: game ?? owner,
    lesson: lesson,
    practice: drill != null,
    practiceIndex: drill ?? 0,
    parcelOpened: open,
    replacementArrived: replacementArrived,
    rackHint: rackHint,
    sortingRound: round,
    photoFrame: frame,
    guest: dock,
    onHit: (_) {},
    motionDisabled: false,
    helped: false,
    greetings: 0,
    zone: '',
    action: 0,
    paused: false,
    still: const SizedBox.shrink(),
  ).visualState;

  Map<String, Object> order(
    Lesson lesson, {
    int? drill,
    bool open = false,
    int round = 0,
    int? frame,
  }) =>
      scene(
            lesson,
            drill: drill,
            open: open,
            round: round,
            frame: frame,
          )['workshop']!
          as Map<String, Object>;

  test('Storage, assembly, claims and sorting use the current drill', () {
    for (var i = 0; i < 24; i++) {
      final parcel = JourneyParcel.practice(i);
      for (final step in [Lesson.storage, Lesson.night, Lesson.assembly]) {
        final state = order(step, drill: i);
        expect(state['cells'], parcel.storageLabels);
        expect(state['cell'], parcel.storageIndex);
      }
      final claim = order(Lesson.noCode, drill: i);
      expect(
        claim['claims'],
        parcel.claimLabels.map((s) => s.split(' ').last).toList(),
      );
      expect(claim['claim'], parcel.claimIndex);
      for (final (round, row) in parcel.sortingRows.indexed) {
        expect(order(Lesson.sorting, drill: i, round: round)['row'], row);
      }
      expect(order(Lesson.cart, drill: i)['row'], parcel.row);
    }
  });

  test('Advanced drills only highlight the answer after a mistake', () {
    for (final skill in [SkillMode.experienced, SkillMode.master]) {
      owner.skillMode = skill;
      for (final (lesson, key) in [
        (Lesson.storage, 'cell'),
        (Lesson.noCode, 'claim'),
        (Lesson.sorting, 'row'),
      ]) {
        final hidden = order(lesson, drill: 1);
        final hinted =
            scene(lesson, drill: 1, rackHint: true)['workshop']!
                as Map<String, Object>;
        expect(hidden, isNot(contains(key)));
        expect(hinted, contains(key));
        expect({...hinted}..remove(key), hidden);
      }
    }
  });

  test('Replacement corrects the model and size in the current drill only', () {
    for (var i = 0; i < 8; i++) {
      final parcel = JourneyParcel.practice(i);
      final arrived = scene(Lesson.defect, drill: i, replacementArrived: true);
      expect(arrived['workshop'], {
        'white': false,
        'model': parcel.model,
        'size': parcel.shoeSize,
      });
      expect(order(Lesson.defect, drill: i), {
        'white': parcel.wrongColor,
        'model': parcel.sentModel,
        'size': parcel.sentSize,
      });
    }
  });

  test(
    'Photos show what arrived. Only a requested exchange corrects delivery',
    () {
      for (var i = 0; i < 8; i++) {
        owner.journey.runs = i;
        final parcel = JourneyParcel(i);
        for (final requested in [false, true]) {
          owner.journey.requested = requested;
          final capture = order(Lesson.photo, frame: 1);
          expect(capture, {
            'white': parcel.wrongColor,
            'model': parcel.sentModel,
            'size': parcel.sentSize,
            'photoFrame': 1,
          });
          expect(order(Lesson.defect).containsKey('photoFrame'), false);
          expect(order(Lesson.weigh, open: true)['opened'], false);
          expect(order(Lesson.home)['opened'], false);
          final contents = order(Lesson.home, open: true);
          expect(contents['opened'], true);
          expect(contents['white'], !requested && parcel.wrongColor);
          expect(
            contents['model'],
            requested ? parcel.model : parcel.sentModel,
          );
          expect(
            contents['size'],
            requested ? parcel.shoeSize : parcel.sentSize,
          );
          expect(order(Lesson.finish)['opened'], true);
        }
      }
    },
  );

  test('A practice parcel never borrows the active delivery or changes it', () {
    owner.journey
      ..runs = 7
      ..extra = ParcelExtra.backpack
      ..requested = true;
    final ongoing = order(Lesson.home, open: true);
    for (var i = 0; i < 8; i++) {
      final parcel = JourneyParcel.practice(i);
      final contents = order(Lesson.home, open: true, drill: i);
      expect(contents['extra'], parcel.extra.name);
      expect(order(Lesson.packing, drill: i)['extra'], parcel.extra.name);
      expect(contents['white'], !parcel.practiceRequested && parcel.wrongColor);
    }
    expect(ongoing['extra'], 'backpack');
    expect(order(Lesson.home, open: true), ongoing);
  });

  test('Only the owner shows level, mastery and lesson details', () {
    final mine = scene(Lesson.photo);
    expect(mine['warehouseLevel'], owner.levelNumber);
    expect(mine['mastered'], owner.masteredCount);
    final visitor = GameProgress.forGuest([Goods.scanner]);
    for (final dock in [false, true]) {
      final state = scene(Lesson.photo, game: visitor, dock: dock);
      for (final key in ['warehouseLevel', 'mastered', 'workshop', 'lesson']) {
        expect(state.containsKey(key), false);
      }
      if (!dock) expect(state['scanner'], true);
    }
  });
}
