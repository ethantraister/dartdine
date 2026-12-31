import XCTest

/// TestFlight feedback on build 20: getting out of search, days across the whole screen, and checking in by hand
/// without a page in between (with a way to set up automatic check-in under heading over).
final class FeedbackBuild20Tests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    /// "Can't click out of search": type, put the keyboard away by scrolling, clear the text. Cancel is still there,
    /// and it brings the top bar back.
    func testYouCanAlwaysGetOutOfSearch() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner", "-sampleMenu"]
        app.launch()
        app.buttons["tab.Menu"].tap()
        let field = app.openMenuSearch()
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        field.tap()
        field.typeText("ch")
        app.swipeUp()   // scrolling puts the keyboard away
        sleep(1)
        XCTAssertEqual(app.keyboards.count, 0, "keyboard down")
        app.buttons["Clear search"].tap()
        sleep(1)
        // Clearing with the keyboard down closes search (or at worst leaves Cancel); either way the bar comes back.
        if app.textFields["menuSearch"].exists {
            XCTAssertTrue(app.buttons["Cancel"].isHittable, "there's a way out")
            app.buttons["Cancel"].tap()
        }
        XCTAssertTrue(app.buttons["openSearch"].waitForExistence(timeout: 3), "back to the top bar")
        XCTAssertTrue(app.buttons["openMe"].firstMatch.exists)

        // Opened and left alone, empty, with the keyboard put away: Cancel still closes it.
        app.buttons["openSearch"].tap()
        XCTAssertTrue(app.textFields["menuSearch"].waitForExistence(timeout: 3))
        app.swipeUp()
        sleep(1)
        if app.textFields["menuSearch"].exists {
            app.buttons["Cancel"].tap()
        }
        XCTAssertTrue(app.buttons["openSearch"].waitForExistence(timeout: 3), "back to the top bar again")
    }

    /// Five of the seven days show at a time, as wide as the top bar: the first from the left edge of your photo,
    /// the fifth to the right edge of the friends button; the other two slide in.
    func testTheDaysLineUpWithTheTopBar() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner", "-sampleMenu"]
        app.launch()
        app.buttons["tab.Menu"].tap()
        let days = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Today' OR label BEGINSWITH 'Tomorrow' OR label MATCHES '^(Sunday|Monday|Tuesday|Wednesday|Thursday|Friday|Saturday), .*'"))
        XCTAssertTrue(days.firstMatch.waitForExistence(timeout: 10))
        sleep(1)
        let tiles = days.allElementsBoundByIndex.filter { $0.frame.minY < 300 }.sorted { $0.frame.minX < $1.frame.minX }
        XCTAssertEqual(tiles.count, 7, "seven days")
        let width = app.frame.width
        let onScreen = tiles.filter { $0.frame.minX >= 0 && $0.frame.maxX <= width }
        XCTAssertEqual(onScreen.count, 5, "five show at a time")
        let me = app.buttons["openMe"].firstMatch.frame, friends = app.buttons.matching(identifier: "openFriends").allElementsBoundByIndex.first { $0.isHittable }!.frame
        XCTAssertEqual(tiles[0].frame.minX, me.minX, accuracy: 1.5, "the first lines up with your photo")
        XCTAssertEqual(tiles[4].frame.maxX, friends.maxX, accuracy: 1.5, "the fifth with the friends button")
        let widths = tiles.map(\.frame.width)
        XCTAssertLessThan(widths.max()! - widths.min()!, 1, "all the same width")
        XCTAssertGreaterThan(widths[0], 60, "not squished")
        if let dir = ProcessInfo.processInfo.environment["SHOTS"] {
            try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/days.png"))
        }
    }

    /// "I'm already here" checks you in at once (no how-long page), and under heading over there's Set up auto
    /// check-in while it's off. (Checking in needs Foco open; outside meals the closed note comes instead.)
    func testCheckingInByHandAndSettingUpAutoCheckIn() {
        signUp()
        let setUp = app.buttons["Turn on auto check-in"]
        XCTAssertTrue(setUp.waitForExistence(timeout: 5), "under heading over while auto check-in is off")
        let heading = app.buttons["I'm heading over"]
        XCTAssertLessThan(heading.frame.maxY, setUp.frame.minY + 1, "under it")

        heading.tap()
        let byHand = app.buttons["I'm already here"]
        for _ in 0..<3 where !byHand.isHittable { app.swipeUp() }
        byHand.tap()
        sleep(2)
        XCTAssertFalse(app.navigationBars["I'm at Foco"].exists, "no page asking how long")
        if app.alerts.firstMatch.exists {
            app.alerts.firstMatch.buttons.firstMatch.tap()   // Foco is closed right now
        } else {
            XCTAssertTrue(app.staticTexts["You're here"].waitForExistence(timeout: 5), "checked in")
            app.buttons["Leave"].tap()
            sleep(2)
        }

        // Turning it on asks for location; allowed, the button goes away.
        XCTAssertTrue(setUp.waitForExistence(timeout: 5))
        setUp.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow While Using App", "Change to Always Allow", "Allow"] where springboard.buttons[label].waitForExistence(timeout: 4) {
            springboard.buttons[label].tap()
        }
        XCTAssertTrue(waitGone(setUp), "set up")
    }

    private func waitGone(_ element: XCUIElement) -> Bool {
        for _ in 0..<10 { if !element.exists { return true }; sleep(1) }
        return !element.exists
    }

    private func signUp() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES"]
        app.launch()
        app.buttons["tab.Foco"].tap()
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("b20.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Feedback Test\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Agree and join"].tap()
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8))
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.buttons["Allow"].waitForExistence(timeout: 2) { springboard.buttons["Allow"].tap() }
        sleep(3)
    }
}
