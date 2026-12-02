# TV Remote for Samsung Tizen

iOS-пульт для телевизоров Samsung Smart TV на Tizen (2016 года и новее).
SwiftUI, тёмный неон, iOS 17+, только iPhone.

- App Store: «TV Remote for Samsung Tizen»
- Bundle ID: `com.sams.tizenremote`, SKU `TIZENREMOTE001`, Team `K2D223J9QH`
- Имя сборки (CFBundleName): `TVRemoteSamsungTizen`, имя под иконкой совпадает с именем в App Store (короткие имена вроде «TV Remote» Apple отклоняет как занятые, ITMS-90129)

## Как это работает

Телевизор Samsung слушает WebSocket `wss://<ip>:8002/api/v2/channels/samsung.remote.control`.
При первом подключении на экране ТВ появляется запрос «Разрешить / Запретить».
После «Разрешить» телевизор присылает токен, приложение его запоминает и дальше
подключается без вопросов. Старые модели без порта 8002 пробуются через `ws://<ip>:8001`.

Поиск ТВ: приложение опрашивает адреса своей Wi-Fi-подсети (`http://<ip>:8001/api/v2/`).
Нужно только разрешение «Локальная сеть», специальных прав Apple не требуется.
Если ТВ не нашёлся, можно ввести IP вручную.

## Структура

| Папка / файл | Что внутри |
|---|---|
| `TizenRemote/Samsung/` | Протокол Tizen: подключение, клавиши, приложения ТВ, поиск в сети |
| `TizenRemote/Views/` | Экраны: онбординг, пульт, тачпад, приложения, «Ещё», список ТВ, настройки, оценка |
| `TizenRemote/AppModel.swift` | Состояние приложения и все команды на ТВ |
| `TizenRemote/Analytics.swift` | Firebase Analytics и Crashlytics (включаются, только если при сборке есть конфиг) |
| `TizenRemote/PhoneVolumeButtons.swift` | Боковые кнопки iPhone меняют громкость ТВ |
| `TizenRemote/Localizable.xcstrings` | Переводы интерфейса: 34 языка (en, ru, uk, es, de, fr, it, pt-BR, pt-PT, tr, ja, ko, zh-Hans, zh-Hant, pl, nl, sv, da, nb, fi, cs, sk, hu, ro, hr, el, he, ar, hi, id, ms, th, vi, ca) |
| `TizenRemote/PrivacyInfo.xcprivacy` | Манифест приватности для Apple |
| `Config/Info.plist` | Доступ к локальной сети, тёмная тема, шифрование «нет» |

## Workflows (вкладка Actions)

| Workflow | Когда | Что делает |
|---|---|---|
| **Build** | сам, на каждый PR и push | Проверяет, что проект собирается под симулятор. Секреты не нужны. |
| **Firebase app** | вручную, один раз | Регистрирует приложение в общем Firebase-проекте и проверяет, что конфиг скачивается. |
| **TestFlight** | вручную | Собирает приложение, подписывает облачным сертификатом через API-ключ и загружает в TestFlight. |
| **App Store texts** | вручную; проверка сама на PR | Проверяет тексты из `appstore/locales.json` (лимиты Apple, повторы ключевых слов) и заливает их в App Store Connect на 50 языков: описание, ключевые слова, промо-текст, подзаголовок, ссылки на поддержку и политику. |
| **Screenshots** | вручную | Снимает 5 экранов английской версии приложения в симуляторе, вставляет их в неоновую рамку телефона без растягивания, пишет заголовок на языке стора и загружает скриншоты iPhone 6.9" для 50 языков. Превью: ветка `screenshots-preview`. |
| **Release audit** | вручную, перед отправкой | Только читает App Store Connect и показывает, чего не хватает для ревью: сборка, контакты, заметка, тексты и скриншоты по языкам, категория, рейтинг, цена, страны. |

Секреты репозитория: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8`, `FIREBASE_SERVICE_ACCOUNT`.
`GoogleService-Info.plist` в репозиторий не кладётся: TestFlight скачивает его при каждой сборке.

## Скриншоты без телевизора

Debug-сборка с аргументом запуска `-screenshotScene <scene>` показывает готовый экран
с демо-данными: `remote`, `touchpad`, `apps`, `more`, `devices`, `approval`, `onboarding`, `settings`.
В Release этот режим выключен.
