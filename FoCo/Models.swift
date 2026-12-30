import Foundation

enum Meal: String, CaseIterable, Identifiable, Codable {
    case breakfast, lunch, dinner
    case lateNight = "late-night"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .lateNight: "Late Night"
        }
    }

    var symbol: String {
        switch self {
        case .breakfast: "sunrise"
        case .lunch: "sun.max"
        case .dinner: "sunset"
        case .lateNight: "moon.stars"
        }
    }

    /// The salad bar is published as its own "all-day" menu; it's shown inside lunch and dinner.
    var includesSaladBar: Bool { self == .lunch || self == .dinner }

    static var current: Meal { current(at: .now) }

    /// The meal being served at a time, or the next one (Late Night from 8:30 PM to 1:30 AM).
    static func current(at date: Date) -> Meal {
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: date)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        switch minutes {
        case 90..<(11 * 60): return .breakfast
        case (11 * 60)..<(16 * 60): return .lunch
        case (16 * 60)..<(20 * 60 + 30): return .dinner
        default: return .lateNight
        }
    }

    /// The meal and the day whose menu to open on. Dining files Late Night under the evening it starts, so between
    /// midnight and 1:30 AM the Late Night being served is the previous day's.
    static func menuToOpen(at date: Date = .now) -> (meal: Meal, day: Date) {
        let meal = current(at: date)
        let today = FoCoCalendar.startOfDay(date)
        let hour = FoCoCalendar.cal.component(.hour, from: date)
        return (meal, meal == .lateNight && hour < 2 ? FoCoCalendar.adding(days: -1, to: today) : today)
    }

    /// Dining periods from Dartmouth Dining, in minutes after midnight; late night runs past midnight.
    private var startMinute: Int {
        switch self {
        case .breakfast: 7 * 60 + 30
        case .lunch: 11 * 60
        case .dinner: 16 * 60
        case .lateNight: 21 * 60 + 30
        }
    }

    private var endMinute: Int {
        switch self {
        case .breakfast: 11 * 60
        case .lunch: 16 * 60
        case .dinner: 20 * 60 + 30
        case .lateNight: 24 * 60 + 90
        }
    }

    /// The meal Foco is serving right now, if any, and when it ends.
    static func serving(at date: Date = .now) -> (meal: Meal, ends: Date)? {
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: date)
        var minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if minutes < 90 { minutes += 24 * 60 }
        guard let meal = allCases.first(where: { minutes >= $0.startMinute && minutes < $0.endMinute }) else { return nil }
        return (meal, date.addingTimeInterval(Double(meal.endMinute - minutes) * 60))
    }

    /// The meal Foco serves at a time, or nil when it's closed (8:30–9:30 PM and 1:30–7:30 AM).
    static func at(_ date: Date) -> Meal? { serving(at: date)?.meal }

    var isOverToday: Bool {
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: .now)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return minutes >= 90 && minutes >= endMinute
    }

    /// When a "this food is on the menu" alert fires, relative to the day it's served.
    var alertTime: (dayOffset: Int, hour: Int) {
        switch self {
        case .breakfast: (-1, 20)
        case .lunch: (0, 9)
        case .dinner: (0, 15)
        case .lateNight: (0, 19)
        }
    }

    var alertTimeDescription: String {
        switch self {
        case .breakfast: "8 PM the night before"
        case .lunch: "9 AM"
        case .dinner: "3 PM"
        case .lateNight: "7 PM"
        }
    }
}

enum MenuSource {
    static let saladBar = "all-day"
    static func key(_ meal: Meal) -> String { meal.rawValue }
}

struct FoodItem: Identifiable, Hashable, Codable {
    let id: String
    let name: String
    let station: String
    let calories: Double?
    let protein: Double?
    let carbs: Double?
    let fat: Double?
    let fiber: Double?
    let sugar: Double?
    let sodium: Double?
    let serving: String?
    let ingredients: String?
    let tags: Set<String>
    let isMain: Bool

    var isDessert: Bool { FoodClassifier.isDessert(name: name, station: station) }

    /// Protein alone is 4 cal/g, so protein calories can't exceed total calories.
    var nutritionLooksWrong: Bool {
        guard let c = calories, let p = protein else { return false }
        return p * 4 > c * 1.15
    }

    var proteinPer100Cal: Double? {
        guard !nutritionLooksWrong, let c = calories, let p = protein, c > 0 else { return nil }
        return p / c * 100
    }

    var macroLine: String? {
        var parts: [String] = []
        if let calories { parts.append("\(Int(calories)) cal") }
        if let protein { parts.append("\(Int(protein))g protein") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    var diets: [Diet] { Diet.allCases.filter { tags.contains($0.rawValue) || ($0 == .vegetarian && tags.contains("vegan")) } }
    var allergens: [Allergen] { Allergen.allCases.filter { tags.contains($0.rawValue) } }
    var hasAllergenInfo: Bool { !tags.isEmpty }
}

/// Dining's labels, by the slugs its feed uses. Peanuts are labeled (every dish with peanuts as an ingredient carries
/// it); tree nuts never are.
enum Allergen: String, CaseIterable, Identifiable {
    case dairy, egg, peanuts, soy, wheat, sesame, fish, shellfish, mustard, coconut, pork, alcohol
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum Diet: String, CaseIterable, Identifiable {
    case vegan, vegetarian
    case glutenFree = "gluten-free"
    case halal, kosher
    var id: String { rawValue }
    var title: String {
        switch self {
        case .glutenFree: "Gluten Free"
        default: rawValue.capitalized
        }
    }
    var short: String {
        switch self {
        case .vegan: "VG"
        case .vegetarian: "V"
        case .glutenFree: "GF"
        case .halal: "H"
        case .kosher: "K"
        }
    }
}

struct FoodRequest: Identifiable, Codable, Hashable {
    var id = UUID()
    var food: String
    var meal: Meal?
    var note: String
    var created = Date()
}

struct MenuMatch: Identifiable, Hashable {
    let day: String
    let meal: Meal
    let keyword: String
    let items: [FoodItem]
    var id: String { "\(day)|\(meal.rawValue)|\(keyword)" }

    var date: Date? { FoCoCalendar.date(from: day) }

    var fireDate: Date? {
        guard let date else { return nil }
        let t = meal.alertTime
        guard let shifted = FoCoCalendar.cal.date(byAdding: .day, value: t.dayOffset, to: date) else { return nil }
        return FoCoCalendar.cal.date(bySettingHour: t.hour, minute: 0, second: 0, of: shifted)
    }
}

struct SearchHit: Identifiable, Hashable {
    let day: String
    let meal: Meal
    let item: FoodItem
    var id: String { item.id }
    var date: Date { FoCoCalendar.date(from: day) ?? .now }
}

/// The order you like Foco's stations in (Me → Stations, and a step of setup): Dine shows them that way, desserts and
/// the salad bar included. Until you move one, Dine keeps its own order.
enum StationOrder {
    /// Foco's stations in Dine's own order: desserts, the stations with main dishes, the rest, then the salad bar.
    static let defaults = ["Desserts", "Ma Thayer's", "Herbivore", "Hearth", "Grill", "Pavilion", "Sauté Fresh", "A9",
                           "Deli", "Soups", "Bakery", "Farmstand", "Salad Bar"]

    /// The name a station is ranked by. Dining splits some by place or time: Farmstand North, South and East are
    /// Farmstand; Late Night Grill is the Grill; Late Night Ma's is Ma Thayer's.
    static func key(for station: String) -> String {
        let s = station.trimmingCharacters(in: .whitespaces)
        let lower = s.lowercased()
        if lower.hasPrefix("farmstand") { return "Farmstand" }
        if lower == "late night grill" { return "Grill" }
        if lower == "late night ma's" || lower == "late night ma’s" { return "Ma Thayer's" }
        return s
    }

    /// The list to rank: yours, or Dine's own, with any station Dining adds later at the end.
    static func list(saved: [String]?, seen: [String] = []) -> [String] {
        var out = saved ?? defaults
        for name in defaults + seen where !out.contains(where: { same($0, name) }) { out.append(name) }
        return out
    }

    /// Things in your order first, then the rest as they came. Stable, so unranked stations keep Dine's order.
    static func sorted<T>(_ items: [T], by saved: [String]?, key: (T) -> String) -> [T] {
        guard let saved, !saved.isEmpty else { return items }
        func rank(_ item: T) -> Int { saved.firstIndex { same($0, key(item)) } ?? saved.count }
        return items.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }

    private static func same(_ a: String, _ b: String) -> Bool { a.caseInsensitiveCompare(b) == .orderedSame }
}

/// When Foco is open: 7:30 AM to 8:30 PM, then Late Night 9:30 PM to 1:30 AM.
enum FoCoHours {
    static func isOpen(at date: Date) -> Bool { Meal.at(date) != nil }

    /// How long a check-in lasts, by hand or automatic: until the meal ends, but at least 30 minutes and at most two hours.
    static func stayMinutes(at date: Date) -> Int {
        guard let serving = Meal.serving(at: date) else { return 30 }
        return max(30, min(120, Int(serving.ends.timeIntervalSince(date) / 60)))
    }

    /// "Foco is closed at 9:00 PM" / "Late Night starts at 9:30 PM.", for the popup when you pick a closed time.
    static func closedTitle(at date: Date) -> String {
        "Foco is closed at \(date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: FoCoCalendar.tz)))"
    }

    static func closedMessage(at date: Date) -> String {
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: date)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        if minutes >= 20 * 60 + 30 && minutes < 21 * 60 + 30 {
            return "Late Night starts at 9:30 PM."
        }
        return "Opens at 7:30 AM."
    }

    /// What opens next while Foco is closed: "Late Night at 9:30 PM" between dinner and late night, else breakfast.
    /// When Foco next opens: 9:30 PM between dinner and Late Night, otherwise 7:30 AM (today before breakfast,
    /// tomorrow after Late Night ends).
    static func nextOpeningTime(after date: Date) -> Date {
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: date)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let lateNight = minutes >= 20 * 60 + 30 && minutes < 21 * 60 + 30
        var opens = FoCoCalendar.cal.date(bySettingHour: lateNight ? 21 : 7, minute: 30, second: 0, of: date) ?? date
        if opens <= date { opens = FoCoCalendar.adding(days: 1, to: opens) }
        return opens
    }

    static func nextOpening(after date: Date) -> String {
        let c = FoCoCalendar.cal.dateComponents([.hour, .minute], from: date)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        return minutes >= 20 * 60 + 30 && minutes < 21 * 60 + 30 ? "Late Night at 9:30 PM" : "Breakfast at 7:30 AM"
    }
}

enum FoCoCalendar {
    static let tz = TimeZone(identifier: "America/New_York")!

    static let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = tz
        c.firstWeekday = 1
        return c
    }()

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = cal
        f.timeZone = tz
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func dayString(_ d: Date) -> String { dayFormatter.string(from: d) }
    static func date(from s: String) -> Date? { dayFormatter.date(from: s) }
    static func startOfDay(_ d: Date) -> Date { cal.startOfDay(for: d) }
    static func weekStart(_ d: Date) -> Date { cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d }
    static func adding(days: Int, to d: Date) -> Date { cal.date(byAdding: .day, value: days, to: d) ?? d }

    /// "today", "tomorrow", or "on Thursday" — for use mid-sentence.
    static func phrase(_ d: Date) -> String {
        let r = relativeName(d)
        return r == "Today" || r == "Tomorrow" ? r.lowercased() : "on \(r)"
    }

    static func relativeName(_ d: Date) -> String {
        if cal.isDateInToday(d) { return "Today" }
        if cal.isDateInTomorrow(d) { return "Tomorrow" }
        return d.formatted(Date.FormatStyle(timeZone: tz).weekday(.wide))
    }
}
