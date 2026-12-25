import XCTest
@testable import FoCo

/// The words the Foco tab builds from who's there and who's coming.
@MainActor
final class FocoTextTests: XCTestCase {
    func testWhosOnTheWay() {
        XCTAssertNil(TogetherView.onTheWay([]))
        XCTAssertEqual(TogetherView.onTheWay(["Priya"]), "Priya's on the way.")
        XCTAssertEqual(TogetherView.onTheWay(["Priya", "Sam"]), "Priya and Sam are on the way.")
        XCTAssertEqual(TogetherView.onTheWay(["Priya", "Sam", "Maya"]), "Priya and 2 others are on the way.")
    }

    /// "I'll be there at…" times step by five minutes, like the picker.
    func testHeadingOverTimesStepByFive() {
        let base = FoCoCalendar.cal.date(bySettingHour: 18, minute: 12, second: 0, of: FoCoCalendar.date(from: "2026-12-22")!)!
        let mark = HeadingSheet.fiveMinuteMark(after: base)
        XCTAssertEqual(FoCoCalendar.cal.component(.minute, from: mark), 15)
        let onTheMark = FoCoCalendar.cal.date(bySettingHour: 18, minute: 15, second: 0, of: base)!
        XCTAssertEqual(HeadingSheet.fiveMinuteMark(after: onTheMark), onTheMark, "already on a five-minute mark")
    }

    func testClassYears() {
        XCTAssertEqual(ClassYear.picked(nil), 2030, "no year picks the newest class")
        XCTAssertEqual(ClassYear.picked(2026), 2027, "an older year shows as the oldest class on campus")
        XCTAssertEqual(ClassYear.picked(2029), 2029)
    }
}
