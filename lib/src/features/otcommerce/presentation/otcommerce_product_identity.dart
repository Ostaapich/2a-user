import 'package:flutter/material.dart';
import '../../../core/ui/cargo_design.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/ui/app_toast.dart';
import '../../../core/utils/clipboard_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../domain/otcommerce_product.dart';

class OtcommerceProductTitle extends StatefulWidget {
  const OtcommerceProductTitle({super.key, required this.title});
  final String title;
  @override
  State<OtcommerceProductTitle> createState() => _ProductTitleState();
}

class _ProductTitleState extends State<OtcommerceProductTitle> {
  bool _expanded = false;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final design = CargoDesign(context);
      final style = design.text(
        constraints.maxWidth < 320 ? 17 : 18,
        FontWeight.w700,
        lineHeight: 23,
      );
      final measure = TextPainter(
        text: TextSpan(text: widget.title, style: style),
        maxLines: 3,
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context),
      )..layout(maxWidth: constraints.maxWidth);
      final overflowing = measure.didExceedMaxLines;
      measure.dispose();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.title,
            style: style,
            maxLines: _expanded ? null : 3,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          if (overflowing)
            TextButton.icon(
              onPressed: () => setState(() => _expanded = !_expanded),
              iconAlignment: IconAlignment.end,
              icon: Icon(
                _expanded
                    ? Icons.expand_less_rounded
                    : Icons.expand_more_rounded,
                size: 18,
              ),
              style: TextButton.styleFrom(
                foregroundColor: design.accentInk,
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: design.text(14, FontWeight.w700),
              ),
              label: Text(
                tr(
                  context,
                  ru: _expanded ? 'Свернуть название' : 'Полное название',
                  zh: _expanded ? '收起标题' : '展开完整标题',
                ),
              ),
            ),
        ],
      );
    },
  );
}

class OtcommerceProductArticle extends StatelessWidget {
  const OtcommerceProductArticle({super.key, required this.article});
  final String article;
  @override
  Widget build(BuildContext context) => article.trim().isEmpty
      ? const SizedBox.shrink()
      : Row(
          children: [
            Expanded(
              child: Text(
                tr(
                  context,
                  ru: 'Артикул: $article',
                  en: 'Articule: $article',
                  be: 'Артыкул: $article',
                  zh: '货号：$article',
                ),
              ),
            ),
            IconButton(
              tooltip: tr(context, ru: 'Скопировать артикул', zh: '复制货号'),
              onPressed: () async {
                final copied = await AppClipboard.copyText(article);
                if (!context.mounted) return;
                AppToast.show(
                  context,
                  copied
                      ? tr(context, ru: 'Артикул скопирован', zh: '货号已复制')
                      : tr(context, ru: 'Не удалось скопировать', zh: '复制失败'),
                  isError: !copied,
                );
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
            ),
          ],
        );
}

class OtcommerceProductShareButton extends StatelessWidget {
  const OtcommerceProductShareButton({super.key, required this.product});
  final OtcommerceProduct product;
  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(product.externalUrl);
    final valid =
        uri != null &&
        uri.scheme == 'https' &&
        uri.host.isNotEmpty &&
        uri.userInfo.isEmpty;
    return IconButton(
      tooltip: tr(context, ru: 'Поделиться товаром', zh: '分享商品'),
      onPressed: !valid
          ? null
          : () async {
              final box = context.findRenderObject();
              final origin = box is RenderBox
                  ? box.localToGlobal(Offset.zero) & box.size
                  : null;
              try {
                final result = await Share.share(
                  '${product.title.isEmpty ? product.originalTitle : product.title}\n$uri',
                  sharePositionOrigin: origin,
                );
                if (!context.mounted) return;
                if (result.status != ShareResultStatus.unavailable) return;
              } catch (_) {
                if (!context.mounted) return;
              }
              final copied = await AppClipboard.copyText(uri.toString());
              if (!context.mounted) return;
              AppToast.show(
                context,
                copied
                    ? tr(context, ru: 'Ссылка скопирована', zh: '链接已复制')
                    : tr(context, ru: 'Не удалось поделиться', zh: '分享失败'),
                isError: !copied,
              );
            },
      icon: const Icon(Icons.ios_share_rounded, size: 22),
    );
  }
}
