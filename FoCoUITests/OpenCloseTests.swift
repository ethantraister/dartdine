import XCTest

/// Opens and closes every main screen over and over (a dish, Food alerts, Me and its pages incl. Stations, Friends, search), so a
/// leak or a screen that stops opening shows up. TEST_RUNNER_OPEN_CLOSE_ROUNDS sets how many rounds (default 3); the
/// final audit ran 100 while sampling the app's memory from the Mac.
final class OpenCloseTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner"]
        app.launch()
    }

    func testOpenAndCloseEveryScreen() {
        let rounds = ProcessInfo.processInfo.environment["OPEN_CLOSE_ROUNDS"].flatMap(Int.init) ?? 3
        signUp()
        for round in 1...rounds {
            // A dish, from the menu.
            app.buttons["tab.Menu"].tap()
            let dish = app.buttons.matching(NSPredicate(format: "label CONTAINS ' station'")).firstMatch
            XCTAssertTrue(dish.waitForExistence(timeout: 10), "round \(round): the menu has dishes")
            dish.tap()
            XCTAssertTrue(app.staticTexts["Nutrition"].waitForExistence(timeout: 5), "round \(round): the dish opened")
            app.navigationBars.buttons.element(boundBy: 0).tap()

            // Food alerts.
            app.buttons["Food alerts"].tap()
            XCTAssertTrue(app.navigationBars["Food alerts"].waitForExistence(timeout: 5), "round \(round): Food alerts opened")
            app.navigationBars.buttons.element(boundBy: 0).tap()

            // Search.
            let field = app.openMenuSearch()
            XCTAssertTrue(field.exists, "round \(round): search opened")
            field.tap()
            field.typeText("chicken")
            app.buttons["Cancel"].firstMatch.tap()

            // Me, and each of its pages.
            for page in ["My diet", "Stations", "Notifications", "Settings"] {
                app.openMe()
                app.buttons[page].tap()
                sleep(1)
                app.navigationBars.buttons.element(boundBy: 0).tap()
                app.navigationBars.buttons.element(boundBy: 0).tap()
                XCTAssertTrue(app.buttons["tab.Foco"].waitForExistence(timeout: 5), "round \(round): back from \(page)")
            }

            // Friends, from Dart.
            app.buttons["tab.Foco"].tap()
            let friends = app.buttons.matching(identifier: "openFriends").allElementsBoundByIndex.first { $0.isHittable }
            friends?.tap()
            XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5), "round \(round): Friends opened")
            app.buttons["Done"].tap()
            XCTAssertEqual(app.state, .runningForeground, "round \(round)")
            if round % 10 == 0 { print("open/close: round \(round) of \(rounds)") }
        }
    }

    private func signUp() {
        app.buttons["tab.Foco"].tap()
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("openclose.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Open Close\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Agree and join"].tap()
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8))
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "Allow While Using App"] where springboard.buttons[label].waitForExistence(timeout: 2) {
            springboard.buttons[label].tap()
        }
        sleep(1)
    }
}
