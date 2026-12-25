import XCTest

/// Замеры для оценки прикладного эффекта (глава 3): время до показа главного экрана,
/// число действий и время отклика при добавлении операции, время получения месячного отчета.
/// Результаты печатаются в лог строками «EFFECT …» – их удобно найти поиском.
/// Время здесь – время работы приложения в автоматическом сценарии, а не время человека:
/// XCUITest вводит текст и нажимает кнопки сам.
final class EffectUITests: XCTestCase {
    static let repeats = 5

    override func setUp() {
        continueAfterFailure = false
    }

    /// НФТ-01: от старта процесса до первого показа экрана «Обзор» с демо-данными (метка из LaunchClock).
    func testHomeScreenTime() throws {
        var values: [Int] = []
        for _ in 0..<Self.repeats {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting", "-demoData", "-measureLaunch"]
            app.launch()
            let title = app.staticTexts["Обзор"]
            XCTAssertTrue(title.waitForExistence(timeout: 10))
            var value = ""
            for _ in 0..<50 where value.isEmpty {
                value = title.value as? String ?? ""
                if value.isEmpty { usleep(100_000) }
            }
            values.append(try XCTUnwrap(Int(value), "Нет метки времени запуска"))
            app.terminate()
        }
        report("home_screen_ms", values)
    }

    /// Добавление типового расхода: «+» → сумма → категория → «Сохранить».
    /// Считаются действия пользователя и время от нажатия «Сохранить» до появления операции на главном экране.
    func testAddExpenseScenario() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-demoData"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Обзор"].waitForExistence(timeout: 10))

        var saveTimes: [Int] = []
        let digits = "185000"
        for _ in 0..<Self.repeats {
            app.buttons["Добавить операцию"].tap()                         // 1 нажатие
            let amount = app.textFields["Сумма"]
            XCTAssertTrue(amount.waitForExistence(timeout: 3))
            amount.tap()                                                    // 1 нажатие
            amount.typeText(digits)                                         // 6 нажатий клавиш
            app.buttons["Продукты"].tap()                                   // 1 нажатие
            let sheet = app.navigationBars["Новая операция"]
            let started = Date()
            app.buttons["Сохранить"].tap()                                  // 1 нажатие
            XCTAssertTrue(waitUntilGone(sheet, timeout: 5))
            saveTimes.append(Int(Date().timeIntervalSince(started) * 1000))
        }
        print("EFFECT add_expense_actions taps=4 keystrokes=\(digits.count) total=\(4 + digits.count)")
        report("add_expense_save_ms", saveTimes)
    }

    /// Месячный отчет: от нажатия вкладки «Аналитика» до появления диаграммы по месяцам.
    func testMonthReportTime() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-demoData"]
        app.launch()
        XCTAssertTrue(app.staticTexts["Обзор"].waitForExistence(timeout: 10))

        var values: [Int] = []
        for _ in 0..<Self.repeats {
            app.tabBars.buttons["Главная"].tap()
            let started = Date()
            app.tabBars.buttons["Аналитика"].tap()                          // 1 нажатие
            XCTAssertTrue(app.staticTexts["Доходы и расходы за полгода"].waitForExistence(timeout: 5))
            values.append(Int(Date().timeIntervalSince(started) * 1000))
        }
        print("EFFECT month_report_actions taps=1")
        report("month_report_ms", values)
    }

    /// Ждет, пока элемент исчезнет (лист «Новая операция» закрылся после сохранения).
    private func waitUntilGone(_ element: XCUIElement, timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while element.exists && Date() < deadline { usleep(20_000) }
        return !element.exists
    }

    private func report(_ name: String, _ values: [Int]) {
        let mean = Double(values.reduce(0, +)) / Double(max(values.count, 1))
        print("EFFECT \(name) values=\(values) mean=\(String(format: "%.0f", mean)) max=\(values.max() ?? 0)")
    }
}
