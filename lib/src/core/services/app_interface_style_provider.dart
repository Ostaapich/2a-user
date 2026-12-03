import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/app_interface_style.dart';
import 'app_appearance_provider.dart';

final appInterfaceStyleProvider =
    NotifierProvider<AppInterfaceStyleNotifier, AppInterfaceStyle>(
      AppInterfaceStyleNotifier.new,
    );

class AppInterfaceStyleNotifier extends Notifier<AppInterfaceStyle> {
  @override
  AppInterfaceStyle build() =>
      ref.watch(appAppearanceProvider.select((value) => value.style));

  Future<bool> setStyle(AppInterfaceStyle value) =>
      ref.read(appAppearanceProvider.notifier).save(style: value);
}
