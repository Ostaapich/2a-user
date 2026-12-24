# Мобильный выпуск Cargo

В Android 1.2.59 (90) при сборке использовали Flutter 3.41.3 из `PATH`. Сбой в нативном кэше разметки текста завершал процесс при открытии уведомлений и других экранов. Дефект движка подтверждён на Android и iOS. [Flutter issue #184554](https://github.com/flutter/flutter/issues/184554)

## SDK для выпуска

Используйте отдельный Flutter SDK с framework commit `43150a886d38fe7febfdee16c9b6813f3cf69cb1` и Android/iOS engine artifacts `0fb0ab6f8809de788680c204f42ecf3d012846a4`. В Android 1.2.58 (89) и хотфиксе 1.2.60 (91) используется этот движок. Для Xcode проверьте, что `FLUTTER_ROOT` в `ios/Flutter/Generated.xcconfig` указывает на отдельный SDK.

```sh
git -C "$flutter_repo" worktree add --detach "$mobile_flutter_sdk" 43150a886d38fe7febfdee16c9b6813f3cf69cb1
export FLUTTER_PREBUILT_ENGINE_VERSION=0fb0ab6f8809de788680c204f42ecf3d012846a4
"$mobile_flutter_sdk/bin/flutter" precache --android --ios
"$mobile_flutter_sdk/bin/flutter" --version --machine
```

В изолированной копии Android 1.2.60 (91) использовались Gradle 9.3.1 (`android/gradle/wrapper/gradle-wrapper.properties`), AGP 9.1.1 и Kotlin 2.4.10 (`android/settings.gradle.kts`). Для Android-библиотек `compileSdk` поднимался в `LibraryAndroidComponentsExtension.finalizeDsl` до 36 (`android/build.gradle.kts`). Флаги Gradle `android.builtInKotlin=false` и `android.newDsl=false` сохраняли совместимость плагинов. Результат `flutter pub get --offline` совпал с Android 1.2.58 (89).

Из подготовленной изолированной копии запускайте `build_web.sh` с закреплённым SDK. Выберите пункт 2, 3 или 6 для Android. Веб выпускайте отдельным запуском, чтобы его сборка использовала свой SDK и файл с версиями зависимостей.

```sh
export PATH="$mobile_flutter_sdk/bin:$PATH"
bash build_web.sh
```

После перехода на Sentry Flutter 10.7.0 текущий pubspec.lock требует Dart 3.13 или новее и Flutter не ниже 3.47.0. Проверьте совместимость закреплённого Flutter SDK с текущим `pubspec.lock` перед выпуском. Android-приложение собирается с compileSdk 37.

Для кандидата 1.2.62+105 проверка `dart pub get --dry-run --offline` на закреплённом мобильном SDK меняет только тестовую зависимость `test_api` с 0.7.14 на 0.7.15. Веб на Flutter 3.50.2 сохраняет исходный файл зависимостей. В Android CI используется изолированный каталог со сверкой зависимостей после разрешения версий. Для локального мобильного выпуска проверьте эту разницу в каталоге сборки, сохранив исходный `pubspec.lock` основной копии. В `bin/cache/engine.stamp` должен быть указан закреплённый движок. Окончательная проверка выполняется по готовому APK, AAB или архиву Xcode.

Для iOS оставьте `enable-swift-package-manager: true` в `pubspec.yaml`. Sentry, Firebase, AppMetrica, AppMetricaPush и SDWebImage подключаются через Swift Package Manager. CocoaPods нужен для остальных плагинов без поддержки Swift Package Manager. Повторное подключение AppMetricaPush в Podfile приводит к дублированию символов AppMetrica.

Перед архивированием откройте `Runner.xcworkspace` и проверьте версию в сгенерированной конфигурации Xcode. Для наклона сцены Коробыша укажите `NSMotionUsageDescription` в обоих вариантах настроек Runner, `Info.plist` и `ScreenTranslationLive-Info.plist`. Проверка архива ниже читает описание из собранного приложения.

## Проверка готового артефакта

Запускайте проверку из корня `2a-user` до загрузки. Она сверяет `libflutter.so` во всех трёх архитектурах Android или UUID iOS `Flutter.framework`. Загрузчик RuStore и APK-публикация в `build_web.sh` выполняют ту же проверку автоматически.

```sh
python3 tools/verify_mobile_release_engine.py /path/to/app.apk
python3 tools/verify_mobile_release_engine.py /path/to/app.aab
python3 tools/verify_mobile_release_engine.py /path/to/Runner.xcarchive
```

Проверьте обновление поверх предыдущей версии и переход с главной в уведомления с заполненным списком. Откройте также треки и счета. При смене SDK сначала подтвердите наличие исправления Skia, воспроизведите сценарий на устройстве и обновите эталонные хеши и UUID в проверке.
