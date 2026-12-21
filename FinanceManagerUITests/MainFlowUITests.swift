import XCTest

/// Сквозной сценарий из табл. 1.9: первый счет → расход → итоги на главной.
/// Приложение запускается с флагом -uiTesting: база в памяти, без кода-пароля.
final class MainFlowUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testAddAccountAndExpense() {
        let app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()

        app.buttons["Добавить счет"].firstMatch.tap()
        let name = app.textFields["Название, например «Зарплатная карта»"]
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        name.tap()
        name.typeText("Карта")
        let initial = app.textFields["0"]
        initial.tap()
        initial.typeText("1000000")
        app.buttons["Сохранить"].tap()

        let add = app.buttons["Добавить операцию"]
        XCTAssertTrue(add.waitForExistence(timeout: 3))
        add.tap()
        let amount = app.textFields["Сумма"]
        XCTAssertTrue(amount.waitForExistence(timeout: 3))
        amount.tap()
        amount.typeText("185000")
        app.buttons["Продукты"].tap()
        app.buttons["Сохранить"].tap()

        XCTAssertTrue(app.staticTexts["Последние операции"].waitForExistence(timeout: 3))
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Продукты")).firstMatch
        XCTAssertTrue(row.exists)
    }

    func testLaunchPerformance() {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            let app = XCUIApplication()
            app.launchArguments = ["-uiTesting"]
            app.launch()
        }
    }
}
