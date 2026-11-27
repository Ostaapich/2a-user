import 'dart:async';
import 'package:flutter/material.dart';
import '../data/otcommerce_category_cache.dart';

import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_search_field.dart';
import '../../../core/utils/error_utils.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';
import '../domain/otcommerce_store.dart';

/// Category navigation stays in the sheet; only a product category is returned.
class OtcommerceCategorySheet extends StatefulWidget {
  const OtcommerceCategorySheet({
    super.key,
    required this.provider,
    required this.loadCategories,
    this.categories,
    this.loadProviderCategories,
    this.categoryUpdates,
    this.language = 'ru',
    this.initialPath = const [],
  });

  final OtcommerceMarketplace provider;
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
    final rows = _roots == null ? <List<OtcommerceCategory>>[] : _matches();
    final searching = _search.text.trim().isNotEmpty;
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .84,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.appBorder(const Color(0xFFE3E7EE)),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    tr(context, ru: 'Каталог', zh: '商品分类'),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: context.appInset(const Color(0xFFF0F0F3)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  for (final provider in OtcommerceMarketplace.values)
                    Expanded(
                      child: Semantics(
                        selected: provider == _provider,
                        button: true,
                        child: InkWell(
                          key: ValueKey('category-provider-${provider.name}'),
                          onTap: () => _changeProvider(provider),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: provider == _provider
                                  ? context.brandPrimary.withValues(alpha: .10)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Text(
                              provider.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: provider == _provider
                                    ? context.brandPrimary
                                    : context.appSecondaryInk,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            AppSearchField(
              controller: _search,
              hintText: tr(context, ru: 'Найти категорию', zh: '搜索分类'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            if (_path.isNotEmpty && !searching)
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
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  tr(
                    context,
                    ru: searching ? 'Результаты поиска' : 'Все разделы',
                    zh: searching ? '搜索结果' : '全部分类',
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            if (_path.isNotEmpty && !searching) ...[
              const SizedBox(height: 8),
              FilledButton.icon(
                key: const ValueKey('category-view-all'),
                onPressed: () => Navigator.of(context).pop(_path),
                icon: const Icon(Icons.shopping_bag_outlined, size: 20),
                label: Text(
                  tr(context, ru: 'Все товары раздела', zh: '查看本分类全部商品'),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: context.brandPrimary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Expanded(
              child: _error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            ErrorUtils.getErrorInfo(_error).getMessage(context),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _load,
                            child: Text(tr(context, ru: 'Повторить', zh: '重试')),
                          ),
                        ],
                      ),
                    )
                  : _roots == null
                  ? const Center(child: CircularProgressIndicator())
                  : rows.isEmpty
                  ? Center(
                      child: Text(
                        tr(
                          context,
                          ru: searching
                              ? 'Категории не найдены'
                              : 'Категории пока недоступны',
                          zh: searching ? '未找到分类' : '分类暂时不可用',
                        ),
                      ),
                    )
                  : ListView.separated(
                      key: ValueKey(
                        '${_provider.name}:${_path.lastOrNull?.id}:$searching:${_search.text}',
                      ),
                      padding: const EdgeInsets.only(top: 4, bottom: 16),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) => Divider(
                        height: 1,
                        color: context.appMuted(const Color(0xFFEDEDF0)),
                      ),
                      itemBuilder: (context, index) {
                        final path = rows[index], node = path.last;
                        final branch = node.children.isNotEmpty;
                        return Material(
                          color: context.appSurface(Colors.white),
                          borderRadius: BorderRadius.circular(12),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: ValueKey(
                              'category-${node.provider.name}-${node.id}',
                            ),
                            onTap: () => _select(path),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 14,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    branch
                                        ? Icons.grid_view_rounded
                                        : Icons.shopping_bag_outlined,
                                    size: 20,
                                    color: context.appSecondaryInk,
                                  ),
                                  const SizedBox(width: 14),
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
                                        if (searching && path.length > 1) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            path
                                                .take(path.length - 1)
                                                .map((n) => n.name)
                                                .join(' · '),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: context.appSecondaryInk,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(
                                    branch
                                        ? Icons.chevron_right_rounded
                                        : Icons.arrow_forward_rounded,
                                    size: 20,
                                    color: context.appSecondaryInk,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
