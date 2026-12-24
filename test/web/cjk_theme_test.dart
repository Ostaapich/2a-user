import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/app/theme/app_theme.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/core/ui/cargo_design.dart';
import 'package:twoalogisticcabineuser/src/features/auth/presentation/auth_pixso.dart';

void main() {
  for (final style in AppInterfaceStyle.values) {
    testWidgets(
      'Gilroy and CJK fallback survive button styles in ${style.name}',
      (tester) async {
        const product = 'Рюкзак Nike 双肩包';
        for (final theme in [
          AppTheme.lightWithColors(BrandColors.defaultColors, style: style),
          AppTheme.darkWithColors(BrandColors.defaultColors, style: style),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              theme: theme,
              themeAnimationDuration: Duration.zero,
              home: Scaffold(
                body: Builder(
                  builder: (context) => Column(
                    children: [
                      Text(
                        product,
                        style: CargoDesign(context).text(13, FontWeight.w800),
                      ),
                      const AuthButton('登录'),
                      AuthButton(
                        '创建账户',
                        kind: AuthButtonKind.outline,
                        onPressed: () {},
                      ),
                      AuthButton(
                        '忘记密码？',
                        kind: AuthButtonKind.text,
                        onPressed: () {},
                      ),
                      FilledButton(onPressed: () {}, child: const Text('继续')),
                      OutlinedButton(onPressed: () {}, child: const Text('取消')),
                      TextButton(onPressed: () {}, child: const Text('返回')),
                    ],
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          for (final label in [
            product,
            '登录',
            '创建账户',
            '忘记密码？',
            '继续',
            '取消',
            '返回',
          ]) {
            // Inspect the final merged text style, not just the theme definition.
            final text = tester.widget<RichText>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is RichText && widget.text.toPlainText() == label,
              ),
            );
            expect(text.text.style?.fontFamily, 'Gilroy', reason: label);
            expect(
              text.text.style?.fontFamilyFallback ?? const <String>[],
              kIsWeb
                  ? contains('Noto Sans SC')
                  : isNot(contains('Noto Sans SC')),
              reason: label,
            );
          }
        }
      },
    );
  }
}
