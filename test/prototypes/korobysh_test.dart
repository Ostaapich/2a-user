import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/live_scene.dart'
    show parseDragonHit;
import '../../prototypes/korobysh/main.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/product_picture.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/warehouse_art.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/zones.dart';
import '../helpers/pixso_render.dart';

final _screen = GlobalKey();

Finder control(String id) => find.byKey(ValueKey(id));

Future<void> open(
  WidgetTester tester,
  Size size, {
  GameProgress? game,
  Future<void> Function(String)? save,
}) async {
  tester.platformDispatcher.localesTestValue = const [Locale('ru')];
  addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final images = {
    for (final id in ['dragon', 'warehouse'])
      id: AssetImage('assets/korobysh/$id.png'),
  };
  await tester.pumpWidget(
    RepaintBoundary(
      key: _screen,
      child: WarehouseApp(
        images: (name) => images[name]!,
        game: game,
        save: save,
      ),
    ),
  );
  await tester.runAsync(() async {
    for (final image in [
      ...images.values,
      ProductPicture.atlas,
      WarehouseArt.zoneSheet,
      WarehouseArt.hudSheet,
    ]) {
      await precacheImage(image, _screen.currentContext!);
    }
  });
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
}

Future<void> tap(WidgetTester tester, String id) async {
  await tester.ensureVisible(control(id));
  await tester.pumpAndSettle();
  await tester.tap(control(id));
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull, reason: id);
}

Future<void> setLanguage(WidgetTester tester, String code) async {
  tester.platformDispatcher.localesTestValue = [Locale(code)];
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadPixsoFonts);
  testWidgets('Taste and replay a purchase in the warehouse on a small phone', (
    tester,
  ) async {
    final game = GameProgress()..complete(Need.fun);
    await open(tester, const Size(320, 568), game: game);
    await tap(tester, 'page-store');
    await tap(tester, 'goods-mango');
    final buy = find.text('Купить');
    await tester.ensureVisible(buy);
    await tester.pumpAndSettle();
    await tester.tap(buy);
    await tester.pumpAndSettle();
    expect(game.coins, 0);
    expect(game.due(Need.food), isTrue);
    expect(find.textContaining('Сытость +10%'), findsOneWidget);
    final event = game.reaction!['id'];
    await savePixsoRender(tester, _screen, 'snack-mango');
    await tester.tap(find.text('На склад'));
    await tester.pumpAndSettle();
    expect(game.reaction?['kind'], 'food');
    expect(game.reaction?['id'], isNot(event));
    expect(control('goods-mango'), findsNothing);
  });
  testWidgets(
    'Demo departure updates only the cargo album and survives restart',
    (tester) async {
      final game = GameProgress()..complete(Need.food);
      String? saved;
      await open(
        tester,
        const Size(390, 844),
        game: game,
        save: (data) async {
          saved = data;
        },
      );
      await tap(tester, 'page-store');
      await tap(tester, 'dept-operations');
      expect(control('mock-invoice'), findsNothing);
      expect(control('advance'), findsNothing);
      expect(control('exchange'), findsNothing);
      await tap(tester, 'freight');
      await tester.tap(find.text('Оплатить'));
      await tester.pumpAndSettle();
      expect(game.coins, 0);
      expect(
        find.text('Кило пошло! · Всего пара покупок · В добрый путь!'),
        findsOneWidget,
      );
      expect(game.demoTrips, 1);
      expect(control('pin-dispatch'), findsOneWidget);
      expect(game.send(), isFalse);
      expect(game.kg, 0);
      final restored = GameProgress.decode(saved!);
      expect(restored.demoTrips, 1);
      expect(restored.send(), isFalse);
      restored.nextDay();
      restored.complete(Need.food);
      expect(restored.send(), isTrue);
      expect(restored.demoTrips, 2);
      await tap(tester, 'page-companion');
      await tap(tester, 'growth');
      await tap(tester, 'cargo-goals');
      expect(find.text('10 кг / 25 кг'), findsOneWidget);
      expect(find.text('Ещё 15 кг'), findsOneWidget);
      await savePixsoRender(tester, _screen, 'freight-album');
      await tap(tester, 'series-weight');
      expect(find.text('Всего пара покупок'), findsOneWidget);
      expect(find.text('Тонна удовольствия'), findsOneWidget);
      await savePixsoRender(tester, _screen, 'freight-expanded');
      await tap(tester, 'badge-weight-10');
      expect(find.text('Ступень 2 · Получено'), findsOneWidget);
      await savePixsoRender(tester, _screen, 'freight-medal');
      await tap(tester, 'badge-weight-25');
      expect(find.text('Ступень 3 · Ещё 15 кг'), findsOneWidget);
      await tap(tester, 'pet-goals');
      expect(find.text('Первая забота'), findsOneWidget);
    },
  );

  test('Only nonempty normalized dragon bounds reach the tap target', () {
    expect(
      parseDragonHit('hit:0.3,0.45,0.4,0.65'),
      const Rect.fromLTRB(.3, .45, .4, .65),
    );
    expect(parseDragonHit('hit:0,0,1,1'), const Rect.fromLTRB(0, 0, 1, 1));
    for (final event in [
      'stage-ready',
      '0.3,0.45,0.4,0.65',
      'hit:',
      'hit:0,0,1',
      'hit:0,0,1,1,1',
      'hit:0,zero,1,1',
      'hit:0,0,NaN,1',
      'hit:0,0,1,Infinity',
      'hit:-0.1,0,1,1',
      'hit:0,-0.1,1,1',
      'hit:0,0,1.1,1',
      'hit:0,0,1,1.1',
      'hit:0.5,0,0.5,1',
      'hit:0,0.5,1,0.5',
      'hit:0.7,0,0.3,1',
      'hit:0,0.7,1,0.3',
    ]) {
      expect(parseDragonHit(event), isNull, reason: event);
    }
  });

  testWidgets('Reload after a day skip leaves arrivals in storage', (
    tester,
  ) async {
    DateTime clock() => DateTime.utc(2026, 12, 14, 8);
    final game = GameProgress(clock: clock)..nextDay();
    final restored = GameProgress.decode(game.encode(), clock: clock);
    await open(tester, const Size(320, 568), game: restored);
    await tap(tester, 'pin-sorting');
    expect(
      find.text('Сегодня новых посылок нет. Ранее принятые — в хранении.'),
      findsOneWidget,
    );
    expect(find.textContaining('KR-', findRichText: true), findsNothing);
    await setLanguage(tester, 'zh');
    expect(find.text('今天没有新包裹，之前入库的包裹已上架。'), findsOneWidget);
    await setLanguage(tester, 'ru');
    await tap(tester, 'pin-storage');
    expect(find.text('Воздушный змей'), findsOneWidget);
    expect(find.text('Акварель'), findsOneWidget);
    expect(find.text('Рюкзак'), findsOneWidget);
  });

  testWidgets('Companion saves haptics and opens achievements in RU and ZH', (
    tester,
  ) async {
    final game = GameProgress()..complete(Need.food);
    String? saved;
    await open(
      tester,
      const Size(320, 568),
      game: game,
      save: (data) async {
        saved = data;
      },
    );
    await tap(tester, 'page-companion');
    bool enabled() => tester.widget<SwitchListTile>(control('haptics')).value;
    expect(enabled(), isTrue);
    await tap(tester, 'haptics');
    expect(enabled(), isFalse);
    expect(game.hapticsEnabled, isFalse);
    expect(GameProgress.decode(saved!).hapticsEnabled, isFalse);
    for (final zh in [false, true]) {
      if (zh) await setLanguage(tester, 'zh');
      expect(find.text(zh ? '查看三维模型' : 'Рассмотреть в 3D'), findsNothing);
      expect(find.text(zh ? '触觉反馈' : 'Тактильный отклик'), findsOneWidget);
      expect(find.text(zh ? '10 经验' : '10 XP'), findsOneWidget);
      expect(find.text('1 / ${Milestone.values.length}'), findsOneWidget);
      await tap(tester, 'growth');
      expect(find.text(zh ? '成就' : 'Достижения'), findsOneWidget);
      expect(find.text(zh ? '初次照料' : 'Первая забота'), findsOneWidget);
      final last = find.text(zh ? '机械师' : 'Механик');
      await tester.ensureVisible(last);
      await tester.pumpAndSettle();
      expect(last.hitTestable(), findsOneWidget);
      await tester.tap(find.byTooltip(zh ? '关闭' : 'Закрыть'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(enabled(), isFalse);
    }
    await tap(tester, 'haptics');
    expect(enabled(), isTrue);
    expect(GameProgress.decode(saved!).hapticsEnabled, isTrue);
  });

  test('Daily cap, China midnight, free replays and 17 days per demo kg', () {
    var time = DateTime.utc(2026, 12, 14, 15, 59);
    final game = GameProgress(clock: () => time);
    expect(game.complete(Need.fun), 15);
    expect(game.complete(Need.fun), 0);
    expect(game.level(Need.fun), 100);
    expect(game.exchange(), false);
    for (final n in Need.values) {
      game.complete(n);
    }
    expect(game.earnedToday, 60);
    time = time.add(const Duration(minutes: 1));
    expect(game.earnedToday, 0);
    for (int i = 0; i < 16; i++) {
      for (final n in Need.values) {
        game.complete(n);
      }
      game.nextDay();
    }
    expect(game.level(Need.order), 0);
    expect(game.coins, 1020);
    expect(game.exchange(), true);
    expect(game.exchange(), false);
    expect(game.coins, 20);
    expect(GameProgress.decode(game.encode()).kg, 1);
  });
  test('Catalog counts, wear slots, exclusive themes and saved upgrades', () {
    expect(Department.values.map((d) => Goods.of(d).length), [
      12,
      24,
      10,
      10,
      5,
      0,
    ]);
    final game = GameProgress();
    for (int i = 0; i < 6; i++) {
      for (final n in Need.values) {
        game.complete(n);
      }
      game.nextDay();
    }
    for (final item in [
      Goods.scarf,
      Goods.glasses,
      Goods.scarfMint,
      Goods.scanner,
      Goods.cart,
      Goods.twilight,
      Goods.dawn,
      Goods.pear,
      Goods.kiwi,
    ]) {
      expect(game.buy(item), true);
      expect(game.buy(item), false);
    }
    final copy = GameProgress.decode(game.encode());
    expect(copy.activeIn(Department.wear), unorderedEquals([2, 4]));
    expect(copy.activeIn(Department.design), [1]);
    expect(copy.activeIn(Department.upgrades), unorderedEquals([0, 1]));
    expect(copy.activeIn(Department.food), [7]);
    copy.toggle(Goods.scarf);
    expect(copy.uses(Goods.scarfMint), false);
    expect(copy.uses(Goods.glasses), true);
  });
  test('No overdrafts, timed rent, optional freight and single purchase', () {
    final game = GameProgress();
    expect(game.buy(Goods.route), false);
    expect(game.send(), false);
    expect(game.lease(), false);
    for (final n in Need.values) {
      game.complete(n);
    }
    expect(game.lease(), false);
    game.nextDay();
    for (final n in [Need.food, Need.fun, Need.bath]) {
      game.complete(n);
    }
    expect(game.lease(), true);
    expect(game.lease(), false);
    expect(game.send(), false);
    game.nextDay();
    expect(game.daysLeft, 6);
    for (final n in Need.values) {
      game.complete(n);
    }
    expect(game.buy(Goods.route), true);
    expect(game.buy(Goods.route), false);
    expect(game.send(), false);
    game.nextDay();
    game.complete(Need.food);
    game.complete(Need.fun);
    expect(game.send(), true);
    expect(game.send(), false);
    expect(game.buy(Goods.scarf), true);
    expect(game.coins, 5);
    game.toggle(Goods.scarf);
    final restored = GameProgress.decode(game.encode());
    expect(restored.uses(Goods.scarf), false);
    expect(restored.owns(Goods.scarf), true);
    expect(restored.uses(Goods.route), true);
    for (int i = 0; i < 6; i++) {
      restored.nextDay();
    }
    expect(restored.daysLeft, 0);
    expect(restored.coins, 5);
  });
  testWidgets(
    'Playing after the daily fun reward opens new stages without paying again',
    (tester) async {
      final game = GameProgress()..complete(Need.fun);
      await open(tester, const Size(320, 568), game: game);
      await tap(tester, 'page-companion');
      await tap(tester, 'need-fun');
      await savePixsoRender(tester, _screen, 'match-game');
      expect(find.text('Очки  0 / 240'), findsOneWidget);
      for (
        var i = 0;
        i < 8 && control('round-result').evaluate().isEmpty;
        i++
      ) {
        await tap(tester, 'hint');
        final marked = [
          for (int index = 0; index < 36; index++)
            if (tester
                .widgetList<Semantics>(
                  find.ancestor(
                    of: control('cell-$index'),
                    matching: find.byType(Semantics),
                  ),
                )
                .any((element) => element.properties.selected == true))
              index,
        ];
        expect(marked, hasLength(2));
        for (final index in marked) {
          await tap(tester, 'cell-$index');
        }
        for (int frame = 0; frame < 24; frame++) {
          await tester.pump(const Duration(milliseconds: 240));
        }
        await tester.pumpAndSettle();
      }
      expect(control('round-result'), findsOneWidget);
      expect(game.coins, 15);
      expect(game.xp, 10);
      expect(game.stageFor('match'), 2);
      await tap(tester, 'next-stage');
      expect(find.text('Очки  0 / 280'), findsOneWidget);
      expect(control('puzzle-grid'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      await tap(tester, 'load');
      expect(find.text('Ряды  0 / 5'), findsOneWidget);
      expect(game.stageFor('load'), 1);
      expect(game.coins, 15);
    },
  );

  testWidgets(
    'The result waits for confirmation and survives a replay in Chinese',
    (tester) async {
      final game = GameProgress(clock: () => DateTime.utc(2026, 12, 26, 4))
        ..serverRewards = true;
      await open(tester, const Size(320, 568), game: game);
      await setLanguage(tester, 'zh');
      await tap(tester, 'page-companion');
      await tap(tester, 'need-bath');
      Future<void> wash(int count) async {
        for (int i = 0; i < count; i++) {
          await tap(tester, 'spot-$i');
        }
        await tap(tester, 'care-finish');
        await tester.pump(const Duration(milliseconds: 750));
        await tester.pumpAndSettle();
        expect(control('round-result'), findsOneWidget);
      }

      await wash(5);
      expect(game.coins, 0);
      expect(game.pendingTasks, [Need.bath]);
      expect(find.textContaining('确认后'), findsOneWidget);
      expect(
        find.descendant(
          of: control('round-result'),
          matching: find.textContaining('+15'),
        ),
        findsNothing,
      );
      final reply = GameEarnings.fromJson({
        'day': gameDate(game.day),
        'earnedToday': 12,
        'earnedMonth': 2000,
        'earnedTotal': 42,
        'helped': 0,
        'tasks': ['bath'],
      });
      expect(game.reconcile(reply), 42);
      await tester.pumpAndSettle();
      expect(game.pendingRewards, isFalse);
      expect(find.textContaining('确认后'), findsNothing);
      expect(find.textContaining('余额 42'), findsOneWidget);
      expect(find.textContaining('上限'), findsOneWidget);
      expect(game.reconcile(reply), 0);
      await tap(tester, 'next-stage');
      expect(find.text('0 / 6'), findsOneWidget);
      await wash(6);
      expect(game.pendingRewards, isFalse);
      expect(game.coins, 42);
      expect(game.xp, 10);
      expect(game.stageFor('bath'), 3);
      await tap(tester, 'finish-run');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Shipment cap keeps levels playable without promising coins', (
    tester,
  ) async {
    final game = GameProgress()..serverRewards = true;
    game.reconcile(
      GameEarnings.fromJson({
        'day': gameDate(game.day),
        'earnedToday': 0,
        'shipmentCoinsToday': 80,
        'earnedMonth': 120,
        'earnedTotal': 120,
        'helped': 0,
        'tasks': [],
      }),
    );
    await open(tester, const Size(320, 568), game: game);
    await tap(tester, 'page-companion');
    expect(find.textContaining('Лимит монет на сегодня'), findsOneWidget);
    expect(find.text('+15'), findsNothing);
    await tap(tester, 'need-bath');
    for (var i = 0; i < 5; i++) {
      await tap(tester, 'spot-$i');
    }
    await tap(tester, 'care-finish');
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: control('round-result'),
        matching: find.textContaining('Лимит монет на сегодня'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Монеты появятся'), findsNothing);
    expect(game.pendingTasks, [Need.bath]);
    expect(game.coins, 120);
    await tap(tester, 'next-stage');
    expect(game.stageFor('bath'), 2);
  });

  testWidgets('Play for coins then buy a scarf and reload the save', (
    tester,
  ) async {
    String? saved;
    final game = GameProgress();
    await open(
      tester,
      const Size(390, 844),
      game: game,
      save: (value) async {
        saved = value;
      },
    );
    await tap(tester, 'page-companion');
    await savePixsoRender(tester, _screen, 'companion');
    await tap(tester, 'need-food');
    await savePixsoRender(tester, _screen, 'lunch');
    Future<void> feed() async {
      final menu = ['fish', 'rice', 'eggs'];
      double x(String name) => tester.getCenter(control('order-$name')).dx;
      menu.sort((a, b) => x(a).compareTo(x(b)));
      for (final item in menu) {
        await tap(tester, 'food-$item');
      }
      await tester.tap(control('care-finish'));
      await tester.pump(const Duration(milliseconds: 120));
      await tester.tapAt(const Offset(2, 2));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }

    await feed();
    expect(game.coins, 0);
    expect(find.text('Подача 2 / 2'), findsOneWidget);
    await feed();
    await savePixsoRender(tester, _screen, 'level-cleared');
    expect(game.coins, 15);
    expect(game.stageFor('food'), 2);
    expect(GameProgress.decode(saved!).stageFor('food'), 2);
    expect(game.xp, 10);
    await tap(tester, 'next-stage');
    expect(find.text('Подача 1 / 2'), findsOneWidget);
    await feed();
    await feed();
    expect(game.coins, 15);
    expect(game.xp, 10);
    expect(game.stageFor('food'), 3);
    expect(find.textContaining('+15 монет'), findsNothing);
    await tap(tester, 'finish-run');
    await tap(tester, 'need-food');
    expect(find.text('Уровень 3'), findsOneWidget);
    expect(find.text('Подача 1 / 3'), findsOneWidget);
    await tester.tap(find.byTooltip('Закрыть'));
    await tester.pumpAndSettle();
    expect(game.stageFor('food'), 3);
    expect(game.level(Need.food), 100);
    expect(
      find.descendant(of: control('header-coins'), matching: find.text('15')),
      findsOneWidget,
    );
    await tap(tester, 'page-store');
    await savePixsoRender(tester, _screen, 'shop');
    await tap(tester, 'dept-wear');
    await savePixsoRender(tester, _screen, 'outfits');
    await tap(tester, 'goods-scarf');
    await tester.tap(find.text('Купить'));
    await tester.pumpAndSettle();
    expect(game.coins, 0);
    expect(GameProgress.decode(saved!).uses(Goods.scarf), true);
    await tap(tester, 'page-warehouse');
    expect(
      find.descendant(of: control('header-coins'), matching: find.text('0')),
      findsOneWidget,
    );
    expect(control('motion'), findsNothing);
    expect(find.text('3D'), findsNothing);
    expect(control('travel'), findsNothing);
    expect(control('page-warehouse'), findsOneWidget);
    expect(control('page-store'), findsOneWidget);
    expect(control('page-companion'), findsOneWidget);
  });
  testWidgets(
    'Small phone store in both languages, locked and unlocked games',
    (tester) async {
      final game = GameProgress();
      await open(tester, const Size(320, 568), game: game);
      await tap(tester, 'page-companion');
      await tap(tester, 'more-games');
      expect(control('goods-route'), findsOneWidget);
      await tap(tester, 'goods-scaleGame');
      expect(find.text('Нужно ещё 100 монет'), findsOneWidget);
      await tester.tap(find.byTooltip('Закрыть'));
      await tester.pumpAndSettle();
      expect(game.coins, 0);
      for (int day = 0; day < 7; day++) {
        for (final n in Need.values) {
          game.complete(n);
        }
        game.nextDay();
      }
      for (final item in Goods.of(Department.games)) {
        await tap(tester, 'goods-${item.name}');
        await tester.ensureVisible(find.text('Купить'));
        await tester.tap(find.text('Купить'));
        await tester.pumpAndSettle();
        expect(game.owns(item), isTrue);
      }
      expect(game.coins, 20);
      for (final item in Goods.of(Department.games)) {
        await tap(tester, 'goods-${item.name}');
        final play = find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Играть'),
        );
        await tester.ensureVisible(play);
        await tester.pumpAndSettle();
        await tester.tap(play);
        await tester.pumpAndSettle();
        expect(control('game-stage'), findsOneWidget);
        expect(game.stageFor(item.name), 1);
        await savePixsoRender(tester, _screen, 'game-${item.name}');
        await tester.tap(find.byTooltip('Закрыть'));
        await tester.pumpAndSettle();
        expect(game.coins, 20);
        expect(game.stageFor(item.name), 1);
        expect(game.due(Need.fun), isTrue);
      }
      await setLanguage(tester, 'zh');
      for (final dept in Department.values) {
        await tap(tester, 'dept-${dept.name}');
        if (dept == Department.operations) {
          expect(find.text('仓库运营'), findsWidgets);
          continue;
        }
        final item = Goods.of(dept).last;
        await tap(tester, 'goods-${item.name}');
        expect(find.byTooltip('关闭'), findsOneWidget);
        await tester.tap(find.byTooltip('关闭'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
      await tap(tester, 'page-warehouse');
      await tap(tester, 'pin-sorting');
      expect(find.text('水彩颜料'), findsNothing);
      await tap(tester, 'pin-storage');
      expect(find.text('水彩颜料'), findsOneWidget);
    },
  );

  testWidgets(
    'One assembly, two parcels. The standalone warehouse has no visits.',
    (tester) async {
      await open(tester, const Size(1200, 800));
      expect(find.text('Воздушный змей'), findsOneWidget);
      await tap(tester, 'tab-photo');
      expect(find.text('Наушники'), findsOneWidget);
      expect(find.text('Фарфоровая ваза'), findsOneWidget);
      expect(find.text('Фотоотчёты'), findsOneWidget);
      await savePixsoRender(tester, _screen, 'photo');
      await tap(tester, 'tab-packing');
      expect(find.text('Сборка A1'), findsOneWidget);
      expect(find.text('Спальный мешок'), findsOneWidget);
      expect(find.text('Походный фонарь'), findsOneWidget);
      expect(control('travel'), findsNothing);
      await tap(tester, 'pin-sorting');
      expect(find.text('Акварель'), findsOneWidget);
    },
  );

  for (final size in const [
    Size(320, 568),
    Size(390, 844),
    Size(500, 815),
    Size(1024, 768),
    Size(1440, 900),
  ]) {
    testWidgets('Warehouse zones and dragon in RU / ZH at $size', (
      tester,
    ) async {
      await open(tester, size);
      expect(control('language'), findsNothing);
      expect(find.byIcon(Icons.translate_rounded), findsNothing);
      expect(
        find.textContaining(RegExp(r'демо|demo|演示', caseSensitive: false)),
        findsNothing,
      );
      await savePixsoRender(tester, _screen, 'warehouse-${size.width.toInt()}');
      for (final zone in Zone.values) {
        await tap(tester, 'pin-${zone.name}');
        expect(find.textContaining('KR-', findRichText: true), findsWidgets);
      }
      await tap(tester, 'gate');
      expect(find.text('Общие ворота'), findsOneWidget);
      await tap(tester, 'dragon');
      expect(find.text('Дракон узнал вас'), findsOneWidget);
      await savePixsoRender(tester, _screen, 'dragon-${size.width.toInt()}');
      await setLanguage(tester, 'zh');
      expect(find.text('我的仓库'), findsOneWidget);
      await tap(tester, 'pin-receiving');
      expect(find.text('茶具'), findsOneWidget);
      expect(control('travel'), findsNothing);
      expect(find.text('去做客'), findsNothing);
    });
  }
}
