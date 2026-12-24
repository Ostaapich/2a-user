import 'package:flutter/material.dart';

import '../../../core/media/authenticated_media.dart';
import '../../../core/network/api_config.dart';
import '../../../core/ui/app_skeleton.dart';
import '../../../core/utils/locale_text.dart';

/// Agent-supplied QR artwork must keep its original proportions and quiet zone.
class PaymentQrArtwork extends StatelessWidget {
  const PaymentQrArtwork(this.imageUrl, {super.key});
  final String imageUrl;

  @override
  Widget build(BuildContext context) => Image(
    key: ValueKey(imageUrl),
    semanticLabel: tr(context, ru: 'QR-код для оплаты', zh: '付款二维码'),
    image: authenticatedImageProvider(context, ApiConfig.getMediaUrl(imageUrl)),
    width: 220,
    height: 220,
    fit: BoxFit.contain,
    frameBuilder: (context, child, frame, synchronous) {
      if (synchronous || frame != null) {
        return child;
      }
      return SizedBox(
        width: 220,
        height: 220,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Expanded(
              child: ExcludeSemantics(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: AppSkeleton(kind: SkeletonKind.bar),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              tr(context, ru: 'Загрузка QR-кода…', zh: '正在加载二维码…'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black87, fontSize: 13),
            ),
          ],
        ),
      );
    },
    errorBuilder: (_, error, stack) => SizedBox(
      width: 220,
      height: 220,
      child: Center(
        child: Text(
          tr(
            context,
            ru: 'Не удалось загрузить QR. Обновите страницу.',
            zh: '二维码加载失败，请刷新页面。',
          ),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black87),
        ),
      ),
    ),
  );
}
