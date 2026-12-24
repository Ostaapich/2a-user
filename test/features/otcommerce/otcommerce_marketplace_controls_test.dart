import 'dart:async';
import 'package:twoalogisticcabineuser/src/features/otcommerce/data/otcommerce_category_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_product.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/domain/otcommerce_store.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_category_sheet.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_catalog_header.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_price_filter.dart';

const ali = OtcommerceMarketplace.alibaba1688;
OtcommerceCategory category(String name, OtcommerceMarketplace provider) =>
    OtcommerceCategory(id: name, name: name, provider: provider);

void main() {
  testWidgets(
    'category switches fence stale loads, reset search and reuse roots',
    (tester) async {
      final taobao = Completer<List<OtcommerceCategory>>();
      final poizon = Completer<List<OtcommerceCategory>>();
      final calls = <OtcommerceMarketplace>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtcommerceCategorySheet(
              provider: ali,
              categories: [category('1688 root', ali)],
              loadCategories: () async => [],
              loadProviderCategories: (provider) {
                calls.add(provider);
                return provider == OtcommerceMarketplace.taobao
                    ? taobao.future
                    : poizon.future;
              },
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), 'missing');
      await tester.tap(find.byKey(const ValueKey('category-provider-taobao')));
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '',
      );
      await tester.tap(find.byKey(const ValueKey('category-provider-poizon')));
      await tester.pump();
      poizon.complete([category('Poizon root', OtcommerceMarketplace.poizon)]);
      await tester.pumpAndSettle();
      taobao.complete([category('Taobao root', OtcommerceMarketplace.taobao)]);
      await tester.pumpAndSettle();
      expect(find.text('Poizon root'), findsOneWidget);
      expect(find.text('Taobao root'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('category-provider-taobao')));
      await tester.pumpAndSettle();
      expect(find.text('Taobao root'), findsOneWidget);
      await tester.tap(find.byKey(ValueKey('category-provider-${ali.name}')));
      await tester.pumpAndSettle();
      expect(find.text('1688 root'), findsOneWidget);
      expect(calls, [
        OtcommerceMarketplace.taobao,
        OtcommerceMarketplace.poizon,
      ]);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'open category modal adopts new versions and reconciles branch IDs',
    (tester) async {
      final updates = StreamController<OtcommerceCategoryUpdate>.broadcast();
      addTearDown(updates.close);
      OtcommerceCategory branch(String name, {String id = 'root'}) =>
          OtcommerceCategory(
            id: id,
            name: name,
            provider: ali,
            children: [category('Leaf', ali)],
          );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtcommerceCategorySheet(
              provider: ali,
              categories: [branch('Original')],
              loadCategories: () async => [],
              categoryUpdates: updates.stream,
            ),
          ),
        ),
      );
      await tester.tap(find.text('Original'));
      await tester.pump();
      updates.add(
        OtcommerceCategoryUpdate(ali, 'ru', 'b' * 64, [branch('Renamed')]),
      );
      await tester.pumpAndSettle();
      expect(find.text('Renamed'), findsOneWidget);
      expect(find.text('Leaf'), findsOneWidget);
      expect(find.byKey(const ValueKey('category-view-all')), findsOneWidget);
      updates.add(
        OtcommerceCategoryUpdate(ali, 'ru', 'c' * 64, [
          branch('Replacement', id: 'new'),
        ]),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('category-view-all')), findsNothing);
      expect(find.text('Replacement'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('category result carries the selected provider', (tester) async {
    List<OtcommerceCategory>? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showModalBottomSheet<List<OtcommerceCategory>>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => OtcommerceCategorySheet(
                    provider: ali,
                    categories: [category('ali', ali)],
                    loadCategories: () async => [],
                    loadProviderCategories: (p) async => [
                      category('selected', p),
                    ],
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('category-provider-poizon')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('selected'));
    await tester.pumpAndSettle();
    expect(result!.single.provider, OtcommerceMarketplace.poizon);
  });

  testWidgets(
    'filter defaults all, applies RUB scope, reset clears everything',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 844);
      addTearDown(tester.view.reset);
      OtcommerceFilterSelection? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                child: const Text('Open'),
                onPressed: () async {
                  result =
                      await showModalBottomSheet<OtcommerceFilterSelection>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const OtcommercePriceFilter(),
                      );
                },
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<Semantics>(
              find
                  .ancestor(
                    of: find.byKey(const ValueKey('filter-provider-all')),
                    matching: find.byType(Semantics),
                  )
                  .first,
            )
            .properties
            .selected,
        true,
      );
      expect(find.text('Цена товара, ₽'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('filter-provider-taobao')));
      await tester.enterText(find.byType(TextField).first, '100,50');
      await tester.enterText(find.byType(TextField).last, '500');
      await tester.pump();
      await tester.tap(find.text('Показать'));
      await tester.pumpAndSettle();
      expect(result?.min, 100.5);
      expect(result?.max, 500.0);
      expect(result?.provider, OtcommerceMarketplace.taobao);
      expect(result?.properties, isEmpty);
      expect(result?.brand, isNull);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Сбросить'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Показать'));
      await tester.pumpAndSettle();
      expect(result?.min, isNull);
      expect(result?.max, isNull);
      expect(result?.provider, isNull);
      expect(result?.properties, isEmpty);
      expect(result?.brand, isNull);
    },
  );

  testWidgets('header does not repeat the selected marketplace as a caption', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    Widget header({required bool show, required bool all}) => MaterialApp(
      home: Scaffold(
        body: OtcommerceCatalogHeader(
          controller: controller,
          provider: ali,
          searchProvider: OtcommerceMarketplace.poizon,
          sort: 'default',
          imageSearch: false,
          onSearch: () {},
          onPhotoSearch: () {},
          onProviderChanged: (_) {},
          onSortChanged: (_) {},
          onFilters: () {},
          showProviderSelector: show,
          searchAllProviders: all,
        ),
      ),
    );
    await tester.pumpWidget(header(show: true, all: true));
    expect(find.text('1688'), findsOneWidget);
    expect(find.text('Поиск: все площадки'), findsNothing);
    await tester.pumpWidget(header(show: false, all: false));
    expect(find.text('1688'), findsNothing);
    expect(find.text('Поиск: Poizon'), findsNothing);
  });
  testWidgets(
    'a seventh property requires clearing a choice and switching providers clears selections',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.reset);
      final facets = OtcommerceFacets(
        provider: ali,
        brands: const [(id: 'brand', name: 'JBL')],
        properties: [
          for (var i = 0; i < 7; i++)
            (
              id: 'p$i',
              name: 'Свойство $i',
              values: [(id: 'v$i', name: 'Значение $i')],
            ),
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OtcommercePriceFilter(
              provider: ali,
              facets: {ali: facets},
              brand: facets.brands.single,
              properties: {
                for (final p in facets.properties.take(6))
                  p.id: p.values.single,
              },
            ),
          ),
        ),
      );
      final seventh = find.byKey(const ValueKey('filter-group-p6'));
      expect(tester.widget<OutlinedButton>(seventh).onPressed, isNull);
      final remove = find.byTooltip('Убрать Свойство 0');
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      expect(tester.widget<OutlinedButton>(seventh).onPressed, isNotNull);
      final change = find.byKey(const ValueKey('filter-provider-taobao'));
      await tester.ensureVisible(change);
      await tester.tap(change);
      await tester.pumpAndSettle();
      expect(seventh, findsNothing);
      await tester.tap(
        find.byKey(const ValueKey('filter-provider-alibaba1688')),
      );
      await tester.pumpAndSettle();
      expect(find.text('JBL'), findsNothing);
      expect(find.text('Значение 1'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'filter explains invalid range and remains usable with large text and keyboard',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(child: const OtcommercePriceFilter()),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).first, '500');
      await tester.enterText(find.byType(TextField).last, '100');
      await tester.pump();
      expect(find.text('Не меньше цены «От»'), findsOneWidget);
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField).last, '1000');
      await tester.pump();
      await tester.ensureVisible(find.text('Показать'));
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
