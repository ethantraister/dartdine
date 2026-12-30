import XCTest

/// From the random walk (seed 777, step 164): close the heading-over sheet, leave the app straight away, come back,
/// and tap your photo. Me has to open, every time. (The walk's own failure there was a tap during iOS's open
/// animation, which iOS drops; a second tap opened Me.)
final class MeAfterAwayTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner"]
        app.launch()
    }

    func testMeOpensAfterLeavingMidSheet() {
        signUp()
        for round in 1...3 {
            app.buttons["tab.Foco"].tap()
            let go = app.buttons.matching(NSPredicate(format: "label IN {'I\\'m heading over', 'Change time'}")).firstMatch
            XCTAssertTrue(go.waitForExistence(timeout: 5), "round \(round): heading over")
            go.tap()
            XCTAssertTrue(app.navigationBars["Heading over"].waitForExistence(timeout: 3))
            app.buttons["Cancel"].tap()
            // Away while the sheet is still sliding down, and back.
            XCUIDevice.shared.press(.home)
            usleep(800_000)
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5))
            // iOS says the app is in front before its open animation ends, and a tap during that animation never
            // reaches the app (seen in screenshots: the Home Screen, the app still zooming up).
            sleep(2)
            let me = app.buttons.matching(identifier: "openMe").allElementsBoundByIndex.first { $0.isHittable }
            XCTAssertNotNil(me, "round \(round): your photo")
            me?.tap()
            let opened = app.descendants(matching: .any)["page.Me"].firstMatch.waitForExistence(timeout: 5)
            if !opened {
                // Does a second tap work, or is the button dead?
                let again = app.buttons.matching(identifier: "openMe").allElementsBoundByIndex.first { $0.isHittable }
                again?.tap()
                let second = app.descendants(matching: .any)["page.Me"].firstMatch.waitForExistence(timeout: 5)
                XCTFail("round \(round): Me didn't open on the first tap after coming back; a second tap \(second ? "opened it" : "didn't either")")
                return
            }
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
    }

    private func signUp() {
        app.buttons["tab.Foco"].tap()
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("away.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Away Test\n")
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
