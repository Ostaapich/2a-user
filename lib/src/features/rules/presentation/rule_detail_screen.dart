import '../../photos/presentation/photo_viewer_screen.dart';
import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:go_router/go_router.dart';
import '../../help/presentation/help_ui.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_colors.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/searchable_document.dart';
import '../../../core/utils/locale_text.dart';
import '../data/rules_provider.dart';

class RuleDetailScreen extends ConsumerStatefulWidget {
  final String slug;
  const RuleDetailScreen({super.key, required this.slug});

  @override
  ConsumerState<RuleDetailScreen> createState() => _RuleDetailScreenState();
}

class _RuleDetailScreenState extends ConsumerState<RuleDetailScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = ruleItemProvider(widget.slug);
    final state = ref.watch(provider);
    final item = state.value;
    final design = CargoDesign(context);
    final rules = ref.watch(rulesListProvider).value;
    final index = rules?.indexWhere((rule) => rule.slug == widget.slug) ?? -1;
    final next = rules != null && index >= 0 && index + 1 < rules.length
        ? rules[index + 1]
        : null;
    return HelpPageList(
      controller: _scrollController,
      onRefresh: () async {
        ref.invalidate(provider);
        await ref.read(provider.future);
      },
      children: [
        HelpPageHeader(
          item?.title ?? tr(context, ru: 'Правило', zh: '规则'),
          fallback: '/rules',
        ),
        const SizedBox(height: 12),
        if (item == null)
          HelpStateCard(
            title: state.hasError
                ? tr(context, ru: 'Не удалось загрузить правило', zh: '无法加载内容')
                : state.isLoading
                ? tr(context, ru: 'Загружаем правило', zh: '正在加载内容')
                : tr(context, ru: 'Правило не найдено', zh: '未找到内容'),
            loading: state.isLoading && !state.hasError,
            onRetry: state.hasError ? () => ref.invalidate(provider) : null,
          )
        else ...[
          if (item.order > 0 || index >= 0) ...[
            Text(
              tr(
                context,
                ru: 'Пункт ${item.order > 0 ? item.order : index + 1}',
                zh: '第 ${item.order > 0 ? item.order : index + 1} 条',
              ),
              style: design.text(
                13,
                FontWeight.w700,
                color: design.secondary,
                lineHeight: 18,
              ),
            ),
            const SizedBox(height: 12),
          ],
          _RuleContentCard(
            content: item.content,
            onImageTap: (url) =>
                _openImageFullscreen(context, _normalizeImageUrl(url)),
          ),
          if (next != null) ...[
            const SizedBox(height: 12),
            HelpLinkRow(
              title: tr(context, ru: 'Следующий пункт', zh: '下一条'),
              titleSize: 15,
              subtitle: next.title,
              onTap: () => context.pushReplacement('/rules/${next.slug}'),
            ),
          ],
        ],
      ],
    );
  }

  String _normalizeImageUrl(String value) {
    final raw = value.trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    return ApiConfig.getMediaUrl(raw);
  }

  void _openImageFullscreen(BuildContext context, String imageUrl) {
    PhotoViewerScreen.openImage(context, imageUrl: imageUrl);
  }
}

class _RuleContentCard extends StatelessWidget {
  final String content;
  final ValueChanged<String> onImageTap;

  const _RuleContentCard({required this.content, required this.onImageTap});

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
            final imageUrl =
                raw.startsWith('http://') || raw.startsWith('https://')
                ? raw
                : ApiConfig.getMediaUrl(raw);
            return _RuleMarkdownImage(
              imageUrl: imageUrl,
              onTap: () => onImageTap(imageUrl),
            );
          },
        ),
      ),
    );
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
        fontSize: 17,
        height: 22 / 17,
        fontWeight: FontWeight.w800,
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

class _RuleMarkdownImage extends StatelessWidget {
  final String imageUrl;
  final VoidCallback onTap;

  const _RuleMarkdownImage({required this.imageUrl, required this.onTap});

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
