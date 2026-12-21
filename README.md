# Финансы: персональный финансовый менеджер для iOS

Учебный проект к выпускной квалификационной работе «Разработка мобильного приложения „Персональный финансовый менеджер“ для аналитики расходов и доходов физического лица» (Финансовый университет, 09.03.03, группа ДПИ22-2, А. А. Рахманов).

## Скриншоты

| Главная | Последние операции | Новая операция |
|---|---|---|
| ![Главная](docs/screenshots/01_home.png) | ![Последние операции](docs/screenshots/02_home_recent.png) | ![Новая операция](docs/screenshots/03_add_operation.png) |

| Операции | Аналитика | Динамика за полгода |
|---|---|---|
| ![Операции](docs/screenshots/04_operations.png) | ![Аналитика](docs/screenshots/05_analytics.png) | ![Динамика](docs/screenshots/06_analytics_history.png) |

| Бюджет | Правило 50/30/20 | Настройки |
|---|---|---|
| ![Бюджет](docs/screenshots/07_budget.png) | ![50/30/20](docs/screenshots/08_budget_rule.png) | ![Настройки](docs/screenshots/09_settings.png) |

Скриншоты сняты тестом `ScreenshotTests` на демо-данных (суммы из контрольного примера ВКР). Обновить:

```bash
xcrun simctl status_bar booted override --time 9:41 --batteryState charged --batteryLevel 100
xcodebuild test -scheme FinanceManager -destination 'platform=iOS Simulator,name=iPhone 16' \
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
- [ ] Скриншоты и замеры для главы 3 ВКР
