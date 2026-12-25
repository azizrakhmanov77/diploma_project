import XCTest

/// Снимает экраны приложения с демо-данными для README и ВКР (глава 3, приложение 2).
/// Запускать на симуляторе: картинки сохраняются в папку docs/screenshots репозитория.
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
    }

    private func launch(appearance: String) {
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-demoData", "-appearance", appearance]
        app.launch()
        XCTAssertTrue(app.staticTexts["Обзор"].waitForExistence(timeout: 5))
    }

    func testCaptureScreens() {
        launch(appearance: "light")
        save("01_home")

        tab("Операции")
        save("02_operations")

        tab("Аналитика")
        sleep(1)
        save("03_analytics")
        app.buttons["Доходы"].tap()
        sleep(1)
        save("03b_analytics_income")
        app.buttons["Расходы"].tap()
        app.swipeUp()
        sleep(1)
        save("03c_analytics_history")
        app.swipeDown()
        app.buttons["Год"].tap()
        sleep(1)
        save("03d_analytics_year")
        app.swipeUp()
        sleep(1)
        save("03e_analytics_year_chart")
        app.swipeDown()
        app.buttons["Месяц"].tap()

        tab("Бюджет")
        save("04_budget")
        app.swipeUp()
        sleep(1)
        save("04b_budget_rule")

        tab("Настройки")
        save("05_settings")

        tab("Главная")
        app.buttons["Добавить операцию"].tap()
        XCTAssertTrue(app.navigationBars["Новая операция"].waitForExistence(timeout: 3))
        let amount = app.textFields["Сумма"]
        amount.tap()
        amount.typeText("185000")
        app.navigationBars["Новая операция"].tap()   // убрать клавиатуру
        app.buttons["Продукты"].tap()
        sleep(1)
        save("06_add_operation")
    }

    /// Темная тема (НФТ-02): те же экраны с оформлением «Темное».
    func testCaptureDarkScreens() {
        launch(appearance: "dark")
        save("07_dark_home")
        tab("Аналитика")
        sleep(1)
        save("08_dark_analytics")
        tab("Бюджет")
        save("09_dark_budget")
        tab("Операции")
        save("10_dark_operations")
    }

    private func tab(_ title: String) {
        app.tabBars.buttons[title].tap()
        _ = app.navigationBars[title].waitForExistence(timeout: 3)
    }

    /// Сохраняет снимок и как вложение к тесту, и файлом в docs/screenshots (работает на симуляторе).
    private func save(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        let dir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("docs/screenshots", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // JPEG шириной как на экране: README грузится быстрее, чем с PNG по 500 КБ.
        try? shot.image.jpegData(compressionQuality: 0.8)?.write(to: dir.appendingPathComponent("\(name).jpg"))
    }
}
