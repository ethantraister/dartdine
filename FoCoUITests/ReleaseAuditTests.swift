import XCTest

/// Bugs found in the Dec 2026 release audit (AUDIT.md), each checked end to end on the menu. They use the sample
/// menu (-sampleMenu, debug builds only), so they don't depend on what Dining posted today.
final class ReleaseAuditTests: XCTestCase {
    private var app: XCUIApplication!
    private var shot = 0

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func snap(_ name: String) {
        shot += 1
        let dir = ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory()
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "r%02d-%@.png", shot, name)))
    }

    private func tab(_ name: String) {
        if name == "Me" { app.openMe(); return }
        let item = app.buttons["tab.\(name)"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "\(name) tab")
        item.tap()
    }

    private func dish(_ name: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name + ",")).firstMatch
    }

    /// A1: with an allergen filter on, a dessert Dining didn't label says "Not labeled" (on screen and to VoiceOver),
    /// instead of looking like it passed the filter. Labeled desserts with the allergen are hidden.
    func testUnlabeledDessertSaysSoWhenFiltering() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-meal", "dinner"]
        app.launch()
        tab("Me")
        app.buttons["My diet"].tap()
        XCTAssertTrue(app.navigationBars["My diet"].waitForExistence(timeout: 5))
        app.buttons["Dairy"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tab("Menu")

        let crisp = dish("Apple Crisp")
        XCTAssertTrue(crisp.waitForExistence(timeout: 10), "the unlabeled dessert is shown")
        snap("unlabeled-dessert")
        // The tile is one button to VoiceOver, so its "Not labeled" line is read as the button's value.
        XCTAssertTrue((crisp.value as? String ?? "").contains("not labeled"), "it says it isn't labeled")
        XCTAssertFalse(dish("Key Lime Cheesecake").exists, "a dessert labeled with dairy is hidden")
    }

    /// A11: when the menu can't be refreshed, the copy saved on the phone is shown. It says so once that copy is more
    /// than two hours old (Dining doesn't change a menu after posting it, so a newer copy needs no note). The app only
    /// fetches a saved week again after 12 hours, or when you pull down.
    func testSavedMenuSaysItCouldntBeUpdated() {
        let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH \"Couldn't update the menu\"")).firstMatch

        // First, a normal launch saves the menu on the phone.
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10), "menu loaded")
        XCTAssertFalse(note.exists, "no note while it's fresh")
        app.terminate()

        // Refreshing fails a minute later: the saved menu shows, with no note.
        app.launchArguments = ["-onboarded", "<true/>", "-menuRefreshFails", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10), "the saved menu is shown")
        sleep(2)
        XCTAssertFalse(note.exists, "no note: the saved copy is minutes old")
        app.terminate()

        // Three hours old: still used as it is, so no fetch and no note. Pulling down tries, fails, and says so.
        app.launchArguments = ["-onboarded", "<true/>", "-menuRefreshFails", "-menuSavedHoursAgo", "3", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10), "the saved menu is shown")
        sleep(2)
        XCTAssertFalse(note.exists, "a 3-hour-old copy isn't fetched again on its own")
        // From the top of the list (the desserts' heading), well past where a refresh starts, on any size of iPhone.
        let top = app.staticTexts["Desserts"].firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        top.press(forDuration: 0.05, thenDragTo: top.withOffset(CGVector(dx: 0, dy: 420)), withVelocity: .slow, thenHoldForDuration: 0.5)
        snap("pulled-down")
        XCTAssertTrue(note.waitForExistence(timeout: 8), "pulling down fails, and the note says so")
        app.terminate()

        // Thirteen hours old: the app fetches on its own, fails, and the note shows.
        app.launchArguments = ["-onboarded", "<true/>", "-menuRefreshFails", "-menuSavedHoursAgo", "13", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10), "the saved menu is shown")
        XCTAssertTrue(note.waitForExistence(timeout: 5), "and says it couldn't be updated")
        snap("saved-menu-note")
    }

    /// Following a dish from its page: the bell answers, and the menu then says the food is on.
    func testAFoodYouFollowIsCalledOut() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["yourFoods"].exists, "nothing followed yet")
        dish("Chicken Parmesan").tap()
        let follow = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Alert me when'")).firstMatch
        XCTAssertTrue(follow.waitForExistence(timeout: 5))
        follow.switches.firstMatch.exists ? follow.switches.firstMatch.tap() : follow.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.buttons["Allow"].waitForExistence(timeout: 3) { springboard.buttons["Allow"].tap() }
        sleep(1)
        snap("followed")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let line = app.descendants(matching: .any)["yourFoods"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "the menu calls out a food you follow")
        XCTAssertEqual(line.label, "Chicken Parmesan at Ma Thayer's")
        snap("your-foods")
    }

    /// Holding a dish card lifts that card alone (not the station's whole row) with "Alert me when … is served".
    func testHoldingACardOffersItsAlert() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10))
        dish("Chicken Parmesan").press(forDuration: 1.2)
        let alert = app.buttons["Alert me when Chicken Parmesan is served"]
        XCTAssertTrue(alert.waitForExistence(timeout: 3), "holding a card offers its alert")
        sleep(1)
        if let dir = ProcessInfo.processInfo.environment["SHOTS"] {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("r-held-card.png"))
        }
        alert.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        if springboard.buttons["Allow"].waitForExistence(timeout: 3) { springboard.buttons["Allow"].tap() }
        XCTAssertTrue(app.descendants(matching: .any)["yourFoods"].waitForExistence(timeout: 5), "and following it from there works")
        // A dessert tile too.
        let cookie = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Vegan Oatmeal Craisin Cookie'")).firstMatch
        XCTAssertTrue(cookie.waitForExistence(timeout: 3))
        cookie.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Alert me when Vegan Oatmeal Craisin Cookie is served"].waitForExistence(timeout: 3))
        sleep(1)
        if let dir = ProcessInfo.processInfo.environment["SHOTS"] {
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("r-held-dessert.png"))
        }
    }
}
