import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogistic_shared/twoalogistic_shared.dart';
import 'package:twoalogisticcabineuser/src/core/media/authenticated_media.dart';
import 'package:twoalogisticcabineuser/src/features/chat/presentation/cargo_chat_message.dart';

import '../../helpers/mock_data.dart';
import '../../helpers/pump_app.dart';

void main() {
  test('quotes follow loaded, edited and removed messages', () {
    final original = MockData.createMockMessage(id: 3);
    final quotes = ChatMessageQuotes([original]);
    expect(quotes[null], isNull);
    expect(quotes[2], isNull);
    expect(quotes[3], same(original));
    final edited = original.copyWith(content: 'Updated');
    expect(ChatMessageQuotes([edited])[3], same(edited));
    expect(ChatMessageQuotes([])[3], isNull);
  });

  testWidgets('photo preview follows pixel density and keeps the disk limit', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    for (final (width, ratio, expected) in [
      (320.0, 2.0, 380),
      (390.0, 1.0, 219),
      (390.0, 3.0, 420),
      (768.0, 1.0, 230),
    ]) {
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = Size(width * ratio, 844 * ratio);
      await tester.pumpApp(
        const CargoChatAttachments(
          attachments: [
            ChatAttachment(
              id: 1,
              fileName: 'image.png',
              fileType: 'image/png',
              url: '/attachments/1',
            ),
          ],
        ),
      );
      final image = tester.widget<AuthenticatedCachedImage>(
        find.byType(AuthenticatedCachedImage),
      );
      expect(image.memCacheWidth, expected);
      expect(image.memCacheHeight, expected);
      expect(image.maxWidthDiskCache, 900);
      expect(image.maxHeightDiskCache, 900);
      expect(image.fit, BoxFit.contain);
    }
  });
}
