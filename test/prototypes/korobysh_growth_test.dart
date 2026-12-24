import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/freight_album.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/game/growth_panel.dart';
import 'package:twoalogisticcabineuser/src/features/korobysh/game/progress.dart';

void main() {
  final midnight = DateTime.utc(2026, 12, 13, 16);
  DateTime clock() => midnight;

  void fullDay(GameProgress game) {
    for (final need in Need.values) {
      expect(game.complete(need), 15);
    }
  }

  GameProgress restore(GameProgress game) =>
      GameProgress.decode(game.encode(), clock: clock);

  GameProgress migrate(GameProgress game) {
    final legacy = jsonDecode(game.encode()) as Map<String, dynamic>
      ..remove('xp')
      ..remove('milestones');
    return GameProgress.decode(jsonEncode(legacy), clock: clock);
  }

  test('XP and coins are awarded once per need per Shanghai day', () {
    var time = midnight.subtract(const Duration(milliseconds: 1));
    final game = GameProgress(clock: () => time);
    expect(game.xp, 0);
    expect(game.levelNumber, 1);
    expect(game.experienceToNext, 100);
    expect(game.milestones, isEmpty);
    expect(game.complete(Need.food), 15);
    expect(game.complete(Need.food), 0);
    expect(game.xp, 10);
    expect(game.milestones, {Milestone.firstCare});
    time = midnight;
    final restored = restore(game);
    for (final need in [Need.fun, Need.order, Need.bath]) {
      restored.complete(need);
    }
    expect(restored.milestones, {Milestone.firstCare});
    expect(restored.complete(Need.food), 15);
    expect(restored.milestones, {Milestone.firstCare, Milestone.fullDay});
    expect(restored.coins, 75);
    expect(restored.xp, 50);
    final copy = restore(restored);
    expect(copy.complete(Need.fun), 0);
    expect(copy.xp, 50);
    expect(copy.coins, 75);
    copy.nextDay();
    copy.complete(Need.order);
    expect(restore(copy).milestones, contains(Milestone.fullDay));
  });

  test('Every 100 XP levels up regardless of purchases, rent or rides', () {
    final game = GameProgress(clock: clock);
    expect(game.buy(Goods.scanner), isFalse);
    expect(game.milestones, isEmpty);
    fullDay(game);
    expect(game.lease(), isFalse);
    expect(game.coins, 60);
    expect(game.xp, 40);
    expect(game.milestones, isNot(contains(Milestone.firstPurchase)));
    game.nextDay();
    fullDay(game);
    expect(game.lease(), isTrue);
    expect(game.send(), isTrue);
    expect(game.coins, 5);
    expect(game.xp, 80);
    game.nextDay();
    game.complete(Need.order);
    expect(game.experienceToNext, 10);
    expect(game.levelNumber, 1);
    game.complete(Need.food);
    final restored = restore(game);
    expect(restored.xp, 100);
    expect(restored.experienceToNext, 100);
    expect(restored.levelNumber, 2);
    expect(restored.coins, 35);
    expect(restored.buy(Goods.scanner), isFalse);
    restored.complete(Need.bath);
    expect(restored.buy(Goods.scanner), isTrue);
    expect(restored.buy(Goods.scanner), isFalse);
    expect(restored.coins, 10);
    expect(restored.xp, 110);
    expect(restored.milestones, contains(Milestone.operator));
  });

  test('Offline demo exchange keeps all 17 days of experience', () {
    final game = GameProgress(clock: clock);
    for (var i = 0; i < 17; i++) {
      fullDay(game);
      game.nextDay();
    }
    expect(game.exchange(), isTrue);
    expect(game.coins, 20);
    expect(restore(game).xp, 680);
    expect(game.levelNumber, 7);
    expect(game.milestones, {Milestone.firstCare, Milestone.fullDay});
  });

  test('Three worn kinds, not colours or purchases, unlock outfitter', () {
    final game = GameProgress(clock: clock);
    for (var i = 0; i < 4; i++) {
      fullDay(game);
      game.nextDay();
    }
    for (final item in [Goods.scarf, Goods.scarfMint, Goods.scarfSun]) {
      expect(game.buy(item), isTrue);
    }
    expect(game.milestones, contains(Milestone.firstPurchase));
    expect(game.milestones, isNot(contains(Milestone.outfitter)));
    game.toggle(Goods.scarfSun);
    expect(game.buy(Goods.glasses), isTrue);
    expect(game.buy(Goods.vest), isTrue);
    expect(game.milestones, isNot(contains(Milestone.outfitter)));
    game.toggle(Goods.scarf);
    expect(game.milestones, contains(Milestone.outfitter));
    game.toggle(Goods.scarf);
    expect(game.buy(Goods.scanner), isTrue);
    game.toggle(Goods.scanner);
    game.recordGuestHelp();
    game.recordGuestHelp();
    game.nextDay();
    final restored = restore(game);
    expect(restored.milestones, unorderedEquals(Milestone.values));
    expect(restored.milestones.clear, throwsUnsupportedError);
    expect(restored.xp, 160);
  });

  test('Old saves backfill proven achievements without replaying rewards', () {
    final game = GameProgress(clock: clock);
    expect(migrate(game).milestones, isEmpty);
    game.recordGuestHelp();
    fullDay(game);
    game.nextDay();
    fullDay(game);
    game.nextDay();
    fullDay(game);
    for (final item in [Goods.scarf, Goods.cap, Goods.glasses, Goods.cart]) {
      expect(game.buy(item), isTrue);
    }
    game.toggle(Goods.cart);
    game.nextDay();
    final migrated = migrate(game);
    expect(migrated.milestones, unorderedEquals(Milestone.values));
    expect(migrated.xp, 40);
    expect(migrated.coins, game.coins);
    expect(migrated.earnedToday, 0);
    expect(migrated.complete(Need.fun), 15);
    final copy = restore(migrated);
    expect(copy.xp, 50);
    expect(copy.complete(Need.fun), 0);
    expect(copy.milestones, unorderedEquals(Milestone.values));
  });

  for (final zh in [false, true]) {
    testWidgets(
      'Account freight tab mounts on demand and never falls back to local totals in ${zh ? 'zh' : 'ru'}',
      (tester) async {
        final game = GameProgress(clock: clock)..complete(Need.food);
        expect(game.send(), isTrue);
        final unavailable = ValueNotifier(false);
        addTearDown(unavailable.dispose);
        int loads = 0;
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(zh ? 'zh' : 'ru'),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(
              body: GrowthPanel(
                game: game,
                freightAlbum: ValueListenableBuilder<bool>(
                  valueListenable: unavailable,
                  builder: (_, failed, _) {
                    loads++;
                    return Text(failed ? 'unavailable' : 'loading');
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(zh ? '货运成就' : 'Достижения за грузы'), findsOneWidget);
        expect(
          find.textContaining(zh ? '货运成就 ·' : 'Достижения за грузы ·'),
          findsNothing,
        );
        await tester.tap(find.byKey(const ValueKey('growth')));
        await tester.pumpAndSettle();
        expect(loads, 0);
        await tester.tap(find.byKey(const ValueKey('cargo-goals')));
        await tester.pumpAndSettle();
        expect(find.text('loading'), findsOneWidget);
        expect(find.byType(FreightAlbum), findsNothing);
        unavailable.value = true;
        await tester.pump();
        expect(find.text('unavailable'), findsOneWidget);
        expect(find.byType(FreightAlbum), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Growth opens all six achievements at 320 in ${zh ? 'zh' : 'ru'}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 480);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final game = GameProgress(clock: clock)..complete(Need.food);
        await tester.pumpWidget(
          MaterialApp(
            locale: Locale(zh ? 'zh' : 'ru'),
            supportedLocales: const [Locale('ru'), Locale('zh')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: GrowthPanel(game: game),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(zh ? '第 1 级' : 'Уровень 1'), findsOneWidget);
        expect(find.text('1 / 6'), findsOneWidget);
        expect(
          tester
              .widget<LinearProgressIndicator>(
                find.byType(LinearProgressIndicator),
              )
              .value,
          closeTo(.1, 1e-9),
        );
        await tester.tap(find.byKey(const ValueKey('growth')));
        await tester.pumpAndSettle();
        expect(find.text(zh ? '成就' : 'Достижения'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
        expect(find.byIcon(Icons.lock_outline_rounded), findsNWidgets(5));
        final last = find.text(zh ? '机械师' : 'Механик');
        await tester.ensureVisible(last);
        await tester.pumpAndSettle();
        expect(last.hitTestable(), findsOneWidget);
        await tester.tap(find.byTooltip(zh ? '关闭' : 'Закрыть'));
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
