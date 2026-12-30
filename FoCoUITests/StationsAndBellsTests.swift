import XCTest

/// Ranking stations (Me → Stations) reorders Dine; a friend's bell turns off and on, and stays as you left it.
final class StationsAndBellsTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// Dragging Ma Thayer's above Desserts puts it first on Dine; "Use Dining's order" puts Desserts back on top.
    func testRankingAStationMovesItOnDine() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner", "-sampleMenu"]
        app.launch()
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(header("Desserts").waitForExistence(timeout: 10), "the sample dinner has desserts")
        XCTAssertTrue(header("Ma Thayer's").waitForExistence(timeout: 5))
        XCTAssertLessThan(header("Desserts").frame.minY, header("Ma Thayer's").frame.minY, "Dine's own order: desserts first")

        app.openMe()
        app.buttons["Stations"].tap()
        let mas = app.buttons["Reorder Ma Thayer's"], desserts = app.buttons["Reorder Desserts"]
        XCTAssertTrue(mas.waitForExistence(timeout: 5))
        mas.press(forDuration: 0.6, thenDragTo: desserts, withVelocity: .slow, thenHoldForDuration: 0.4)
        sleep(1)
        XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", "Ma Thayer's")).firstMatch.value as? String, "Number 1", "Ma Thayer's is first")

        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(header("Ma Thayer's").waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertLessThan(header("Ma Thayer's").frame.minY, header("Desserts").frame.minY, "Dine follows your order")

        // It's saved: still first after the app starts again.
        app.terminate()
        app.launchArguments = ["-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner", "-sampleMenu"]
        app.launch()
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(header("Ma Thayer's").waitForExistence(timeout: 10))
        XCTAssertTrue(header("Desserts").waitForExistence(timeout: 5))
        XCTAssertLessThan(header("Ma Thayer's").frame.minY, header("Desserts").frame.minY, "your order is kept")

        app.openMe()
        app.buttons["Stations"].tap()
        // Under the last station: off screen on smaller iPhones until the list scrolls to it.
        let reset = app.buttons["Use Dining's order"]
        for _ in 0..<4 where !(reset.exists && reset.isHittable) { app.swipeUp() }
        reset.tap()
        sleep(1)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["tab.Menu"].tap()
        sleep(1)
        XCTAssertLessThan(header("Desserts").frame.minY, header("Ma Thayer's").frame.minY, "back to Dine's order")
    }

    /// Sam's bell starts on; tapping it turns it off (struck through), and it's still off after the list loads again.
    func testAFriendsBellTurnsOffAndOn() {
        signUp()
        app.buttons.matching(identifier: "openFriends").allElementsBoundByIndex.first { $0.isHittable }?.tap()
        let bell = app.buttons["bell.Sam"]
        XCTAssertTrue(bell.waitForExistence(timeout: 8), "a bell beside each friend")
        XCTAssertEqual(bell.value as? String, "On", "on to start")
        XCTAssertGreaterThan(bell.frame.midX, app.frame.width * 0.8, "at the right edge")
        snap("bells-on")
        bell.tap()
        XCTAssertEqual(bell.value as? String, "Off")
        sleep(1)
        snap("bell-off")
        app.buttons["Done"].tap()

        // From the server again: still off.
        app.swipeDown(velocity: .fast)
        sleep(2)
        app.buttons.matching(identifier: "openFriends").allElementsBoundByIndex.first { $0.isHittable }?.tap()
        app.swipeDown()   // pull to refresh the list
        sleep(2)
        XCTAssertTrue(app.buttons["bell.Sam"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["bell.Sam"].value as? String, "Off", "kept")
        app.buttons["bell.Sam"].tap()
        XCTAssertEqual(app.buttons["bell.Sam"].value as? String, "On")
    }

    private func snap(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
    }

    private func header(_ name: String) -> XCUIElement {
        // A section's name on Dine (dish cards read as buttons, so the only text with just this name is the header).
        app.staticTexts.matching(NSPredicate(format: "label == %@", name)).firstMatch
    }

    private func signUp() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES"]
        app.launch()
        app.buttons["tab.Foco"].tap()
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("bells.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Bell Test\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Agree and join"].tap()
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8))
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "Allow While Using App"] where springboard.buttons[label].waitForExistence(timeout: 2) {
            springboard.buttons[label].tap()
        }
        sleep(3)
    }
}
