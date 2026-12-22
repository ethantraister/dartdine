import XCTest

/// The TestFlight feedback from Nov–Dec 2026, screen by screen: each test goes to what a feedback screenshot showed
/// and checks it's fixed. Screenshots go to SHOTS, to compare with the feedback's.
final class FeedbackTests: XCTestCase {
    private var app: XCUIApplication!
    private var shot = 0

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    private func snap(_ name: String) {
        shot += 1
        let dir = ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory()
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "f%02d-%@.png", shot, name)))
    }

    private func tab(_ name: String) {
        let item = app.buttons["tab.\(name)"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "\(name) tab")
        item.tap()
    }

    /// A tab's page title drawn on screen (each tab's first page is named but has no top bar).
    private func titleShows(_ title: String) -> Bool {
        let bar = app.navigationBars[title]
        return bar.exists && bar.staticTexts[title].exists && bar.staticTexts[title].isHittable
    }

    private func signUp(_ extraArgs: [String] = []) {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES"] + extraArgs
        app.launch()
        tab("Together")
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("feedback.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Feedback User\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Join Dart Dine"].tap()
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8), "signing up ends on adding friends")
    }

    private func finishSignUp() {
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.Together"].waitForExistence(timeout: 8))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "Allow While Using App"] where springboard.buttons[label].waitForExistence(timeout: 1) {
            springboard.buttons[label].tap()
        }
        sleep(2)
    }

    /// "Big", "Weird bug", "What happens when I scroll up on the menu screen": pulling a tab's page down, or scrolling
    /// back up, drew its big title ("Menu") over the days.
    func testPagesNeverShowABigTitle() {
        signUp(["-meal", "dinner"])
        finishSignUp()
        for name in ["Menu", "Together", "Me"] {
            tab(name)
            sleep(3)
            let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            // Pulled down to refresh, and looked at while it's refreshing.
            middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 320)), withVelocity: .slow, thenHoldForDuration: 0.3)
            snap("\(name.lowercased())-pulled")
            XCTAssertFalse(titleShows(name), "\(name): no big title when pulled down")
            sleep(2)
            // Scrolled down, then back up a little.
            app.swipeUp()
            sleep(1)
            middle.press(forDuration: 0.05, thenDragTo: middle.withOffset(CGVector(dx: 0, dy: 140)), withVelocity: .slow, thenHoldForDuration: 0.5)
            snap("\(name.lowercased())-scrolled-back")
            XCTAssertFalse(titleShows(name), "\(name): no big title after scrolling back up")
            for _ in 0..<3 { app.swipeDown() }
        }
        // Screens pushed from the tabs keep their large titles.
        app.buttons["My diet"].tap()
        let diet = app.navigationBars["My diet"]
        XCTAssertTrue(diet.waitForExistence(timeout: 5))
        snap("my-diet")
        XCTAssertGreaterThan(diet.frame.height, 80, "My diet keeps its large title")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tab("Menu")
        for _ in 0..<4 where !app.buttons["Food alerts"].isHittable { app.swipeDown() }
        app.buttons["Food alerts"].tap()
        let alerts = app.navigationBars["Food alerts"]
        XCTAssertTrue(alerts.waitForExistence(timeout: 5))
        snap("food-alerts")
        XCTAssertGreaterThan(alerts.frame.height, 80, "Food alerts keeps its large title")
    }
}
