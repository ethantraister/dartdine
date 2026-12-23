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

    /// Across a filled button, how far the middle of its white text and icon (from the leftmost white to the
    /// rightmost) is from the button's center, in points (positive: right of center). Only the straight middle of the
    /// capsule counts, not its round ends.
    private func whiteInkOffset(_ element: XCUIElement) -> CGFloat {
        guard let cg = element.screenshot().image.cgImage else { return .infinity }
        let w = cg.width, h = cg.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        let context = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var left = w, right = -1
        for y in h / 4..<h * 3 / 4 {
            for x in h / 2..<(w - h / 2) {
                let i = (y * w + x) * 4
                if pixels[i] > 200 && pixels[i + 1] > 200 && pixels[i + 2] > 200 { left = min(left, x); right = max(right, x) }
            }
        }
        guard right >= left else { return .infinity }
        return CGFloat(Double(left + right) / 2 - Double(w) / 2) * element.frame.width / CGFloat(w)
    }

    /// The first photo in the system photo picker. (iOS 26 puts a one-time note about private access above them.)
    private func pickFirstPhoto() {
        let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'")).firstMatch
        if photo.waitForExistence(timeout: 3) {
            photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.43)).tap()
        }
    }

    /// The test server drops every connection for this long, like losing signal.
    private func goOffline(seconds: Int) {
        let done = expectation(description: "test server offline")
        var request = URLRequest(url: URL(string: "http://localhost:54321/dev/offline?seconds=\(seconds)")!)
        request.httpMethod = "POST"
        URLSession.shared.dataTask(with: request) { _, _, _ in done.fulfill() }.resume()
        wait(for: [done], timeout: 5)
    }

    /// The middle of your photo at the top of Me (inside the circle), as 70 × 70 RGBA pixels.
    private func photoOnMe() -> [UInt8] {
        let top = app.buttons["myProfile"].frame
        let shot = app.screenshot().image
        let scale = shot.scale
        let box = CGRect(x: (top.midX - 35) * scale, y: (top.minY + 62 - 35) * scale, width: 70 * scale, height: 70 * scale)
        var pixels = [UInt8](repeating: 0, count: 70 * 70 * 4)
        guard let cropped = shot.cgImage?.cropping(to: box) else { return pixels }
        let context = CGContext(data: &pixels, width: 70, height: 70, bitsPerComponent: 8, bytesPerRow: 70 * 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: 70, height: 70))
        return pixels
    }

    /// How different two of those are: the average difference per color, 0 (the same) to 255.
    private func difference(_ a: [UInt8], _ b: [UInt8]) -> Double {
        zip(a, b).enumerated().reduce(0.0) { $1.offset % 4 == 3 ? $0 : $0 + abs(Double($1.element.0) - Double($1.element.1)) } / Double(a.count / 4 * 3)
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

    /// "Add friend is off centered": its icon was green on the green button, so the words sat right of center.
    func testAddFriendButtonIsCentered() {
        signUp()
        let search = app.textFields["friendSearch"]
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("Theo")
        let theo = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Theo'")).firstMatch
        XCTAssertTrue(theo.waitForExistence(timeout: 5), "find Theo by name")
        theo.tap()
        let add = app.buttons["Add friend"]
        XCTAssertTrue(add.waitForExistence(timeout: 5), "Theo's page has Add friend")
        sleep(1)
        snap("add-friend")
        let offset = whiteInkOffset(add)
        print("FEEDBACK addFriend ink offset=\(offset)")
        XCTAssertLessThan(abs(offset), 3, "the icon and words are centered in the button")
    }

    /// From the screenshot sent with "only increments of five": the picker said 10:45 AM and the line under it
    /// "Around 12:45 PM." on a phone set to Argentina's time.
    func testGoingSoonTimeMatchesThePicker() {
        app.launchEnvironment["TZ"] = "America/Argentina/Rio_Gallegos"
        signUp()
        finishSignUp()
        let going = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Going soon'")).firstMatch
        XCTAssertTrue(going.waitForExistence(timeout: 5))
        going.tap()
        app.buttons["Custom"].tap()
        sleep(1)
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        snap("custom-time")
        let footer = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Around' OR label BEGINSWITH 'Foco is closed at'")).firstMatch
        XCTAssertTrue(footer.exists)
        let shown = picker.buttons.firstMatch.value as? String ?? ""
        print("FEEDBACK picker=\(shown) footer=\(footer.label)")
        XCTAssertFalse(shown.isEmpty)
        XCTAssertTrue(footer.label.contains(shown), "the line under the picker says the picked time (\(shown)): \(footer.label)")
    }

    /// The minutes on a time picker's wheel, after spinning it a little.
    private func spunMinute() -> Int {
        let minutes = app.pickerWheels.element(boundBy: 1)
        XCTAssertTrue(minutes.waitForExistence(timeout: 3))
        minutes.swipeUp()
        sleep(1)
        print("FEEDBACK minute wheel=\(minutes.value ?? "nil")")
        return Int((minutes.value as? String ?? "").prefix { $0.isNumber }) ?? -1
    }

    /// "Have this be only increments of five for the minutes": Going soon's Custom time, and Plan a meal's time.
    func testTimesStepByFiveMinutes() {
        signUp()
        finishSignUp()
        let going = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Going soon'")).firstMatch
        XCTAssertTrue(going.waitForExistence(timeout: 5))
        going.tap()
        app.buttons["Custom"].tap()
        sleep(1)
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 3))
        let shown = picker.buttons.firstMatch.value as? String ?? ""
        let shownMinute = Int(shown.split(separator: ":").last?.prefix { $0.isNumber } ?? "") ?? -1
        XCTAssertEqual(shownMinute % 5, 0, "it starts on a five-minute mark: \(shown)")
        picker.buttons.firstMatch.tap()
        sleep(1)
        let minute = spunMinute()
        snap("going-soon-wheel")
        XCTAssertEqual(minute % 5, 0, "Going soon's minutes step by five")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()   // closes the wheel
        sleep(1)
        app.buttons["Cancel"].tap()
        sleep(1)

        let plan = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Plan a meal'")).firstMatch
        plan.tap()
        let planPicker = app.datePickers.firstMatch
        XCTAssertTrue(planPicker.waitForExistence(timeout: 3))
        planPicker.buttons.firstMatch.tap()
        sleep(1)
        let planMinute = spunMinute()
        snap("plan-a-meal-wheel")
        XCTAssertEqual(planMinute % 5, 0, "Plan a meal's minutes step by five")
    }

    /// "Button should be bigger to match modern style": Try again when the menu can't load (it was 28 points tall).
    func testTryAgainButtonIsFullSize() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-menuOffline", "YES"]
        app.launch()
        let retry = app.buttons["Try again"]
        XCTAssertTrue(retry.waitForExistence(timeout: 10), "can't load the menu")
        sleep(1)
        snap("try-again")
        print("FEEDBACK tryAgain=\(retry.frame)")
        XCTAssertGreaterThanOrEqual(retry.frame.height, 44, "at least the usual 44-point button")
    }

    /// "The pfp takes time to load sometimes when I go to my profile page": Me showed your initials for a second or
    /// two first. Your photo should be there the moment Me opens: right after you change it, and after a relaunch even
    /// with no connection (the server asks phones to check before reusing a photo, which took the second or two).
    func testYourPhotoShowsAtOnce() {
        signUp()
        finishSignUp()
        tab("Me")
        XCTAssertTrue(app.buttons["myProfile"].waitForExistence(timeout: 5))
        let initials = photoOnMe()
        app.buttons["myProfile"].tap()
        XCTAssertTrue(app.buttons["Add photo"].waitForExistence(timeout: 3))
        app.buttons["Add photo"].tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout: 3))
        app.buttons["Choose photo"].tap()
        sleep(3)
        pickFirstPhoto()
        XCTAssertTrue(app.staticTexts["Move and Scale"].waitForExistence(timeout: 8))
        app.buttons["Choose"].tap()
        XCTAssertTrue(app.buttons["Edit photo"].waitForExistence(timeout: 3))
        app.navigationBars.buttons["Save"].tap()
        let sheet = app.navigationBars["Edit profile"]
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: sheet)
        waitForExpectations(timeout: 10)
        usleep(600_000)   // the sheet slides away
        let justSaved = photoOnMe()
        snap("me-just-saved")
        sleep(3)
        let photo = photoOnMe()
        snap("me-photo")
        print("FEEDBACK photo vs initials=\(difference(photo, initials)) justSaved vs photo=\(difference(justSaved, photo))")
        XCTAssertGreaterThan(difference(photo, initials), 30, "the photo replaced the initials")
        XCTAssertLessThan(difference(justSaved, photo), 8, "the new photo shows as soon as it's saved")

        // Opened again with no connection.
        goOffline(seconds: 25)
        app.terminate()
        app.launchArguments = ["-onboarded", "<true/>", "-useLocalServer", "YES"]   // same phone and session, no reset
        app.launch()
        tab("Me")
        XCTAssertTrue(app.buttons["myProfile"].waitForExistence(timeout: 5))
        usleep(600_000)   // the page slides in
        let relaunched = photoOnMe()
        snap("me-relaunched-offline")
        print("FEEDBACK relaunched vs photo=\(difference(relaunched, photo))")
        XCTAssertLessThan(difference(relaunched, photo), 8, "your photo, not your initials, when Me opens")
        sleep(20)   // the connection comes back before the next test
    }

    /// "The diet options button looks a little ugly and out of place": the floating chip under the meal picker is a
    /// quiet line now, lined up with the picker, that still shows everything with one tap.
    func testDietLineUnderTheMealPicker() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner"]
        app.launch()
        tab("Me")
        app.buttons["My diet"].tap()
        XCTAssertTrue(app.navigationBars["My diet"].waitForExistence(timeout: 5))
        app.buttons["Vegetarian"].tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        tab("Menu")
        let line = app.buttons["Filtered for your diet: Vegetarian only"]
        XCTAssertTrue(line.waitForExistence(timeout: 5), "the menu says what it's hiding")
        sleep(2)
        snap("diet-line")
        let picker = app.segmentedControls.firstMatch
        XCTAssertEqual(line.frame.minX, picker.frame.minX, accuracy: 1, "lined up with the meal picker, not centered")
        XCTAssertLessThan(line.frame.minY - picker.frame.maxY, 14, "right under it")
        line.tap()
        let paused = app.buttons["Showing everything"]
        XCTAssertTrue(paused.waitForExistence(timeout: 3), "one tap shows everything")
        snap("diet-line-paused")
        paused.tap()
        XCTAssertTrue(line.waitForExistence(timeout: 3), "and another filters again")
    }
}
