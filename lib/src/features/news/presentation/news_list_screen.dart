import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/tutorial_card.dart';
import '../../../core/utils/locale_text.dart';
import '../../help/presentation/help_ui.dart';
import '../../training/presentation/training_target.dart';
import '../data/news_provider.dart';
import '../domain/news_item.dart';

class NewsListScreen extends ConsumerStatefulWidget {
  const NewsListScreen({super.key});

  @override
  ConsumerState<NewsListScreen> createState() => _NewsListScreenState();
}

class _NewsListScreenState extends ConsumerState<NewsListScreen> {
  final _scroll = ScrollController();
  final _listKey = GlobalKey();
  final _firstKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final news = ref.watch(newsListProvider);
    final design = CargoDesign(context);
    final items = news.value;
    return TutorialScreenWrapper(
      screenKey: 'news_list',
      steps: [
        TutorialStep(
          icon: Icons.newspaper_rounded,
          title: tr(
            context,
            ru: 'Новости компании',
            en: 'Company News',
            be: 'Навіны кампаніі',
            zh: '公司新闻公司',
          ),
          description: tr(
            context,
            ru: 'Здесь публикуются важные новости и изменения в работе.',
            en: 'Important news and service changes appear here.',
            be: 'Тут публікуюцца важныя навіны і змены ў працы.',
            zh: '这里发布重要消息和服务变动。',
          ),
          targetKey: _listKey,
        ),
        TutorialStep(
          icon: Icons.open_in_new_rounded,
          title: tr(
            context,
            ru: 'Читать подробнее',
            en: 'Read More',
            be: 'Чытаць далей',
            zh: '更多信息',
          ),
          description: tr(
            context,
            ru: 'Нажмите на новость, чтобы прочитать полный текст.',
            en: 'Press the news to read the full text.',
            be: 'Націсніце на навіну, каб прачытаць поўны тэкст.',
            zh: '按新闻来读全文。',
          ),
          targetKey: _firstKey,
        ),
      ],
      child: HelpPageList(
        controller: _scroll,
        listKey: _listKey,
        onRefresh: () async {
          ref.invalidate(newsListProvider);
          await ref.read(newsListProvider.future);
        },
        children: [
          HelpPageHeader(tr(context, ru: 'Новости', zh: '新闻')),
          if (items == null || items.isEmpty) ...[
            const SizedBox(height: 17),
            if (news.hasError)
              HelpStateCard(
                title: tr(
                  context,
                  ru: 'Не удалось загрузить новости',
                  zh: '无法加载新闻',
                ),
                message: tr(
                  context,
                  ru: 'Проверьте интернет и попробуйте ещё раз.',
                  zh: '请检查网络后重试。',
                ),
                onRetry: () => ref.invalidate(newsListProvider),
              )
            else if (items == null)
              HelpStateCard(
                title: tr(context, ru: 'Загружаем новости', zh: '正在加载新闻'),
                loadingKind: SkeletonKind.list,
                loading: true,
                icon: 'helpStateNews',
              )
            else
              HelpStateCard(
                title: tr(context, ru: 'Пока нет новостей', zh: '暂无新闻'),
                icon: 'helpStateNews',
                message: tr(
                  context,
                  ru: 'Здесь появятся объявления компании.',
                  zh: '这里将显示公司公告。',
                ),
              ),
          ] else
            for (final (index, item) in items.indexed) ...[
              const SizedBox(height: 11),
              if (index == 0 ||
                  !DateUtils.isSameDay(
                    items[index - 1].publishedAt.toLocal(),
                    item.publishedAt.toLocal(),
                  )) ...[
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 25),
                  child: Row(
                    spacing: 10,
                    children: [
                      Text(
                        (isZh(context)
                                ? DateFormat.yMMMMd('zh')
                                : DateFormat('d MMMM yyyy', 'ru'))
                            .format(item.publishedAt.toLocal()),
                        style: design.text(13, FontWeight.w800, lineHeight: 17),
                      ),
                      Expanded(child: Divider(color: design.border)),
                    ],
                  ),
                ),
                const SizedBox(height: 11),
              ],
              TrainingTarget(
                key: index == 0 ? _firstKey : null,
                id: index == 0 ? 'news.open' : 'news.open.${item.slug}',
                child: _NewsCard(item),
              ),
            ],
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard(this.item);
  final NewsItem item;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final cover = item.imageUrl?.trim();
    final hasCover = cover?.isNotEmpty == true;
    final excerpt = item.excerpt.trim();
    final corners = design.corners(16, hasCover ? 24 : 23.4);
    final newsCard = Material(
      color: design.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: design.border),
        borderRadius: corners,
      ),
      borderOnForeground: design.bubble,
      clipBehavior: Clip.none,
      child: InkWell(
        onTap: () => context.push('/news/${item.slug}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (hasCover)
              ClipRRect(
                borderRadius: BorderRadius.vertical(top: corners.topLeft),
                child: SizedBox(
                  height: 175,
                  child: AuthenticatedCachedImage(
                    imageUrl: cover!,
                    fit: BoxFit.cover,
                    placeholder: (_, _) => ColoredBox(color: design.inset),
                    errorWidget: (_, _, _) => ColoredBox(
                      color: design.inset,
                      child: Center(
                        child: CargoIcon(
                          'helpNews',
                          width: 24,
                          color: design.secondary,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            else
              _Headline(title: item.title),
            CargoPerforation(
              background: design.background,
              height: 10,
              lineInset: 12,
              strokeWidth: 1,
            ),
            if (hasCover)
              _Headline(title: item.title, excerpt: excerpt)
            else if (excerpt.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: Text(
                  excerpt,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: design.text(
                    13,
                    FontWeight.w600,
                    color: design.secondary,
                    lineHeight: 18,
                  ),
                ),
              )
            else
              const SizedBox(height: 12),
          ],
        ),
      ),
    );
    return design.withCardShadow(newsCard, radius: corners.topLeft.x);
  }
}

class _Headline extends StatelessWidget {
  const _Headline({required this.title, this.excerpt = ''});
  final String title;
  final String excerpt;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: excerpt.isEmpty ? 44 : 65),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    title,
                    style: design.text(16, FontWeight.w800, lineHeight: 21),
                  ),
                  if (excerpt.isNotEmpty)
                    Text(
                      excerpt,
                      style: design.text(
                        13,
                        FontWeight.w600,
                        color: design.secondary,
                        lineHeight: 18,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
            CargoIcon(
              'helpNext',
              width: 17,
              height: 17,
              color: design.secondary,
            ),
          ],
        ),
      ),
    );
  }
}
