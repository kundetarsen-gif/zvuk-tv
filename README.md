# ZvukTV («Звук» для Apple TV)

Нативный tvOS-клиент (SwiftUI, tvOS 17.0+, Swift 5.9+, только системные фреймворки) для домашнего сервера `zvuk-online` (`http://192.168.1.88:47394`). Версия **v1** без сторонних зависимостей, авторизации, токенов и прямых обращений к `zvuk.com`.

## Структура проекта (`ZvukTV/`)

- `ZvukTV/Info.plist` — конфигурация бандла (`CFBundleDisplayName = Звук`, `CFBundleName = ZvukTV`, подстановка Xcode-переменных), `NSAppTransportSecurity` (`NSAllowsArbitraryLoads = true`, `NSAllowsLocalNetworking = true`), пустой `UILaunchScreen`.
- `ZvukTV/ZvukTVApp.swift` — точка входа `@main`, единый `@StateObject AudioPlayer`, принудительная тёмная тема.
- `ZvukTV/Config.swift` — адрес сервера (`http://192.168.1.88:47394`), таймауты (15 с запрос, 8 с авто-откат FLAC), версия `1.0`, палитра темы (`#0E1210`, `#3EE27F`).
- `ZvukTV/Models.swift` — модели `ItemKind`, `Item` (безопасный парсинг, обработка `{size}` → `600`, игнорирование относительных путей и SVG-логотипов радио), `SearchGroup`, `SearchResponse`, `ItemsResponse`, `APIErrorResponse`, `StreamQuality`, `PlaybackStatus`, кэш обложек `ImageCache` в памяти (до 150 изображений), форматирование времени и склонений.
- `ZvukTV/APIClient.swift` — HTTP-клиент к домашнему серверу с кодированием через `URLComponents`/`URLQueryItem`, таймаутом 15 с и обработкой русских сообщений об ошибках.
- `ZvukTV/AudioPlayer.swift` — единый `AVPlayer` (`allowsExternalPlayback = true`), настройка `AVAudioSession`, очередь воспроизведения, авто-откат FLAC → MP3 320 по текущему треку (ошибка `AVPlayerItem` или таймаут 8 с), наблюдатели прогресса/статусов, интеграция с `MPNowPlayingInfoCenter` и `MPRemoteCommandCenter`.
- `ZvukTV/Views/Components.swift` — стили фокуса для tvOS (`TVCardButtonStyle`, `TVPillButtonStyle`), `CoverImageView` с плейсхолдерами, бейджи качества и `LIVE`, `MediaCardView`, `TrackRowView`, `ErrorStateView`, `EmptyStateView`.
- `ZvukTV/Views/RootView.swift` — верхняя панель вкладок (**Радио · Поиск · Плейлисты · Настройки**, по умолчанию «Поиск»), `NavigationStack`, нижний мини-плеер и полноэкранный вызов `NowPlayingView`.
- `ZvukTV/Views/SearchView.swift` — поле поиска с отправкой по Enter / кнопке «Найти», горизонтальные ряды результатов по группам, кнопка «Играть всё» для групп с `playable`-элементами.
- `ZvukTV/Views/MyPlaylistsView.swift` — сетка пользовательских плейлистов из `/api/my` с обновлением при возврате на вкладку.
- `ZvukTV/Views/RadioView.swift` — сетка радиостанций из `/api/radio` с плейсхолдерами вместо SVG и бейджем `LIVE`.
- `ZvukTV/Views/CollectionView.swift` — экран альбома, плейлиста, аудиокниги или подкаста (`/api/<kind>?id=<id>`) с шапкой, счётчиком элементов, кнопкой «Играть всё» и вертикальным списком.
- `ZvukTV/Views/NowPlayingView.swift` — полноэкранный плеер с обложкой 420×420, бейджем качества, кастомным прогресс-баром (перемотка свайпами влево/вправо на ±15 с), кнопками `◀ 15 с` / `⏮` / `▶⏸` / `⏭` / `▶ 15 с`, списком «Далее» и обработкой ошибок.
- `ZvukTV/Views/SettingsView.swift` — адрес сервера, переключатель качества «Максимум (FLAC)» / «MP3 320» (`@AppStorage("preferFlac")`), проверка доступности сервера через `GET /api/radio`, версия приложения.
- `ZvukTV/Assets.xcassets/` — `Contents.json`, а также точные копии `AppIcon.appiconset` и `AccentColor.colorset` из папки `ресурсы/`.

## Используемые эндпоинты сервера

Базовый URL: `http://192.168.1.88:47394`

| Метод | Путь | Назначение |
|---|---|---|
| GET | `/api/search?q=<запрос>` | Поиск (группы: Треки, Альбомы, Плейлисты, Аудиокниги, Выпуски, Подкасты) |
| GET | `/api/my` | Список плейлистов пользователя |
| GET | `/api/playlist?id=<id>` | Треки плейлиста |
| GET | `/api/release?id=<id>` | Треки альбома |
| GET | `/api/book?id=<id>` | Главы аудиокниги |
| GET | `/api/podcast?id=<id>` | Выпуски подкаста |
| GET | `/api/radio` | Список радиостанций и проверка доступности сервера в Настройках |
| GET | `/stream?id=<id>&q=flac\|high` | Воспроизведение треков (`flac`/`high`), глав и выпусков (`high`) |
| GET | `/radio?id=<ключ>` | Прямой эфир радиостанции |

Эндпоинт `/logo?id=<ключ>` (SVG) намеренно не используется — для радио показываются плейсхолдеры. Поле `url` в ответе `/api/radio` игнорируется. Относительные пути в `image` (например, `/static/avatar/...`) не дописываются к `zvuk.com` и заменяются плейсхолдером.

## Как проверялось локально

Xcode на этом MacBook не установлен, поэтому `xcodebuild`, сборка и симулятор **не запускались**. Выполнены статические проверки:

- соответствие структуры папки `ZvukTV/` разделу 6 ТЗ;
- валидация `ZvukTV/Info.plist` через `plutil -lint`;
- валидация JSON-файлов в `ZvukTV/Assets.xcassets/`;
- побайтовое сравнение скопированных `AppIcon.appiconset` и `AccentColor.colorset` с `ресурсы/`;
- статический аудит кода на отсутствие `TODO`/`FIXME`, обращений к `zvuk.com` и iOS-only API (`.searchable`, `.navigationBarTitleDisplayMode`, `Slider`, `NavigationView` и др.).

## Что осталось непроверенным (проверить в CI и на Apple TV)

- Компиляция в GitHub Actions: `xcodebuild -sdk appletvos -destination 'generic/platform=tvOS' -configuration Release CODE_SIGNING_ALLOWED=NO build` (возможные мелкие предупреждения компилятора Swift 5.9/6 или нюансы tvOS SDK).
- Воспроизведение **FLAC в MP4-контейнере через `AVPlayer` на реальном Apple TV**.
- Срабатывание авто-отката с `q=flac` на `q=high` через 8 с / при `.failed` на живом потоке и отображение бейджа `MP3 320`.
- Поведение фокуса, свайпов на прогресс-баре (`◀ 15 с` / `▶ 15 с`) и кнопок Play/Pause/Menu на физическом пульте Siri Remote.
- Отображение метаданных и обложки в системном Пункте управления tvOS (`MPNowPlayingInfoCenter`).

## Известные риски

- **FLAC в MP4 через AVPlayer на tvOS** ранее не проверялся на устройстве; при отказе заложен автоматический откат на `MP3 320` только для текущего трека (глобальная настройка не меняется).
- **Обложки**: поле `image` бывает пустым, содержит `{size}` (подставляется `600`) или относительный путь (вместо него показывается плейсхолдер).
- **Истечение ссылки потока**: ссылка живёт 24 ч, поэтому каждый запуск трека заново обращается к `/stream`.
- **Недоступность сервера**: при выключенном `macmini` или ошибке сети приложение не падает, а показывает русское сообщение об ошибке и кнопку «Повторить».
- **Радио**: бесконечный поток без длительности и перемотки; переключение треков и авто-переход отключены.
