import XCTest

/// The menu's meal picker, a Liquid Glass segmented control on iOS 26: sliding a finger along it changes the meal,
/// and its labels stay readable picked, not picked, and while the finger is down (the screen is recorded around this
/// test to check that), in light and dark mode.
final class MealPickerTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
        super.tearDown()
    }

    func testSlidingAlongTheMealPicker() {
        for dark in [false, true] {
            XCUIDevice.shared.appearance = dark ? .dark : .light
            app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-meal", "breakfast"]
            app.launch()
            app.buttons["tab.Menu"].tap()
            let meals = app.segmentedControls.firstMatch
            XCTAssertTrue(meals.waitForExistence(timeout: 5))
            print("MEAL-PICKER \(dark ? "dark" : "light") \(meals.frame)")
            // Under it, whether that meal is on: being served, later, over, or its hours.
            let status = app.descendants(matching: .any)["mealStatus"]
            XCTAssertTrue(status.waitForExistence(timeout: 3), "the menu says whether the meal is on")
            XCTAssertTrue(["Serving now", "Starts at", "Ended at", "–"].contains { status.label.contains($0) }, status.label)
            sleep(2)
            snap("\(dark ? "dark" : "light")-at-rest")
            // Slide from Breakfast to Late Night, holding at the end with the finger still down.
            let from = meals.buttons["Breakfast"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            let to = meals.buttons["Late Night"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.6, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 1.5)
            sleep(1)
            XCTAssertTrue(meals.buttons["Late Night"].isSelected, "sliding along the picker picks the meal under the finger")
            snap("\(dark ? "dark" : "light")-after-slide")
            app.terminate()
        }
    }

    /// With nothing posted for a meal (a break, a holiday), the menu says so and doesn't claim the meal is on: the
    /// hours behind "Serving now" are the regular term's.
    func testNoMealTimesWhenNothingIsPosted() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-sampleMenu", "-samplePostsNothing", "lunch", "-meal", "lunch"]
        app.launch()
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(app.staticTexts["No lunch posted"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["mealStatus"].exists, "no hours for a meal Dining hasn't posted")
        app.segmentedControls.firstMatch.buttons["Dinner"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["mealStatus"].waitForExistence(timeout: 5), "dinner is posted: its hours show")
        snap("nothing-posted-then-dinner")
    }

    private func snap(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("picker-\(name).png"))
    }
}
