# Загрузка AAB в RuStore

Пункт **RuStore (AAB)** в `build_web.sh` собирает `rustore` flavor с текущей версией из `pubspec.yaml`, загружает AAB и отправляет его на модерацию с автоматической публикацией. Текст «Что нового» можно передать через `RUSTORE_WHATS_NEW`. Отчёт о каждой версии сохраняется в `build/rustore-release/`.

На Mac загрузчик берёт приватный ключ RuStore в исходном формате Base64 из Связки ключей. Служба `2a-user-rustore-private-key`, учётная запись `com.twoalogistic.user`. Для старой установки с PEM можно указать `--private-key`. Токен для запросов хранится в памяти и передаётся curl через stdin.

Загрузчик проверяет пакет, версию и SHA-256 AAB перед запросами к RuStore. Если черновик уже существует, создание нового останавливается. Продолжить собственную загрузку можно с тем же отчётом через `--resume-report`. Если ответ на запись потерян, сначала проверьте состояние версии в RuStore.

Пример отдельной загрузки в черновик из корня `2a-user`.

```sh
python3 tools/upload_rustore_aab.py \
  --aab build/app/outputs/bundle/rustoreRelease/app-rustore-release.aab \
  --version-name 1.2.48 --version-code 79 \
  --expected-sha256 '<проверенный SHA256>' \
  --whats-new-file /absolute/path/release-notes.txt \
  --report /absolute/path/rustore-upload-report.json
```

Добавьте `--submit`, чтобы отправить версию на модерацию с автоматической публикацией. RuStore может показать загруженный через API файл в консоли только после отправки на модерацию.

`certs/rustore-request-ca.pem` — публичные root/intermediate сертификаты Минцифры из официальных ссылок Госуслуг, приведённых RuStore. Они применяются только к HTTPS-запросам этого загрузчика. Системные trust stores, браузеры и приложение не меняются; TLS chain/hostname validation включена.

Источники: [миграция API и сертификатов](https://www.rustore.ru/help/developers/monetization/payment-callback/Preparing-the-server-for-RuStore%20API), [AAB upload](https://www.rustore.ru/help/work-with-rustore-api/api-upload-publication-app/apk-file-upload/file-upload-aab).
