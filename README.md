# ReplayMini

Save the last 5–20 minutes of gameplay with **⌃⇧S**.

[![Download the latest beta for macOS](docs/download.svg)](https://github.com/Ledarre/ReplayMini/releases/download/v1.0.0-beta/ReplayMini-v1.0.0-beta-macOS-arm64.zip)

**v1.0.0-beta** · Apple silicon · macOS 14+ · [Installation / Установка](https://github.com/Ledarre/ReplayMini/releases/tag/v1.0.0-beta)

<p>
  <img src="docs/replay.png" width="48%" align="top" alt="ReplayMini buffering a game at 1080p and 60 fps">
  <img src="docs/settings.png" width="48%" align="top" alt="ReplayMini settings for language, login and clips folder">
</p>

**[English](#english) · [Русский](#русский)**

## English

ReplayMini is a minimalist menu bar app for Apple silicon Macs. It keeps the last **5–20 minutes** of your screen and system audio in a rolling buffer. Press **Control + Shift + S** after a great play to save it. You can also use it for demos, tutorials or reproducing a bug.

### Build from source

Requires macOS 14 or later, Apple silicon and recent Xcode Command Line Tools with Swift. Download and unzip the source or clone this repository. In the project folder run:

```sh
bash build.sh
open build/Replay.app
```

The app appears as **Replay** in macOS. The build script signs it locally (ad hoc). This is a source release, without a Developer ID signature or Apple notarization. macOS may ask for screen recording permission again after a rebuild.

### Save your first clip

1. Open **Settings** from the menu bar. Choose a clips folder and, if you have multiple displays, the one to record. English is the default. Russian and launch at login are optional.
2. Choose a buffer length and quality. Available presets are 720p30, 1080p30, 1080p60 and 1440p60. Allow screen and system audio recording when macOS asks.
3. **Games only** is on by default. Launch a game while Replay is running. It recognizes many Steam games, NotProton game identifiers and apps in macOS game categories.
4. If detection misses a game, launch it and choose **Add game**. Select the app, executable or a window title, including for CrossOver. Replay remembers the rule. Remove it from the same menu. A changing window title can break a title rule.
5. Press **⌃⇧S** or **Save** before quitting the game. **Show in Finder** selects the saved MOV file. Automatic sessions use the game name. Manually started sessions use the Replay prefix.

When the buffer fills, new footage replaces the oldest footage. Only a manual save creates a clip. After the last detected game exits, automatic capture stops within a few seconds and discards unsaved footage. Switching apps does not pause capture.

For general screen capture, turn off **Games only**. With a folder configured, this starts buffering immediately and on subsequent launches. Use **Stop** to end capture.

### Privacy and limits

- Replay captures the **entire selected display** and system audio, including other windows and notifications. It does not record the microphone. Record only content you have permission to capture.
- Uses ScreenCaptureKit and hardware H.264 encoding. Temporary segments use local disk space and may remain until the next launch after a crash.
- Game detection checks running apps and, for window rules, window metadata. Saved rules, folder access and the last clip path stay local.
- No telemetry or network entitlements. Choose a local folder if you want to avoid cloud sync.

## Русский

ReplayMini — минималистичное приложение в строке меню для Mac с Apple Silicon. Оно держит в буфере последние **5–20 минут** видео с экрана и системного звука. После удачного момента в игре нажмите **Control + Shift + S**, чтобы сохранить клип. Так же можно записать демонстрацию программы или воспроизведение ошибки.

### Сборка из исходников

Нужны macOS 14 или новее, Apple Silicon и актуальные инструменты командной строки Xcode со Swift. Распакуйте архив исходников или клонируйте репозиторий. В папке проекта выполните команды

```sh
bash build.sh
open build/Replay.app
```

В macOS приложение называется **Replay**. Скрипт ставит локальную подпись ad hoc. Публикуются исходники без подписи Developer ID и нотариализации Apple. После пересборки macOS может повторно запросить разрешение на запись.

### Как сохранить первый клип

1. Нажмите значок в строке меню и откройте **Settings**. Выберите русский язык, папку для клипов и, если мониторов несколько, нужный дисплей. По желанию включите запуск при входе.
2. Задайте длительность буфера и качество. Доступны 720p30, 1080p30, 1080p60 и 1440p60. Разрешите запись экрана и системного звука по запросу macOS.
3. По умолчанию включён режим **«Только в играх»**. Пока Replay работает, он распознаёт многие игры Steam, игровые идентификаторы NotProton и приложения из игровых категорий macOS.
4. Если игра не определилась, запустите её и нажмите **«Добавить игру»**. Выберите приложение, исполняемый файл или заголовок окна, в том числе для CrossOver. Replay запомнит правило. Удалить его можно в том же меню. Если заголовок меняется, правило может перестать работать.
5. До выхода из игры нажмите **⌃⇧S** или **«Сохранить»**. Кнопка **«Показать в Finder»** откроет папку и выделит MOV-файл. При автоматическом запуске записи имя начинается с названия игры, при ручном — с Replay.

При заполнении буфера новые кадры заменяют самые старые. Клип сохраняется только вручную. Через несколько секунд после выхода из последней обнаруженной игры автоматическая запись останавливается, а несохранённый буфер очищается. Переключение между окнами не приостанавливает запись.

Для обычной записи экрана выключите **«Только в играх»**. Если папка уже выбрана, запись начнётся сразу и будет включаться при следующих запусках. Для завершения нажмите «Остановить».

### Приватность и ограничения

- Записываются **весь выбранный дисплей** и системный звук. В кадр могут попасть другие окна и уведомления. Микрофон не используется. Записывайте только то, на что у вас есть разрешение.
- Для захвата используется ScreenCaptureKit, для аппаратного кодирования — H.264. Временные фрагменты занимают место на диске. После сбоя они могут остаться до следующего запуска.
- Для распознавания игр проверяются запущенные приложения и при необходимости сведения об окнах. Правила, доступ к папке и путь к последнему клипу хранятся локально.
- Телеметрии и сетевых разрешений нет. Если не нужна облачная синхронизация, выберите локальную папку.

## License / Лицензия

[MIT](LICENSE) covers the project source and the app icon. The icon was generated with OpenAI tools. Apple frameworks and SF Symbols are provided by macOS and are not redistributed here.

[MIT](LICENSE) распространяется на код проекта и иконку, созданную с помощью инструментов OpenAI. Системные библиотеки Apple и SF Symbols предоставляет macOS. В репозитории их нет.
