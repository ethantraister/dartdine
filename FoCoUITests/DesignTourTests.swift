import XCTest

/// Screenshots of every main screen, light and dark, for design reviews. Skipped unless DESIGN_TOUR is set
/// (run xcodebuild with TEST_RUNNER_DESIGN_TOUR=1 and TEST_RUNNER_SHOTS=<folder>; add TEST_RUNNER_SAMPLE_MENU=1 for a
/// sample menu instead of Dining's live one). Uses the local test server.
final class DesignTourTests: XCTestCase {
    private var app: XCUIApplication!
    private var prefix = "light"
    private var shot = 0

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["DESIGN_TOUR"] != nil, "design screenshots only on request")
        continueAfterFailure = true
        app = XCUIApplication()
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
    }

    func testLight() { tour(dark: false) }
    func testDark() { tour(dark: true) }

    private func tour(dark: Bool) {
        prefix = dark ? "dark" : "light"
        XCUIDevice.shared.appearance = dark ? .dark : .light
        signUp()

        snap("together")
        app.swipeUp(); sleep(1)
        snap("together-scrolled")
        // A friend's pin opens their bubble; their name there opens their page; their photo there opens big.
        let friend = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sam,'")).firstMatch
        if friend.waitForExistence(timeout: 3) {
            friend.tap(); sleep(1); snap("bubble")
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sam O.'")).firstMatch.tap(); sleep(2); snap("profile")
            app.buttons["Sam's photo"].tap(); sleep(2); snap("photo-viewer")
            app.buttons["Close"].tap(); sleep(1)
            app.buttons["Done"].firstMatch.tap(); sleep(1)
        }
        app.swipeDown(); app.swipeDown(); sleep(1)

        tapButton("I'm heading over")
        sleep(1); snap("going-soon")
        app.buttons["Cancel"].firstMatch.tap(); sleep(1)

        tapButton("Friends")
        sleep(1); snap("friends")
        app.buttons["Done"].firstMatch.tap(); sleep(1)

        tab("Menu"); sleep(3); snap("menu")
        app.swipeUp(); sleep(1); snap("menu-scrolled")
        let dish = onScreenDish(3)
        if dish.exists {
            dish.tap(); sleep(2); snap("dish")
            app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        }

        for _ in 0..<8 where !app.buttons["Food alerts"].exists { app.swipeDown() }
        sleep(1)
        app.buttons["Food alerts"].tap(); sleep(2); snap("food-alerts")
        app.navigationBars.buttons.element(boundBy: 0).tap(); sleep(1)
        tab("Me"); sleep(1); snap("me")
        app.buttons["Settings"].tap(); sleep(1); snap("settings")
    }

    /// Wholly in view, between the top bar and the bottom bar: rows of cards slide out past the screen's edges, and
    /// asking whether a card the list has clipped is hittable fails instead of answering no.
    private func onScreen(_ e: XCUIElement) -> Bool {
        let f = e.frame
        return f.width > 0 && f.minX >= 0 && f.maxX <= app.frame.maxX && f.minY >= 120 && f.maxY <= app.frame.maxY - 110
    }

    /// The nth dish (card or row) that's on screen: cards further along a station's row aren't, until it slides.
    private func onScreenDish(_ n: Int) -> XCUIElement {
        let dishes = app.buttons.matching(NSPredicate(format: "label CONTAINS 'calories'"))
        _ = dishes.firstMatch.waitForExistence(timeout: 10)
        let visible = dishes.allElementsBoundByIndex.filter { self.onScreen($0) }
        return visible.isEmpty ? dishes.firstMatch : visible[min(n, visible.count - 1)]
    }

    private func signUp() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner"]
        // With SAMPLE_MENU set (TEST_RUNNER_SAMPLE_MENU=1), a sample week instead of Dining's live menu.
        if ProcessInfo.processInfo.environment["SAMPLE_MENU"] != nil { app.launchArguments.append("-sampleMenu") }
        // With APPSTORE set (TEST_RUNNER_APPSTORE=1), no "local test server" note, for App Store screenshots.
        if ProcessInfo.processInfo.environment["APPSTORE"] != nil { app.launchArguments.append("-appStoreShots") }
        app.launch()
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 5))
        sleep(2)
        snap("signed-out-menu")
        tab("Foco")
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        snap("sign-in")
        email.tap()
        email.typeText("design.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        // TOUR_NAME (TEST_RUNNER_TOUR_NAME) gives App Store screenshots a made-up student instead.
        name.typeText((ProcessInfo.processInfo.environment["TOUR_NAME"] ?? "Ethan Traister") + "\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Agree and join"].tap()
        // Signing up ends on adding friends (it can wait).
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8), "signing up ends on adding friends")
        sleep(1)
        snap("add-friends")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.Foco"].waitForExistence(timeout: 8))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "Allow While Using App"] where springboard.buttons[label].waitForExistence(timeout: 2) {
            springboard.buttons[label].tap()
        }
        sleep(3)
    }

    private func tab(_ name: String) {
        if name == "Me" { app.openMe(); return }
        let item = app.buttons["tab.\(name)"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "\(name) tab")
        item.tap()
    }

    private func tapButton(_ prefix: String) {
        let button = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
        XCTAssertTrue(button.waitForExistence(timeout: 5), prefix)
        button.tap()
    }

    private func snap(_ name: String) {
        shot += 1
        let dir = ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory()
        let file = String(format: "%@-%02d-%@.png", prefix, shot, name)
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(file))
    }
}
