import XCTest

final class SavedMacsUITests: XCTestCase {
    func testSavedMacsPickerIsReadableOnIPad() {
        let app = XCUIApplication()
        app.launchEnvironment["MIRADOR_UI_TESTING"] = "1"
        app.launch()

        XCTAssertTrue(app.staticTexts["No saved Macs"].waitForExistence(timeout: 5))
        addMac(named: "Studio", host: "studio.fixture", token: "fixture-studio", app: app)
        addMac(named: "Work Mac", host: "work.fixture", token: "fixture-work", app: app)

        XCTAssertTrue(app.staticTexts["Studio"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Work Mac"].exists)
        XCTAssertTrue(app.buttons["connect-selected-mac"].exists)
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "saved-macs-picker-ipad"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func addMac(named name: String, host: String, token: String, app: XCUIApplication) {
        app.buttons["add-mac"].tap()
        XCTAssertTrue(app.navigationBars["Add Mac"].waitForExistence(timeout: 5))
        app.textFields["Name"].tap()
        app.textFields["Name"].typeText(name)
        app.textFields["Host or IP"].tap()
        app.textFields["Host or IP"].typeText(host)
        app.secureTextFields["Token"].tap()
        app.secureTextFields["Token"].typeText(token)
        app.buttons["Save"].tap()
    }
}
