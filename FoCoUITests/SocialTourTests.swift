import CoreLocation
import XCTest

final class SocialTourTests: XCTestCase {
    private var app: XCUIApplication!
    private var shot = 0

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
    }

    private func snap(_ name: String) {
        shot += 1
        let dir = ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory()
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent(String(format: "s%02d-%@.png", shot, name)))
    }

    private func button(_ prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    /// A friend's pin in the room, or their chip at the door: "Sam, Got here 10 min ago".
    private func pin(_ firstName: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", firstName + ",")).firstMatch
    }

    private func text(containing part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    /// The app's own bottom bar (Foco, Menu, Me).
    private func tab(_ name: String) {
        if name == "Me" { app.openMe(); return }
        let item = app.buttons["tab.\(name)"]
        XCTAssertTrue(item.waitForExistence(timeout: 5), "\(name) tab")
        item.tap()
    }

    /// The first photo in the system photo picker. (iOS 26 puts a one-time note about private access above them.)
    private func pickFirstPhoto() {
        let photo = app.images.matching(NSPredicate(format: "label BEGINSWITH 'Photo'")).firstMatch
        if photo.waitForExistence(timeout: 3) {
            // The picker runs in its own process, so its photos don't count as hittable: tap where it is.
            photo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.16, dy: 0.43)).tap()
        }
    }

    private func back() {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        sleep(1)
    }

    /// Small drags until the element sits between the top (bar, or the status bar on a tab's page) and the tab bar
    /// (a swipe on a half-hidden row misses).
    private func scrollIntoView(_ element: XCUIElement) {
        let nav = app.navigationBars.firstMatch
        let top = (nav.exists ? nav.frame.maxY : 70) + 10
        let bar = app.descendants(matching: .any)["tabBar"]
        let bottom = (bar.exists ? bar.frame.minY : app.frame.maxY) - 10
        // Rows off screen don't exist yet in a list: scroll down until it shows up.
        for _ in 0..<6 where !element.exists { app.swipeUp(); sleep(1) }
        for _ in 0..<8 {
            let frame = element.frame
            if frame.minY >= top && frame.maxY <= bottom { return }
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: frame.maxY > bottom ? -180 : 180)))
            sleep(1)
        }
    }

    private func allowAlerts() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for label in ["Allow", "Allow While Using App", "Change to Always Allow"] where springboard.buttons[label].waitForExistence(timeout: 1) {
            springboard.buttons[label].tap()
        }
    }

    /// A time Foco is closed gets a popup instead of going through. Returns true if that happened (and dismisses it).
    private func closedPopupShown() -> Bool {
        let alert = app.alerts.matching(NSPredicate(format: "label BEGINSWITH 'Foco is closed'")).firstMatch
        guard alert.waitForExistence(timeout: 2) else { return false }
        snap("foco-closed")
        alert.buttons["OK"].tap()
        return true
    }

    func testSocialTour() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES"]
        app.launch()

        // Signed out, it opens on the menu; Foco is where you sign in.
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].waitForExistence(timeout: 5), "signed out, the app opens on the menu")
        XCTAssertFalse(app.buttons["tab.Feed"].exists, "there's no feed")
        XCTAssertFalse(app.buttons["See which friends are at Foco"].exists, "no sign-in nudge on the menu")
        snap("signed-out-menu")
        app.buttons["tab.Foco"].tap()
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5), "which asks you to sign in")
        XCTAssertTrue(app.buttons["tab.Foco"].isSelected)
        snap("signin")
        email.tap()
        email.typeText("uitest.\(Int.random(in: 1000...99999))")
        app.buttons["Email me a code"].tap()

        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("12345")
        snap("code")
        code.typeText("6")   // the sixth digit signs you in, no button

        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "a full code signs in by itself")
        name.tap()
        name.typeText("Ethan T.\n")
        sleep(1)
        app.swipeUp()
        XCTAssertTrue(app.buttons["Agree and join"].exists && app.staticTexts["No harassment or hate."].exists,
                      "joining is agreeing to the community rules")
        snap("profile-setup")
        app.buttons["Agree and join"].tap()
        // Signing up ends on adding friends (it can wait).
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8), "signing up ends on adding friends")
        XCTAssertTrue(app.textFields["friendSearch"].exists, "with search by name")
        XCTAssertFalse(app.staticTexts["Groups"].exists, "no groups")
        sleep(1)
        snap("add-friends")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()

        XCTAssertTrue(app.descendants(matching: .any)["page.Foco"].waitForExistence(timeout: 8))
        allowAlerts()
        sleep(3)
        snap("together")

        // Who's at Foco and who's heading over, nothing else: no plans or groups, even though the test server
        // gives every new account a meal invite and a group invite. And no list under the room: friends are pins.
        XCTAssertTrue(pin("Sam").waitForExistence(timeout: 5), "friends at Foco are pins in the room")
        XCTAssertFalse(app.buttons["I'm coming"].exists, "no list of who's here, each with I'm coming")
        XCTAssertFalse(text(containing: "on the way.").exists, "no line naming who's on the way: they're at the door")
        XCTAssertFalse(button("Plan a meal").exists, "no planning meals ahead")
        XCTAssertFalse(app.staticTexts["Invites for you"].exists, "no meal or group invites")
        XCTAssertFalse(app.staticTexts["Coming up"].exists, "no plans coming up")
        XCTAssertFalse(app.buttons["Join"].exists, "no group to join")

        // Tapping a friend inside: a bubble with how long they've been here (no side: you call them when you get
        // there). Their name in it opens their page.
        pin("Sam").tap()
        let howLong = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Got here' OR label BEGINSWITH 'Just got here'")).firstMatch
        XCTAssertTrue(howLong.waitForExistence(timeout: 3), "how long they've been here")
        XCTAssertFalse(howLong.label.contains("side"), "no side of the room, even though Sam's check-in has one")
        XCTAssertTrue(app.buttons["I'm coming"].exists, "and I'm coming")
        snap("bubble-here")
        button("Sam O.").tap()
        XCTAssertTrue(app.buttons["Sam's photo"].waitForExistence(timeout: 5), "their name opens their page")
        app.buttons["Done"].firstMatch.tap()
        sleep(1)

        // Joining a friend who's heading over, from their bubble at the door.
        pin("Priya").tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Arriving'")).firstMatch.waitForExistence(timeout: 3),
                      "when they'll get here")
        snap("bubble-heading")
        app.buttons["I'm coming"].tap()
        sleep(2)
        XCTAssertTrue(app.staticTexts["You're heading over"].waitForExistence(timeout: 5))
        snap("heading-me-too")
        for _ in 0..<3 { app.swipeDown() }
        button("Change time").tap()
        sleep(1)
        XCTAssertTrue(app.buttons["Custom"].exists, "15 min, 30 min, 1 hour, or a time you pick")
        if app.buttons["15 min"].exists {
            app.buttons["15 min"].tap()
        } else {
            // Closed now: the choices are when Foco opens and just after.
            XCTAssertTrue(text(containing: "Foco is closed").exists, "closed: times from when it opens")
        }
        XCTAssertFalse(app.buttons["Dark side"].exists, "no side to pick")
        XCTAssertFalse(app.switches["Notify friends"].exists, "just when")
        XCTAssertFalse(app.staticTexts["Who sees it"].exists)
        snap("heading-sheet")
        app.buttons["Post"].tap()
        if closedPopupShown() { app.buttons["Cancel"].tap() }
        allowAlerts()   // posting is when the app asks about notifications
        sleep(2)

        // Checking in by hand (automatic check-in is off here) is in the same sheet, not on the home screen.
        XCTAssertFalse(app.buttons["I'm already here"].exists, "not on the home screen")
        button("Change time").tap()
        sleep(1)
        let byHand = app.buttons["I'm already here"]
        for _ in 0..<3 where !byHand.isHittable { app.swipeUp() }
        byHand.tap()
        if !closedPopupShown() {
            // Checked in at once: no page asking for how long (TestFlight feedback, build 20).
            sleep(2)
            XCTAssertFalse(app.navigationBars["I'm at Foco"].exists, "no how-long page")
            XCTAssertFalse(app.buttons["Dark side"].exists, "no side to pick")
            snap("checked-in")
            XCTAssertTrue(app.staticTexts["You're here"].waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["Upstairs"].exists, "and nowhere to pick one after")
        }
        for _ in 0..<3 { app.swipeDown() }
        sleep(1)

        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Friends'")).firstMatch.tap()
        sleep(2)
        snap("friends")
        XCTAssertFalse(button("New group").exists, "no groups on Friends")
        let accept = button("Accept")
        XCTAssertTrue(accept.waitForExistence(timeout: 3), "friend request with Accept")
        XCTAssertTrue(button("Decline").exists, "and Decline next to it")
        XCTAssertEqual(accept.frame.midY, button("Decline").frame.midY, accuracy: 2, "side by side, under the name")
        accept.tap()
        sleep(2)
        snap("friend-accepted")
        // One row layout, and no close friends anywhere (Ethan took them out), nor inviting by text.
        XCTAssertFalse(app.buttons["Make Maya a close friend"].exists, "no star on each row")
        XCTAssertFalse(button("Invite friends by text").exists, "no inviting by text")
        let maya = text(containing: "Maya R.")
        // Lists only make rows as they scroll into view.
        for _ in 0..<3 where !(maya.exists && maya.isHittable) { app.swipeUp(); sleep(1) }
        maya.tap()
        // Their page: half the screen, their name and class ("Class of ’29"), and not "Friends".
        let done = app.navigationBars.containing(.button, identifier: "More").firstMatch.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 5), "their page opened")
        sleep(1)
        XCTAssertTrue(text(containing: "Class of ’").exists, "their class under their name")
        XCTAssertFalse(text(containing: "· Friends").exists, "no \"Friends\" under the name")
        XCTAssertFalse(app.buttons["Make Maya a close friend"].exists, "no Close friend button")
        XCTAssertLessThan(done.frame.minY, app.frame.height, "on screen")
        XCTAssertGreaterThan(done.frame.minY, app.frame.height * 0.35, "a half-height sheet, not the whole screen")
        snap("profile-half")
        done.tap()
        sleep(1)
        XCTAssertFalse(app.staticTexts["Close friend"].exists, "the list doesn't mention close friends")
        // Removing a friend is in the ⋯ on their page: no swipe on the row.
        let mayaRow = text(containing: "Maya R.")
        mayaRow.swipeLeft()
        sleep(1)
        XCTAssertFalse(app.buttons["Remove"].exists, "no swipe to remove a friend")
        app.buttons["Done"].tap()

        XCTAssertFalse(app.buttons["tab.Chats"].exists, "no Chats tab")
        tab("Me")
        sleep(1)
        snap("me")
        XCTAssertTrue(app.buttons["Friends"].exists, "Friends, not Friends and groups")
        XCTAssertTrue(text(containing: "Class of ’").exists, "Me: your photo, name, and class")
        XCTAssertFalse(button("Invite friends by text").exists, "no inviting by text")
        XCTAssertFalse(app.buttons["Who sees when I'm at Foco"].exists, "everyone's check-ins go to all their friends")
        XCTAssertFalse(app.switches["Check me in automatically"].exists, "switches are in Settings, not on Me")
        app.buttons["Notifications"].tap()
        XCTAssertTrue(text(containing: "Friends going soon").waitForExistence(timeout: 5), "notification settings")
        XCTAssertTrue(app.switches["Friends say they're at Foco"].exists, "arrivals: only when friends say so, on or off")
        XCTAssertTrue(app.switches["Someone joins or backs out"].exists, "joins, and backing out")
        XCTAssertFalse(text(containing: "Close friends").exists, "no close friends choice")
        XCTAssertFalse(app.switches["Messages"].exists, "no message notifications without chats")
        XCTAssertFalse(app.switches["Meal invites and changes"].exists, "no plan notifications")
        XCTAssertFalse(app.switches["Group invites and team meals"].exists, "no group notifications")
        snap("notification-settings")
        back()
        sleep(1)
        app.buttons["myProfile"].tap()   // your photo and name open Edit profile
        XCTAssertTrue(app.buttons["Add photo"].waitForExistence(timeout: 3), "no photo yet: initials, and a way to add one")
        snap("edit-profile")
        app.buttons["Add photo"].tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout: 3), "profile picture can come from the camera roll")
        XCTAssertFalse(app.buttons["Remove photo"].exists, "nothing to remove yet")
        snap("photo-options")
        app.buttons["Close"].tap()
        sleep(1)
        app.buttons["Cancel"].tap()
    }

    /// Walk into Foco, get checked in; walk out, get checked out. Needs a meal to be on (Eastern time).
    func testAutoCheckIn() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/New_York")!
        let c = cal.dateComponents([.hour, .minute], from: .now)
        let m = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        try XCTSkipUnless((7 * 60 + 40..<20 * 60 + 20).contains(m), "Foco isn't serving right now")

        let baker = XCUILocation(location: CLLocation(latitude: 43.70573, longitude: -72.28869))
        let foco = XCUILocation(location: CLLocation(latitude: 43.70311, longitude: -72.29090))
        XCUIDevice.shared.location = baker
        signUp()
        let leave = app.buttons["Leave"]
        XCTAssertFalse(leave.exists, "not checked in yet")

        // The switch is in Me → Settings; Together shows the result.
        XCTAssertFalse(app.switches["Check me in automatically"].exists, "not on Together anymore")
        app.openMe()
        app.buttons["Settings"].tap()
        let auto = app.switches["Check me in automatically"]
        XCTAssertTrue(auto.waitForExistence(timeout: 3))
        XCTAssertFalse(app.buttons["Who sees when I'm at Foco"].exists, "everyone's check-ins go to all their friends")
        auto.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        sleep(1)
        allowAlerts()
        sleep(2)
        allowAlerts()
        snap("auto-on")
        app.buttons["tab.Foco"].tap()
        sleep(1)

        XCUIDevice.shared.location = foco
        XCTAssertTrue(leave.waitForExistence(timeout: 40), "checked in on arrival")
        sleep(1)
        snap("auto-arrived")

        XCUIDevice.shared.location = baker
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: leave)
        wait(for: [gone], timeout: 60)
        snap("auto-left")
    }


    private func signUp(_ extraArgs: [String] = [], netID: String = "audit.\(Int.random(in: 1000...99999))") {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES"] + extraArgs
        app.launch()
        tab("Foco")
        let email = app.textFields["NetID"]
        XCTAssertTrue(email.waitForExistence(timeout: 5))
        email.tap()
        email.typeText(netID)
        app.buttons["Email me a code"].tap()
        let code = app.textFields["6-digit code"]
        XCTAssertTrue(code.waitForExistence(timeout: 5))
        sleep(1)
        code.tap()
        code.typeText("123456")
        let name = app.textFields["First and last name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Audit User\n")
        sleep(1)
        app.swipeUp()
        app.buttons["Agree and join"].tap()
        // Signing up ends on adding friends (it can wait).
        XCTAssertTrue(app.navigationBars["Add your friends"].waitForExistence(timeout: 8), "signing up ends on adding friends")
        app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.Foco"].waitForExistence(timeout: 8))
        allowAlerts()
        sleep(3)
    }

    /// The flows App Review and a public release depend on: the review account's password sign-in, reporting and
    /// blocking (and unblocking) people, Settings, changing the profile photo, and deleting the account.
    func testReleaseFlows() {
        app.launchArguments = ["-resetForUITests", "-onboarded", "<true/>", "-useLocalServer", "YES"]
        app.launch()
        tab("Foco")
        let netID = app.textFields["NetID"]
        XCTAssertTrue(netID.waitForExistence(timeout: 5))
        netID.tap()
        netID.typeText("focoreview")
        let password = app.secureTextFields["Password"]
        XCTAssertTrue(password.waitForExistence(timeout: 3), "the review account signs in with a password, not a code")
        XCTAssertFalse(app.buttons["Email me a code"].exists)
        password.tap()
        password.typeText("local-review-password")
        sleep(1)
        snap("review-sign-in")
        // Sign in sits on the password's line, so the keyboard can't cover it.
        XCTAssertTrue(app.buttons["Sign in"].waitForExistence(timeout: 3), "Sign in shows above the keyboard")
        app.buttons["Sign in"].tap()
        let name = app.textFields["First and last name"]
        if name.waitForExistence(timeout: 5) {
            name.tap()
            name.typeText("App Review\n")
            sleep(1)
            app.swipeUp()
            app.buttons["Agree and join"].tap()
            // Signing up ends on adding friends (it can wait).
            if app.navigationBars["Add your friends"].waitForExistence(timeout: 8) {
                app.navigationBars.buttons.matching(NSPredicate(format: "label IN {'Later', 'Done'}")).firstMatch.tap()
            }
        }
        XCTAssertTrue(app.descendants(matching: .any)["page.Foco"].waitForExistence(timeout: 8), "the review account gets in")
        allowAlerts()
        sleep(2)

        // Report and block are only in the ⋯ menu on someone's page (the App Store asks for both); unblocking is in
        // Me → Settings → Blocked people.
        button("Friends").tap()
        let friend = text(containing: "Maya R.")
        for _ in 0..<3 where !(friend.exists && friend.isHittable) { app.swipeUp(); sleep(1) }
        XCTAssertTrue(friend.waitForExistence(timeout: 6), "a friend to report")
        XCTAssertFalse(app.buttons["Blocked people"].exists, "not in Friends anymore")
        friend.press(forDuration: 1.2)
        XCTAssertFalse(app.buttons["Block Maya"].waitForExistence(timeout: 2), "no press-and-hold menu")
        friend.tap()
        let more = app.buttons["More"]
        XCTAssertTrue(more.waitForExistence(timeout: 5), "their page has a ⋯ menu")
        sleep(1)   // their page finishes sliding up before the menu can open
        more.tap()
        XCTAssertTrue(app.buttons["Report Maya"].waitForExistence(timeout: 3), "report opens an email to us about them")
        snap("report-or-block")
        let block = app.buttons["Block Maya"]
        XCTAssertTrue(block.exists)
        let blocked = "Maya"
        block.tap()   // the red Block in the list is the confirmation
        XCTAssertTrue(text(containing: "Blocked Maya").waitForExistence(timeout: 5), "a note says it's done, and where to undo it")
        XCTAssertFalse(app.buttons["More"].exists, "their page closes")
        sleep(1)
        XCTAssertFalse(friend.exists, "they're gone from your friends")
        snap("blocked")
        app.buttons["Done"].tap()
        tab("Me")
        app.buttons["Settings"].tap()
        let blockedPeople = app.buttons["Blocked people"]
        XCTAssertTrue(blockedPeople.waitForExistence(timeout: 3), "blocked people are in Settings")
        // A way to reach us and the privacy policy (dartdine.com/privacy) are in Settings too.
        let contact = app.descendants(matching: .any)["Contact us"]   // a button, or (iOS 27) a link
        XCTAssertTrue(contact.exists, "a way to reach us, in Settings")
        XCTAssertTrue(app.descendants(matching: .any)["Privacy policy"].exists, "the privacy policy, in Settings")
        XCTAssertFalse(app.buttons["About"].exists, "no About page")
        snap("settings")
        XCTAssertFalse(app.buttons["Edit profile"].exists, "editing your profile is on Me")
        blockedPeople.tap()
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label BEGINSWITH %@", blocked)).firstMatch.waitForExistence(timeout: 5),
                      "blocked people are listed")
        snap("blocked-people")
        app.buttons["Unblock"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["You haven't blocked anyone."].waitForExistence(timeout: 5), "and can be unblocked")
        back()   // Settings
        back()   // Me

        // A new profile photo replaces the old one: your photo and name at the top of Me open Edit profile.
        sleep(1)
        app.buttons["myProfile"].tap()
        let editPhoto = app.buttons.matching(NSPredicate(format: "label IN {'Add photo', 'Edit photo'}")).firstMatch
        XCTAssertTrue(editPhoto.waitForExistence(timeout: 3))
        editPhoto.tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout: 3))
        snap("photo-options")
        app.buttons["Choose photo"].tap()
        sleep(3)
        pickFirstPhoto()
        // A camera-roll photo opens the crop screen: drag, pinch, then Choose.
        XCTAssertTrue(app.staticTexts["Move and Scale"].waitForExistence(timeout: 8), "a chosen photo can be cropped")
        let photo = app.otherElements["Photo, centered in the circle"]
        snap("crop-start")
        photo.pinch(withScale: 2, velocity: 1)
        photo.swipeLeft()
        snap("crop-photo")
        app.buttons["Choose"].tap()
        XCTAssertTrue(app.buttons["Edit photo"].waitForExistence(timeout: 3), "the cropped photo is the new profile picture")
        snap("edit-photo")
        app.navigationBars.buttons["Save"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["page.Me"].waitForExistence(timeout: 10), "Save closes the sheet once it's saved")
        sleep(1)

        // A dish's page offers an alert, and promises nothing on Dining's behalf.
        tab("Menu")
        let dish = app.buttons.containing(NSPredicate(format: "label CONTAINS ' station'")).firstMatch
        if dish.waitForExistence(timeout: 8) {
            dish.tap()
            XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 3), "Alert me when it's served")
            XCTAssertFalse(button("Ask Dining").exists)
            snap("dish")
            back()
        }

        // Deleting the account signs you out (and removes your photos; the test script checks the folder).
        tab("Me")
        app.buttons["Settings"].tap()
        let delete = app.buttons["Delete my account"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        for _ in 0..<3 where !delete.isHittable { app.swipeUp() }
        app.buttons["Sign out"].tap()
        XCTAssertTrue(app.alerts["Sign out?"].waitForExistence(timeout: 3), "sign out asks in the middle of the screen")
        snap("sign-out-alert")
        XCTAssertEqual(app.alerts.buttons["Cancel"].frame.midY, app.alerts.buttons["Sign out"].frame.midY, accuracy: 2, "side by side")
        app.alerts.buttons["Cancel"].tap()
        delete.tap()
        XCTAssertTrue(app.alerts["Delete your account?"].waitForExistence(timeout: 3))
        snap("delete-alert")
        let buttons = app.alerts.buttons
        XCTAssertEqual(buttons["Cancel"].frame.midY, buttons["Delete"].frame.midY, accuracy: 2, "side by side, like Sign out")
        app.alerts.buttons["Delete"].tap()
        XCTAssertTrue(button("Sign in with your NetID").waitForExistence(timeout: 10), "signed out after deleting")
        snap("deleted")
    }

    /// Losing signal must never sign you out, and the app opens to what it last loaded.
    func testStaysSignedInOffline() {
        signUp(netID: "shortlived.\(Int.random(in: 1000...99999))")   // tokens that need refreshing before every request
        XCTAssertTrue(button("I'm heading over").waitForExistence(timeout: 5))
        goOffline(seconds: 20)
        app.terminate()
        app.launchArguments = ["-onboarded", "<true/>", "-useLocalServer", "YES"]   // same phone and session, no reset
        app.launch()
        tab("Foco")
        XCTAssertTrue(button("I'm heading over").waitForExistence(timeout: 8), "opens to Together with no connection")
        XCTAssertFalse(app.textFields["NetID"].exists, "still signed in")
        XCTAssertFalse(app.navigationBars["Set up your profile"].exists, "no profile setup screen")
        XCTAssertFalse(app.alerts.firstMatch.exists, "no error pop-up just for being offline")
        let offline = app.staticTexts["No connection. Pull down to try again."]
        XCTAssertTrue(offline.waitForExistence(timeout: 10), "says it's offline instead of spinning")
        XCTAssertTrue(pin("Sam").exists, "and shows who it last saw at Foco")
        snap("offline-together")
        tab("Me")
        XCTAssertTrue(app.buttons["myProfile"].waitForExistence(timeout: 3), "your profile is there offline")
        snap("offline-me")
        sleep(18)   // the connection comes back
        tab("Foco")
        app.swipeDown()
        sleep(3)
        XCTAssertFalse(app.textFields["NetID"].exists, "still signed in once it's back")
        XCTAssertTrue(button("I'm heading over").exists)
        XCTAssertFalse(offline.exists, "the offline note goes away")
        snap("back-online")
    }

    /// A busy sign-in server (429, too many requests) mustn't sign you out either: the app tries again later.
    func testRateLimitKeepsYouSignedIn() {
        signUp(netID: "shortlived.\(Int.random(in: 1000...99999))")   // tokens that need refreshing before every request
        XCTAssertTrue(button("I'm heading over").waitForExistence(timeout: 5))
        serverSwitch("ratelimit", seconds: 20)
        app.terminate()
        app.launchArguments = ["-onboarded", "<true/>", "-useLocalServer", "YES"]   // same phone and session, no reset
        app.launch()
        tab("Foco")
        XCTAssertTrue(button("I'm heading over").waitForExistence(timeout: 8), "opens to Together while refreshing is turned away")
        XCTAssertFalse(app.textFields["NetID"].exists, "still signed in")
        snap("rate-limited")
        sleep(18)   // the limit lifts
        tab("Foco")
        app.swipeDown()
        sleep(3)
        XCTAssertFalse(app.textFields["NetID"].exists, "still signed in once it lifts")
        XCTAssertTrue(button("I'm heading over").exists)
    }

    /// Signing out sticks, even when the app is closed straight away.
    func testSignOutSticks() {
        signUp(netID: "signout.\(Int.random(in: 1000...99999))")
        XCTAssertTrue(button("I'm heading over").waitForExistence(timeout: 5))
        tab("Me")
        app.buttons["Settings"].tap()
        let signOut = app.buttons["Sign out"]
        XCTAssertTrue(signOut.waitForExistence(timeout: 3))
        for _ in 0..<3 where !signOut.isHittable { app.swipeUp() }
        signOut.tap()
        XCTAssertTrue(app.alerts["Sign out?"].waitForExistence(timeout: 3))
        app.alerts.buttons["Sign out"].tap()
        app.terminate()   // before the server has heard about it
        app.launchArguments = ["-onboarded", "<true/>", "-useLocalServer", "YES"]   // same phone, no reset
        app.launch()
        tab("Me")
        XCTAssertTrue(button("Sign in with your NetID").waitForExistence(timeout: 8), "still signed out after reopening")
        snap("signed-out-after-relaunch")
    }

    /// Deleting your account never leaves your photos behind: if they can't be removed (here, photo storage is down),
    /// the account stays, an error shows, and trying again once storage is back works.
    func testDeleteAccountKeepsGoingOnlyOncePhotosAreGone() {
        signUp(netID: "deletefail.\(Int.random(in: 1000...99999))")
        tab("Me")
        app.buttons["Settings"].tap()
        let delete = app.buttons["Delete my account"]
        XCTAssertTrue(delete.waitForExistence(timeout: 3))
        for _ in 0..<3 where !delete.isHittable { app.swipeUp() }
        serverSwitch("storagefail", seconds: 60)
        delete.tap()
        XCTAssertTrue(app.alerts["Delete your account?"].waitForExistence(timeout: 3))
        app.alerts.buttons["Delete"].tap()
        let error = app.alerts.firstMatch
        XCTAssertTrue(error.waitForExistence(timeout: 10), "an error instead of deleting")
        snap("delete-blocked")
        XCTAssertFalse(error.label.hasPrefix("Delete your account"), "the error, not the question again")
        error.buttons.firstMatch.tap()
        XCTAssertFalse(button("Sign in with your NetID").waitForExistence(timeout: 2), "still signed in: nothing was deleted")
        XCTAssertTrue(delete.exists, "still on Settings")

        serverSwitch("storagefail", seconds: 0)
        delete.tap()
        XCTAssertTrue(app.alerts["Delete your account?"].waitForExistence(timeout: 3))
        app.alerts.buttons["Delete"].tap()
        // Signed out: Foco is the sign-in page again (Me, opened from it, goes with it).
        let signIn = app.textFields["NetID"]
        XCTAssertTrue(signIn.waitForExistence(timeout: 10) || button("Sign in with your NetID").exists, "deleted once storage is back")
    }

    private func goOffline(seconds: Int) { serverSwitch("offline", seconds: seconds) }

    /// The test server's switches: "offline" drops every connection, "ratelimit" turns token refreshes away,
    /// "storagefail" makes photo storage fail.
    private func serverSwitch(_ name: String, seconds: Int) {
        let done = expectation(description: "test server switch \(name)")
        var request = URLRequest(url: URL(string: "http://localhost:54321/dev/\(name)?seconds=\(seconds)")!)
        request.httpMethod = "POST"
        URLSession.shared.dataTask(with: request) { _, _, _ in done.fulfill() }.resume()
        wait(for: [done], timeout: 5)
    }

    /// The Foco page at the largest text size with a friend's bubble open, and Apple's accessibility audit on it (its
    /// issues are printed as A11Y[bubble]); the tabs still have names for VoiceOver with no words under the icons; and
    /// the camera on your photo opens the photo options.
    func testBubbleAtLargeTextAndThePhotoBadge() throws {
        // Signed up at the usual size (at this size the sign-in button is below the screen's edge), then reopened.
        signUp()
        app.terminate()
        app.launchArguments = ["-onboarded", "<true/>", "-useLocalServer", "YES",
                               "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        tab("Foco")
        sleep(3)
        XCTAssertTrue(pin("Sam").waitForExistence(timeout: 8))
        pin("Sam").tap()
        let coming = app.buttons["I'm coming"]
        XCTAssertTrue(coming.waitForExistence(timeout: 3), "the bubble opens at the largest text size")
        XCTAssertTrue(coming.isHittable, "and I'm coming fits on the screen")
        snap("large-bubble")
        try app.performAccessibilityAudit(for: [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait]) { issue in
            print("A11Y[bubble] \(issue.auditType.rawValue) — \(issue.compactDescription) — \(issue.element?.label ?? "?")")
            return true
        }
        // Tapping outside closes the bubble: the system's area around a popover, or (if it has none) beside the room.
        let outside = app.otherElements["PopoverDismissRegion"].firstMatch
        if outside.exists { outside.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)).tap() }
        XCTAssertTrue(coming.waitForNonExistence(timeout: 3), "tapping outside closes the bubble")
        XCTAssertTrue(app.buttons["tab.Menu"].isHittable, "and the tabs can be reached again")

        for (name, label) in [("Foco", "Dart"), ("Menu", "Dine")] {
            XCTAssertEqual(app.buttons["tab.\(name)"].label, label, "VoiceOver hears \(label), as the bar says")
        }

        tab("Me")
        sleep(1)
        app.buttons["Change your photo"].tap()
        XCTAssertTrue(app.buttons["Choose photo"].waitForExistence(timeout: 5), "the camera on your photo opens the photo options")
        snap("photo-badge")
    }

    func testSocialAccessibilityAndQuietMenu() throws {
        signUp(["-meal", "dinner"])
        for name in ["Foco", "Me"] {
            tab(name)
            sleep(3)
            try app.performAccessibilityAudit(for: [.contrast, .elementDetection, .hitRegion, .sufficientElementDescription, .trait]) { issue in
                print("A11Y[\(name)] \(issue.auditType.rawValue) — \(issue.compactDescription) — \(issue.element?.label ?? "?")")
                return true
            }
        }
        tab("Menu")
        sleep(3)
        // Who's eating is on Together, not the menu (TestFlight feedback): no "Jordan and 4 others are eating dinner"
        // tonight, or tomorrow.
        // Their names with an initial ("Sam O."), so a dish like "Sambal Chicken" doesn't count.
        func friendsLine() -> Bool { ["Jordan K.", "Sam O.", "Maya R.", "Theo"].contains { button($0).exists } }
        XCTAssertTrue(app.descendants(matching: .any)["page.Menu"].exists)
        snap("menu-no-friends-line")
        XCTAssertFalse(friendsLine(), "no friends line on tonight's menu")
        button("Tomorrow").tap()
        sleep(2)
        XCTAssertFalse(friendsLine(), "or tomorrow's")
    }

    func testSocialDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        signUp()
        snap("dark-together")
        button("I'm heading over").tap()
        sleep(1)
        snap("dark-going-soon")
        app.buttons["Cancel"].tap()
        sleep(1)
        tab("Menu")
        sleep(4)
        snap("dark-menu")
        app.swipeUp()
        sleep(1)
        snap("dark-menu-stations")
    }
}
