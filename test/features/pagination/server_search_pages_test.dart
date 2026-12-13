import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/cache/stale_data_cache.dart';
import 'package:twoalogisticcabineuser/src/core/network/api_client.dart';
import 'package:twoalogisticcabineuser/src/features/invoices/data/invoices_provider.dart';
import 'package:twoalogisticcabineuser/src/features/post/data/post_api.dart';
import 'package:twoalogisticcabineuser/src/features/search/presentation/search_controller.dart';
import 'package:twoalogisticcabineuser/src/features/shop/data/shop_provider.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_models.dart';
import 'package:twoalogisticcabineuser/src/features/sp_finance/data/sp_v2_repository.dart';
import 'package:twoalogisticcabineuser/src/features/tracks/data/tracks_provider.dart';

typedef _Query = Map<String, dynamic>;

class _Api extends ApiClient {
  final calls = <_Query>[];
  final FutureOr<Object> Function(_Query) reply;
  _Api(this.reply);

  @override
  Future<Response<T>> get<T>(
    String path, {
    _Query? queryParameters,
    Options? options,
  }) async {
    final q = {'path': path, ...?queryParameters};
    calls.add(q);
    final data = await reply(q);
    return Response<T>(
      requestOptions: RequestOptions(path: path),
      statusCode: 200,
      data: data as T,
    );
  }
}

ProviderContainer _container(_Api api) {
  final container = ProviderContainer(
    overrides: [
      apiClientProvider.overrideWithValue(api),
      staleDataCacheEnabledProvider.overrideWithValue(false),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final mode in ['all', 'singles', 'groups']) {
    test(
      'tracks $mode retain search, filters and server cursor through refresh',
      () async {
        final grouped = mode == 'groups';
        final api = _Api((q) {
          final skip = q['skip'] as int;
          final take = q['take'] as int;
          final count = grouped && skip == 0 ? 60 : take;
          return {
            'data': [
              for (var id = skip + 1; id <= skip + count && id <= 105; id++)
                {
                  'id': id,
                  'trackNumber': id == 1 ? 'YT12' : 'YT12-$id',
                  'status': 'in_warehouse',
                  'createdAt': '2026-11-10T00:00:00Z',
                  'updatedAt': '2026-11-10T00:00:00Z',
                  if (grouped) 'assemblyId': skip + 1,
                  if (grouped) 'assemblyRef': skip + 1,
                },
            ],
            if (grouped) 'encoding': 'assemblies-v1',
            if (grouped)
              'assembliesById': {
                '${skip + 1}': {
                  'id': skip + 1,
                  'number': 'ASM-$skip',
                  'status': 'shipped',
                },
              },
            'nextSkip': (skip + count).clamp(0, 105),
            'total': 105,
            'hasMore': skip + count < 105,
          };
        });
        final c = _container(api);
        final p = paginatedTracksProvider('TEST');
        c.listen(p, (_, _) {});
        final n = c.read(p);
        n.seedInitialFilters(
          TracksFilterParams(
            clientCode: 'TEST',
            viewMode: mode,
            search: 'YT12',
            sortBy: 'updatedAt',
            assemblyStatusCode: grouped ? 'shipped' : null,
            assemblyDeliveryInfo: grouped ? 'filled' : null,
            statusCode: grouped ? null : 'in_warehouse',
            productInfo: grouped ? null : 'filled',
            photoRequestStatus: grouped ? null : 'none',
            questionStatus: grouped ? null : 'none',
          ),
        );
        await Future<void>.delayed(Duration.zero);
        for (var i = 0; i < 2 && n.state.hasMore; i++) {
          await n.loadMore();
        }
        void check() {
          expect(n.state.error, isNull);
          expect(n.state.total, 105);
          expect(n.state.nextSkip, 105);
          expect(n.state.hasMore, isFalse);
          expect(n.state.tracks.map((t) => t.id).toSet(), hasLength(105));
          if (!grouped) {
            expect(
              n.state.tracks.map((t) => t.id),
              List.generate(105, (i) => i + 1),
            );
          }
        }

        check();
        await n.loadInitial(silent: true);
        check();
        final offsets = api.calls.map((q) => q['skip']);
        expect(offsets, switch (mode) {
          'groups' => [0, 60, 0, 60],
          'singles' => [0, 50, 100, 0, 50],
          _ => [0, 50, 100, 0, 50, 100],
        });
        for (final q in api.calls) {
          expect(
            {...q}
              ..remove('take')
              ..remove('skip'),
            {
              'path': '/tracks',
              'clientCode': 'TEST',
              'search': 'YT12',
              'compact': 'assemblies-v1',
              'sortBy': 'updatedAt',
              if (grouped) ...{
                'hasAssembly': 'true',
                'includeBoxOnlyAssemblies': 'true',
                'assemblyStatus': 'shipped',
                'assemblyDeliveryInfo': 'filled',
              } else ...{
                'status': 'in_warehouse',
                'productInfo': 'filled',
                'photoRequestStatus': 'none',
                'questionStatus': 'none',
              },
              if (mode == 'singles') 'assemblyId': 'null',
            },
          );
        }
        await n.updateFilters(
          const TracksFilterParams(clientCode: 'TEST', viewMode: 'all'),
        );
        expect(api.calls.last, {
          'path': '/tracks',
          'clientCode': 'TEST',
          'skip': 0,
          'take': 50,
          'sortBy': 'createdAt',
          'compact': 'assemblies-v1',
        });
      },
    );
  }

  test(
    'invoice search and status apply to all requested pages and clear together',
    () async {
      final api = _Api((q) {
        final skip = q['skip'] as int;
        return {
          'total': 101,
          'hasMore': skip < 100,
          'data': [
            for (var i = skip; i < skip + 50 && i < 101; i++)
              {
                'id': 'INV-$i',
                'invoiceNumber': 'INV-$i',
                'status': 'unpaid',
                'totalCostUsd': 10,
                'clientCode': {'id': 1, 'code': 'TEST'},
                'createdAt': '2026-11-10T00:00:00Z',
                'updatedAt': '2026-11-10T00:00:00Z',
              },
          ],
        };
      });
      final c = _container(api);
      final result = await c.read(
        invoiceDirectoryProvider((
          clientCode: 'TEST',
          search: ' INV ',
          status: 'unpaid',
          pages: 4,
        )).future,
      );
      expect(result.items, hasLength(101));
      expect(result.total, 101);
      expect(result.hasMore, isFalse);
      expect(api.calls, [
        for (final skip in [0, 50, 100])
          {
            'path': '/invoices',
            'clientCode': 'TEST',
            'projection': 'client_list',
            'skip': skip,
            'take': 50,
            'search': 'INV',
            'status': 'unpaid',
          },
      ]);
      await c.read(
        invoiceDirectoryProvider((
          clientCode: 'TEST',
          search: '',
          status: null,
          pages: 1,
        )).future,
      );
      expect(api.calls.last, {
        'path': '/invoices',
        'clientCode': 'TEST',
        'projection': 'client_list',
        'skip': 0,
        'take': 50,
      });
    },
  );

  test('NOCODE slow initial catalog cannot replace a typed search', () async {
    final held = Completer<void>();
    final api = _Api((q) async {
      if (q['query'] == null) await held.future;
      return {
        'total': 1,
        'data': [
          {'id': 1, 'trackNumber': q['query'] ?? 'STALE'},
        ],
      };
    });
    final c = _container(api);
    c.listen(searchControllerProvider, (_, _) {});
    await c.read(searchControllerProvider.notifier).search('ABC');
    held.complete();
    await Future<void>.delayed(Duration.zero);
    expect(c.read(searchControllerProvider).requireValue.query, 'ABC');
  });

  test(
    'NOCODE ignores an old page after searching A, B, then A again',
    () async {
      final held = Completer<void>();
      final api = _Api((q) async {
        final more = q['skip'] != 0;
        if (more) await held.future;
        return {
          'total': 2,
          'hasMore': !more,
          'data': [
            {'id': more ? 2 : 1, 'trackNumber': more ? 'OLD' : 'NEW'},
          ],
        };
      });
      final c = _container(api);
      await c.read(searchControllerProvider.future);
      final n = c.read(searchControllerProvider.notifier);
      await n.search(' ABC ');
      final old = n.loadMore();
      expect(api.calls.last, containsPair('query', 'ABC'));
      expect(api.calls.last, containsPair('skip', 1));
      expect(api.calls.last, containsPair('onlyNocode', 'true'));
      await n.search('DEF');
      await n.search('ABC');
      held.complete();
      await old;
      expect(
        c.read(searchControllerProvider).requireValue.items.map((e) => e.id),
        [1],
      );
      await n.loadMore();
      expect(
        c.read(searchControllerProvider).requireValue.items.map((e) => e.id),
        [1, 2],
      );
      await n.search('');
      expect(api.calls.last.containsKey('query'), isFalse);
      expect(api.calls.last['skip'], 0);
    },
  );

  test(
    'post, purchase and store pages carry their own query and filters',
    () async {
      final api = _Api(
        (q) => q['path'] == '/client/sp-v2/purchases'
            ? []
            : {'data': <String, dynamic>{}},
      );
      final c = _container(api);
      for (final page in [1, 2, 3]) {
        for (final view in ['tracks', 'shipments']) {
          await PostApi(api).page(
            view,
            page: page,
            search: ' ABC ',
            codeId: view == 'tracks' ? 7 : null,
            available: view == 'tracks',
          );
          expect(api.calls.last, {
            'path': '/client/post',
            'view': view,
            'page': page,
            'search': 'ABC',
            if (view == 'tracks') ...{'clientCodeId': 7, 'available': '1'},
          });
        }
        await SpV2Repository(api).getPurchasesPage(
          SpV2PurchaseDirectoryQuery(
            query: ' ABC ',
            kind: 'group',
            page: page,
            scope: 'all',
          ),
        );
        expect(api.calls.last, {
          'path': '/client/sp-v2/purchases',
          'page': page,
          'limit': 20,
          'q': 'ABC',
          'scope': 'all',
          'kind': 'group',
          'sortBy': 'createdAt',
          'sortDirection': 'desc',
        });
        final cursor = page == 1 ? null : 'next-$page';
        await c.read(
          shopSearchProvider(
            ShopSearchParams(
              query: 'ABC',
              page: page,
              categoryId: '7',
              minPrice: 10,
              maxPrice: 30,
              cursor: cursor,
            ),
          ).future,
        );
        expect(api.calls.last, containsPair('q', 'ABC'));
        expect(api.calls.last['page'], page);
        expect(api.calls.last['cursor'], cursor);
        expect(api.calls.last['categoryId'], '7');
        expect(api.calls.last['minPrice'], 10);
        expect(api.calls.last['maxPrice'], 30);
      }
    },
  );
}
