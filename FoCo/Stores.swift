import Foundation
import Network
import Observation

/// Whether the phone is on cellular, a personal hotspot, or Low Data Mode, so the big menu downloads can wait for
/// Wi-Fi. Started when the app launches, so it knows by the time it's asked.
enum Connection {
    private static let monitor: NWPathMonitor = {
        let monitor = NWPathMonitor()
        monitor.start(queue: DispatchQueue(label: "Connection"))
        return monitor
    }()

    static func start() { _ = monitor }
    static var isExpensive: Bool { monitor.currentPath.isExpensive || monitor.currentPath.isConstrained }
}

@MainActor @Observable
final class MenuStore {
    static let shared = MenuStore()

    private(set) var menus: [String: [FoodItem]] = [:]
    private(set) var inFlight: Set<String> = []
    private(set) var errors: [String: String] = [:]
    /// When each week's menu last came from Dining, saved with the menus.
    private var updatedAt: [String: Date] = [:]
    /// Dining doesn't change a menu once it's posted, and its feed is slow (3 to 6 seconds and up to 2 MB for one
    /// meal's week), so a saved week is used for this long before it's fetched again. Pulling down always fetches.
    static let reuseFor: TimeInterval = 12 * 60 * 60
    /// A saved copy only gets the "Couldn't update" note when refreshing fails and it's older than this.
    static let outOfDateAfter: TimeInterval = 2 * 60 * 60

    /// The saved menus and when each week came from Dining, in one file so they can't disagree.
    private struct Saved: Codable {
        var menus: [String: [FoodItem]]
        var updatedAt: [String: Date]
    }

    private static var cacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("menus.v4.json")
    }
    /// Before the app kept times: menus only (they count as old, so they're shown and fetched again).
    private static var oldCacheURL: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("menus.v3.json")
    }

    private init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-menuOffline") { return }   // UI tests: no saved menus either
        // UI tests start clean: no menus saved by an earlier test (a sample week, or the live one), which would now be
        // reused for 12 hours.
        if ProcessInfo.processInfo.arguments.contains("-resetForUITests") {
            try? FileManager.default.removeItem(at: Self.cacheURL)
            try? FileManager.default.removeItem(at: Self.oldCacheURL)
        }
        #endif
        if let data = try? Data(contentsOf: Self.cacheURL), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            menus = saved.menus
            updatedAt = saved.updatedAt
        } else if let data = try? Data(contentsOf: Self.oldCacheURL),
                  let cached = try? JSONDecoder().decode([String: [FoodItem]].self, from: data) {
            menus = cached
        }
        #if DEBUG
        // UI tests: the saved menus came from Dining this many hours ago.
        let hoursAgo = UserDefaults.standard.double(forKey: "menuSavedHoursAgo")
        if hoursAgo > 0 { updatedAt = updatedAt.mapValues { _ in .now.addingTimeInterval(-hoursAgo * 3600) } }
        #endif
    }

    static func key(_ day: String, _ source: String) -> String { "\(day)|\(source)" }

    private static func weekKey(_ date: Date, _ source: String) -> String {
        "\(FoCoCalendar.dayString(FoCoCalendar.weekStart(date)))|\(source)"
    }

    func items(on date: Date, meal: Meal) -> [FoodItem]? {
        menus[Self.key(FoCoCalendar.dayString(date), meal.rawValue)]
    }

    /// Every station in the saved menus, by the name it's ranked by (for Me → Stations).
    var stationKeys: [String] {
        var seen = Set<String>()
        return menus.filter { !$0.key.hasSuffix("|" + MenuSource.saladBar) }.values.joined()
            .map { StationOrder.key(for: $0.station) }
            .filter { $0 != "Foco" && seen.insert($0.lowercased()).inserted }
            .sorted()
    }

    func saladBar(on date: Date) -> [FoodItem] {
        menus[Self.key(FoCoCalendar.dayString(date), MenuSource.saladBar)] ?? []
    }

    func isLoading(_ date: Date, _ meal: Meal) -> Bool { inFlight.contains(Self.weekKey(date, meal.rawValue)) }
    func error(_ date: Date, _ meal: Meal) -> String? { errors[Self.weekKey(date, meal.rawValue)] }

    /// Refreshing failed and the saved copy came from Dining more than two hours ago.
    func isOutOfDate(_ date: Date, _ meal: Meal, now: Date = .now) -> Bool {
        let wk = Self.weekKey(date, meal.rawValue)
        return errors[wk] != nil && Self.isOld(updatedAt[wk], now: now)
    }

    /// A copy with no time saved (from before the app kept one) counts as old.
    static func isOld(_ updated: Date?, now: Date) -> Bool {
        guard let updated else { return true }
        return now.timeIntervalSince(updated) > outOfDateAfter
    }

    /// A day Dining hadn't posted yet when its week was fetched: checked again after this, in case it's up now.
    static let recheckEmptyAfter: TimeInterval = 30 * 60

    /// A week fetched within the last 12 hours is used as it is, unless the day on screen came back empty and it's
    /// been half an hour.
    static func canReuse(_ updated: Date?, dayIsEmpty: Bool = false, now: Date) -> Bool {
        guard let updated else { return false }
        return now.timeIntervalSince(updated) < (dayIsEmpty ? recheckEmptyAfter : reuseFor)
    }

    /// Everything coming up, ahead of time, so switching meals or days doesn't wait on Dining: the meal the menu opens
    /// on first, then the rest. Weeks fetched in the last 12 hours are skipped, so this is cheap to call whenever the
    /// app opens.
    func prefetch() async {
        let opening = Meal.menuToOpen()
        await load(date: opening.day, meal: opening.meal)
        await loadWeeks(Self.prefetchWeeks(from: .now, onCellular: Connection.isExpensive))
    }

    /// On Wi-Fi, this week and next (the next 7 days). On cellular, a hotspot or Low Data Mode, just this week: each
    /// meal's week is up to 2 MB. (Next week still loads when it's opened, searched, or has a food alert.)
    static func prefetchWeeks(from now: Date, onCellular: Bool) -> [Date] {
        onCellular ? [now] : [now, FoCoCalendar.adding(days: 7, to: now)]
    }

    /// The meal on screen: a day that came back empty is checked again after half an hour.
    func load(date: Date, meal: Meal, force: Bool = false) async {
        async let main: Void = load(date: date, source: meal.rawValue, force: force, recheckIfEmpty: true)
        if meal.includesSaladBar {
            async let salad: Void = load(date: date, source: MenuSource.saladBar, force: force, recheckIfEmpty: true)
            _ = await (main, salad)
        } else {
            await main
        }
    }

    private func load(date: Date, source: String, force: Bool, recheckIfEmpty: Bool = false) async {
        let wk = Self.weekKey(date, source)
        let dayIsEmpty = recheckIfEmpty && (menus[Self.key(FoCoCalendar.dayString(date), source)]?.isEmpty ?? true)
        if inFlight.contains(wk) || (!force && Self.canReuse(updatedAt[wk], dayIsEmpty: dayIsEmpty, now: .now)) { return }
        inFlight.insert(wk)
        defer { inFlight.remove(wk) }
        do {
            let week = try await NutrisliceAPI.fetchWeek(source: source, date: date)
            for (day, items) in week { menus[Self.key(day, source)] = items }
            errors[wk] = nil
            updatedAt[wk] = .now
            saveCache()
        } catch {
            errors[wk] = "Couldn't load. Pull to retry."
        }
    }

    /// Loads this week and next week for every meal, which covers the next 7 days.
    func loadUpcoming(force: Bool = false) async {
        await loadWeeks([.now, FoCoCalendar.adding(days: 7, to: .now)], force: force)
    }

    private func loadWeeks(_ dates: [Date], force: Bool = false) async {
        await withTaskGroup(of: Void.self) { group in
            for meal in Meal.allCases {
                for date in dates {
                    group.addTask { await self.load(date: date, source: meal.rawValue, force: force) }
                }
            }
        }
    }

    private func upcoming(days: Int) -> [(day: String, meal: Meal, items: [FoodItem])] {
        let start = FoCoCalendar.startOfDay(.now)
        var out: [(String, Meal, [FoodItem])] = []
        for offset in 0..<days {
            let day = FoCoCalendar.dayString(FoCoCalendar.adding(days: offset, to: start))
            for meal in Meal.allCases where !(offset == 0 && meal.isOverToday) {
                if let items = menus[Self.key(day, meal.rawValue)] { out.append((day, meal, items)) }
            }
        }
        return out
    }

    func matches(for keywords: [String], days: Int = 7) -> [MenuMatch] {
        upcoming(days: days).flatMap { slot in
            keywords.compactMap { keyword in
                let hits = slot.items.filter { FoodClassifier.matches($0.name, keyword: keyword) }
                return hits.isEmpty ? nil : MenuMatch(day: slot.day, meal: slot.meal, keyword: keyword, items: hits)
            }
        }
    }

    func search(_ query: String, days: Int = 7) -> [SearchHit] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        return upcoming(days: days).flatMap { slot in
            slot.items
                .filter { $0.name.localizedCaseInsensitiveContains(q) || $0.station.localizedCaseInsensitiveContains(q) }
                .map { SearchHit(day: slot.day, meal: slot.meal, item: $0) }
        }
    }

    /// The menus on disk, written off the main thread (the file is a couple of megabytes, and a prefetch saves nine
    /// times within seconds), one write after another so an older copy never lands last.
    private var lastSave: Task<Void, Never>?

    private func saveCache() {
        let cutoff = FoCoCalendar.dayString(FoCoCalendar.adding(days: -7, to: .now))
        // Weeks start up to 6 days before the cutoff day, so keep two weeks of times.
        let weekCutoff = FoCoCalendar.dayString(FoCoCalendar.adding(days: -14, to: .now))
        let saved = Saved(menus: menus.filter { $0.key >= cutoff }, updatedAt: updatedAt.filter { $0.key >= weekCutoff })
        let url = Self.cacheURL, old = Self.oldCacheURL
        let previous = lastSave
        lastSave = Task.detached(priority: .utility) {
            await previous?.value
            guard let data = try? JSONEncoder().encode(saved) else { return }
            try? data.write(to: url, options: .atomic)
            try? FileManager.default.removeItem(at: old)
        }
    }
}

@MainActor @Observable
final class Preferences {
    static let shared = Preferences()

    var avoid: Set<String> { didSet { save() } }
    var require: Set<String> { didSet { save() } }
    var watches: [String] { didSet { save() } }
    /// Your order for Foco's stations (StationOrder); nil until you move one, and Dine keeps its own order.
    var stationOrder: [String]? { didSet { save() } }
    /// Requests from before they went to Dining through the server. Only read once, to follow those foods.
    private var requests: [FoodRequest] { didSet { save() } }
    /// Lets you peek at the full menu without losing your diet settings.
    var filtersPaused = false

    private struct Snapshot: Codable {
        var avoid: Set<String> = []
        var require: Set<String> = []
        var watches: [String] = []
        var requests: [FoodRequest] = []
        /// Optional, so a copy saved before stations could be ranked still loads (a missing key would fail the whole
        /// snapshot, and with it your diet).
        var stationOrder: [String]? = nil
    }

    private static let defaultsKey = "preferences.v1"

    /// What a saved copy holds, for tests: an older one (without newer settings) has to keep its diet.
    static func decodedForTests(_ data: Data) -> (avoid: Set<String>, watches: [String], stationOrder: [String]?)? {
        (try? JSONDecoder().decode(Snapshot.self, from: data)).map { ($0.avoid, $0.watches, $0.stationOrder) }
    }

    private init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-resetForUITests") {
            // Not "tab": the app picks the tab at every launch (FoCoApp.init), before this store is first used.
            for key in [Self.defaultsKey, "onboarded", "goingLoud", "shareWith", "deviceToken", "headingSide"] {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
        #endif
        let s = UserDefaults.standard.data(forKey: Self.defaultsKey)
            .flatMap { try? JSONDecoder().decode(Snapshot.self, from: $0) } ?? Snapshot()
        avoid = s.avoid
        require = s.require
        watches = s.watches
        stationOrder = s.stationOrder
        requests = s.requests
        // Requested foods used to be followed invisibly, so they couldn't be unfollowed. Move them into the visible list once.
        if !UserDefaults.standard.bool(forKey: "requestsFoldedIntoWatches") {
            for r in requests where !isWatching(r.food) { watches.append(r.food) }
            UserDefaults.standard.set(true, forKey: "requestsFoldedIntoWatches")
            save()   // didSet doesn't run inside init
        }
    }

    private func save() {
        let s = Snapshot(avoid: avoid, require: require, watches: watches, requests: requests, stationOrder: stationOrder)
        if let data = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(data, forKey: Self.defaultsKey)
        }
    }

    var hasFilters: Bool { !avoid.isEmpty || !require.isEmpty }
    var filtering: Bool { hasFilters && !filtersPaused }

    var filterSummary: String {
        var parts: [String] = []
        if !require.isEmpty { parts.append(Diet.allCases.filter { require.contains($0.rawValue) }.map(\.title).joined(separator: ", ") + " only") }
        if !avoid.isEmpty { parts.append("no " + Allergen.allCases.filter { avoid.contains($0.rawValue) }.map { $0.title.lowercased() }.joined(separator: ", ")) }
        return parts.joined(separator: " · ")
    }

    /// Everything that should trigger an alert.
    var alertKeywords: [String] {
        var seen = Set<String>()
        return watches.filter { seen.insert($0.lowercased()).inserted }
    }

    func follow(_ name: String) {
        if !isWatching(name) { watches.append(name) }
        SocialStore.shared.noteUse(.alert)
    }

    func unfollow(_ name: String) {
        watches.removeAll { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    /// A dish Dining didn't label, shown while you're filtering: marked "Not labeled" everywhere it appears (and read out
    /// by VoiceOver), never shown as if it passed your filter.
    func notLabeled(_ item: FoodItem) -> Bool { filtering && !item.hasAllergenInfo }

    /// What VoiceOver says after a dish's name: whether you get alerts for it, and whether Dining labeled it.
    func accessibilityNotes(_ item: FoodItem) -> String {
        [isWatching(item.name) ? "Alert on" : nil, notLabeled(item) ? "Allergens not labeled" : nil].compactMap { $0 }.joined(separator: ", ")
    }

    func allows(_ item: FoodItem) -> Bool {
        guard filtering else { return true }
        return fitsDiet(item)
    }

    /// Whether a dish fits your diet, even while the filter is set aside ("Showing everything").
    func fitsDiet(_ item: FoodItem) -> Bool {
        var tags = item.tags
        if tags.contains("vegan") { tags.insert("vegetarian") }
        return avoid.isDisjoint(with: tags) && require.isSubset(of: tags)
    }

    /// The dishes in a meal that a food alert would fire for (the same matching as alerts: "steak" finds Pepper Steak).
    func followedFoods(in items: [FoodItem]) -> [FoodItem] {
        let keywords = alertKeywords
        return items.filter { item in keywords.contains { FoodClassifier.matches(item.name, keyword: $0) } }
    }

    /// The line at the top of the menu when foods you follow are on, just what and where (Ethan): "Pad Thai at
    /// Herbivore", "Pepper Steak at Grill, Pad Thai at Herbivore", "Pepper Steak at Grill, and 2 more".
    static func yourFoodsLine(_ items: [FoodItem]) -> String? {
        var seen = Set<String>()
        let foods = items.filter { seen.insert($0.name.lowercased()).inserted }.map { "\($0.name) at \($0.station)" }
        switch foods.count {
        case 0: return nil
        case 1, 2: return foods.joined(separator: ", ")
        default: return "\(foods[0]), and \(foods.count - 1) more"
        }
    }

    func isWatching(_ name: String) -> Bool {
        watches.contains { $0.caseInsensitiveCompare(name) == .orderedSame }
    }

    func toggleWatch(_ name: String) {
        if let i = watches.firstIndex(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) {
            watches.remove(at: i)
        } else {
            watches.append(name)
            SocialStore.shared.noteUse(.alert)
        }
    }
}
