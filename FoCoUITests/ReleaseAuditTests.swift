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

    /// A11: when the menu can't be refreshed, the copy saved on the phone is shown with a note saying so.
    func testSavedMenuSaysItCouldntBeUpdated() {
        // First, a normal launch saves the menu on the phone.
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10), "menu loaded")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH \"Couldn't update the menu\"")).firstMatch.exists,
                       "no note while it's fresh")
        app.terminate()

        // Then refreshing fails: the saved menu shows, with the note.
        app.launchArguments = ["-onboarded", "<true/>", "-menuRefreshFails", "-meal", "dinner"]
        app.launch()
        tab("Menu")
        XCTAssertTrue(dish("Chicken Parmesan").waitForExistence(timeout: 10), "the saved menu is shown")
        let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH \"Couldn't update the menu\"")).firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 5), "and says it's the saved copy")
        snap("saved-menu-note")
    }
}
