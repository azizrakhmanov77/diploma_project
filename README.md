# Финансы: персональный финансовый менеджер для iOS

Учебный проект к выпускной квалификационной работе «Разработка мобильного приложения „Персональный финансовый менеджер“ для аналитики расходов и доходов физического лица» (Финансовый университет, 09.03.03, группа ДПИ22-2, А. А. Рахманов).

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
| `FinanceManagerTests` | Тесты; расчеты проверяются на контрольном примере из табл. 2.7 ВКР |

## План

- [x] Каркас проекта, модель данных, расчеты показателей и статусов лимитов, тесты
- [x] Сервисы операций, аналитики и бюджета
- [ ] Экраны: Главная (готов), Форма операции (готов), Операции, Форма операции, Аналитика, Бюджет, Настройки
- [x] Блокировка: Face ID и код-пароль (PBKDF2 + Keychain)
- [ ] Уведомления о лимитах, экспорт CSV, резервная копия
