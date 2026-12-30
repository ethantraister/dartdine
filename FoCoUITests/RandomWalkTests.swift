import XCTest

/// Wanders the app for a while with quick, random, repeatable actions: tabs, swipes, meals and days, dishes, search with
/// odd text, Me and its pages, friends, food alerts, heading over, pull to refresh, leaving and coming back. The app
/// has to keep running throughout. Each run logs its seed and every step (walk-<seed>.log in the screenshots folder),
/// and the same seed replays the same walk.
///
/// TEST_RUNNER_WALK_SEED picks the seed (otherwise it's random and logged); TEST_RUNNER_WALK_MINUTES how long (default 1).
final class RandomWalkTests: XCTestCase {
    private var app: XCUIApplication!
    private var rng = SplitMix64(seed: 0)
    private var log: [String] = []
    private var seed: UInt64 = 0

    override func setUpWithError() throws {
        continueAfterFailure = false
        let env = ProcessInfo.processInfo.environment
        seed = env["WALK_SEED"].flatMap(UInt64.init) ?? UInt64.random(in: 1...999_999)
        rng = SplitMix64(seed: seed)
        app = XCUIApplication()
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner"]
        app.launch()
    }

    override func tearDown() {
        let dir = ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory()
        let text = (["seed \(seed)"] + log).joined(separator: "\n")
        try? text.write(toFile: dir + "/walk-\(seed).log", atomically: true, encoding: .utf8)
        super.tearDown()
    }

    func testRandomWalk() {
        let minutes = ProcessInfo.processInfo.environment["WALK_MINUTES"].flatMap(Double.init) ?? 1
        print("Random walk: seed \(seed), \(minutes) min")
        signUp()
        let end = Date.now.addingTimeInterval(minutes * 60)
        var step = 0
        while Date.now < end {
            step += 1
            let action = Self.actions[pick(Self.actions.count)]
            log.append("\(step) \(action)")
            perform(action)
            // Coming back from the Home Screen takes a moment; an app that crashed never gets back to the foreground.
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 5), "seed \(seed): the app stopped after step \(step) (\(action)), state \(app.state.rawValue)")
            if step % 25 == 0 { recover(); XCTAssertTrue(app.buttons["tab.Foco"].waitForExistence(timeout: 8), "seed \(seed): the bar is back after step \(step)") }
        }
        log.append("done: \(step) steps")
        print("Random walk: seed \(seed), \(step) steps, app still running")
    }

    // MARK: Actions

    private static let actions = [
        "tabFoco", "tabMenu", "tabMenu", "flick", "flick", "meal", "meal", "day", "dish", "dish", "search", "me", "mePage",
        "friends", "alerts", "diet", "refresh", "scroll", "heading", "doubleTap", "away", "stations", "bell",
    ]

    /// Odd things people type or paste: emoji, right-to-left, quotes and wildcards, a very long line, real foods.
    private static let texts = [
        "steak", "chicken", "pad thai", "🍕🍣", "مرحبا", "שלום", "%_'\"\\", "a", "  ", String(repeating: "pancakes ", count: 30),
        "Ma Thayer's", "ÉCLAIR", "<script>", "drop table", "🥗 salad",
    ]

    private func perform(_ action: String) {
        switch action {
        case "tabFoco": tapIfThere(app.buttons["tab.Foco"])
        case "tabMenu": tapIfThere(app.buttons["tab.Menu"])
        case "flick": flick(left: pick(2) == 0, y: [0.105, 0.3, 0.5, 0.7][pick(4)])
        case "meal":
            let meal = ["Breakfast", "Lunch", "Dinner", "Late Night"][pick(4)]
            tapIfThere(app.buttons[meal].firstMatch)
        case "day":
            let days = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Today' OR label CONTAINS 'January' OR label CONTAINS 'December'"))
            let visible = days.allElementsBoundByIndex.filter { $0.isHittable }
            if !visible.isEmpty { visible[pick(visible.count)].tap() }
        case "dish":
            let dishes = app.buttons.matching(NSPredicate(format: "label CONTAINS ' station'")).allElementsBoundByIndex.filter(onScreen)
            guard !dishes.isEmpty else { return }
            // A card can slide under the bar between finding it and tapping it.
            let dish = dishes[pick(dishes.count)]
            guard dish.isHittable else { log.append("   (card not tappable; skipped)"); return }
            dish.tap()
            usleep(400_000)
            if pick(3) == 0 { app.swipeUp() }
            back()
        case "search":
            app.buttons["tab.Menu"].tap()
            let field = app.openMenuSearch()
            guard field.exists else { return }
            field.tap()
            field.typeText(Self.texts[pick(Self.texts.count)])
            usleep(500_000)
            if pick(2) == 0 { app.swipeUp() }
            tapIfThere(app.buttons["Cancel"].firstMatch)
        case "me":
            guard openMe() else { return }
            back()
        case "mePage":
            guard openMe() else { return }
            let row = ["My diet", "Notifications", "Settings", "Friends"][pick(4)]
            tapIfThere(app.buttons[row].firstMatch)
            usleep(600_000)
            back()
            back()
        case "friends":
            tapIfThere(app.buttons.matching(identifier: "openFriends").allElementsBoundByIndex.first { $0.isHittable })
            let field = app.textFields["friendSearch"]
            if field.waitForExistence(timeout: 3) {
                field.tap()
                field.typeText(Self.texts[pick(Self.texts.count)])
                usleep(600_000)
            }
            tapIfThere(app.buttons["Done"].firstMatch)
        case "alerts":
            app.buttons["tab.Menu"].tap()
            for _ in 0..<4 where !app.buttons["Food alerts"].isHittable { app.swipeDown() }
            tapIfThere(app.buttons["Food alerts"])
            let field = app.textFields.firstMatch
            if field.waitForExistence(timeout: 3), pick(2) == 0 {
                field.tap()
                field.typeText(Self.texts[pick(Self.texts.count)] + "\n")
                usleep(400_000)
            }
            let chips = app.buttons.matching(NSPredicate(format: "label ENDSWITH ', following'")).allElementsBoundByIndex.filter { $0.isHittable }
            if !chips.isEmpty, pick(2) == 0 { chips[pick(chips.count)].tap() }
            back()
        case "diet": tapIfThere(app.buttons["dietRow"])
        case "stations":
            guard openMe() else { return }
            tapIfThere(app.buttons["Stations"])
            let handles = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reorder '")).allElementsBoundByIndex.filter { $0.isHittable }
            if handles.count > 1 {
                let from = handles[pick(handles.count)], to = handles[pick(handles.count)]
                from.press(forDuration: 0.5, thenDragTo: to, withVelocity: .fast, thenHoldForDuration: 0.2)
            }
            if pick(4) == 0 { tapIfThere(app.buttons["Use Dining's order"]) }
            back()
            back()
        case "bell":
            tapIfThere(app.buttons.matching(identifier: "openFriends").allElementsBoundByIndex.first { $0.isHittable })
            let bells = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'bell.'")).allElementsBoundByIndex.filter { $0.isHittable }
            if !bells.isEmpty { bells[pick(bells.count)].tap() }
            if !bells.isEmpty, pick(2) == 0 { bells[pick(bells.count)].tap() }   // and again, quickly
            tapIfThere(app.buttons["Done"].firstMatch)
        case "refresh": app.swipeDown(velocity: .fast)
        case "scroll": if pick(2) == 0 { app.swipeUp(velocity: .fast) } else { app.swipeDown() }
        case "heading":
            app.buttons["tab.Foco"].tap()
            let go = app.buttons.matching(NSPredicate(format: "label IN {'I\\'m heading over', 'Change time'}")).firstMatch
            guard go.waitForExistence(timeout: 2), go.isHittable else { return }
            go.tap()
            guard app.navigationBars["Heading over"].waitForExistence(timeout: 3) else { return }
            let chips = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'min' OR label ENDSWITH 'hour' OR label ENDSWITH 'PM' OR label ENDSWITH 'AM'"))
                .allElementsBoundByIndex.filter { $0.isHittable }
            if !chips.isEmpty { chips[pick(chips.count)].tap() }
            tapIfThere(app.buttons[pick(3) == 0 ? "Post" : "Cancel"])
            dismissAlerts()
        case "doubleTap":
            let tab = app.buttons[pick(2) == 0 ? "tab.Foco" : "tab.Menu"]
            if tab.exists { tab.tap(); tab.tap() }
        case "away":
            XCUIDevice.shared.press(.home)
            usleep(800_000)
            app.activate()
            _ = app.wait(for: .runningForeground, timeout: 5)
            sleep(2)   // iOS drops taps until its open animation ends
        default: break
        }
    }

    // MARK: Helpers

    /// Me, from your photo at the top of either page, if it's there: an open search takes the top bar's place on Dine.
    private func openMe() -> Bool {
        closeSearch()
        let me = app.buttons.matching(identifier: "openMe").allElementsBoundByIndex.first { $0.exists && $0.isHittable }
        guard let me else { log.append("   (no Me button on screen; skipped)"); return false }
        me.tap()
        return app.descendants(matching: .any)["page.Me"].firstMatch.waitForExistence(timeout: 5)
    }

    /// Clears and closes Dine's search, if it's open.
    private func closeSearch() {
        guard app.textFields["menuSearch"].exists else { return }
        tapIfThere(app.buttons["Clear search"])
        tapIfThere(app.buttons["Cancel"].firstMatch)
    }

    private func pick(_ n: Int) -> Int { Int(rng.next() % UInt64(n)) }

    private func tapIfThere(_ element: XCUIElement?) {
        guard let element, element.exists, element.isHittable else { return }
        element.tap()
    }

    /// Wholly in view, between the top bar and the bottom bar.
    private func onScreen(_ e: XCUIElement) -> Bool {
        let f = e.frame
        return f.width > 0 && f.minX >= 0 && f.maxX <= app.frame.maxX && f.minY >= 120 && f.maxY <= app.frame.maxY - 110
    }

    private func flick(left: Bool, y: Double) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.85 : 0.15, dy: y))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.15 : 0.85, dy: y))
        start.press(forDuration: 0.01, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Back out of a pushed page or a sheet, whichever is showing.
    private func back() {
        dismissAlerts()
        let bar = app.navigationBars.firstMatch
        if bar.exists, bar.buttons.firstMatch.exists, bar.buttons.firstMatch.isHittable,
           !["Done", "Cancel"].contains(bar.buttons.firstMatch.label) {
            bar.buttons.firstMatch.tap()
        } else {
            for label in ["Done", "Cancel"] where app.buttons[label].firstMatch.exists && app.buttons[label].firstMatch.isHittable {
                app.buttons[label].firstMatch.tap()
                return
            }
        }
    }

    private func dismissAlerts() {
        let alert = app.alerts.firstMatch
        if alert.exists { alert.buttons.firstMatch.tap() }
    }

    /// Back to a tab's first screen with nothing on top, whatever the walk left open.
    private func recover() {
        for _ in 0..<4 {
            dismissAlerts()
            if app.keyboards.count > 0 { tapIfThere(app.buttons["Cancel"].firstMatch) }
            if app.buttons["tab.Foco"].exists && app.buttons["tab.Foco"].isHittable { break }
            back()
            if !app.buttons["tab.Foco"].isHittable { app.swipeDown(velocity: .fast) }
        }
        tapIfThere(app.buttons["tab.Menu"])
        tapIfThere(app.buttons["tab.Menu"])
        closeSearch()
    }

    private func signUp() {
        app.buttons["tab.Foco"].tap()
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        // A new account each run (the seed only steers the walk): an account that has a profile skips setting one up.
        email.typeText("walk.\(seed).\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Walk Test\n")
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

/// A small seeded random number generator, so a walk can be replayed from its seed.
struct SplitMix64 {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
