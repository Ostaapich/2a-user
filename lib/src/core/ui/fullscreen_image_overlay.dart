import 'package:flutter/material.dart';

import '../../features/photos/presentation/photo_viewer_screen.dart';

void showFullscreenImageOverlay({
  required BuildContext context,
  required String imageUrl,
  required String fileName,
  required VoidCallback onDownload,
}) {
  PhotoViewerScreen.openImage(
    context,
    imageUrl: imageUrl,
    title: fileName,
    onDownload: onDownload,
  );
}
