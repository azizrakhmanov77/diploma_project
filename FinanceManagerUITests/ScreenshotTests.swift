import XCTest

/// Снимает экраны приложения с демо-данными для README и главы 3 ВКР.
/// Запускать на симуляторе: картинки сохраняются в папку docs/screenshots репозитория.
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting", "-demoData"]
        app.launch()
    }

    func testCaptureScreens() {
        XCTAssertTrue(app.staticTexts["Обзор"].waitForExistence(timeout: 5))
        save("01_home")

        app.swipeUp()
        save("02_home_recent")
        app.swipeDown()

        app.buttons["Добавить операцию"].tap()
        XCTAssertTrue(app.navigationBars["Новая операция"].waitForExistence(timeout: 3))
        app.buttons["Продукты"].tap()
        save("03_add_operation")
        app.buttons["Отмена"].tap()

        tab("Операции")
        save("04_operations")

        tab("Аналитика")
        sleep(1)
        save("05_analytics")
        app.swipeUp()
        save("06_analytics_history")

        tab("Бюджет")
        save("07_budget")
        app.swipeUp()
        save("08_budget_rule")

        tab("Настройки")
        save("09_settings")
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
        try? shot.pngRepresentation.write(to: dir.appendingPathComponent("\(name).png"))
    }
}
