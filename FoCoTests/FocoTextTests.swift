import XCTest
@testable import FoCo

/// The words the Foco tab builds from who's there and who's coming.
@MainActor
final class FocoTextTests: XCTestCase {
    /// The Foco screen's one line: how many friends are here, and nothing about who's on the way (that's at the door).
    func testFocoTitle() {
        XCTAssertEqual(TogetherView.title(friendsHere: 0, imHere: false), "No friends here yet")
        XCTAssertEqual(TogetherView.title(friendsHere: 0, imHere: true), "You're at Foco")
        XCTAssertEqual(TogetherView.title(friendsHere: 1, imHere: false), "1 friend at Foco")
        XCTAssertEqual(TogetherView.title(friendsHere: 2, imHere: true), "2 friends at Foco")
        XCTAssertEqual(TogetherView.title(friendsHere: 4, imHere: false, friends: 4), "Everyone's at Foco", "every friend inside")
        XCTAssertEqual(TogetherView.title(friendsHere: 2, imHere: false, friends: 2), "2 friends at Foco", "not with only two")
        XCTAssertEqual(TogetherView.title(friendsHere: 4, imHere: false, friends: 5), "4 friends at Foco")
    }

    /// "I'll be there at…" times step by five minutes, like the picker.
    func testHeadingOverTimesStepByFive() {
        let base = FoCoCalendar.cal.date(bySettingHour: 18, minute: 12, second: 0, of: FoCoCalendar.date(from: "2026-12-22")!)!
        let mark = HeadingSheet.fiveMinuteMark(after: base)
        XCTAssertEqual(FoCoCalendar.cal.component(.minute, from: mark), 15)
        let onTheMark = FoCoCalendar.cal.date(bySettingHour: 18, minute: 15, second: 0, of: base)!
        XCTAssertEqual(HeadingSheet.fiveMinuteMark(after: onTheMark), onTheMark, "already on a five-minute mark")
    }

    /// The server's errors, in words: a name over 40 characters used to show Postgres's own message.
    func testServerErrorsInWords() {
        func message(_ raw: String) -> String {
            SupabaseClient.message(from: try! JSONSerialization.data(withJSONObject: ["message": raw]), status: 400)
        }
        XCTAssertEqual(message("new row for relation \"profiles\" violates check constraint \"profiles_name_check\""),
                       "Use a name of 40 characters or fewer.")
        XCTAssertEqual(message("Token has expired or is invalid"), "That code didn't work. Check it or send a new one.")
        XCTAssertEqual(SupabaseClient.message(from: Data(), status: 503), "Something went wrong (503).")
    }

    func testClassYears() {
        XCTAssertEqual(ClassYear.picked(nil), 2030, "no year picks the newest class")
        XCTAssertEqual(ClassYear.picked(2026), 2027, "an older year shows as the oldest class on campus")
        XCTAssertEqual(ClassYear.picked(2029), 2029)
    }

    /// A friend's bubble: how long they've been here and where they sit, or when they'll get here.
    func testFriendBubbleLine() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let sam = Person(id: UUID(), name: "Sam O.", emoji: "")
        func here(_ minutes: Double, spot: String? = nil) -> Checkin {
            Checkin(user: sam, spot: spot, eta: nil, startedAt: now.addingTimeInterval(-minutes * 60), expiresAt: now.addingTimeInterval(3600))
        }
        XCTAssertEqual(FriendBubble.detail(here(0.5), now: now), "Just got here")
        XCTAssertEqual(FriendBubble.detail(here(25, spot: "Dark side"), now: now), "Got here 25 min ago")
        XCTAssertEqual(FriendBubble.detail(here(60), now: now), "Got here 1 hr ago")
        XCTAssertEqual(FriendBubble.detail(here(75), now: now), "Got here 1 hr 15 min ago")
        let priya = Checkin(user: sam, spot: nil, eta: now.addingTimeInterval(14 * 60 + 30), startedAt: now, expiresAt: now.addingTimeInterval(3600))
        XCTAssertEqual(FriendBubble.detail(priya, now: now), "Arriving in 14 min")
        let soon = Checkin(user: sam, spot: nil, eta: now.addingTimeInterval(40), startedAt: now, expiresAt: now.addingTimeInterval(3600))
        XCTAssertEqual(FriendBubble.detail(soon, now: now), "Arriving any minute")
    }

    /// A friend's line in the friends list: where they are at Foco, or how soon they'll get there.
    func testFriendsListLine() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let sam = Person(id: UUID(), name: "Sam O.", emoji: "")
        XCTAssertNil(FriendsView.statusLine(nil, now: now), "not at Foco: no line")
        let here = Checkin(user: sam, spot: "Dark side", eta: nil, startedAt: now, expiresAt: now.addingTimeInterval(3600))
        XCTAssertEqual(FriendsView.statusLine(here, now: now), "At Foco", "no side: you call your friend when you get there")
        let noSide = Checkin(user: sam, spot: nil, eta: nil, startedAt: now, expiresAt: now.addingTimeInterval(3600))
        XCTAssertEqual(FriendsView.statusLine(noSide, now: now), "At Foco")
        let coming = Checkin(user: sam, spot: nil, eta: now.addingTimeInterval(14 * 60 + 20), startedAt: now, expiresAt: now.addingTimeInterval(3600))
        XCTAssertEqual(FriendsView.statusLine(coming, now: now), "On the way · 14 min")
    }

    /// Heading over opens on 30 minutes, or 15 when Foco would be closed in 30 but still open in 15.
    func testHeadingOverPicksATimeFocoIsOpen() {
        func at(_ hour: Int, _ minute: Int) -> Date {
            var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 22; c.hour = hour; c.minute = minute
            c.timeZone = FoCoCalendar.tz
            return FoCoCalendar.cal.date(from: c)!
        }
        XCTAssertEqual(HeadingSheet.defaultMinutes(now: at(12, 0)), 30)
        XCTAssertEqual(HeadingSheet.defaultMinutes(now: at(1, 4)), 15, "1:34 AM is past Late Night; 1:19 isn't")
        XCTAssertEqual(HeadingSheet.defaultMinutes(now: at(20, 10)), 15, "8:40 PM is between dinner and Late Night")
        XCTAssertEqual(HeadingSheet.defaultMinutes(now: at(1, 20)), 30, "neither makes it: the sheet says it's closed")
    }

    /// The side you sit on is remembered for heading over, but it's yours: signing out forgets it.
    func testSigningOutForgetsYourSide() {
        UserDefaults.standard.set("Dark side", forKey: "headingSide")
        SocialStore.forgetAccountDefaults()
        XCTAssertNil(UserDefaults.standard.string(forKey: "headingSide"))
    }


    /// Heading over while Foco is closed: when it opens, and just after.
    func testHeadingOverWhileClosed() {
        func at(_ hour: Int, _ minute: Int) -> Date {
            var c = DateComponents(); c.year = 2026; c.month = 12; c.day = 22; c.hour = hour; c.minute = minute
            c.timeZone = FoCoCalendar.tz
            return FoCoCalendar.cal.date(from: c)!
        }
        let opens = FoCoHours.nextOpeningTime(after: at(20, 50))
        XCTAssertEqual(opens, at(21, 30), "between dinner and Late Night")
        XCTAssertEqual(HeadingSheet.closedOptions(opensAt: opens).map { $0.1.replacingOccurrences(of: "\u{202F}", with: " ") },
                       ["9:30 PM", "9:45 PM", "10:00 PM", "10:30 PM"])
        XCTAssertEqual(FoCoHours.nextOpeningTime(after: at(6, 0)), at(7, 30), "before breakfast")
        XCTAssertEqual(FoCoHours.nextOpeningTime(after: at(1, 45)), at(7, 30), "after Late Night, the same morning")
    }
}
