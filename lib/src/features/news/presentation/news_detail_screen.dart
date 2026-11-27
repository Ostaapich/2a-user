import '../../photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../help/presentation/help_ui.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/searchable_document.dart';
import '../../../core/utils/locale_text.dart';
import '../data/news_provider.dart';

class NewsDetailScreen extends ConsumerStatefulWidget {
  final String slug;

  const NewsDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<NewsDetailScreen> createState() => _NewsDetailScreenState();
}

class _NewsDetailScreenState extends ConsumerState<NewsDetailScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = newsItemProvider(widget.slug);
    final state = ref.watch(provider);
    final item = state.value;
    final design = CargoDesign(context);
    return HelpPageList(
      controller: _scrollController,
      onRefresh: () async {
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
      children: [
        HelpPageHeader(
          item?.title ?? tr(context, ru: 'Новость', zh: '新闻'),
          fallback: '/news',
        ),
        const SizedBox(height: 12),
        if (item == null)
          HelpStateCard(
            title: state.hasError
                ? tr(context, ru: 'Не удалось загрузить новость', zh: '无法加载内容')
                : state.isLoading
                ? tr(context, ru: 'Загружаем новость', zh: '正在加载内容')
                : tr(context, ru: 'Статья не найдена', zh: '未找到内容'),
            loading: state.isLoading && !state.hasError,
            onRetry: state.hasError ? () => ref.invalidate(provider) : null,
          )
        else ...[
          Text(
            (isZh(context)
                    ? DateFormat.yMMMMd('zh')
                    : DateFormat('d MMMM yyyy', 'ru'))
                .format(item.publishedAt.toLocal()),
            style: design.text(
              13,
              FontWeight.w700,
              color: design.secondary,
              lineHeight: 18,
            ),
          ),
          const SizedBox(height: 12),
          if (item.imageUrl case final imageUrl? when imageUrl.isNotEmpty) ...[
            _ArticleCoverImage(
              imageUrl: imageUrl,
              onTap: () =>
                  _openImageFullscreen(context, imageUrl, title: item.title),
            ),
            const SizedBox(height: 12),
          ],
          _ArticleContentCard(
            content: item.content,
            onImageTap: (url) =>
                _openImageFullscreen(context, url, title: item.title),
          ),
        ],
      ],
    );
  }

  void _openImageFullscreen(
    BuildContext context,
    String imageUrl, {
    required String title,
  }) {
    PhotoViewerScreen.openImage(
      context,
      imageUrl: imageUrl,
      title: title,
      articlePhoto: true,
    );
  }
}

class _ArticleCoverImage extends StatelessWidget {
  final String imageUrl;
  final VoidCallback onTap;

  const _ArticleCoverImage({required this.imageUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Container(
          height: 228,
          clipBehavior: Clip.antiAlias,
          decoration: CargoDesign(context).box(radius: 13),
          child: Semantics(
            button: true,
            label: tr(context, ru: 'Открыть фотографию', zh: '打开照片'),
            child: AuthenticatedCachedImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) =>
                  ColoredBox(color: CargoDesign(context).inset),
              errorWidget: (_, _, _) => const _ArticleImageError(),
            ),
          ),
        ),
      ),
    );
  }
}

class _ArticleImageError extends StatelessWidget {
  const _ArticleImageError();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: context.appInset(const Color(0xFFF8FAFC)),
      child: Center(
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(
            color: context.brandPrimary.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Icon(
            Icons.image_not_supported_rounded,
            color: context.brandInk,
            size: 30,
          ),
        ),
      ),
    );
  }
}

class _ArticleContentCard extends StatelessWidget {
  final String content;
  final ValueChanged<String> onImageTap;

  const _ArticleContentCard({required this.content, required this.onImageTap});

  @override
  Widget build(BuildContext context) {
    final hasContent = content.trim().isNotEmpty;

    final design = CargoDesign(context);
    if (!hasContent) {
      return Container(
        decoration: design.box(radius: 15),
        padding: const EdgeInsets.all(14),
        child: Text(
          tr(context, ru: 'Текст пока не опубликован.', zh: '内容尚未发布。'),
          style: design.text(14, FontWeight.w600, color: design.secondary),
        ),
      );
    }
    return SearchableDocument(
      cargo: true,
      contentIdentity: content,
      child: Container(
        decoration: design.box(radius: 15),
        padding: const EdgeInsets.all(14),
        child: MarkdownBody(
          data: content,
          selectable: true,
          styleSheet: _markdownStyleSheet(context),
          onTapLink: (text, href, title) async {
            final uri = Uri.tryParse(href ?? '');
            var opened = false;
            try {
              if (uri != null &&
                  const {
                    'https',
                    'http',
                    'mailto',
                    'tel',
                  }.contains(uri.scheme)) {
                opened = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
              }
            } catch (_) {
              /* A missing handler is actionable in the reader. */
            }
            if (!context.mounted) return;
            if (!opened) {
              AppToast.show(
                context,
                tr(
                  context,
                  ru: 'Не удалось открыть ссылку. Попробуйте открыть её в браузере.',
                  zh: '无法打开链接，请尝试在浏览器中打开。',
                ),
                isError: true,
              );
            }
          },
          imageBuilder: (uri, title, alt) {
            final raw = uri.toString();
            final imageUrl = _normalizeImageUrl(raw);
            return _ArticleMarkdownImage(
              imageUrl: imageUrl,
              onTap: () => onImageTap(imageUrl),
            );
          },
        ),
      ),
    );
  }

  String _normalizeImageUrl(String value) {
    final raw = value.trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    return ApiConfig.getMediaUrl(raw);
  }

  MarkdownStyleSheet _markdownStyleSheet(BuildContext context) {
    final design = CargoDesign(context);
    final base = design.text(15, FontWeight.w600, lineHeight: 23);

    return MarkdownStyleSheet(
      p: base,
      pPadding: EdgeInsets.zero,
      strong: base.copyWith(fontWeight: FontWeight.w900),
      em: base.copyWith(fontStyle: FontStyle.italic),
      a: base.copyWith(
        color: context.brandPrimary,
        decoration: TextDecoration.underline,
        decorationColor: context.brandPrimary,
      ),
      h1: base.copyWith(
        fontSize: 22,
        height: 1.12,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.25,
      ),
      h1Padding: const EdgeInsets.only(top: 8, bottom: 10),
      h2: base.copyWith(
        fontSize: 20,
        height: 1.15,
        fontWeight: FontWeight.w900,
        letterSpacing: -0.2,
      ),
      h2Padding: const EdgeInsets.only(top: 10, bottom: 8),
      h3: base.copyWith(fontSize: 17, height: 1.2, fontWeight: FontWeight.w900),
      h3Padding: const EdgeInsets.only(top: 8, bottom: 6),
      listBullet: base.copyWith(
        color: context.brandPrimary,
        fontWeight: FontWeight.w900,
      ),
      listIndent: 22,
      blockSpacing: 11,
      blockquote: base.copyWith(color: design.secondary),
      blockquotePadding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      blockquoteDecoration: BoxDecoration(
        color: context.brandPrimary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.brandPrimary.withValues(alpha: 0.16)),
      ),
      code: base.copyWith(
        fontFamily: 'monospace',
        fontSize: 13.5,
        color: context.brandPrimary,
        backgroundColor: context.brandPrimary.withValues(alpha: 0.08),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      codeblockDecoration: BoxDecoration(
        color: context.appInset(const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withValues(alpha: 0.035)),
      ),
    );
  }
}

class _ArticleMarkdownImage extends StatelessWidget {
  final String imageUrl;
  final VoidCallback onTap;

  const _ArticleMarkdownImage({required this.imageUrl, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: AuthenticatedCachedImage(
              imageUrl: imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(
                height: 170,
                color: const Color(0xFFF5F5F5),
                child: Center(
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: context.brandPrimary,
                  ),
                ),
              ),
              errorWidget: (_, _, _) => Container(
                height: 170,
                color: context.appInset(const Color(0xFFF8FAFC)),
                child: Icon(
                  Icons.broken_image_rounded,
                  color: context.brandInk.withValues(alpha: 0.45),
                  size: 38,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
