import 'package:flutter/material.dart';

enum AppInterfaceStyle {
  strict,
  bubble;

  static AppInterfaceStyle of(BuildContext context) =>
      Theme.of(context).extension<AppInterfaceTheme>()?.style ?? strict;

  static bool isBubble(BuildContext context) => of(context) == bubble;
}

@immutable
class AppInterfaceTheme extends ThemeExtension<AppInterfaceTheme> {
  const AppInterfaceTheme(this.style);

  final AppInterfaceStyle style;

  @override
  AppInterfaceTheme copyWith({AppInterfaceStyle? style}) =>
      AppInterfaceTheme(style ?? this.style);

  @override
  AppInterfaceTheme lerp(AppInterfaceTheme? other, double t) =>
      t < .5 ? this : other ?? this;
}
