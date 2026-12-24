import 'dart:async';
import 'package:flutter/material.dart';
import '../data/otcommerce_category_cache.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/ui/app_layout.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';
import 'otcommerce_store_design.dart';
import 'otcommerce_store_widgets.dart';

/// Category navigation stays in the sheet; only a product category is returned.
class OtcommerceCategorySheet extends StatefulWidget {
  const OtcommerceCategorySheet({
    super.key,
    required this.provider,
    required this.loadCategories,
    this.categories,
    this.loadProviderCategories,
    this.categoryUpdates,
    this.maintenanceProviders = const [],
    this.markets = OtcommerceMarketplace.values,
    this.language = 'ru',
    this.initialPath = const [],
  });
  final List<OtcommerceMarketplace> markets;

  final OtcommerceMarketplace provider;
  final List<OtcommerceMarketplace> maintenanceProviders;
  final String language;
  final Stream<OtcommerceCategoryUpdate>? categoryUpdates;
  final List<OtcommerceCategory>? categories;
  final List<OtcommerceCategory> initialPath;
  final Future<List<OtcommerceCategory>> Function() loadCategories;
  final Future<List<OtcommerceCategory>> Function(OtcommerceMarketplace)?
  loadProviderCategories;

  @override
  State<OtcommerceCategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<OtcommerceCategorySheet> {
  final _search = TextEditingController();
  late List<OtcommerceCategory> _path = [...widget.initialPath];
  List<OtcommerceCategory>? _roots;
  Object? _error;
  late OtcommerceMarketplace _provider = widget.provider;
  final _cache = <OtcommerceMarketplace, List<OtcommerceCategory>>{};
  int _generation = 0;
  StreamSubscription<OtcommerceCategoryUpdate>? _subscription;

  @override
  void initState() {
    super.initState();
    _listenUpdates();
    _roots = widget.categories;
    if (_roots == null) {
      _load();
    } else {
      _cache[_provider] = _roots!;
    }
  }

  void _listenUpdates() {
    _subscription = widget.categoryUpdates?.listen((update) {
      if (!mounted || update.language != widget.language) return;
      _cache[update.provider] = update.categories;
      if (update.provider != _provider) return;
      ++_generation;
      final nextPath = <OtcommerceCategory>[];
      var children = update.categories;
      for (final old in _path) {
        final matching = children
            .where((node) => node.id == old.id)
            .firstOrNull;
        if (matching == null) {
          nextPath.clear();
          break;
        }
        nextPath.add(matching);
        children = matching.children;
      }
      setState(() {
        _roots = update.categories;
        _path = nextPath;
        _error = null;
      });
    });
  }

  @override
  void didUpdateWidget(covariant OtcommerceCategorySheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryUpdates != widget.categoryUpdates) {
      _subscription?.cancel();
      _listenUpdates();
    }
  }

  Future<void> _load() async {
    if (widget.maintenanceProviders.contains(_provider)) return;
    final generation = ++_generation;
    final provider = _provider;
    setState(() => _error = null);
    try {
      final roots = await (widget.loadProviderCategories != null
          ? widget.loadProviderCategories!(provider)
          : provider == widget.provider
          ? widget.loadCategories()
          : Future<List<OtcommerceCategory>>.value([]));
      if (!mounted) return;
      _cache[provider] = roots;
      if (generation != _generation || provider != _provider) return;
      setState(() => _roots = roots);
    } catch (error) {
      if (!mounted) return;
      if (generation != _generation || provider != _provider) return;
      setState(() => _error = error);
    }
  }

  void _changeProvider(OtcommerceMarketplace provider) {
    if (_provider == provider) return;
    ++_generation;
    setState(() {
      _provider = provider;
      _path = [];
      _search.clear();
      _error = null;
      _roots = _cache[provider];
    });
    if (_roots == null) _load();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _search.dispose();
    super.dispose();
  }

  List<List<OtcommerceCategory>> _matches() {
    final query = _search.text.trim().toLowerCase();
    if (query.isEmpty) {
      return (_path.isEmpty ? _roots! : _path.last.children)
          .map((node) => [..._path, node])
          .toList(growable: false);
    }
    final result = <List<OtcommerceCategory>>[];
    void visit(List<OtcommerceCategory> nodes, List<OtcommerceCategory> path) {
      for (final node in nodes) {
        final next = [...path, node];
        if (node.name.toLowerCase().contains(query)) result.add(next);
        visit(node.children, next);
      }
    }

    visit(_roots!, []);
    return result;
  }

  void _select(List<OtcommerceCategory> path) {
    if (path.last.children.isEmpty) {
      Navigator.of(context).pop(path);
    } else {
      setState(() {
        _path = path;
        _search.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final maintenance = widget.maintenanceProviders.contains(_provider);
    final rows = _roots == null ? <List<OtcommerceCategory>>[] : _matches();
    final searching = _search.text.trim().isNotEmpty;
    final wide = AppLayout.useSideNavigation(context);
    final maxHeight = MediaQuery.sizeOf(context).height * .84;
    final rowRoom = switch ((_error != null, _roots == null, rows.isEmpty)) {
      (true, _, _) => 132.0,
      (_, true, _) => 194.0,
      (_, _, true) => 152.0,
      _ => (rows.length * 45 + 32).clamp(146.0, 480.0).toDouble(),
    };
    return SizedBox(
      height: (226 + rowRoom + (_path.isNotEmpty && !searching ? 78 : 0)).clamp(
        0.0,
        maxHeight,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          wide ? 24 : 16,
          wide ? 24 : 0,
          wide ? 24 : 16,
          12 + MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide) const CargoSheetHandle(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(context, ru: 'Каталог', zh: '商品分类'),
                    style: design.text(24, FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            StoreMarketplaceSelector(
              selected: _provider,
              onSelect: (provider) => _changeProvider(provider!),
              keyPrefix: 'category-provider',
              markets: widget.markets,
              includeAll: false,
            ),
            const SizedBox(height: 12),
            if (!maintenance)
              AppSearchField(
                controller: _search,
                cargo: true,
                cargoIcon: 'procurementSearch',
                height: 44,
                radius: 12,
                hintText: tr(context, ru: 'Найти категорию', zh: '搜索分类'),
                onChanged: (_) => setState(() {}),
              ),
            const SizedBox(height: 16),
            if (!maintenance && _path.isNotEmpty && !searching)
              Row(
                children: [
                  IconButton(
                    tooltip: tr(context, ru: 'Назад к разделам', zh: '返回上级'),
                    onPressed: () => setState(
                      () => _path = _path.take(_path.length - 1).toList(),
                    ),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Text(
                      _path.last.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            if (!maintenance && _path.isNotEmpty && !searching) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('category-view-all'),
                onPressed: () => Navigator.of(context).pop(_path),
                icon: const Icon(Icons.shopping_bag_outlined, size: 20),
                label: Text(
                  tr(context, ru: 'Все товары раздела', zh: '查看本分类全部商品'),
                ),
                style: design.filled(),
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: maintenance
                  ? SingleChildScrollView(
                      child: OtcommerceMaintenanceNotice(
                        providers: [_provider],
                      ),
                    )
                  : _error != null
                  ? SingleChildScrollView(
                      child: OtcommerceStoreNotice(
                        title: tr(
                          context,
                          ru: 'Не удалось загрузить категории',
                          zh: '分类加载失败',
                        ),
                        message: ErrorUtils.getErrorInfo(
                          _error,
                        ).getMessage(context),
                        tone: OtcommerceNoticeTone.error,
                        onRetry: _load,
                      ),
                    )
                  : _roots == null
                  ? const Align(
                      alignment: Alignment.topCenter,
                      child: AppSkeleton(kind: SkeletonKind.row, count: 6),
                    )
                  : rows.isEmpty
                  ? SingleChildScrollView(
                      child: OtcommerceStoreNotice(
                        icon: Icons.search_rounded,
                        title: tr(
                          context,
                          ru: 'Категории не найдены',
                          zh: '未找到分类',
                        ),
                        message: tr(
                          context,
                          ru: 'Уточните запрос или выберите другую площадку.',
                          zh: '请修改搜索词或更换平台。',
                        ),
                      ),
                    )
                  : Align(
                      alignment: Alignment.topCenter,
                      child: design.withCardShadow(
                        Material(
                          color: design.inset,
                          shape: RoundedRectangleBorder(
                            borderRadius: design.corners(12, 24),
                            side: BorderSide(color: design.border),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: ListView.separated(
                            shrinkWrap: true,
                            key: ValueKey(
                              '${_provider.name}:${_path.lastOrNull?.id}:$searching:${_search.text}',
                            ),
                            padding: EdgeInsets.zero,
                            itemCount:
                                rows.length +
                                (_path.isEmpty && !searching ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                Divider(height: 1, color: design.border),
                            itemBuilder: (context, index) {
                              final root = _path.isEmpty && !searching;
                              if (root && index == 0) {
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    10,
                                    12,
                                    10,
                                  ),
                                  child: Text(
                                    tr(context, ru: 'Все разделы', zh: '全部分类'),
                                    style: design.text(15, FontWeight.w800),
                                  ),
                                );
                              }
                              final path = rows[root ? index - 1 : index],
                                  node = path.last;
                              return InkWell(
                                key: ValueKey(
                                  'category-${node.provider.name}-${node.id}',
                                ),
                                onTap: () => _select(path),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 11,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              node.name,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (searching &&
                                                path.length > 1) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                path
                                                    .take(path.length - 1)
                                                    .map((n) => n.name)
                                                    .join(' · '),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      context.appSecondaryInk,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        size: 20,
                                        color: context.appSecondaryInk,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
