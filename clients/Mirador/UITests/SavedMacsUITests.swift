import XCTest

final class SavedMacsUITests: XCTestCase {
    func testSetupGuideFromFirstRunAndAddMac() {
        continueAfterFailure = false
        let app = launchFixtureApp()
        XCTAssertTrue(app.staticTexts["No saved Macs"].waitForExistence(timeout: 5))
        verifySetupLink("host-setup", in: app, screenshot: "first-run")

        app.buttons["add-mac"].tap()
        XCTAssertTrue(app.navigationBars["Add Mac"].waitForExistence(timeout: 5))
        verifySetupLink("add-mac-setup", in: app, screenshot: "add-mac")
    }

    private func setupLink(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        // XCTest reports the same SwiftUI Link as a button on iOS 26.2 and a link on iOS 27.
        let link = app.descendants(matching: .any)[identifier]
        XCTAssertTrue(link.waitForExistence(timeout: 5), app.debugDescription)
        XCTAssertTrue([.button, .link].contains(link.elementType))
        XCTAssertEqual(link.label, "Set up your Mac")
        return link
    }

    private func verifySetupLink(_ identifier: String, in app: XCUIApplication, screenshot: String) {
        let link = setupLink(identifier, in: app)
        attachScreenshot(named: screenshot, app: app)
        XCTAssertTrue(link.isHittable, app.debugDescription)
        link.tap()
        let alert = app.alerts["External URL"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.staticTexts["https://arniesaha.github.io/mirador/setup.html"].exists)
        alert.buttons["OK"].tap()
    }

    func testFixtureProfileJourneyPersistsMetadataAndKeepsOfflineNavigationLocal() {
        // Hosted iOS 26.2 reached the second launch at 114.55s. XCTest budgets whole minutes.
        executionTimeAllowance = 180
        let app = launchFixtureApp()

        XCTAssertTrue(app.staticTexts["No saved Macs"].waitForExistence(timeout: 5))
        addMac(named: "Studio", host: "studio.fixture", token: "fixture-studio", app: app)
        // `.invalid` is reserved and cannot name a real fixture, host, or user machine.
        addMac(named: "Work Mac", host: "offline.invalid", token: "fixture-work", app: app)

        app.staticTexts["Studio"].tap()
        XCTAssertTrue(app.buttons["Edit Studio"].waitForExistence(timeout: 5))
        app.buttons["Edit Studio"].tap()
        XCTAssertTrue(app.navigationBars["Edit Mac"].waitForExistence(timeout: 5))
        appendText(in: app.textFields["Name"], text: " Updated")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["Studio Updated"].waitForExistence(timeout: 5))

        app.staticTexts["Work Mac"].tap()
        XCTAssertTrue(app.buttons["connect-selected-mac"].waitForExistence(timeout: 5))
        app.buttons["connect-selected-mac"].tap()
        let disconnect = app.buttons["Disconnect"]
        XCTAssertTrue(disconnect.waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["stream-connection-status"].waitForExistence(timeout: 5))
        let failedStatus = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "failed:")).firstMatch
        XCTAssertTrue(failedStatus.waitForExistence(timeout: 8), "Reserved fixture hostname must remain an offline navigation target.")

        // Wait past the normal chrome auto-hide deadline. A failed session must leave a touchable
        // path back to saved Macs rather than trapping the user on an offline remote screen.
        RunLoop.current.run(until: Date().addingTimeInterval(3.5))
        XCTAssertTrue(disconnect.isHittable, "Disconnect must remain reachable after an offline connection fails.")
        attachScreenshot(named: "offline-second-host", app: app)

        disconnect.tap()
        XCTAssertTrue(app.buttons["Delete Work Mac"].waitForExistence(timeout: 5))
        app.buttons["Delete Work Mac"].tap()
        XCTAssertFalse(app.staticTexts["Work Mac"].waitForExistence(timeout: 2))

        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["Studio Updated"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Work Mac"].exists)
        XCTAssertTrue(setupLink("host-setup", in: app).isHittable)
        attachScreenshot(named: "profile-metadata-after-relaunch", app: app)
    }

    private func launchFixtureApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["MIRADOR_UI_TESTING"] = "1"
        app.launchEnvironment["MIRADOR_UI_TEST_DEFAULTS_SUITE"] = "MiradorUITests.\(UUID().uuidString)"
        app.launch()
        return app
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

    private func appendText(in field: XCUIElement, text: String) {
        field.tap()
        field.typeText(text)
    }

    private func attachScreenshot(named name: String, app: XCUIApplication) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
