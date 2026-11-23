import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_cached_image.dart';

void main() {
  testWidgets(
    'offscreen image does not start until outer viewport reaches it',
    (tester) async {
      var started = 0;
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: Column(
                children: [
                  const SizedBox(height: 1800),
                  SizedBox(
                    height: 200,
                    child: ListView(
                      children: [
                        SizedBox(
                          height: 180,
                          child: OtcommerceDeferredMedia(
                            builder: (_) {
                              started++;
                              return const ColoredBox(color: Colors.orange);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 500),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(started, 0);
      scroll.jumpTo(1600);
      await tester.pump();
      await tester.pump();
      expect(started, greaterThan(0));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
