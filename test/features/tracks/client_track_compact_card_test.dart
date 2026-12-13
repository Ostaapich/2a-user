import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/presentation/widgets/client_track_compact_card.dart';

void main() {
  setUpAll(() async {
    await (FontLoader('Gilroy')
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Regular.ttf'))
          ..addFont(rootBundle.load('assets/fonts/gilroy/Gilroy-Bold.ttf')))
        .load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('CupertinoIcons')..addFont(
          rootBundle.load('packages/cupertino_icons/assets/CupertinoIcons.ttf'),
        ))
        .load();
  });

  for (final (dark, fill, ink) in [
    (false, Color(0xFFD7E9FF), Color(0xFF174974)),
    (true, Color(0xFF233E5E), Color(0xFFA9D5FF)),
  ]) {
    testWidgets(
      'Bubble pending chip has its Pixso fill and opens history, dark=$dark',
      (tester) async {
        var historyOpened = false;
        final buildTheme = dark
            ? AppTheme.darkWithColors
            : AppTheme.lightWithColors;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildTheme(
              BrandColors.defaultColors,
              style: AppInterfaceStyle.bubble,
            ),
            home: Scaffold(
              body: SizedBox(
                width: 288,
                child: ClientTrackCompactCard(
                  cargoStyle: true,
                  trackNumber: 'DEMO8801001',
                  statusCode: 'pending',
                  status: 'В ожидании',
                  statusColor: Colors.orange,
                  productName: '',
                  selectable: false,
                  selected: false,
                  onToggleSelection: null,
                  onCopyTrack: () {},
                  onOpenDetails: (_) {},
                  onOpenStatus: () => historyOpened = true,
                  indicators: const [],
                  actions: const [],
                ),
              ),
            ),
          ),
        );
        final status = find.text('В ожидании');
        expect(tester.widget<Text>(status).style?.color, ink);
        expect(
          find.ancestor(
            of: status,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is DecoratedBox &&
                  widget.decoration ==
                      BoxDecoration(
                        color: fill,
                        borderRadius: BorderRadius.circular(8),
                      ),
            ),
          ),
          findsOneWidget,
        );
        await tester.tap(status);
        expect(historyOpened, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final (complete, photoState) in [
    (false, ClientTrackPhotoState.ready),
    (true, ClientTrackPhotoState.ready),
    (false, ClientTrackPhotoState.requested),
  ]) {
    testWidgets(
      'warehouse, product and photo states, complete=$complete, photo=$photoState',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: _testApp(
              child: SizedBox(
                width: 288,
                child: ClientTrackCompactCard(
                  cargoStyle: true,
                  trackNumber: 'TRACK-STATE-01',
                  status: 'На складе',
                  statusColor: Colors.black,
                  statusCode: 'in_warehouse',
                  productName: '',
                  productComplete: complete,
                  selectable: false,
                  selected: false,
                  onToggleSelection: null,
                  onCopyTrack: () {},
                  onOpenDetails: (_) {},
                  indicators: [
                    const ClientTrackIndicator(
                      icon: Icons.inventory_2,
                      title: 'Товар',
                      value: '',
                      label: 'Товар',
                      color: Colors.grey,
                      tabIndex: 0,
                    ),
                    ClientTrackIndicator(
                      icon: Icons.photo,
                      title: 'Фото',
                      value: '',
                      label: 'Фото',
                      color: Colors.grey,
                      tabIndex: 2,
                      photoState: photoState,
                    ),
                    const ClientTrackIndicator(
                      icon: Icons.help,
                      title: 'Вопрос',
                      value: '',
                      label: 'Вопрос',
                      color: Colors.grey,
                      tabIndex: 3,
                    ),
                  ],
                  actions: const [],
                ),
              ),
            ),
          ),
        );
        final warehouse = tester.widget<Text>(find.text('На складе'));
        final product = tester.widget<Text>(find.text('Товар'));
        final photos = tester.widget<Text>(find.text('Фото'));
        final questions = tester.widget<Text>(find.text('Вопрос'));
        const green = Color(0xFF08733F);
        expect(warehouse.style?.color, green);
        expect(product.style?.color, questions.style?.color);
        expect(photos.style?.color, questions.style?.color);
        final greenDot = find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration ==
                  const BoxDecoration(color: green, shape: BoxShape.circle),
        );
        for (final (index, isReady) in [
          (0, complete),
          (2, photoState == ClientTrackPhotoState.ready),
          (3, false),
        ]) {
          final indicator = find.byKey(
            ValueKey('client-track-indicator-$index'),
          );
          final svg = tester.widget<SvgPicture>(
            find.descendant(of: indicator, matching: find.byType(SvgPicture)),
          );
          final android =
              !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
          expect(svg.renderingStrategy.name, android ? 'raster' : 'picture');
          final dot = find.descendant(of: indicator, matching: greenDot);
          expect(dot, isReady ? findsOneWidget : findsNothing);
          if (isReady) {
            expect(tester.getSize(dot), const Size.square(8));
            final icon = find.descendant(
              of: indicator,
              matching: find.byType(CargoIcon),
            );
            expect(
              tester.getRect(dot).right,
              lessThan(tester.getRect(icon).left),
            );
          }
        }
        expect(tester.takeException(), isNull);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.iOS,
      }),
    );
  }

  for (final assembly in [false, true]) {
    testWidgets('Pixso ticket geometry and actions, assembly=$assembly', (
      tester,
    ) async {
      final width = assembly ? 288.0 : 408.0;
      final statusLabel = assembly ? 'Доставлена' : 'На складе';
      if (assembly) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 844);
        addTearDown(tester.view.reset);
      }
      final opened = <int>[];
      var viewedHistory = false;
      await tester.pumpWidget(
        ProviderScope(
          child: _testApp(
            child: SizedBox(
              width: width,
              child: ClientTrackCompactCard(
                cargoStyle: true,
                cargoAssembly: assembly,
                trackNumber: 'DEMO8801002',
                status: statusLabel,
                statusCode: assembly ? 'delivered' : null,
                statusColor: const Color(0xFF206148),
                productName: 'Кроссовки Nike Air Max 270',
                selectable: !assembly,
                selected: false,
                onToggleSelection: () {},
                onCopyTrack: () {},
                showCopyAction: false,
                onOpenDetails: opened.add,
                onOpenStatus: () => viewedHistory = true,
                indicators: [
                  ClientTrackIndicator(
                    icon: Icons.photo_library_outlined,
                    title: assembly ? 'Треки' : 'Фото',
                    value: assembly ? '2' : 'Готово',
                    label: assembly ? 'Два трека' : 'Фотоотчёт готов',
                    color: const Color(0xFF206148),
                    tabIndex: assembly ? 4 : 2,
                  ),
                  if (assembly) ...[
                    const ClientTrackIndicator(
                      icon: Icons.inventory_2_outlined,
                      title: 'Места',
                      value: '1',
                      label: 'Одно место',
                      color: Color(0xFF206148),
                      tabIndex: 3,
                    ),
                    const ClientTrackIndicator(
                      icon: Icons.local_shipping_outlined,
                      title: 'Доставка',
                      value: 'Самовывоз',
                      label: 'Самовывоз из терминала',
                      color: Color(0xFF206148),
                      tabIndex: 2,
                    ),
                  ],
                ],
                actions: [
                  ClientTrackQuickAction(
                    icon: Icons.edit_note,
                    label: 'Заметка',
                    onTap: () => opened.add(0),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      const code = ValueKey('client-track-card-DEMO8801002');
      expect(
        tester.getSize(find.byKey(code)),
        Size(width, assembly ? 118 : 104),
      );
      final status = find.text(statusLabel);
      var statusBounds = tester.getRect(status);
      if (assembly) {
        final card = tester.getRect(find.byKey(code));
        final badge = find.ancestor(
          of: status,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration ==
                    BoxDecoration(
                      color: const Color(0xFFD9F6E5),
                      borderRadius: BorderRadius.circular(8),
                    ),
          ),
        );
        expect(badge, findsOneWidget);
        final badgeBounds = tester.getRect(badge);
        expect(badgeBounds.right, card.right - 12);
        expect(statusBounds.right, badgeBounds.right - 8);
        statusBounds = badgeBounds;
        for (final (index, label, value) in [
          (4, 'Треки', '2'),
          (3, 'Места', '1'),
          (2, 'Доставка', 'Самовывоз'),
        ]) {
          final indicator = find.byKey(
            ValueKey('client-track-indicator-$index'),
          );
          expect(
            tester.getCenter(find.text(label)).dx,
            closeTo(tester.getCenter(indicator).dx, 0.01),
          );
          expect(
            tester.getCenter(find.text(value)).dx,
            closeTo(tester.getCenter(indicator).dx, 0.01),
          );
        }
      }
      await tester.tapAt(
        Offset(statusBounds.left - 10, statusBounds.center.dy),
      );
      await tester.tapAt(
        Offset(statusBounds.center.dx, statusBounds.bottom + 6),
      );
      expect(opened, [0, 0]);
      expect(viewedHistory, isFalse);
      opened.clear();

      await tester.tap(status);
      expect(viewedHistory, isTrue);
      expect(opened, isEmpty);
      await tester.tap(find.text(assembly ? 'Треки' : 'Фото'));
      expect(opened, [assembly ? 4 : 2]);
      if (!assembly) {
        await tester.tap(find.byTooltip('Действия с треком'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Заметка'));
        await tester.pumpAndSettle();
        expect(opened, [2, 0]);
      }
    });
  }

  testWidgets('card keeps selection independent from opening details', (
    tester,
  ) async {
    var selectionCount = 0;
    final openedTabs = <int>[];

    await tester.pumpWidget(
      _testApp(
        child: ClientTrackCompactCard(
          trackNumber: 'YT123456789',
          status: 'На складе',
          statusColor: const Color(0xFF168A5B),
          productName: 'Кроссовки',
          selectable: true,
          selected: false,
          onToggleSelection: () => selectionCount++,
          onCopyTrack: () {},
          onOpenDetails: openedTabs.add,
          indicators: const [
            ClientTrackIndicator(
              icon: Icons.photo_library_outlined,
              title: 'Фото',
              value: 'Готово',
              label: 'Фотоотчёт готов',
              color: Color(0xFF168A5B),
              tabIndex: 1,
            ),
          ],
          actions: const [],
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('client-track-selection')));
    await tester.pump();
    expect(selectionCount, 1);
    expect(openedTabs, isEmpty);

    await tester.tap(
      find.byKey(const ValueKey('client-track-card-YT123456789')),
    );
    await tester.pump();
    expect(openedTabs, [0]);
  });

  testWidgets('status indicators open their matching detail tab', (
    tester,
  ) async {
    final openedTabs = <int>[];
    await tester.pumpWidget(
      _testApp(
        child: ClientTrackCompactCard(
          trackNumber: 'YT123',
          status: 'В ожидании',
          statusColor: const Color(0xFFD97706),
          productName: '',
          selectable: false,
          selected: false,
          onToggleSelection: null,
          onCopyTrack: () {},
          onOpenDetails: openedTabs.add,
          indicators: const [
            ClientTrackIndicator(
              icon: Icons.inventory_2_outlined,
              title: 'Товар',
              value: 'Не заполнено',
              label: 'Товар не заполнен',
              color: Color(0xFFD97706),
              tabIndex: 0,
            ),
            ClientTrackIndicator(
              icon: Icons.help_outline_rounded,
              title: 'Вопросы',
              value: 'Ждёт ответа',
              label: '2 · ждёт ответа',
              color: Color(0xFFD97706),
              tabIndex: 2,
            ),
          ],
          actions: const [],
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('client-track-indicator-2')));
    await tester.pump();
    expect(openedTabs, [2]);
    expect(find.text('Информация о товаре не заполнена'), findsNothing);
  });

  testWidgets('compact card stays overflow-free on a narrow viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _testApp(
        textScale: 1.3,
        child: ClientTrackCompactCard(
          trackNumber: '79132563149057',
          status: 'Передан транспортной компании',
          statusColor: const Color(0xFF2D6CDF),
          productName: 'Очень длинное название товара для проверки карточки',
          selectable: true,
          selected: true,
          onToggleSelection: () {},
          onCopyTrack: () {},
          onOpenDetails: (_) {},
          indicators: const [
            ClientTrackIndicator(
              icon: Icons.photo_library_outlined,
              title: 'Фото',
              value: 'Готово',
              label: 'Фотоотчёт готов',
              color: Color(0xFF168A5B),
              tabIndex: 1,
            ),
          ],
          actions: [
            ClientTrackQuickAction(
              icon: Icons.help_outline_rounded,
              label: 'Вопрос',
              onTap: () {},
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('79132563149057'), findsOneWidget);
  });

  testWidgets('state and action cells stay uniform and tappable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _testApp(
        textScale: 1.3,
        child: ClientTrackCompactCard(
          trackNumber: 'YT123456789',
          status: 'На складе',
          statusColor: const Color(0xFF168A5B),
          productName: 'Кроссовки',
          selectable: true,
          selected: false,
          onToggleSelection: () {},
          onCopyTrack: () {},
          onOpenDetails: (_) {},
          indicators: const [
            ClientTrackIndicator(
              icon: Icons.inventory_2_rounded,
              title: 'Товар',
              value: 'Заполнено',
              label: 'Товар заполнен',
              color: Color(0xFF168A5B),
              tabIndex: 0,
            ),
            ClientTrackIndicator(
              icon: Icons.photo_library_rounded,
              title: 'Фото',
              value: 'Готово',
              label: 'Фотоотчёт готов',
              color: Color(0xFF168A5B),
              tabIndex: 1,
            ),
            ClientTrackIndicator(
              icon: Icons.help_outline_rounded,
              title: 'Вопросы',
              value: 'Ждёт ответа',
              label: 'Вопрос ждёт ответа',
              color: Color(0xFFD97706),
              tabIndex: 2,
            ),
            ClientTrackIndicator(
              icon: Icons.assignment_return_rounded,
              title: 'Возврат',
              value: 'Оформлен',
              label: 'Возврат оформлен',
              color: Color(0xFFD97706),
              tabIndex: 3,
            ),
          ],
          actions: [
            ClientTrackQuickAction(
              icon: Icons.help_outline_rounded,
              label: 'Вопрос',
              onTap: () {},
            ),
            ClientTrackQuickAction(
              icon: Icons.swap_horiz_rounded,
              label: 'Перенести',
              onTap: () {},
            ),
            ClientTrackQuickAction(
              icon: Icons.edit_note_rounded,
              label: 'Заметка',
              onTap: () {},
            ),
            ClientTrackQuickAction(
              icon: Icons.photo_camera_outlined,
              label: 'Фотоотчёт',
              onTap: () {},
            ),
            ClientTrackQuickAction(
              icon: Icons.assignment_return_outlined,
              label: 'Возврат',
              onTap: () {},
            ),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(
      tester
          .getSize(find.byKey(const ValueKey('client-track-indicator-0')))
          .height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('client-track-action-Вопрос')))
          .height,
      greaterThanOrEqualTo(44),
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('client-track-action-panel')))
          .height,
      greaterThanOrEqualTo(64),
    );
    expect(
      tester
          .getSize(find.byKey(const ValueKey('client-track-action-panel')))
          .width,
      lessThanOrEqualTo(
        tester
            .getSize(
              find.byKey(const ValueKey('client-track-card-YT123456789')),
            )
            .width,
      ),
    );
    expect(find.text('Заполнено'), findsNothing);
    expect(find.text('Готово'), findsNothing);
    expect(find.text('Ждёт ответа'), findsNothing);
    expect(find.text('Оформлен'), findsNothing);
  });

  testWidgets(
    'all six actions remain visible and tappable at320px with large text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final labels = [
        'Вопросы',
        'Перенести',
        'Заметка',
        'Фотоотчёт',
        'Возврат',
        'Удалить',
      ];
      final taps = <String>[];
      await tester.pumpWidget(
        _testApp(
          textScale: 1.6,
          child: ClientTrackCompactCard(
            trackNumber: 'TEST',
            status: 'На складе',
            statusColor: Colors.green,
            productName: 'Товар',
            selectable: false,
            selected: false,
            onToggleSelection: null,
            onCopyTrack: () {},
            onOpenDetails: (_) {},
            indicators: const [],
            actions: [
              for (final label in labels)
                ClientTrackQuickAction(
                  icon: Icons.help_outline,
                  label: label,
                  onTap: () => taps.add(label),
                ),
            ],
          ),
        ),
      );
      final panel = tester.getRect(
        find.byKey(const ValueKey('client-track-action-panel')),
      );
      for (final label in labels) {
        final action = find.byKey(ValueKey('client-track-action-$label'));
        final rect = tester.getRect(action);
        expect(rect.left, greaterThanOrEqualTo(panel.left));
        expect(rect.right, lessThanOrEqualTo(panel.right));
        expect(rect.top, greaterThanOrEqualTo(panel.top));
        expect(rect.bottom, lessThanOrEqualTo(panel.bottom));
        expect(rect.width, greaterThanOrEqualTo(44));
        expect(rect.height, greaterThanOrEqualTo(44));
        await tester.tap(action);
      }
      expect(taps, labels);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('compact card visual baseline matches the client app style', (
    tester,
  ) async {
    final comparator = goldenFileComparator;
    if (comparator is LocalFileComparator) {
      goldenFileComparator = _TrackCardGoldenComparator(
        comparator.basedir.resolve('client_track_compact_card_test.dart'),
      );
      addTearDown(() => goldenFileComparator = comparator);
    }
    tester.view.physicalSize = const Size(390, 420);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      _testApp(
        seedColor: const Color(0xFFFF5A1F),
        backgroundColor: const Color(0xFFF4F5FC),
        child: RepaintBoundary(
          key: const ValueKey('client-track-style-golden'),
          child: ColoredBox(
            color: const Color(0xFFF4F5FC),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: ClientTrackCompactCard(
                trackNumber: '79132563149057',
                status: 'На складе',
                statusColor: const Color(0xFF168A5B),
                productName: 'Кроссовки Nike Air Max',
                selectable: true,
                selected: false,
                onToggleSelection: () {},
                onCopyTrack: () {},
                onOpenDetails: (_) {},
                indicators: const [
                  ClientTrackIndicator(
                    icon: Icons.inventory_2_rounded,
                    title: 'Товар',
                    value: 'Заполнено',
                    label: 'Товар заполнен',
                    color: Color(0xFF168A5B),
                    tabIndex: 0,
                  ),
                  ClientTrackIndicator(
                    icon: Icons.photo_library_outlined,
                    title: 'Фото',
                    value: 'Нет',
                    label: 'Фотоотчёта нет',
                    color: Color(0xFF7C8494),
                    tabIndex: 1,
                  ),
                  ClientTrackIndicator(
                    icon: Icons.help_outline_rounded,
                    title: 'Вопросы',
                    value: 'Ждёт ответа',
                    label: 'Вопрос ждёт ответа',
                    color: Color(0xFFD97706),
                    tabIndex: 2,
                  ),
                ],
                actions: [
                  ClientTrackQuickAction(
                    icon: Icons.forum_outlined,
                    label: 'Вопросы',
                    onTap: () {},
                  ),
                  ClientTrackQuickAction(
                    icon: Icons.swap_horiz_rounded,
                    label: 'Перенести',
                    onTap: () {},
                  ),
                  ClientTrackQuickAction(
                    icon: Icons.edit_note_rounded,
                    label: 'Заметка',
                    onTap: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await expectLater(
      find.byKey(const ValueKey('client-track-style-golden')),
      matchesGoldenFile('goldens/client_track_compact_card_style.png'),
    );
  });

  testWidgets('detail tabs expose all five sections and selection semantics', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      _testApp(
        child: StatefulBuilder(
          builder: (context, setState) => ClientTrackDetailTabs(
            selectedIndex: selected,
            onSelected: (value) => setState(() => selected = value),
          ),
        ),
      ),
    );

    for (final label in ClientTrackDetailTabs.labels) {
      expect(find.text(label), findsOneWidget);
    }

    expect(ClientTrackDetailTabs.labels[1], 'До склада');

    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-4')));
    await tester.pumpAndSettle();
    expect(selected, 4);
    expect(
      tester.getSemantics(find.text('Возвраты')),
      matchesSemantics(
        label: 'Возвраты',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
      ),
    );
  });

  testWidgets('warehouse delivery tab can be hidden without shifting indices', (
    tester,
  ) async {
    var selected = 0;
    await tester.pumpWidget(
      _testApp(
        child: StatefulBuilder(
          builder: (context, setState) => ClientTrackDetailTabs(
            selectedIndex: selected,
            visibleIndices: const [0, 2, 3, 4],
            onSelected: (value) => setState(() => selected = value),
          ),
        ),
      ),
    );

    expect(find.text('До склада'), findsNothing);
    expect(find.text('Фото'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('client-track-detail-tab-2')));
    await tester.pumpAndSettle();
    expect(selected, 2);
  });
}

Widget _testApp({
  required Widget child,
  double textScale = 1,
  Color seedColor = const Color(0xFF3267D6),
  Color backgroundColor = Colors.white,
}) {
  return MaterialApp(
    theme: ThemeData(
      fontFamily: 'Gilroy',
      colorScheme: ColorScheme.fromSeed(seedColor: seedColor),
    ),
    home: MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: Scaffold(
        backgroundColor: backgroundColor,
        body: Center(child: child),
      ),
    ),
  );
}

class _TrackCardGoldenComparator extends LocalFileComparator {
  _TrackCardGoldenComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    try {
      if (result.passed) return true;

      // The two supported Skia revisions round a few antialiased colors
      // differently. Keep the dimensions and alpha exact and bound the RGB
      // rounding difference as well as the number of pixels affected.
      if (result.diffPercent <= 0.002) {
        final expected = (await result.diffs!['masterImage']!.toByteData())!;
        final actual = (await result.diffs!['testImage']!.toByteData())!;
        var sameRendering = true;
        for (var offset = 0; offset < actual.lengthInBytes; offset++) {
          final delta = (actual.getUint8(offset) - expected.getUint8(offset))
              .abs();
          if (delta > (offset % 4 == 3 ? 0 : 2)) {
            sameRendering = false;
            break;
          }
        }
        if (sameRendering) return true;
      }

      throw FlutterError(await generateFailureOutput(result, golden, basedir));
    } finally {
      result.dispose();
    }
  }
}
