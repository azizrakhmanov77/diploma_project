# Финансы: персональный финансовый менеджер для iOS

Учебный проект к выпускной квалификационной работе «Разработка мобильного приложения „Персональный финансовый менеджер“ для аналитики расходов и доходов физического лица» (Финансовый университет, 09.03.03, группа ДПИ22-2, А. А. Рахманов).

## Скриншоты

| Главная | Операции | Новая операция |
|---|---|---|
| <img src="docs/screenshots/01_home.jpg" width="220" alt="Главная"> | <img src="docs/screenshots/02_operations.jpg" width="220" alt="Операции"> | <img src="docs/screenshots/06_add_operation.jpg" width="220" alt="Новая операция"> |

| Аналитика | Бюджет | Настройки |
|---|---|---|
| <img src="docs/screenshots/03_analytics.jpg" width="220" alt="Аналитика"> | <img src="docs/screenshots/04_budget.jpg" width="220" alt="Бюджет"> | <img src="docs/screenshots/05_settings.jpg" width="220" alt="Настройки"> |

Экраны на демо-данных: суммы взяты из контрольного примера ВКР (табл. 2.7). Обновить снимки можно тестом `ScreenshotTests`:

```bash
xcodebuild test -scheme FinanceManager -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -only-testing:FinanceManagerUITests/ScreenshotTests
```

## Стек

- Swift 5.10, SwiftUI, iOS 17+
- SwiftData для хранения, файлы базы с защитой `NSFileProtectionComplete`
- Swift Charts, LocalAuthentication, Keychain
- MVVM + слой сервисов, `@Observable`
- Swift Testing для модульных тестов

## Запуск

```bash
brew install xcodegen swiftlint
xcodegen generate
open FinanceManager.xcodeproj
```

Тесты: схема `FinanceManager` → ⌘U, либо

```bash
xcodebuild test -scheme FinanceManager -destination 'platform=iOS Simulator,name=iPhone 15'
```

## Структура

| Папка | Что внутри |
|---|---|
| `FinanceManager/App` | Точка входа, корневой экран |
| `FinanceManager/Models` | Модели SwiftData: счет, категория, операция, бюджет, лимит, шаблон |
| `FinanceManager/Domain` | Чистые расчеты: формулы (2.1)–(2.7), статусы лимитов, отчет за месяц, 50/30/20 |
| `FinanceManager/Services` | Хранилище, начальные данные, далее – сервисы операций, аналитики, бюджета, безопасности |
| `FinanceManager/Features` | Экраны и ViewModel |
| `FinanceManagerTests` | Модульные тесты; расчеты проверяются на контрольном примере из табл. 2.7 ВКР |
| `FinanceManagerUITests` | UI-тест сценария «счет → расход → главная», замер запуска |

## План

- [x] Каркас проекта, модель данных, расчеты показателей и статусов лимитов, тесты
- [x] Сервисы операций, аналитики и бюджета
- [x] Экраны: Главная, Операции, Форма операции, Аналитика, Бюджет, Настройки
- [x] Блокировка: Face ID и код-пароль (PBKDF2 + Keychain)
- [x] Уведомления о лимитах, экспорт CSV, резервная копия, шаблоны и повторы
- [x] UI-тест основного сценария и замер времени запуска
- [x] Скриншоты и замеры для главы 3 ВКР: 42 модульных теста и 3 UI-теста проходят, покрытие 31,4 %, запуск 1,45 с
