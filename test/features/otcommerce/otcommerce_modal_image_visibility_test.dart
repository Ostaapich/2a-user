import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_cached_image.dart';

void main() {
  testWidgets(
    'modal images start when slide animation brings them into view without a scroll',
    (tester) async {
      var loaded = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => SizedBox(
                    width: double.infinity,
                    height: 500,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          OtcommerceDeferredMedia(
                            preloadExtent: 0,
                            placeholder: const SizedBox(height: 200),
                            builder: (_) {
                              loaded++;
                              return const SizedBox(
                                height: 200,
                                child: Text('Photo loaded'),
                              );
                            },
                          ),
                          const SizedBox(height: 1000),
                          OtcommerceDeferredMedia(
                            preloadExtent: 0,
                            placeholder: const SizedBox(height: 200),
                            builder: (_) => const Text('Hidden photo'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(loaded, 1);
      expect(find.text('Photo loaded'), findsOneWidget);
      expect(find.text('Hidden photo'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
