import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/fullscreen_image_overlay.dart';
import '../../../core/ui/pdf_preview_overlay.dart';
import '../../../core/utils/file_download_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/utils/safe_url_launcher.dart';
import '../../post/presentation/post_design.dart';
import 'cargo_chat_design.dart';

/// Индекс живёт вместе с текущим списком и создаётся только для ответов.
class ChatMessageQuotes {
  ChatMessageQuotes(this._messages);

  final List<ChatMessage> _messages;
  late final _byId = {for (final message in _messages) message.id: message};

  ChatMessage? operator [](int? id) => id == null ? null : _byId[id];
}

class CargoChatMessageBubble extends StatelessWidget {
  const CargoChatMessageBubble({
    super.key,
    required this.message,
    required this.bubbleKey,
    required this.staffIcon,
    this.quotedMessage,
    this.staffIconSize = 17,
    this.post = false,
  });

  final bool post;
  final ChatMessage message;
  final Key bubbleKey;
  final String staffIcon;
  final double staffIconSize;
  final ChatMessage? quotedMessage;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final postal = post ? PostDesign(context) : null;
    final isMe = message.isFromClient;
    final quoteId = message.replyToMessageId;
    final hasText =
        message.content.isNotEmpty &&
        (message.attachments.isEmpty ||
            (message.content != 'Файл' && message.content != '文件'));
    final bodyStyle =
        postal?.text(14, FontWeight.w500, height: 18 / 14) ??
        design.text(15, FontWeight.w600, lineHeight: isMe ? 20 : 21);
    final readColor = message.isRead
        ? (design.dark ? const Color(0xFF91D2AF) : const Color(0xFF206148))
        : design.secondary;
    final plainOutgoing =
        isMe && message.attachments.isEmpty && quoteId == null;
    final roundedRadius = isMe ? 24.0 : 21.06;
    final corners = post
        ? design.corners(12, 22)
        : design.bubble
        ? plainOutgoing
              ? const BorderRadius.only(
                  topLeft: Radius.circular(15),
                  topRight: Radius.circular(15),
                  bottomLeft: Radius.circular(15),
                  bottomRight: Radius.circular(5),
                )
              : BorderRadius.circular(roundedRadius)
        : isMe
        ? const BorderRadius.only(
            topLeft: Radius.circular(15),
            topRight: Radius.circular(15),
            bottomLeft: Radius.circular(15),
            bottomRight: Radius.circular(4),
          )
        : BorderRadius.circular(13);
    final metaStyle = design.text(
      post ? 11 : 12,
      post ? FontWeight.w500 : FontWeight.w600,
      color: design.secondary,
      lineHeight: post
          ? 13
          : isMe
          ? 17
          : 16,
    );
    Widget bubbleSurface(Widget child) {
      if (postal != null) {
        if (isMe || !postal.bubble) return child;
        return DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: corners,
            boxShadow: postal.card().boxShadow,
          ),
          child: child,
        );
      }
      return plainOutgoing
          ? child
          : design.withCardShadow(child, radius: roundedRadius);
    }

    return Padding(
      padding: EdgeInsets.only(bottom: post ? 18 : 13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth =
              constraints.maxWidth -
              (post ? (isMe ? 44 : 46) : (isMe ? 54 : 84));
          final bubbleWidth = postal?.wide == true
              ? availableWidth.clamp(0.0, isMe ? 360.0 : 424.0).toDouble()
              : availableWidth;
          return Column(
            crossAxisAlignment: isMe
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            spacing: post ? 7 : 5,
            children: [
              if (!isMe)
                Padding(
                  padding: const EdgeInsets.only(left: 41),
                  child: Text(
                    message.senderName,
                    style: design.text(
                      12,
                      FontWeight.w700,
                      color: design.secondary,
                      lineHeight: post ? 14 : 16,
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: isMe
                    ? MainAxisAlignment.end
                    : MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 8,
                children: [
                  if (!isMe)
                    Container(
                      width: post ? 31 : 32,
                      height: post ? 31 : 32,
                      margin: post ? const EdgeInsets.only(bottom: 9) : null,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: design.muted,
                        borderRadius: design.corners(8, 16),
                      ),
                      child: postal != null
                          ? PostIcon('chat', size: 16, color: postal.accent)
                          : CargoIcon(staffIcon, width: 17, color: design.ink),
                    ),
                  Flexible(
                    child: bubbleSurface(
                      Material(
                        color: !isMe
                            ? (postal?.wide == true
                                  ? postal!.inset
                                  : design.surface)
                            : postal?.success ?? design.muted,
                        shape: RoundedRectangleBorder(
                          borderRadius: corners,
                          side: isMe || postal?.wide == true
                              ? BorderSide.none
                              : BorderSide(color: design.border),
                        ),
                        child: InkWell(
                          key: bubbleKey,
                          borderRadius: corners,
                          child: Container(
                            width: bubbleWidth > 150 ? bubbleWidth : null,
                            padding: post
                                ? const EdgeInsets.fromLTRB(13, 12, 13, 10)
                                : const EdgeInsets.fromLTRB(12, 10, 12, 9),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: post
                                  ? 8
                                  : isMe
                                  ? 7
                                  : 4,
                              children: [
                                if (quoteId != null)
                                  CargoChatQuote(message: quotedMessage),
                                if (hasText)
                                  MarkdownBody(
                                    data: message.content.replaceAll(
                                      '\n',
                                      '  \n',
                                    ),
                                    styleSheet: MarkdownStyleSheet(
                                      p: bodyStyle,
                                      strong: bodyStyle.copyWith(
                                        fontWeight: FontWeight.w800,
                                      ),
                                      a: bodyStyle.copyWith(
                                        color: design.accent,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                    onTapLink: (_, href, _) =>
                                        launchSafeExternalUrl(href),
                                  ),
                                if (message.attachments.isNotEmpty)
                                  CargoChatAttachments(
                                    attachments: message.attachments,
                                  ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: Wrap(
                                    spacing: 5,
                                    runSpacing: 3,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      if (message.isEdited)
                                        Text(
                                          tr(
                                            context,
                                            ru: 'Изменено',
                                            zh: '已编辑',
                                          ),
                                          style: metaStyle,
                                        ),
                                      Text(
                                        DateFormat(
                                          'HH:mm',
                                        ).format(message.createdAt.toLocal()),
                                        style: metaStyle,
                                      ),
                                      if (isMe)
                                        message.isRead
                                            ? CargoIcon(
                                                'supportChatRead',
                                                width: 16,
                                                height: 16,
                                                color: readColor,
                                              )
                                            : Icon(
                                                Icons.check_rounded,
                                                size: 16,
                                                color: readColor,
                                              ),
                                      if (isMe)
                                        Text(
                                          message.isRead
                                              ? tr(
                                                  context,
                                                  ru: 'Прочитано',
                                                  zh: '已读',
                                                )
                                              : tr(
                                                  context,
                                                  ru: 'Не прочитано',
                                                  zh: '未读',
                                                ),
                                          style: metaStyle.copyWith(
                                            color: readColor,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class CargoChatAttachments extends StatefulWidget {
  const CargoChatAttachments({super.key, required this.attachments});

  final List<ChatAttachment> attachments;

  @override
  State<CargoChatAttachments> createState() => _CargoChatAttachmentsState();
}

class _CargoChatAttachmentsState extends State<CargoChatAttachments> {
  @override
  Widget build(BuildContext context) {
    final attachments = widget.attachments;
    final design = CargoDesign(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: attachments.map((attachment) {
        final isImage = attachment.fileType.startsWith('image/');
        final isPdf = _isPdfAttachment(
          attachment.fileName,
          attachment.fileType,
        );
        final fullUrl = ApiConfig.getMediaUrl(attachment.url);
        if (isImage) {
          final previewSize = (MediaQuery.sizeOf(context).width * 0.56)
              .clamp(190.0, 230.0)
              .toDouble();
          final decodeSize =
              (previewSize * MediaQuery.devicePixelRatioOf(context))
                  .ceil()
                  .clamp(1, 420);
          final previewBg = design.inset;
          return GestureDetector(
            onTap: () => _showFullImage(fullUrl, attachment.fileName),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: previewSize,
                  height: previewSize,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ColoredBox(color: previewBg),
                      AuthenticatedCachedImage(
                        imageUrl: fullUrl,
                        width: previewSize,
                        height: previewSize,
                        fit: BoxFit.contain,
                        memCacheWidth: decodeSize,
                        memCacheHeight: decodeSize,
                        maxWidthDiskCache: 900,
                        maxHeightDiskCache: 900,
                        fadeInDuration: Duration.zero,
                        fadeOutDuration: Duration.zero,
                        filterQuality: FilterQuality.medium,
                        placeholder: (context, url) => ExcludeSemantics(
                          child: AppSkeleton(
                            kind: SkeletonKind.bar,
                            height: previewSize,
                          ),
                        ),
                        errorWidget: (context, url, error) => ColoredBox(
                          color: previewBg,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.broken_image, color: design.secondary),
                              const SizedBox(height: 4),
                              Text(
                                tr(context, ru: 'Ошибка загрузки', zh: '加载错误'),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: design.secondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      _buildImageDownloadButton(
                        onPressed: () =>
                            _downloadFile(fullUrl, attachment.fileName),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        } else {
          return Material(
            color: design.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
              side: BorderSide(color: design.border),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: isPdf
                  ? () => _showPdfPreview(fullUrl, attachment.fileName)
                  : () => _downloadFile(fullUrl, attachment.fileName),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 46),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  child: Row(
                    spacing: 8,
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: design.inset,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Icon(
                          _getDocumentIcon(attachment.fileName),
                          size: 17,
                          color: design.ink,
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              attachment.fileName,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: design.text(
                                13,
                                FontWeight.w700,
                                lineHeight: 18,
                              ),
                            ),
                            if (attachment.fileSize != null)
                              Text(
                                _formatFileSize(attachment.fileSize!),
                                style: design.text(
                                  12,
                                  FontWeight.w600,
                                  color: design.secondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      CargoIcon('chevron', width: 12, color: design.secondary),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
      }).toList(),
    );
  }

  Widget _buildImageDownloadButton({required VoidCallback onPressed}) {
    return Positioned(
      top: 6,
      right: 6,
      child: Material(
        color: Colors.black.withValues(alpha: 0.55),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tr(context, ru: 'Скачать', zh: '下载'),
          visualDensity: VisualDensity.compact,
          iconSize: 18,
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          padding: EdgeInsets.zero,
          color: Colors.white,
          onPressed: onPressed,
          icon: const Icon(Icons.download_rounded),
        ),
      ),
    );
  }

  /// Иконка документа по расширению файла
  IconData _getDocumentIcon(String fileName) {
    final ext = fileName.toLowerCase().split('.').last;
    switch (ext) {
      case 'pdf':
        return Icons.picture_as_pdf;
      case 'doc':
      case 'docx':
      case 'rtf':
        return Icons.description;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return Icons.table_chart;
      case 'ppt':
      case 'pptx':
        return Icons.slideshow;
      case 'zip':
      case 'rar':
      case '7z':
        return Icons.folder_zip;
      case 'txt':
        return Icons.article;
      default:
        return Icons.insert_drive_file;
    }
  }

  /// Цвет иконки документа по расширению
  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  void _showFullImage(String url, String fileName) {
    showFullscreenImageOverlay(
      context: context,
      imageUrl: url,
      fileName: fileName,
      onDownload: () => _downloadFile(url, fileName),
    );
  }

  bool _isPdfAttachment(String fileName, String fileType) {
    return fileType.toLowerCase() == 'application/pdf' ||
        fileName.toLowerCase().endsWith('.pdf');
  }

  void _showPdfPreview(String url, String fileName) {
    showPdfPreviewOverlay(
      context: context,
      url: url,
      fileName: fileName,
      onDownload: () => _downloadFile(url, fileName),
    );
  }

  /// Скачать файл
  Future<void> _downloadFile(String url, String fileName) async {
    try {
      // Показываем индикатор загрузки
      AppToast.showFromSnackBar(
        context,
        SnackBar(
          content: Row(
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Text(tr(context, ru: 'Загрузка файла...', zh: '正在下载文件...')),
            ],
          ),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.fixed,
        ),
      );

      final savedText = tr(context, ru: 'Файл сохранён', zh: '文件已保存');
      final bytes = await loadMediaBytes(mediaApiClient(context), url);
      if (!mounted) return;
      final saved = await downloadFile(bytes: bytes, fileName: fileName);
      if (!saved) {
        throw Exception('Could not save file');
      }
      if (!mounted) return;
      AppToast.hide();
      AppToast.showFromSnackBar(
        context,
        SnackBar(
          content: Text('$savedText: $fileName'),
          backgroundColor: Colors.green.shade700,
          behavior: SnackBarBehavior.fixed,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      AppToast.hide();
      AppToast.showFromSnackBar(
        context,
        SnackBar(
          content: Text(
            tr(context, ru: 'Не удалось скачать файл', zh: '无法下载文件'),
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.fixed,
        ),
      );
    }
  }
}
