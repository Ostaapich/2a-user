import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:intl/intl.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_toast.dart';
import '../../../core/ui/cargo_design.dart';
import '../../../core/ui/fullscreen_image_overlay.dart';
import '../../../core/ui/pdf_preview_overlay.dart';
import '../../../core/utils/file_download_helper.dart';
import '../../../core/utils/locale_text.dart';
import '../../../core/utils/safe_url_launcher.dart';
import 'cargo_chat_design.dart';

class CargoChatMessageBubble extends StatelessWidget {
  const CargoChatMessageBubble({
    super.key,
    required this.message,
    required this.bubbleKey,
    required this.staffIcon,
    this.quotedMessage,
    this.staffIconSize = 17,
  });

  final ChatMessage message;
  final Key bubbleKey;
  final String staffIcon;
  final double staffIconSize;
  final ChatMessage? quotedMessage;

  @override
  Widget build(BuildContext context) {
    final design = CargoDesign(context);
    final isMe = message.isFromClient;
    final quoteId = message.replyToMessageId;
    final hasText =
        message.content.isNotEmpty &&
        (message.attachments.isEmpty ||
            (message.content != 'Файл' && message.content != '文件'));
    final bodyStyle = design.text(
      15,
      FontWeight.w600,
      lineHeight: isMe ? 20 : 21,
    );
    final readColor = message.isRead
        ? (design.dark ? const Color(0xFF91D2AF) : const Color(0xFF206148))
        : design.secondary;
    final plainOutgoing =
        isMe && message.attachments.isEmpty && quoteId == null;
    final roundedRadius = isMe ? 24.0 : 21.06;
    final corners = design.bubble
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
      12,
      FontWeight.w600,
      color: design.secondary,
      lineHeight: isMe ? 17 : 16,
    );
    Widget bubbleSurface(Widget child) => plainOutgoing
        ? child
        : design.withCardShadow(child, radius: roundedRadius);

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bubbleWidth = constraints.maxWidth - (isMe ? 54 : 84);
          return Column(
            crossAxisAlignment: isMe
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            spacing: 5,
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
                      lineHeight: 16,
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
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: design.muted,
                        borderRadius: design.corners(8, 16),
                      ),
                      child: CargoIcon(staffIcon, width: 17, color: design.ink),
                    ),
                  Flexible(
                    child: bubbleSurface(
                      Material(
                        color: isMe ? design.muted : design.surface,
                        shape: RoundedRectangleBorder(
                          borderRadius: corners,
                          side: isMe
                              ? BorderSide.none
                              : BorderSide(color: design.border),
                        ),
                        child: InkWell(
                          key: bubbleKey,
                          borderRadius: corners,
                          child: Container(
                            width: bubbleWidth > 150 ? bubbleWidth : null,
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 9),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: isMe ? 7 : 4,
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
        final previewSize = (MediaQuery.sizeOf(context).width * 0.56)
            .clamp(190.0, 230.0)
            .toDouble();
        final previewBg = design.inset;

        if (isImage) {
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
                        memCacheWidth: 420,
                        memCacheHeight: 420,
                        maxWidthDiskCache: 900,
                        maxHeightDiskCache: 900,
                        fadeInDuration: Duration.zero,
                        fadeOutDuration: Duration.zero,
                        filterQuality: FilterQuality.medium,
                        placeholder: (context, url) => ColoredBox(
                          color: previewBg,
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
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
