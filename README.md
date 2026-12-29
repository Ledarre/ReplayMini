# ReplayMini

Save the last 5–20 minutes of gameplay with **⌃⇧S**.

[![Download the latest release for macOS](docs/download.svg)](https://github.com/Ledarre/ReplayMini/releases/latest/download/ReplayMini-macOS-arm64.zip)

**v1.1.7** · Apple silicon · macOS 14+ · [Installation / Установка](https://github.com/Ledarre/ReplayMini/releases/tag/v1.1.7)

<p>
  <img src="docs/replay.png" width="48%" align="top" alt="ReplayMini buffering a game at 1080p and 60 fps">
  <img src="docs/settings.png" width="48%" align="top" alt="ReplayMini settings for language, login and clips folder">
</p>

**[English](#english) · [Русский](#русский)**

## English

ReplayMini is a minimalist menu bar app for Apple silicon Macs. It keeps the last **5–20 minutes** of your screen and system audio in a rolling buffer. Press **Control + Shift + S** after a great play to save it. You can also use it for demos, tutorials or reproducing a bug.

### Build from source

Requires macOS 14 or later, Apple silicon and Xcode Command Line Tools (macOS 26 SDK or newer) with Swift. Download and unzip the source or clone this repository. In the project folder run:

```sh
bash build.sh
open build/Replay.app
```

The app appears as **Replay** in macOS. The build script signs it locally (ad hoc). The prebuilt app also uses ad hoc signing and is not notarized by Apple. macOS may ask for screen recording permission again after a rebuild.

### Save your first clip

1. Open **Settings** from the menu bar. Choose a clips folder and, if you have multiple displays, the one to record. English is the default. Russian and launch at login are optional.
2. Choose a buffer length and quality. Available presets are 720p30, 1080p30, 1080p60 and 1440p60. Allow screen and system audio recording when macOS asks.
3. **Games only** is on by default. Launch a game while Replay is running. It recognizes many Steam games, NotProton game identifiers and apps in macOS game categories.
4. If detection misses a game, launch it and choose **Add game**. Select the app, executable or a window title, including for CrossOver. Replay remembers the rule. Remove it from the same menu. A changing window title can break a title rule.
5. Press **⌃⇧S** or **Save** before quitting the game. **Show in Finder** selects the saved MOV file. Automatic sessions use the game name. Manually started sessions use the Replay prefix.

When the buffer fills, new footage replaces the oldest footage. Only a manual save creates a clip. After the last detected game exits, automatic capture stops within a few seconds and discards unsaved footage. Switching apps does not pause capture.

For general screen capture, turn off **Games only**. With a folder configured, this starts buffering immediately and on subsequent launches. Use **Stop** to end capture.

### Privacy and limits

- Replay captures the **entire selected display** including other windows and notifications. General recording includes system audio. It does not record the microphone. Record only content you have permission to capture.
- Uses ScreenCaptureKit and hardware H.264 or HEVC encoding. Temporary segments use local disk space and may remain until the next launch after a crash.
- Game detection checks running apps and, for window rules, window metadata. Saved rules, folder access and the last clip path stay local.
- No telemetry or network entitlements. Choose a local folder if you want to avoid cloud sync.

## Русский

ReplayMini — минималистичное приложение в строке меню для Mac с Apple Silicon. Оно держит в буфере последние **5–20 минут** видео с экрана и системного звука. После удачного момента в игре нажмите **Control + Shift + S**, чтобы сохранить клип. Так же можно записать демонстрацию программы или воспроизведение ошибки.

### Сборка из исходников

Нужны macOS 14 или новее, Apple Silicon и инструменты командной строки Xcode (SDK macOS 26 или новее) со Swift. Распакуйте архив исходников или клонируйте репозиторий. В папке проекта выполните команды

```sh
bash build.sh
open build/Replay.app
```

В macOS приложение называется **Replay**. Скрипт ставит локальную подпись ad hoc. Готовое приложение также подписано локально и не проходило нотариализацию Apple. После пересборки macOS может повторно запросить разрешение на запись.

### Как сохранить первый клип

1. Нажмите значок в строке меню и откройте **Settings**. Выберите русский язык, папку для клипов и, если мониторов несколько, нужный дисплей. По желанию включите запуск при входе.
2. Задайте длительность буфера и качество. Доступны 720p30, 1080p30, 1080p60 и 1440p60. Разрешите запись экрана и системного звука по запросу macOS.
3. По умолчанию включён режим **«Только в играх»**. Пока Replay работает, он распознаёт многие игры Steam, игровые идентификаторы NotProton и приложения из игровых категорий macOS.
4. Если игра не определилась, запустите её и нажмите **«Добавить игру»**. Выберите приложение, исполняемый файл или заголовок окна, в том числе для CrossOver. Replay запомнит правило. Удалить его можно в том же меню. Если заголовок меняется, правило может перестать работать.
5. До выхода из игры нажмите **⌃⇧S** или **«Сохранить»**. Кнопка **«Показать в Finder»** откроет папку и выделит MOV-файл. При автоматическом запуске записи имя начинается с названия игры, при ручном — с Replay.

При заполнении буфера новые кадры заменяют самые старые. Клип сохраняется только вручную. Через несколько секунд после выхода из последней обнаруженной игры автоматическая запись останавливается, а несохранённый буфер очищается. Переключение между окнами не приостанавливает запись.

Для обычной записи экрана выключите **«Только в играх»**. Если папка уже выбрана, запись начнётся сразу и будет включаться при следующих запусках. Для завершения нажмите «Остановить».

### Приватность и ограничения

- Записываются **весь выбранный дисплей** и, вне игрового режима, системный звук. В кадр могут попасть другие окна и уведомления. Микрофон не используется. Записывайте только то, на что у вас есть разрешение.
- Для захвата используется ScreenCaptureKit, для аппаратного кодирования — H.264 или HEVC. Временные фрагменты занимают место на диске. После сбоя они могут остаться до следующего запуска.
- Для распознавания игр проверяются запущенные приложения и при необходимости сведения об окнах. Правила, доступ к папке и путь к последнему клипу хранятся локально.
- Телеметрии и сетевых разрешений нет. Если не нужна облачная синхронизация, выберите локальную папку.

## License / Лицензия

[MIT](LICENSE) covers the project source and the app icon. The icon was generated with OpenAI tools. Apple frameworks and SF Symbols are provided by macOS and are not redistributed here.

[MIT](LICENSE) распространяется на код проекта и иконку, созданную с помощью инструментов OpenAI. Системные библиотеки Apple и SF Symbols предоставляет macOS. В репозитории их нет.


## 1.1.7 · Changes / Изменения

Games only creates a subfolder per game or manually selected process. You can rename it within the selected root. Save before switching games or modes, which clears the buffer. On macOS 14.2+ Replay captures the default stereo output, including other apps. ScreenCaptureKit system audio is the fallback. Restart capture after changing outputs. On macOS 26+, Auto samples PQ brightness four times per second. Clips with highlights above the SDR threshold retain HEVC Main 10 PQ. Others are converted to SDR on export, which takes extra time. Force HDR for dark scenes or SDR for faster SDR saves.

В режиме «Только в играх» клипы попадают в подпапку игры или выбранного процесса. Её можно переименовать внутри общей папки. Смена игры или режима очищает буфер. На macOS 14.2 и новее захватывается основной стереовыход вместе со звуками других программ. Резервный источник — системный звук ScreenCaptureKit. После смены выхода перезапустите запись. На macOS 26 и новее режим «Авто» проверяет яркость четыре раза в секунду. Клипы с яркими участками выше порога SDR сохраняются в HDR. Остальные при сохранении преобразуются в SDR, что занимает дополнительное время. Для тёмных HDR-сцен или быстрого сохранения SDR можно выбрать режим вручную.

**Updating** — Save any pending clip and quit Replay before replacing it in Applications. macOS may require screen and system audio permission again. Add the installed copy in Privacy & Security, then relaunch Replay. Settings shows the installed version.

**Обновление** — Сохраните нужный клип и выйдите из Replay перед заменой приложения в «Программах». macOS может повторно запросить разрешение на запись экрана и системного звука. Добавьте установленную копию в разделе «Конфиденциальность и безопасность» и перезапустите Replay. Номер версии виден в настройках.
