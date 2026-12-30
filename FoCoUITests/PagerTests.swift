import XCTest

/// Swiping sideways between tabs, like Instagram's: it follows the bar's order, stops at both ends, and a screen
/// pushed on top of a tab swipes back instead of changing tabs. Works signed out (Menu and Me don't need an account).
final class PagerTests: XCTestCase {
    private var app: XCUIApplication!
    private var shot = 0

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES", "-meal", "dinner"]
        app.launch()
    }

    func testSwipeBetweenTabs() {
        XCTAssertTrue(app.buttons["tab.Menu"].waitForExistence(timeout: 5))
        XCTAssertTrue(selected("Menu"), "signed out, it opens on the menu")
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 3))
        snap("menu")
        swipe(left: true)   // the last page (Dart, then Dine): nowhere further to go
        XCTAssertTrue(waitSelected("Menu"))
        swipe(left: false)
        XCTAssertTrue(waitSelected("Foco"))
        snap("together")
        swipe(left: false)  // the first page
        XCTAssertTrue(waitSelected("Foco"))

        swipe(left: true)
        XCTAssertTrue(waitSelected("Menu"))

        // The dessert cards slide on their own instead of changing tabs.
        let desserts = app.buttons.matching(NSPredicate(format: "label CONTAINS 'calories'"))
        if let card = desserts.allElementsBoundByIndex.first(where: { self.onScreen($0) && $0.frame.width < 250 }) {
            card.swipeLeft()
            sleep(1)
            XCTAssertTrue(selected("Menu"), "swiping the dessert cards doesn't change tabs")
            snap("desserts-slid")
        }

        // Tapping the status bar still scrolls the page on screen back to the top.
        let today = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Today'")).firstMatch
        XCTAssertTrue(today.isHittable)
        app.swipeUp(); app.swipeUp(); sleep(1)
        XCTAssertFalse(today.exists && today.isHittable, "scrolled down")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0)).withOffset(CGVector(dx: 0, dy: 12)).tap()
        sleep(2)
        snap("status-bar-tap")
        XCTAssertTrue(today.waitForExistence(timeout: 2) && today.isHittable, "back at the top")

        // Your page opens from your photo at the top; tapping the tab goes back to the menu itself.
        app.openMe()
        snap("me")
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(waitSelected("Menu"))
        XCTAssertTrue(app.buttons["openSearch"].waitForExistence(timeout: 3), "back on the menu")
        sleep(2)   // the menu's stack starting over, before tapping into it

        // On a dish (pushed on top of Menu), a sideways swipe isn't a tab change.
        let dish = onScreenDish(2)
        XCTAssertTrue(dish.waitForExistence(timeout: 10), "menu loaded")
        dish.tap()
        let back = app.navigationBars.buttons.element(boundBy: 0)
        XCTAssertTrue(back.waitForExistence(timeout: 3))
        sleep(1)
        snap("dish")
        // Menu is the last page now (Dart, then Dine): swiping right on the dish goes back, not to Foco.
        swipe(left: false, y: 0.5)
        sleep(1)
        XCTAssertTrue(selected("Menu"), "a pushed screen doesn't swipe to the next tab")
        XCTAssertTrue(app.buttons["openSearch"].waitForExistence(timeout: 3), "it went back to the menu instead")
        sleep(1)
        swipe(left: false)
        XCTAssertTrue(waitSelected("Foco"), "back on Menu's first screen, swiping works again")
    }

    /// On a screen pushed on top of a tab, swiping right goes back, from the screen's edge or (iOS 26) anywhere on it.
    func testSwipeBackFromAPushedScreen() {
        XCTAssertTrue(app.buttons["tab.Menu"].waitForExistence(timeout: 5))
        app.buttons["tab.Menu"].tap()
        for (i, fromEdge) in [true, false].enumerated() {
            let dish = onScreenDish(2 + i)
            XCTAssertTrue(dish.waitForExistence(timeout: 10), "menu loaded")
            dish.tap()
            XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 3), "the dish opened")
            sleep(1)
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: fromEdge ? 0 : 0.2, dy: 0.5))
            start.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
            sleep(1)
            snap(fromEdge ? "back-from-edge" : "back-from-middle")
            XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 3), fromEdge ? "edge swipe went back" : "swipe went back")
            XCTAssertTrue(selected("Menu"))
        }
    }

    /// Pages still move up for the keyboard: the button under the NetID field stays reachable.
    func testKeyboardKeepsTheSignInButtonReachable() {
        app.buttons["tab.Foco"].tap()   // signed out, the app opens on the menu
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("keyboard.\(Int.random(in: 1000...99999))")
        sleep(1)
        snap("keyboard")
        app.buttons["Email me a code"].tap()
        XCTAssertTrue(app.textFields["6-digit code"].waitForExistence(timeout: 5))
    }

    /// Sideways swipes on the menu's rows of cards slide the cards, not the tabs; and a dish row on a station's page
    /// slides nothing open (no swipe for alerts).
    func testSidewaysSwipesOnTheMenu() {
        signUp()
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(waitSelected("Menu"))
        // A row of dish cards slides on its own instead of changing tabs.
        let dishes = app.buttons.matching(NSPredicate(format: "label CONTAINS 'calories'"))
        XCTAssertTrue(dishes.firstMatch.waitForExistence(timeout: 10))
        let midScreen = { (e: XCUIElement) in self.onScreen(e) && e.frame.midY > self.app.frame.height * 0.3 && e.frame.midY < self.app.frame.height * 0.75 }
        for _ in 0..<3 where !dishes.allElementsBoundByIndex.contains(where: midScreen) { app.swipeUp(); sleep(1) }
        guard let card = dishes.allElementsBoundByIndex.first(where: midScreen) else { return XCTFail("no dish card on screen") }
        let row = card.frame.midY / app.frame.height
        swipe(left: true, y: row)
        snap("dish-row-slid")
        XCTAssertTrue(selected("Menu"), "the cards slid; the tab stayed")

        // A station's full list (See all, at the end of its row): rows there slide open for an alert.
        let seeAll = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'See all of'")).firstMatch
        let inView = { seeAll.exists && seeAll.frame.midY > self.app.frame.height * 0.25 && seeAll.frame.midY < self.app.frame.height * 0.75 }
        // Which stations have more than their row shows depends on the day's menu: look through this meal, then others.
        for meal in ["", "Lunch", "Breakfast", "Dinner"] where !inView() {
            if !meal.isEmpty {
                for _ in 0..<10 where !app.buttons["openSearch"].exists { app.swipeDown() }
                app.buttons[meal].tap(); sleep(3)
            }
            for _ in 0..<12 where !inView() { app.swipeUp(); sleep(1) }
        }
        XCTAssertTrue(seeAll.exists, "a station with more dishes than its row shows")
        let seeAllRow = seeAll.frame.midY / app.frame.height
        // Slide the row at an easy pace, and let it stop: a tap on a row that's still coasting only stops it.
        for _ in 0..<5 where !onScreen(seeAll) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: seeAllRow))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: seeAllRow)))
            sleep(2)
        }
        XCTAssertTrue(selected("Menu"))
        snap("see-all-card")
        let station = String(seeAll.label.dropFirst("See all of ".count))
        seeAll.tap()
        XCTAssertTrue(app.navigationBars[station].waitForExistence(timeout: 5), "See all opens \(station)'s list")
        sleep(1)
        // Every dish reads "<name>, <station> station, …" (not every one lists calories).
        let rows = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", " station"))
        let row2 = rows.allElementsBoundByIndex.first { $0.isHittable && $0.frame.width > 300 }
        XCTAssertNotNil(row2, "the station's dishes as a list")
        guard let dish = row2 else { return }
        // No swipe for alerts (TestFlight feedback: unclear); swiping right on a pushed page just goes back.
        dish.swipeRight()
        sleep(1)
        XCTAssertFalse(app.buttons["Alert me"].exists, "no alert buttons slide out")
        XCTAssertFalse(app.buttons["Stop alerts"].exists)
        snap("dish-row-swiped")
        if app.navigationBars[station].exists { app.navigationBars.buttons.element(boundBy: 0).tap() }
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 3), "back on the menu")
        sleep(1)

        // Just under the buttons at the top, where nothing slides on its own, a sideways swipe changes tabs.
        let search = app.buttons["openSearch"]
        for _ in 0..<8 where !search.exists { app.swipeDown() }
        sleep(1)
        let top = (search.frame.maxY + 8) / app.frame.height
        swipe(left: false, y: top)
        snap("after-top-swipe-left")
        XCTAssertTrue(waitSelected("Foco"), "swiping across the top of the menu changes tabs")
    }

    private func signUp() {
        app.terminate()
        app.launch()
        app.buttons["tab.Foco"].tap()   // signed out, the app opens on the menu
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText("pager.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Pager Test\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Agree and join"].tap()
        // Signing up ends on adding friends (it can wait).
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8), "signing up ends on adding friends")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.Foco"].waitForExistence(timeout: 8))
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "Allow While Using App"] where springboard.buttons[label].waitForExistence(timeout: 2) {
            springboard.buttons[label].tap()
        }
        sleep(3)
    }

    /// A full swipe across the page. By default across the top, under the title: clear of rows that slide sideways
    /// (the dessert cards, day chips).
    /// Across the top bar by default (your photo, the name, friends), which doesn't slide on its own: the days just
    /// under it scroll sideways, as the dessert cards do.
    private func swipe(left: Bool, y: Double = 0.105) {
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.85 : 0.15, dy: y))
        let end = app.coordinate(withNormalizedOffset: CGVector(dx: left ? 0.15 : 0.85, dy: y))
        start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        sleep(1)
    }

    /// Tapping the tab you're on goes back to its first screen, like the system's tab bar.
    func testTappingTheCurrentTabGoesBackToItsFirstScreen() {
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 5))
        let dish = onScreenDish(1)
        XCTAssertTrue(dish.waitForExistence(timeout: 10), "menu loaded")
        dish.tap()
        XCTAssertTrue(app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 3), "a dish opened")
        snap("dish-open")
        app.buttons["tab.Menu"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 3), "back on the menu")
        XCTAssertTrue(app.buttons["openSearch"].waitForExistence(timeout: 3), "at its top")
        snap("menu-again")
    }

    /// Pressing on the bottom bar and sliding sideways, like Instagram's: letting go opens the tab under the finger.
    func testSlideAlongTheTabBar() {
        let menu = app.buttons["tab.Menu"], together = app.buttons["tab.Foco"]
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertTrue(selected("Menu"))

        menu.press(forDuration: 0.15, thenDragTo: together, withVelocity: .slow, thenHoldForDuration: 0.3)
        XCTAssertTrue(waitSelected("Foco"), "slid across to Foco")
        snap("slid-to-foco")

        together.press(forDuration: 0.15, thenDragTo: menu, withVelocity: .slow, thenHoldForDuration: 0.3)
        snap("slid-back")
        XCTAssertTrue(waitSelected("Menu"), "slid back across to Menu")

        // Sliding past the end of the bar still lands on the last tab (Menu, after Foco).
        let pastTheEnd = menu.coordinate(withNormalizedOffset: CGVector(dx: 2.5, dy: 0.5))
        together.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.15, thenDragTo: pastTheEnd)
        XCTAssertTrue(waitSelected("Menu"))
        together.tap()
        XCTAssertTrue(waitSelected("Foco"))

        // A plain tap still works.
        menu.tap()
        XCTAssertTrue(waitSelected("Menu"))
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

    private func selected(_ tab: String) -> Bool { app.buttons["tab.\(tab)"].isSelected }

    private func waitSelected(_ tab: String) -> Bool {
        let predicate = NSPredicate(format: "isSelected == true")
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: app.buttons["tab.\(tab)"])
        return XCTWaiter().wait(for: [expectation], timeout: 3) == .completed
    }

    private func snap(_ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        shot += 1
        let file = String(format: "pager-%02d-%@.png", shot, name)
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(file))
    }
}
