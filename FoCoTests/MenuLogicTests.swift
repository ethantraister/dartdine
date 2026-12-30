import XCTest
@testable import FoCo

/// The rules that decide what the menu shows: desserts, main dishes, search and alert matches, and the diet filter,
/// which must never show a dish Dining didn't label as if it passed.
@MainActor
final class MenuLogicTests: XCTestCase {
    private func dish(_ name: String, station: String = "Grill", calories: Double? = 300, protein: Double? = 10,
                      tags: Set<String> = []) -> FoodItem {
        FoodItem(id: name, name: name, station: station, calories: calories, protein: protein, carbs: nil, fat: nil, fiber: nil,
                 sugar: nil, sodium: nil, serving: nil, ingredients: nil, tags: tags,
                 isMain: FoodClassifier.isMain(name: name, station: station, calories: calories, protein: protein))
    }

    func testDesserts() {
        XCTAssertTrue(FoodClassifier.isDessert(name: "Key Lime Cheesecake", station: "Bakery"))
        XCTAssertTrue(FoodClassifier.isDessert(name: "Apple Crisp", station: "Bakery"))
        XCTAssertTrue(FoodClassifier.isDessert(name: "Lemon Bars", station: "Bakery"), "bars count from the bakery")
        XCTAssertFalse(FoodClassifier.isDessert(name: "Salad Bar Toppings", station: "Salad Bar"), "a salad bar isn't dessert")
        XCTAssertFalse(FoodClassifier.isDessert(name: "Chicken Pot Pie", station: "Pavilion"))
        XCTAssertFalse(FoodClassifier.isDessert(name: "Crab Cakes", station: "A9"))
    }

    func testMainDishes() {
        XCTAssertTrue(FoodClassifier.isMain(name: "Chicken Parmesan", station: "Ma Thayer's", calories: 387, protein: 21))
        XCTAssertFalse(FoodClassifier.isMain(name: "Marinara Sauce", station: "Ma Thayer's", calories: 60, protein: 1))
        XCTAssertFalse(FoodClassifier.isMain(name: "Steak Fries", station: "Grill", calories: 320, protein: 4), "fries are a side")
        XCTAssertFalse(FoodClassifier.isMain(name: "Cheese Pizza", station: "Ma Thayer's", calories: 290, protein: 12), "pizza is every day")
        XCTAssertFalse(FoodClassifier.isMain(name: "Chicken Noodle Soup", station: "Soups", calories: 150, protein: 9))
    }

    func testNamesAreCleaned() {
        XCTAssertEqual(FoodClassifier.clean("Pulled Pork LN"), "Pulled Pork")
        XCTAssertEqual(FoodClassifier.clean("SF Chicken  Stir Fry"), "Chicken Stir Fry")
    }

    func testSearchAndAlertMatches() {
        XCTAssertTrue(FoodClassifier.matches("Grilled Steaks", keyword: "steak"), "plurals match")
        XCTAssertTrue(FoodClassifier.matches("Mac & Cheese", keyword: "mac & cheese"))
        XCTAssertFalse(FoodClassifier.matches("Steakhouse Burger", keyword: "steak"), "whole words only")
        XCTAssertFalse(FoodClassifier.matches("Anything", keyword: "  "))
    }

    func testNutritionThatCantBeRight() {
        XCTAssertTrue(dish("Chicken For Stir Fry", calories: 112, protein: 51).nutritionLooksWrong, "51 g protein is 204 cal on its own")
        XCTAssertNil(dish("Chicken For Stir Fry", calories: 112, protein: 51).proteinPer100Cal, "so no per-100-cal figure")
        XCTAssertFalse(dish("Tuscan Chicken", calories: 381, protein: 43).nutritionLooksWrong)
    }

    /// Every allergen label in Dining's feed (four weeks of it, October to January) is one the app knows. Peanuts were
    /// missing: "Rice Noodle Stir-Fry with Thai Peanut Sauce" read "Contains sesame, soy" and couldn't be hidden.
    func testEveryAllergenDiningLabelsIsKnown() {
        let feed: Set<String> = ["dairy", "egg", "peanuts", "soy", "wheat", "sesame", "fish", "shellfish", "mustard", "coconut",
                                 "pork", "alcohol"]
        XCTAssertEqual(Set(Allergen.allCases.map(\.rawValue)), feed)

        let prefs = Preferences.shared
        let saved = (prefs.avoid, prefs.require, prefs.filtersPaused)
        defer { (prefs.avoid, prefs.require, prefs.filtersPaused) = saved }
        let stirFry = dish("Rice Noodle Stir-Fry with Thai Peanut Sauce", tags: ["gluten-free", "halal", "peanuts", "sesame", "soy", "vegan"])
        XCTAssertEqual(stirFry.allergens, [.peanuts, .soy, .sesame])
        prefs.avoid = ["peanuts"]; prefs.require = []; prefs.filtersPaused = false
        XCTAssertFalse(prefs.allows(stirFry), "hiding peanuts hides it")
        XCTAssertEqual(prefs.filterSummary, "no peanuts")
    }

    /// Stations in your order (Me → Stations): Dining's split names rank together, unranked ones keep Dine's order, and
    /// a station Dining adds later shows up at the end of the list to rank.
    func testStationOrder() {
        XCTAssertEqual(StationOrder.key(for: "Farmstand North"), "Farmstand")
        XCTAssertEqual(StationOrder.key(for: "Late Night Grill"), "Grill")
        XCTAssertEqual(StationOrder.key(for: "Late Night Ma's"), "Ma Thayer's")
        XCTAssertEqual(StationOrder.key(for: "Hearth"), "Hearth")

        let dine = ["Desserts", "Ma Thayer's", "Grill", "Bakery", "Salad Bar"]
        XCTAssertEqual(StationOrder.sorted(dine, by: nil) { $0 }, dine, "until you move one, Dine keeps its own order")
        XCTAssertEqual(StationOrder.sorted(dine, by: ["Grill", "Bakery"]) { $0 }, ["Grill", "Bakery", "Desserts", "Ma Thayer's", "Salad Bar"])
        XCTAssertEqual(StationOrder.sorted(["Late Night Grill", "Hearth"], by: ["hearth", "grill"]) { StationOrder.key(for: $0) }, ["Hearth", "Late Night Grill"])

        XCTAssertEqual(StationOrder.list(saved: nil), StationOrder.defaults)
        XCTAssertEqual(StationOrder.list(saved: ["Grill"], seen: ["Waffle Bar"]).prefix(1), ["Grill"])
        XCTAssertEqual(StationOrder.list(saved: ["Grill"], seen: ["Waffle Bar"]).last, "Waffle Bar")
        XCTAssertEqual(Set(StationOrder.list(saved: ["Grill"])), Set(StationOrder.defaults), "nothing goes missing")
    }

    /// A phone's saved settings from before stations could be ranked still load, diet and foods included: a new
    /// setting missing from the saved copy must not fail the whole thing.
    func testOlderSavedSettingsStillLoad() {
        let old = #"{"avoid":["dairy"],"require":[],"watches":["Steak"],"requests":[]}"#.data(using: .utf8)!
        let loaded = Preferences.decodedForTests(old)
        XCTAssertEqual(loaded?.avoid, ["dairy"])
        XCTAssertEqual(loaded?.watches, ["Steak"])
        XCTAssertNil(loaded?.stationOrder ?? nil)
        let new = #"{"avoid":[],"require":[],"watches":[],"requests":[],"stationOrder":["Grill","Desserts"]}"#.data(using: .utf8)!
        XCTAssertEqual(Preferences.decodedForTests(new)?.stationOrder, ["Grill", "Desserts"])
    }

    /// The diet filter: what it hides, and how it treats dishes Dining didn't label.
    func testTheDietFilter() {
        let prefs = Preferences.shared
        let saved = (prefs.avoid, prefs.require, prefs.filtersPaused)
        defer { (prefs.avoid, prefs.require, prefs.filtersPaused) = saved }

        let cheesecake = dish("Key Lime Cheesecake", tags: ["vegetarian", "dairy", "egg", "wheat"])
        let curry = dish("Tofu Mango Curry", tags: ["vegan", "gluten-free", "soy"])
        let crisp = dish("Apple Crisp", tags: [])

        prefs.avoid = ["dairy"]; prefs.require = []; prefs.filtersPaused = false
        XCTAssertFalse(prefs.allows(cheesecake), "dairy is hidden")
        XCTAssertTrue(prefs.allows(curry))
        XCTAssertTrue(prefs.allows(crisp), "an unlabeled dish isn't hidden by an allergen filter…")
        XCTAssertTrue(prefs.notLabeled(crisp), "…but it's marked Not labeled")
        XCTAssertEqual(prefs.accessibilityNotes(crisp), "Allergens not labeled", "and VoiceOver says so")
        XCTAssertFalse(prefs.notLabeled(curry))

        prefs.avoid = []; prefs.require = ["vegetarian"]
        XCTAssertTrue(prefs.allows(curry), "vegan counts as vegetarian")
        XCTAssertFalse(prefs.allows(crisp), "an unlabeled dish can't be shown as vegetarian")

        prefs.filtersPaused = true
        XCTAssertTrue(prefs.allows(cheesecake), "Show all shows everything")
        XCTAssertFalse(prefs.notLabeled(crisp), "and doesn't mark anything while the filter is off")
    }

    /// A food you follow on the menu: found the way alerts find it, and said in one line.
    func testYourFoodsLine() {
        let prefs = Preferences.shared
        let saved = prefs.watches
        defer { prefs.watches = saved }
        prefs.watches = ["steak", "Pad Thai"]
        let pepper = dish("Pepper Steak", station: "Grill"), padThai = dish("Pad Thai", station: "Herbivore")
        let salad = dish("Garden Salad")
        XCTAssertEqual(prefs.followedFoods(in: [salad, pepper, padThai]).map(\.name), ["Pepper Steak", "Pad Thai"],
                       "\"steak\" finds Pepper Steak, like alerts")
        XCTAssertNil(Preferences.yourFoodsLine([]))
        XCTAssertEqual(Preferences.yourFoodsLine([padThai]), "Pad Thai at Herbivore")
        XCTAssertEqual(Preferences.yourFoodsLine([pepper, padThai]), "Pepper Steak at Grill, Pad Thai at Herbivore")
        XCTAssertEqual(Preferences.yourFoodsLine([pepper, padThai, dish("Steak Fries")]), "Pepper Steak at Grill, and 2 more")
        XCTAssertEqual(Preferences.yourFoodsLine([padThai, padThai]), "Pad Thai at Herbivore", "a dish at two stations is one food")
    }

    func testDietCodes() {
        let vegan = dish("Tofu", tags: ["vegan", "gluten-free"])
        XCTAssertEqual(vegan.diets, [.vegan, .vegetarian, .glutenFree], "vegan is also vegetarian")
        XCTAssertTrue(vegan.hasAllergenInfo)
        XCTAssertFalse(dish("Apple Crisp").hasAllergenInfo)
    }

    /// A saved menu only gets the "Couldn't update" note once it came from Dining more than two hours ago.
    func testASavedMenuIsOutOfDateAfterTwoHours() {
        let now = Date.now
        XCTAssertFalse(MenuStore.isOld(now.addingTimeInterval(-10 * 60), now: now))
        XCTAssertFalse(MenuStore.isOld(now.addingTimeInterval(-(2 * 3600 - 60)), now: now), "1 hour 59 minutes is fine")
        XCTAssertTrue(MenuStore.isOld(now.addingTimeInterval(-(2 * 3600 + 60)), now: now), "2 hours 1 minute is old")
        XCTAssertTrue(MenuStore.isOld(nil, now: now), "a copy from before the app kept times counts as old")
    }

    /// A saved week is used as it is for 12 hours, then fetched again (Dining's feed is slow, and a posted menu
    /// doesn't change).
    func testASavedWeekIsReusedForTwelveHours() {
        let now = Date.now
        XCTAssertTrue(MenuStore.canReuse(now.addingTimeInterval(-3 * 3600), now: now))
        XCTAssertTrue(MenuStore.canReuse(now.addingTimeInterval(-(12 * 3600 - 60)), now: now), "11 hours 59 minutes")
        XCTAssertFalse(MenuStore.canReuse(now.addingTimeInterval(-(12 * 3600 + 60)), now: now), "12 hours 1 minute")
        XCTAssertFalse(MenuStore.canReuse(nil, now: now), "never fetched")
    }

    /// The day on screen came back empty (Dining hadn't posted it): checked again after half an hour, not 12 hours.
    func testAnEmptyDayIsCheckedAgainAfterHalfAnHour() {
        let now = Date.now
        XCTAssertTrue(MenuStore.canReuse(now.addingTimeInterval(-20 * 60), dayIsEmpty: true, now: now))
        XCTAssertFalse(MenuStore.canReuse(now.addingTimeInterval(-31 * 60), dayIsEmpty: true, now: now))
        XCTAssertTrue(MenuStore.canReuse(now.addingTimeInterval(-31 * 60), dayIsEmpty: false, now: now), "a posted day waits 12 hours")
    }

    /// Ahead of time: this week and next on Wi-Fi, only this week on cellular (each meal's week is up to 2 MB).
    func testPrefetchOnCellularIsOnlyThisWeek() {
        let now = Date.now
        XCTAssertEqual(MenuStore.prefetchWeeks(from: now, onCellular: true), [now])
        XCTAssertEqual(MenuStore.prefetchWeeks(from: now, onCellular: false), [now, FoCoCalendar.adding(days: 7, to: now)])
    }
}
