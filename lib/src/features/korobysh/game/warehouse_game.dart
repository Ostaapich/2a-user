import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/domain/track_item.dart';

import 'game_panel.dart';
import 'warehouse_town.dart';
import 'growth_panel.dart';
import 'journey_album.dart';
import 'journey_ui.dart';
import 'live_scene.dart';
import 'mobile_bar.dart';
import 'progress.dart';
import 'reward_sync.dart';
import 'scene.dart';
import 'zones.dart';
import 'warehouse_panel.dart';
import 'warehouse_header.dart';
import 'warehouse_viewport.dart';
import 'warehouse_art.dart';

ThemeData warehouseTheme() => ThemeData(
  brightness: Brightness.dark,
  fontFamily: 'Gilroy',
  fontFamilyFallback: const ['PingFang SC', 'Noto Sans SC', 'STHeiti'],
  visualDensity: VisualDensity.standard,
  scaffoldBackgroundColor: background,
  colorScheme: const ColorScheme.dark(
    primary: brass,
    onPrimary: background,
    surface: panel,
    onSurface: ink,
  ),
);

/// Supplied only by the authenticated entry point. Empty tracks are valid.
class CabinetWarehouse {
  const CabinetWarehouse({
    required this.clientCodeId,
    required this.loadEarnings,
    required this.claim,
    required this.tracks,
    required this.freightAlbum,
    this.merch,
    required this.openVisits,
    required this.gate,
    required this.gatePanel,
    required this.refresh,
    required this.exit,
  });
  final ValueNotifier<bool?> gate;
  final Widget Function(VoidCallback visit) gatePanel;
  final int clientCodeId;
  final Future<GameEarnings> Function() loadEarnings;
  final Future<GameEarnings> Function(Need, int) claim;
  final List<TrackItem> tracks;
  final Widget freightAlbum;
  final Widget? merch;
  final Future<void> Function(BuildContext, VoidCallback) openVisits;
  final VoidCallback refresh, exit;
}

class WarehouseGame extends StatefulWidget {
  const WarehouseGame({
    super.key,
    this.cabinet,
    required this.images,
    required this.game,
    required this.save,
    required this.localError,
  });
  final GameProgress game;
  final Future<void> Function(String)? save;
  final bool localError;
  final CabinetWarehouse? cabinet;
  final ImageProvider Function(String) images;
  @override
  State<WarehouseGame> createState() => _WarehouseState();
}

class _WarehouseState extends State<WarehouseGame> {
  ScrollController? _panelController;
  ScrollController get _detailsScroll =>
      _panelController ??= ScrollController(keepScrollOffset: false);
  final _localGate = ValueNotifier<bool?>(null);
  final dragonHit = ValueNotifier(defaultHit);
  late final localTracks = demoTracks(game.demoStartedAt);
  late Map<Zone, List<TrackItem>> _inventory;
  int? _inventoryDay;

  Map<Zone, List<TrackItem>> get inventory {
    final cabinet = widget.cabinet;
    final now = cabinet == null ? game.now : DateTime.now();
    final day = chinaDay(now);
    if (_inventoryDay != day) {
      _inventory = groupTracks(
        cabinet?.tracks ?? localTracks,
        clientCodeId: cabinet?.clientCodeId ?? 1,
        now: now,
      );
      _inventoryDay = day;
    }
    return _inventory;
  }

  @override
  void didUpdateWidget(covariant WarehouseGame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.cabinet != oldWidget.cabinet) _inventoryDay = null;
    if (widget.cabinet?.clientCodeId != oldWidget.cabinet?.clientCodeId ||
        widget.game != oldWidget.game) {
      _sync = null;
      _learning = false;
      _browsing = false;
      _practice = null;
      _scope = null;
      _resetLesson();
      _arrival = false;
      _absence = 0;
      playing = pet = false;
      _prepareWallet();
      unawaited(_syncRewards(load: true));
      _welcome();
    } else if (widget.cabinet?.tracks != oldWidget.cabinet?.tracks) {
      _welcome(enter: false);
    }
  }

  bool _arrival = false;
  int _absence = 0;
  void _welcome({bool enter = true}) {
    final cabinet = widget.cabinet;
    final arrived = cabinet == null
        ? null
        : latestArrival(cabinet.tracks, cabinet.clientCodeId);
    if (enter) _absence = game.enterWarehouse();
    final fresh = arrived != null && game.receiveArrival(arrived);
    if (fresh) {
      _arrival = true;
      action++;
    } else if (enter && _absence > 0) {
      greetings++;
    }
    if (enter || fresh) _saveProgress();
  }

  Zone? zone = Zone.sorting;
  bool pet = false, playing = false;
  GameProgress get game => widget.game;
  PageMode mode = PageMode.warehouse;
  Department shopStart = Department.food;
  late final Timer refresh;
  Future<void> saves = Future.value();
  late bool saveError = widget.localError;

  @override
  void initState() {
    super.initState();
    if (widget.cabinet != null && inventory[Zone.sorting]!.isEmpty) {
      zone =
          Zone.values.where((z) => inventory[z]!.isNotEmpty).firstOrNull ??
          Zone.receiving;
    }
    if (widget.cabinet != null) {
      _prepareWallet();
      unawaited(_syncRewards(load: true));
    }
    _welcome();
    var lastDay = game.day;
    refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (lastDay != game.day || game.pendingRewards || game.needsRewardDate) {
        if (lastDay != game.day) {
          lastDay = game.day;
          game.enterWarehouse();
          _saveProgress();
        }
        unawaited(_syncRewards(load: true));
      } else if (_walletNeedsRefresh) {
        unawaited(_refreshWallet(game));
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    refresh.cancel();
    _panelController?.dispose();
    dragonHit.dispose();
    _localGate.dispose();
    super.dispose();
  }

  void _prepareWallet() {
    final current = game;
    final save = widget.save;
    current.saveWallet = save == null
        ? null
        : (data) {
            final write = saves.then((_) => save(data));
            saves = write.catchError((Object _) {});
            return write;
          };
    unawaited(_refreshWallet(current));
  }

  bool get _walletNeedsRefresh =>
      game.usesWallet &&
      !game.walletBusy &&
      !game.pendingWallet &&
      game.walletFailure == WalletFault.unavailable;

  Future<void> _refreshWallet(GameProgress current) async {
    await current.refreshWallet();
    if (!mounted || current != game) return;
    setState(() {});
    _saveProgress();
  }

  RewardSync? _sync;

  Future<void> _syncRewards({bool load = false}) async {
    final cabinet = widget.cabinet;
    if (cabinet == null) return;
    final sync = _sync ??= RewardSync(
      load: cabinet.loadEarnings,
      claim: cabinet.claim,
    );
    await sync.run(
      game,
      refresh: load,
      current: () => mounted && _sync == sync,
      update: (amount) {
        if (!mounted) return;
        setState(() {});
        _saveProgress();
        if (amount > 0 && _walletNeedsRefresh) {
          unawaited(_refreshWallet(game));
        }
        if (amount > 0 &&
            !playing &&
            ModalRoute.isCurrentOf(context) != false) {
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 76),
                duration: const Duration(seconds: 2),
                content: Text(
                  tr(
                    context,
                    ru: 'Зачислено монет +$amount',
                    en: 'coins +$amount recorded',
                    be: 'Залічана манет +$amount',
                    zh: '金币到账 +$amount',
                  ),
                ),
              ),
            );
        }
      },
    );
  }

  void changed() {
    setState(() {});
    _saveProgress();
    if (game.pendingRewards) unawaited(_syncRewards());
  }

  void _saveProgress() {
    final save = widget.save;
    if (save == null) return;
    final data = game.encode();
    saves = saves.then((_) async {
      try {
        await save(data);
        if (mounted && saveError) setState(() => saveError = false);
      } catch (_) {
        if (mounted) setState(() => saveError = true);
      }
    });
  }

  int reload = 0;
  int greetings = 0;
  int action = 0;
  bool _learning = false;
  bool _browsing = false;
  bool get _showInvite =>
      !_browsing &&
      game.journey.invite &&
      mode == PageMode.warehouse &&
      zone != null;
  Lesson? _practice;
  List<Lesson>? _scope;
  int _attempt = 0, _replayIndex = 0;
  Lesson? get _lesson => _learning ? (_practice ?? game.journey.step) : null;

  int? _shiftDay, _photoFrame;
  bool _parcelOpened = false, _newCard = false;
  bool _rackHint = false, _replacementArrived = false;
  int _sortingRound = 0;

  void _resetLesson() {
    _shiftDay = _photoFrame = null;
    _parcelOpened = _newCard = false;
    _rackHint = _replacementArrived = false;
    _sortingRound = 0;
  }

  void _begin([Lesson? practice, List<Lesson>? scope, int? shiftDay]) {
    assert(scope == null || scope.contains(practice));
    setState(() {
      _resetLesson();
      _shiftDay = shiftDay;
      _absence = 0;
      _arrival = false;
      _replayIndex = practice == null ? 0 : game.beginPractice(practice);
      _learning = true;
      _practice = practice;
      _scope = scope;
      _attempt++;
      if (practice == null) game.beginJourney();
      action++;
    });
    _saveProgress();
  }

  void _leave() {
    final story = _practice == null;
    setState(() {
      _learning = false;
      _practice = null;
      _scope = null;
      _resetLesson();
      action++;
    });
    if (story) _saveProgress();
  }

  Future<void> _map() async {
    final current = game;
    final attempt = _attempt;
    final choice = await chooseLesson(
      context,
      current.journey,
      scope: _scope,
      active: _lesson!,
    );
    if (mounted &&
        _learning &&
        game == current &&
        _attempt == attempt &&
        choice != null &&
        choice != _practice) {
      _begin(choice, _scope);
    }
  }

  Future<void> _album() async {
    final current = game;
    final target = await Navigator.of(context).push<AlbumTarget>(
      MaterialPageRoute<AlbumTarget>(
        builder: (_) => JourneyAlbum(
          game: current,
          merch: widget.cabinet?.merch,
          save: () {
            if (!mounted || current != game) return;
            setState(() => action++);
            _saveProgress();
          },
        ),
      ),
    );
    if (!mounted || game != current || target == null) return;
    if (_learning) _leave();
    if (target.care) {
      openPage(PageMode.companion);
    } else if (target.gameId case final id?) {
      await playWarehouseGame(
        context,
        id: id,
        game: current,
        dragon: DragonPortrait(
          game: current,
          still: art('dragon'),
          paused: false,
        ),
        changed: () {
          if (mounted && game == current) changed();
        },
        onPlay: (value) {
          if (mounted && game == current) setState(() => playing = value);
        },
      );
    } else {
      _begin(target.practice);
    }
  }

  String t(String ru, String zh) => tr(context, ru: ru, zh: zh);

  String name(Zone z) => ZoneLabels(context).name(z);

  String info(Zone z) => ZoneLabels(context).info(z, inventory[z]!.isEmpty);

  String product(TrackItem item) {
    const titles = [
      ('Чайный сервиз', '茶具'),
      ('Резиновые сапоги', '雨靴'),
      ('Воздушный змей', '风筝'),
      ('Акварель', '水彩颜料'),
      ('Рюкзак', '双肩包'),
      ('Блокнот', '笔记本'),
      ('Термокружка', '保温杯'),
      ('Наушники', '耳机'),
      ('Фарфоровая ваза', '瓷花瓶'),
      ('Спальный мешок', '睡袋'),
      ('Походный фонарь', '露营灯'),
      ('Телескоп', '望远镜'),
      ('Кроссовки', '运动鞋'),
    ];
    final i = item.id!;
    if (widget.cabinet == null && i > 0 && i <= titles.length) {
      return t(titles[i - 1].$1, titles[i - 1].$2);
    }
    final names = item.allProductInfos
        .map((p) => p.name?.trim())
        .whereType<String>()
        .where((name) => name.isNotEmpty)
        .join(', ');
    return names.isEmpty ? t('Посылка', '包裹') : names;
  }

  void select(Zone? z) {
    if (_detailsScroll.hasClients) _detailsScroll.jumpTo(0);
    if (game.hapticsEnabled && z != zone) HapticFeedback.selectionClick();
    setState(() {
      _browsing = true;
      mode = PageMode.warehouse;
      zone = z;
      action++;
      pet = false;
    });
  }

  void visit() {
    final cabinet = widget.cabinet;
    final owner = game;
    if (cabinet == null) return;
    unawaited(
      cabinet.openVisits(context, () {
        if (!mounted || game != owner) return;
        owner.recordGuestHelp();
        if (_walletNeedsRefresh) unawaited(_refreshWallet(owner));
        changed();
      }),
    );
  }

  void greet() {
    if (game.hapticsEnabled) HapticFeedback.selectionClick();
    setState(() {
      pet = !pet;
      if (pet) greetings++;
      mode = pet ? PageMode.companion : PageMode.warehouse;
      zone = null;
    });
  }

  Widget art(String id) => Image(
    key: ValueKey('$id-$reload'),
    image: widget.images(id),
    fit: _learning && id == 'warehouse' ? BoxFit.cover : BoxFit.contain,
    excludeFromSemantics: true,
    errorBuilder: (_, error, stack) => id == 'dragon'
        ? const Icon(Icons.pets_outlined)
        : Center(
            child: TextButton.icon(
              onPressed: () {
                widget.images(id).evict();
                setState(() {
                  dragonHit.value = defaultHit;
                  reload++;
                });
              },
              icon: const Icon(Icons.refresh),
              label: Text(t('Загрузить склад ещё раз', '重新加载仓库')),
            ),
          ),
  );

  @override
  Widget build(BuildContext context) {
    final lesson = _lesson;
    return PopScope(
      canPop: !_learning,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _learning) _leave();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _learning
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: _learning ? lessonPaper : warehousePaper,
          body: SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, bounds) {
                final wide = bounds.maxWidth >= 880 && bounds.maxHeight >= 490;
                final h = bounds.maxHeight - MediaQuery.paddingOf(context).top;
                final compact = h < 630;
                final onStage =
                    _learning || wide || mode == PageMode.warehouse || pet;
                return Column(
                  children: [
                    ColoredBox(
                      color: _learning
                          ? warehouseInk
                          : onStage
                          ? warehouseSky
                          : warehousePaper,
                      child: SafeArea(
                        bottom: false,
                        child: lesson != null
                            ? LessonHeader(
                                step: lesson,
                                daily: _shiftDay != null,
                                station: _shiftDay != null
                                    ? lessonTitle(context, lesson)
                                    : _scope == null
                                    ? null
                                    : switch (zone) {
                                        null => t('Ворота', '大门'),
                                        final z => name(z),
                                      },
                                close: _leave,
                                map: _shiftDay == null
                                    ? _map
                                    : () => showWarehouseJournal(context, game),
                                practice: _practice != null,
                              )
                            : WarehouseHeader(
                                title: onStage
                                    ? t('Мой склад', '我的仓库')
                                    : pageTitle(mode),
                                game: game,
                                onStore: () => openPage(PageMode.store),
                                onExit: widget.cabinet?.exit,
                                freightAlbum: widget.cabinet?.freightAlbum,
                              ),
                      ),
                    ),
                    if (wide)
                      Expanded(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: stage()),
                            SizedBox(
                              width: _learning
                                  ? 412
                                  : bounds.maxWidth >= 1200
                                  ? 390
                                  : 348,
                              child: details(compact: false),
                            ),
                          ],
                        ),
                      )
                    else
                      Expanded(
                        child: LayoutBuilder(
                          builder: (_, box) {
                            // Keep one zone strip and the first short waybill in view.
                            final shortInvite =
                                _showInvite && box.maxHeight < 640;
                            final height = _learning
                                ? _lessonSceneHeight(box.biggest)
                                : math.min(
                                    box.maxWidth * 1320 / 1800,
                                    math.max(
                                      145.0,
                                      math.min(
                                        box.maxHeight * .55,
                                        box.maxHeight -
                                            (shortInvite ? 290 : 228),
                                      ),
                                    ),
                                  );
                            final world = Offstage(
                              offstage: !onStage,
                              child: TickerMode(
                                enabled: onStage,
                                child: SizedBox(
                                  height: height,
                                  child: stage(fill: _learning),
                                ),
                              ),
                            );
                            final panel = details(
                              compact: compact,
                              mobile: true,
                              panelHeight: box.maxHeight - height,
                              shortInvite: shortInvite,
                            );
                            if (box.maxHeight < 340 && onStage && !_learning) {
                              return SingleChildScrollView(
                                child: Column(children: [world, panel]),
                              );
                            }
                            return Column(
                              children: [
                                world,
                                Expanded(child: panel),
                              ],
                            );
                          },
                        ),
                      ),
                    if (!wide && !_learning)
                      MobileBar(
                        mode: mode,
                        openPage: openPage,
                        visit: widget.cabinet == null ? null : visit,
                        pageTitle: pageTitle,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  // Always use the same camera viewport for a given phone. The tray
  // includes the tallest mission, including its feedback and actions.
  double _lessonSceneHeight(Size room) {
    final tray = MediaQuery.sizeOf(context).height < 700 ? 406.0 : 436.0;
    final available = math.max(room.height * .16, room.height - tray);
    return math.min(room.width * .96, available);
  }

  Widget stage({bool fill = false}) {
    return CustomPaint(
      painter: StageLight(blendHeader: !_learning),
      child: LayoutBuilder(
        builder: (_, box) {
          final w = fill
              ? box.maxWidth
              : math.min(box.maxWidth, box.maxHeight * 1800 / 1320);
          final h = fill ? box.maxHeight : w * 1320 / 1800;
          Widget target(Rect rect, String label, String key, VoidCallback tap) {
            return Positioned.fromRect(
              rect: Rect.fromLTRB(
                rect.left * w,
                rect.top * h,
                rect.right * w,
                rect.bottom * h,
              ),
              child: Semantics(
                label: label,
                button: true,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    key: ValueKey(key),
                    behavior: HitTestBehavior.opaque,
                    onTap: tap,
                  ),
                ),
              ),
            );
          }

          return Center(
            child: SizedBox(
              width: w,
              height: h,
              child: WarehouseViewport(
                size: Size(w, h),
                owner: game,
                enabled: !_learning && !game.isGuest,
                scene: (camera) => ValueListenableBuilder<bool?>(
                  valueListenable: widget.cabinet?.gate ?? _localGate,
                  builder: (context, open, _) => LiveScene(
                    gateOpen: open,
                    lesson: _lesson,
                    practice: _practice != null,
                    practiceIndex: _replayIndex,
                    parcelOpened: _parcelOpened,
                    rackHint: _rackHint,
                    replacementArrived: _replacementArrived,
                    photoFrame: _photoFrame,
                    sortingRound: _sortingRound,
                    key: ValueKey(reload),
                    guest: false,
                    motionDisabled: MediaQuery.disableAnimationsOf(context),
                    onHit: (rect) {
                      if (mounted) dragonHit.value = rect;
                    },
                    helped: false,
                    greetings: greetings,
                    game: game,
                    paused:
                        playing ||
                        ModalRoute.isCurrentOf(context) == false ||
                        MediaQuery.disableAnimationsOf(context) ||
                        !TickerMode.valuesOf(context).enabled,
                    zone: zone?.name ?? 'gate',
                    action: action,
                    still: camera.preview(art('warehouse')),
                    camera: camera,
                  ),
                ),
                targets: Stack(
                  children: [
                    if (!_learning) ...[
                      target(
                        const Rect.fromLTRB(.20, .10, .43, .48),
                        t('Общие ворота', '仓库大门'),
                        'gate',
                        () => select(null),
                      ),
                      target(
                        const Rect.fromLTRB(.11, .41, .24, .57),
                        name(Zone.receiving),
                        'unload',
                        () => select(Zone.receiving),
                      ),
                      for (final z in Zone.values)
                        target(
                          areas[z]!,
                          name(z),
                          'pin-${z.name}',
                          () => select(z),
                        ),
                      ValueListenableBuilder<Rect>(
                        valueListenable: dragonHit,
                        builder: (_, rect, _) => target(
                          rect,
                          t('Поприветствовать дракона', '和小龙打招呼'),
                          'dragon',
                          greet,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  String pageTitle(PageMode page) => switch (page) {
    PageMode.warehouse => t('Склад', '仓库'),
    PageMode.companion => t('Коробыш', '小龙'),
    PageMode.store => t('Магазин', '商店'),
  };

  Widget details({
    required bool compact,
    bool mobile = false,
    bool shortInvite = false,
    double panelHeight = double.infinity,
  }) {
    final z = zone;
    final step = _lesson;
    if (step != null) {
      final current = game;
      final attempt = _attempt;
      bool active() =>
          mounted &&
          game == current &&
          _learning &&
          attempt == _attempt &&
          step == _lesson;
      void updateScene(VoidCallback update) {
        if (active()) setState(update);
      }

      return LessonBoard(
        onPhotoTaken: (frame) => updateScene(() => _photoFrame = frame),
        onRackHint: () => updateScene(() => _rackHint = true),
        onReplacementArrived: () =>
            updateScene(() => _replacementArrived = true),
        onSortingRound: (round) => updateScene(() {
          _sortingRound = round;
          _rackHint = false;
        }),
        onParcelOpened: () => updateScene(() => _parcelOpened = true),
        practiceAward: _newCard ? shiftAward(context, step) : null,
        practiceThanks: _newCard ? shiftLetter(context, step) : null,
        onPracticePassed: () {
          if (!active() || _practice != step) return;
          final learned = game.journey.learnedInPractice(step);
          final day = _shiftDay;
          final card = day != null && game.collectCard(step, day);
          if (card || learned) {
            setState(() {
              _newCard = card;
              action++;
            });
            _saveProgress();
          }
        },
        key: ValueKey((step, _attempt)),
        replay: () => _begin(step, _scope, _shiftDay),
        replayIndex: _replayIndex,
        step: step,
        practice: _practice != null,
        game: game,
        onClose: _leave,
        onAlbum: _album,
        saveError: saveError,
        onPass: () {
          if (!mounted ||
              game != current ||
              !_learning ||
              attempt != _attempt ||
              _practice != null ||
              step != game.journey.step) {
            return;
          }
          setState(() {
            _resetLesson();
            game.passLesson(step);
            action++;
          });
          _saveProgress();
        },
      );
    }
    final portrait = DragonPortrait(
      game: game,
      still: art('dragon'),
      paused: playing || ModalRoute.isCurrentOf(context) == false,
    );
    void onPlay(bool value) {
      if (mounted) setState(() => playing = value);
    }

    final resume =
        mode == PageMode.warehouse &&
        !game.journey.invite &&
        !game.journey.finished;
    final shift = WarehouseTown(
      game: game,
      start: () => _begin(game.todayJob, [game.todayJob], game.day),
    );
    final inner = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!mobile) ...[
          Row(
            children: [
              TextButton.icon(
                key: const ValueKey('pet'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xff176757),
                ),
                onPressed: greet,
                icon: Icon(
                  pet ? Icons.favorite : Icons.favorite_border,
                  size: 20,
                ),
                label: Text(
                  pet ? t('К складу', '返回仓库') : t('Погладить', '摸一摸'),
                ),
              ),
              if (widget.cabinet != null) ...[
                const Spacer(),
                FilledButton.icon(
                  key: const ValueKey('travel'),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xffffce8a),
                    foregroundColor: const Color(0xff2e372c),
                  ),
                  onPressed: visit,
                  icon: const Icon(Icons.local_shipping_outlined, size: 19),
                  label: Text(t('В гости', '去做客')),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final page in PageMode.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: TextButton(
                      key: ValueKey('page-${page.name}'),
                      onPressed: () => openPage(page),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        foregroundColor: mode == page
                            ? Colors.white
                            : const Color(0xff4a6661),
                        backgroundColor: mode == page
                            ? const Color(0xff185c52)
                            : const Color(0xffe6efeb),
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          pageTitle(page),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (_sync?.failed == true &&
            (game.pendingRewards || mode != PageMode.warehouse))
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xff854314),
            ),
            icon: const Icon(Icons.sync_problem_rounded),
            label: Text(
              game.pendingRewards
                  ? t(
                      'Награда ждёт подтверждения. Проверить ещё раз',
                      '奖励尚未确认，重新查询',
                    )
                  : t('Баланс не обновлён. Повторить', '余额尚未更新，重试'),
            ),
            onPressed: () => _syncRewards(load: true),
          ),
        if (saveError)
          Text(
            t(
              'Прогресс не сохранён. Разрешите локальное хранение данных.',
              '进度未保存，请允许本地存储。',
            ),
            style: copy.copyWith(color: const Color(0xff885330)),
          ),
        if (pet) ...[
          Text(t('Дракон узнал вас', '小龙认出你了'), style: heading),
          Text(t('Машет лапой в ответ.', '它向你挥了挥爪子。'), style: copy),
          const SizedBox(height: 12),
        ],
        if (mode == PageMode.warehouse && (_arrival || _absence > 0))
          WelcomeBack(
            game: game,
            arrival: _arrival,
            days: _absence,
            onClose: () => setState(() {
              _arrival = false;
              _absence = 0;
            }),
          ),
        if (resume) RouteLink(game: game, open: _begin),
        if (_showInvite)
          JourneyInvite(
            game: game,
            compact: shortInvite,
            start: _begin,
            changed: () {
              setState(() {});
              _saveProgress();
            },
          ),
        if (mode == PageMode.warehouse && !_browsing && !_showInvite) shift,
        if (mode != PageMode.warehouse)
          GamePanel(
            game: game,
            freightAlbum: widget.cabinet?.freightAlbum,
            showPortrait: mobile && !pet,
            mode: mode,
            dragon: portrait,
            changed: changed,
            initialDepartment: shopStart,
            openGames: () =>
                openPage(PageMode.store, department: Department.games),
            onShowWarehouse: () {
              if (!mounted) return;
              game.replayReaction();
              openPage(PageMode.warehouse);
            },
            onDeparture: () {
              final unlocked = widget.cabinet != null
                  ? ''
                  : demoFreight(game.demoTrips)
                        .gainedSince(demoFreight(game.demoTrips - 1))
                        .map((b) => b.title(context))
                        .join(' · ');
              openPage(PageMode.warehouse);
              if (game.hapticsEnabled) HapticFeedback.lightImpact();
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    margin: EdgeInsets.fromLTRB(12, 0, 12, mobile ? 82 : 14),
                    content: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(t('Игровой рейс отправлен', '游戏车辆已出发')),
                        if (unlocked.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            unlocked,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ],
                    ),
                    duration: Duration(seconds: unlocked.isEmpty ? 2 : 4),
                  ),
                );
            },
            onPlay: onPlay,
          )
        else if (!pet)
          WarehousePanel(
            panelHeight:
                panelHeight -
                (resume ? 92 : 0) -
                (!_browsing && !_showInvite ? 124 : 0) -
                (shortInvite
                    ? 62
                    : _showInvite
                    ? 150
                    : 0),
            gate: z == null ? widget.cabinet?.gatePanel(visit) : null,
            zone: z,
            select: select,
            drills: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ZoneDrills(
                  zone: z,
                  open: (lesson) => _begin(lesson, drillsFor(z)),
                ),
                if (_showInvite)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: shift,
                  ),
              ],
            ),
            inventory: inventory,
            name: name,
            info: info,
            product: product,
          ),
        if (mode == PageMode.companion ||
            mode == PageMode.warehouse && !_showInvite && !_browsing && !resume)
          RouteLink(game: game, open: _begin),
        if (mode != PageMode.store) AlbumLink(game: game, open: _album),
      ],
    );
    final atWarehouse = mode == PageMode.warehouse;
    final cabinet = widget.cabinet;
    final canRefresh = atWarehouse && cabinet != null;
    final scroll = SingleChildScrollView(
      key: ValueKey((mode, pet)),
      controller: _detailsScroll,
      primary: false,
      physics: canRefresh ? const AlwaysScrollableScrollPhysics() : null,
      padding: EdgeInsets.fromLTRB(
        mobile ? 12 : 16,
        compact ? 8 : 14,
        mobile ? 12 : 16,
        atWarehouse ? 10 : 20,
      ),
      child: inner,
    );
    final behavior = ScrollConfiguration.of(context);
    final contents = atWarehouse
        ? ScrollConfiguration(
            behavior: behavior.copyWith(
              dragDevices: {...behavior.dragDevices, PointerDeviceKind.mouse},
            ),
            child: canRefresh
                ? RefreshIndicator(
                    backgroundColor: Colors.white,
                    color: warehouseJade,
                    onRefresh: () async => cabinet.refresh(),
                    child: scroll,
                  )
                : scroll,
          )
        : scroll;
    if (atWarehouse && mobile) {
      return ColoredBox(
        color: warehouseSky,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: ColoredBox(color: warehousePaper, child: contents),
        ),
      );
    }
    return ColoredBox(color: warehousePaper, child: contents);
  }

  void openPage(PageMode next, {Department department = Department.food}) =>
      setState(() {
        shopStart = department;
        if (next == PageMode.warehouse) {
          if (mode == PageMode.warehouse) zone ??= Zone.receiving;
          _browsing = false;
          if (_detailsScroll.hasClients) _detailsScroll.jumpTo(0);
        }
        mode = next;
        pet = false;
      });

  static const heading = TextStyle(
    color: Color(0xff183b37),
    fontWeight: FontWeight.w800,
    fontSize: 23,
  );
  static const copy = TextStyle(
    color: Color(0xff506660),
    fontSize: 15,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
}
