import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/services/app_language_service.dart';
import 'package:twoalogisticcabineuser/src/core/utils/locale_text.dart';
import 'package:twoalogisticcabineuser/src/features/otcommerce/presentation/otcommerce_store_design.dart';

void main() {
  testWidgets('store labels and quantities follow live locale changes', (
    tester,
  ) async {
    for (final entry in const {
      'ru': '1 товар · 2 товара · 11 товаров · 21 товар · ¥5,20 · Переводчик',
      'en': '1 item · 2 items · 11 items · 21 items · ¥5.20 · Translator',
      'be': '1 тавар · 2 тавары · 11 тавараў · 21 тавар · ¥5,20 · Перакладчык',
      'zh': '1 件商品 · 2 件商品 · 11 件商品 · 21 件商品 · ¥5.20 · 翻译',
    }.entries) {
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: AppLanguage.supportedLocales,
          locale: Locale(entry.key),
          localizationsDelegates: const [
            AppCopy.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          home: Builder(
            builder: (context) => Text(
              [
                for (final count in [1, 2, 11, 21])
                  postStoreItemCount(context, count),
                postStoreYuan(context, 5.2),
                tr(context, ru: 'Переводчик', zh: '翻译'),
              ].join(' · '),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget, reason: entry.key);
    }
  });
}
