import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_colors.dart';
import 'package:twoalogisticcabineuser/src/core/ui/app_interface_style.dart';
import 'package:twoalogisticcabineuser/src/features/home/presentation/initial_appearance_picker.dart';

void main() {
  testWidgets('previews both settings independently and confirms only once', (
    tester,
  ) async {
    final writes = <(AppInterfaceStyle, ThemeMode)>[];
    final saved = Completer<bool>();
    await _openPicker(
      tester,
      onConfirm: (style, themeMode) {
        writes.add((style, themeMode));
        return saved.future;
      },
    );

    final strict = find.byKey(
      InitialAppearancePicker.styleKey(AppInterfaceStyle.strict),
    );
    final bubble = find.byKey(
      InitialAppearancePicker.styleKey(AppInterfaceStyle.bubble),
    );
    final dark = find.byKey(
      InitialAppearancePicker.themeModeKey(ThemeMode.dark),
    );
    final confirm = find.byKey(InitialAppearancePicker.confirmKey);
    expect(_isSelected(tester, strict), isTrue);
    await tester.tap(dark);
    await tester.pumpAndSettle();
    expect(_isSelected(tester, strict), isTrue);
    expect(Theme.of(tester.element(confirm)).brightness, Brightness.dark);

    await tester.tap(bubble);
    await tester.pumpAndSettle();
    expect(_isSelected(tester, dark), isTrue);
    expect(
      AppInterfaceStyle.of(tester.element(confirm)),
      AppInterfaceStyle.bubble,
    );
    expect(writes, isEmpty);

    await tester.tapAt(const Offset(2, 2));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(confirm, findsOneWidget);
    await tester.tap(confirm);
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    expect(writes, [(AppInterfaceStyle.bubble, ThemeMode.dark)]);

    saved.complete(true);
    await tester.pumpAndSettle();
    expect(confirm, findsNothing);
  });

  testWidgets('retains choices and keeps retry reachable on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 350);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    final writes = <(AppInterfaceStyle, ThemeMode)>[];
    await _openPicker(
      tester,
      locale: const Locale('zh'),
      textScale: 2,
      initialStyle: AppInterfaceStyle.bubble,
      allowKeepCurrent: true,
      appBrightness: Brightness.light,
      onConfirm: (style, themeMode) async {
        writes.add((style, themeMode));
        return writes.length == 2;
      },
    );

    final bubble = find.byKey(
      InitialAppearancePicker.styleKey(AppInterfaceStyle.bubble),
    );
    final system = find.byKey(
      InitialAppearancePicker.themeModeKey(ThemeMode.system),
    );
    final confirm = find.byKey(InitialAppearancePicker.confirmKey);
    expect(find.text('应用外观'), findsOneWidget);
    expect(find.text('可随时在个人资料中更改风格和主题。'), findsOneWidget);
    expect(find.text('保留当前设置').hitTestable(), findsOneWidget);
    expect(Theme.of(tester.element(confirm)).brightness, Brightness.dark);
    expect(tester.getSize(confirm).height, greaterThanOrEqualTo(48));
    await tester.tap(confirm);
    await tester.pumpAndSettle();

    expect(find.text('无法保存外观设置，请重试。'), findsOneWidget);
    expect(_isSelected(tester, bubble), isTrue);
    expect(_isSelected(tester, system), isTrue);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(
      writes,
      List.filled(2, (AppInterfaceStyle.bubble, ThemeMode.system)),
    );
    expect(confirm, findsNothing);
    expect(tester.takeException(), isNull);
  });
}

bool? _isSelected(WidgetTester tester, Finder segment) =>
    tester.widget<Semantics>(segment).properties.selected;

Future<void> _openPicker(
  WidgetTester tester, {
  required Future<bool> Function(AppInterfaceStyle, ThemeMode) onConfirm,
  Locale locale = const Locale('ru'),
  double textScale = 1,
  AppInterfaceStyle initialStyle = AppInterfaceStyle.strict,
  bool allowKeepCurrent = false,
  Brightness? appBrightness,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        brandColorsProvider.overrideWithValue(BrandColors.defaultColors),
      ],
      child: MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('ru'), Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            platformBrightness: appBrightness,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (dialogContext) => InitialAppearancePicker(
                  initialStyle: initialStyle,
                  initialThemeMode: ThemeMode.system,
                  allowKeepCurrent: allowKeepCurrent,
                  onConfirm: (style, themeMode) async {
                    final saved = await onConfirm(style, themeMode);
                    if (saved && dialogContext.mounted) {
                      Navigator.of(dialogContext).pop();
                    }
                    return saved;
                  },
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}
