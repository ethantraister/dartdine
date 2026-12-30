import XCTest

extension XCUIApplication {
    /// Me isn't a tab: it opens from your photo ("openMe") at the top of the Menu or Foco page.
    func openMe(file: StaticString = #filePath, line: UInt = #line) {
        if descendants(matching: .any)["page.Me"].firstMatch.exists && buttons["Settings"].exists { return }
        func onScreen() -> XCUIElement? {
            buttons.matching(identifier: "openMe").allElementsBoundByIndex.first { $0.exists && $0.isHittable }
        }
        var me = onScreen()
        // Scrolled down, the buttons at the top are off screen.
        for _ in 0..<6 where me == nil {
            swipeDown()
            me = onScreen()
        }
        if me == nil {
            // Signed out, Foco is the sign-in page, without the button; or Me is already open on this tab. The Menu
            // tab, tapped, is back at its first screen.
            buttons["tab.Menu"].tap()
            _ = buttons["openMe"].firstMatch.waitForExistence(timeout: 5)
            me = onScreen()
        }
        guard let me else { XCTFail("the Me button (your photo)", file: file, line: line); return }
        me.tap()
        XCTAssertTrue(descendants(matching: .any)["page.Me"].firstMatch.waitForExistence(timeout: 5), "Me opened", file: file, line: line)
    }
}

extension XCUIApplication {
    /// The menu's search field opens from the magnifying glass at the top of Dine.
    func openMenuSearch() -> XCUIElement {
        let field = textFields["menuSearch"]
        if field.exists { return field }
        let glass = buttons["openSearch"]
        for _ in 0..<8 where !glass.exists { swipeDown() }
        glass.tap()
        _ = field.waitForExistence(timeout: 3)
        return field
    }
}
