import XCTest
@testable import FoCo

/// Which meal Foco is serving, when it's closed, and which day's menu that is, at Foco's own time (Hanover). Every
/// time here is built in America/New_York, so the answers can't depend on where the phone is.
final class MealTimesTests: XCTestCase {
    /// A time on Foco's clock.
    private func foco(_ day: String, _ hour: Int, _ minute: Int = 0) -> Date {
        let start = FoCoCalendar.date(from: day)!
        return FoCoCalendar.cal.date(bySettingHour: hour, minute: minute, second: 0, of: start)!
    }

    private func dayString(_ date: Date) -> String { FoCoCalendar.dayString(date) }

    func testWhatsBeingServed() {
        let day = "2026-12-22"
        XCTAssertNil(Meal.serving(at: foco(day, 7, 29)), "closed before 7:30 AM")
        XCTAssertEqual(Meal.serving(at: foco(day, 7, 30))?.meal, .breakfast)
        XCTAssertEqual(Meal.serving(at: foco(day, 10, 59))?.meal, .breakfast)
        XCTAssertEqual(Meal.serving(at: foco(day, 11, 0))?.meal, .lunch)
        XCTAssertEqual(Meal.serving(at: foco(day, 16, 0))?.meal, .dinner)
        XCTAssertEqual(Meal.serving(at: foco(day, 20, 29))?.meal, .dinner)
        XCTAssertNil(Meal.serving(at: foco(day, 20, 30)), "closed between dinner and Late Night")
        XCTAssertNil(Meal.serving(at: foco(day, 21, 29)))
        XCTAssertEqual(Meal.serving(at: foco(day, 21, 30))?.meal, .lateNight)
        XCTAssertEqual(Meal.serving(at: foco(day, 0, 45))?.meal, .lateNight, "Late Night runs past midnight")
        XCTAssertNil(Meal.serving(at: foco(day, 1, 30)), "closed overnight from 1:30 AM")
    }

    func testWhenTheMealEnds() {
        let dinner = Meal.serving(at: foco("2026-12-22", 18, 12))
        XCTAssertEqual(dinner?.ends, foco("2026-12-22", 20, 30))
        // Late Night at 12:40 AM ends at 1:30 AM that same night, not a day later.
        let lateNight = Meal.serving(at: foco("2026-12-23", 0, 40))
        XCTAssertEqual(lateNight?.ends, foco("2026-12-23", 1, 30))
    }

    /// A2: between midnight and 1:30 AM, the menu opens on the Late Night that's being served, which Dining files under
    /// the evening it started.
    func testTheMenuOpensOnTheLateNightBeingServed() {
        let afterMidnight = Meal.menuToOpen(at: foco("2026-12-25", 0, 30))
        XCTAssertEqual(afterMidnight.meal, .lateNight)
        XCTAssertEqual(dayString(afterMidnight.day), "2026-12-24", "the evening before")

        let beforeMidnight = Meal.menuToOpen(at: foco("2026-12-24", 22, 0))
        XCTAssertEqual(beforeMidnight.meal, .lateNight)
        XCTAssertEqual(dayString(beforeMidnight.day), "2026-12-24")

        let overnight = Meal.menuToOpen(at: foco("2026-12-25", 3, 0))
        XCTAssertEqual(overnight.meal, .breakfast, "after Late Night, the next thing on is breakfast")
        XCTAssertEqual(dayString(overnight.day), "2026-12-25")

        let lunch = Meal.menuToOpen(at: foco("2026-12-25", 12, 0))
        XCTAssertEqual(lunch.meal, .lunch)
        XCTAssertEqual(dayString(lunch.day), "2026-12-25")
    }

    func testWhatOpensNextWhileClosed() {
        XCTAssertEqual(FoCoHours.nextOpening(after: foco("2026-12-22", 20, 45)), "Late Night at 9:30 PM")
        XCTAssertEqual(FoCoHours.nextOpening(after: foco("2026-12-22", 3, 0)), "Breakfast at 7:30 AM")
        XCTAssertTrue(FoCoHours.isOpen(at: foco("2026-12-22", 12, 0)))
        XCTAssertFalse(FoCoHours.isOpen(at: foco("2026-12-22", 5, 0)))
    }

    /// A phone set to California still sees Foco's meals at Foco's times.
    func testAPhoneInAnotherTimeZone() {
        let saved = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
        defer { NSTimeZone.default = saved }
        // 6:12 PM in Hanover is 3:12 PM in California: still dinner at Foco.
        XCTAssertEqual(Meal.serving(at: foco("2026-12-22", 18, 12))?.meal, .dinner)
        XCTAssertEqual(Meal.menuToOpen(at: foco("2026-12-25", 0, 30)).meal, .lateNight)
        XCTAssertEqual(dayString(Meal.menuToOpen(at: foco("2026-12-25", 0, 30)).day), "2026-12-24")
    }

    /// The menu says whether the meal on screen is on: being served, later today, over, or another day's hours.
    func testTheMenuSaysWhetherAMealIsOn() {
        // Times come with a narrow space before AM/PM, as iOS writes them.
        func plain(_ s: String) -> String { s.replacingOccurrences(of: "\u{202F}", with: " ") }
        let evening = foco("2026-12-22", 18, 12)
        let dec22 = FoCoCalendar.startOfDay(evening)
        XCTAssertEqual(plain(Meal.dinner.status(on: dec22, now: evening).text), "Serving now · until 8:30 PM")
        XCTAssertTrue(Meal.dinner.status(on: dec22, now: evening).live)
        XCTAssertEqual(plain(Meal.lunch.status(on: dec22, now: evening).text), "Ended at 4:00 PM")
        XCTAssertEqual(plain(Meal.lateNight.status(on: dec22, now: evening).text), "Starts at 9:30 PM")
        XCTAssertFalse(Meal.lateNight.status(on: dec22, now: evening).live)
        let dec23 = FoCoCalendar.adding(days: 1, to: dec22)
        XCTAssertEqual(plain(Meal.breakfast.status(on: dec23, now: evening).text), "7:30 AM – 11:00 AM", "another day: its hours")
        // 12:40 AM: the evening before's Late Night is still on, until 1:30.
        XCTAssertEqual(plain(Meal.lateNight.status(on: dec22, now: foco("2026-12-23", 0, 40)).text), "Serving now · until 1:30 AM")
        // The last half hour counts down (rounded up: 30 seconds left is "1 min").
        XCTAssertEqual(Meal.dinner.status(on: dec22, now: foco("2026-12-22", 20, 0)).text, "Serving now · ends in 30 min")
        XCTAssertEqual(Meal.dinner.status(on: dec22, now: foco("2026-12-22", 20, 29).addingTimeInterval(30)).text, "Serving now · ends in 1 min")
        XCTAssertEqual(plain(Meal.dinner.status(on: dec22, now: foco("2026-12-22", 19, 59)).text), "Serving now · until 8:30 PM")
        // Between dinner and Late Night nothing is live.
        XCTAssertEqual(plain(Meal.dinner.status(on: dec22, now: foco("2026-12-22", 20, 45)).text), "Ended at 8:30 PM")
    }

    func testFoodAlertTimes() {
        let match = MenuMatch(day: "2026-12-23", meal: .breakfast, keyword: "pancakes", items: [])
        XCTAssertEqual(match.fireDate, foco("2026-12-22", 20, 0), "breakfast alerts come at 8 PM the night before")
        let dinner = MenuMatch(day: "2026-12-23", meal: .dinner, keyword: "steak", items: [])
        XCTAssertEqual(dinner.fireDate, foco("2026-12-23", 15, 0))
    }
}
