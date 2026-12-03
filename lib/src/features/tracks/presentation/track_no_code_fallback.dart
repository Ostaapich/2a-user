part of 'tracks_screen.dart';

extension _TrackNoCodeFallback on _TracksScreenState {
  Widget? _buildNoCodeFallbackSliver(
    PaginatedTracksState tracks,
    String clientCode,
    double bottomPad,
  ) {
    final query = _query.trim();
    if (_viewMode == ViewMode.groups ||
        query.length < 3 ||
        tracks.filters != _getFilterParams(clientCode) ||
        tracks.isLoading ||
        tracks.hasMore ||
        tracks.total != 0 ||
        tracks.error != null ||
        ref.watch(demoModeProvider)) {
      return null;
    }
    final (clientId, domain) = ref.watch(
      authProvider.select((auth) => (auth.clientId, auth.userDomain)),
    );
    if (clientId == null) return null;

    final provider = trackNoCodeFallbackProvider((
      clientId: clientId,
      clientCode: clientCode,
      domain: domain,
      query: query,
    ));
    final result = ref.watch(provider);
    final sliver = result.when<Widget>(
      skipLoadingOnRefresh: false,
      loading: () => SliverToBoxAdapter(
        child: _DirectoryState(
          icon: Icons.search_rounded,
          title: tr(context, ru: 'Ищем трек…', zh: '正在搜索运单…'),
          loading: true,
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: _DirectoryState(
          icon: ErrorUtils.getErrorInfo(error).icon,
          title: tr(context, ru: 'Не удалось завершить поиск', zh: '无法完成搜索'),
          message: ErrorUtils.getErrorInfo(error).getMessage(context),
          error: true,
          action: tr(context, ru: 'Повторить', zh: '重试'),
          onAction: () => ref.invalidate(provider),
        ),
      ),
      data: (catalog) {
        if (catalog.items.isEmpty) {
          return SliverToBoxAdapter(
            child: _DirectoryState(
              icon: Icons.search_rounded,
              title: catalog.hasOwnMatch
                  ? tr(context, ru: 'Трек есть у клиента', zh: '客户已有此运单')
                  : tr(context, ru: 'Трек не найден', zh: '未找到运单'),
              message: catalog.hasOwnMatch
                  ? tr(
                      context,
                      ru: 'Проверьте код клиента, фильтры или вкладку «Сборки».',
                      zh: '请检查客户代码、筛选条件或「集运单」标签。',
                    )
                  : tr(context, ru: 'Проверьте трек-номер.', zh: '请核对运单号。'),
              action: tr(
                context,
                ru: 'Сбросить поиск и фильтры',
                zh: '重置搜索和筛选',
              ),
              onAction: () => _resetDirectoryFilters(clientCode),
            ),
          );
        }
        return SliverList.builder(
          itemCount: catalog.items.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  tr(context, ru: 'Товары без кода', zh: '无客户代码的货物'),
                  style: CargoDesign(context).text(17, FontWeight.w800),
                ),
              );
            }
            if (index > catalog.items.length) {
              return NoCodeLoadMoreFooter(
                catalog: catalog,
                controllerProvider: provider,
              );
            }
            final item = catalog.items[index - 1];
            return Padding(
              key: ValueKey(item.id),
              padding: const EdgeInsets.only(bottom: 10),
              child: NoCodeResultTile(
                result: item,
                activeClientCode: clientCode,
                controllerProvider: provider,
              ),
            );
          },
        );
      },
    );
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
      sliver: sliver,
    );
  }
}
