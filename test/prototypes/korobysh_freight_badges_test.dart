import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:twoalogisticcabineuser/src/features/korobysh/freight_badges.dart';

void main() {
  test(
    'Five series with unique ascending targets and inclusive thresholds',
    () {
      expect(FreightSeries.values, hasLength(5));
      for (final series in FreightSeries.values) {
        expect(series.badges.length, inInclusiveRange(8, 10));
        expect(series.next(0), series.badges.first);
        var previous = 0;
        for (final badge in series.badges) {
          expect(badge.target, greaterThan(previous));
          expect(series.next(badge.target - 1), badge);
          expect(badge.reached(badge.target - 1), isFalse);
          expect(badge.reached(badge.target), isTrue);
          expect(series.next(badge.target), isNot(badge));
          previous = badge.target;
        }
        expect(series.next(previous), isNull);
        expect(series.next(previous + 1), isNull);
      }
    },
  );

  test('Kilograms use actual totals without premature rounding', () {
    const series = FreightSeries.weight;
    final targets = series.badges.map((b) => b.target);
    expect(targets, containsAllInOrder([10, 50, 100, 150, 200, 500, 1000]));
    for (final badge in series.badges) {
      expect(series.next(badge.target - .001), badge);
      expect(badge.reached(badge.target - .001), isFalse);
      expect(badge.reached(badge.target + .001), isTrue);
      expect(badge.reached(double.nan), isFalse);
      expect(badge.reached(double.infinity), isFalse);
    }
  });

  for (final language in ['ru', 'zh']) {
    testWidgets('All badge titles are distinct and localized in $language', (
      tester,
    ) async {
      const key = ValueKey('lookup');
      await tester.pumpWidget(
        Localizations(
          locale: Locale(language),
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: const SizedBox(key: key),
        ),
      );
      final context = tester.element(find.byKey(key));
      final script = language == 'ru' ? RegExp('[А-Яа-яЁё]') : RegExp('[一-龥]');
      final seen = <String>{};
      for (final series in FreightSeries.values) {
        for (final badge in series.badges) {
          final title = badge.title(context);
          expect(title, matches(script));
          expect(title, title.trim());
          expect(seen.add(title), isTrue, reason: title);
        }
      }
    });
  }
}
