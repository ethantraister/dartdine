import SwiftUI

struct MenuView: View {
    @Environment(MenuStore.self) private var store
    @Environment(Preferences.self) private var prefs
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tabIsActive) private var active
    @State private var leftAt: Date?
    @State private var date = FoCoCalendar.startOfDay(.now)
    @State private var meal = UserDefaults.standard.string(forKey: "meal").flatMap(Meal.init) ?? .current
    @State private var query = ""
    @State private var searchOpen = false
    @FocusState private var searchFocused: Bool
    @State private var showAlerts = false
    @State private var bar = TabBarState.shared
    private var searching: Bool { query.trimmingCharacters(in: .whitespaces).count >= 2 }

    @Environment(SocialStore.self) private var socialStore

    private var allItems: [FoodItem]? { store.items(on: date, meal: meal) }

    private var visible: [FoodItem] { (allItems ?? []).filter(prefs.allows) }
    private var saladBar: [FoodItem] { meal.includesSaladBar ? store.saladBar(on: date).filter(prefs.allows) : [] }

    /// Today's desserts, once each (the same cookie can be at two stations).
    private var desserts: [FoodItem] {
        var seen = Set<String>()
        return visible.filter { $0.isDessert && seen.insert($0.name.lowercased()).inserted }
    }

    /// Each station's main dishes up front and everything else under "More". Desserts are in their own section.
    private struct Station: Identifiable {
        let name: String
        var mains: [FoodItem] = []
        var more: [FoodItem] = []
        var id: String { name }
    }

    private var stations: [Station] {
        var order: [String] = []
        var byName: [String: Station] = [:]
        for item in visible where !item.isDessert {
            if byName[item.station] == nil { order.append(item.station); byName[item.station] = Station(name: item.station) }
            if item.isMain { byName[item.station]!.mains.append(item) } else { byName[item.station]!.more.append(item) }
        }
        return order.compactMap { byName[$0] }
    }

    var body: some View {
        NavigationStack {
            menuList
                .untitledPage("Menu")
                .navigationDestination(isPresented: $showAlerts) { FoodAlertsView() }
                .navigationDestination(for: FoodRoute.self) { FoodDetailView(route: $0) }
                .navigationDestination(for: StationRoute.self) { StationDishesView(route: $0) }
                .tabRoot()
                .task(id: active) { if active { socialStore.noteUse(.menu) } }
        }
        .id(bar.stackID(.menu))
        .onChange(of: bar.stackID(.menu)) { showAlerts = false }
    }

    private var menuList: some View {
        List {
            // The top of the menu, on the page rather than in a card: the meal in big type with its day and hours (tap
            // for another day), search and the food-alerts bell beside it, then the meals as tabs and the diet line.
            // While you search, the search field takes the top and the rest steps aside.
            Section {
                if searchOpen {
                    SearchField(text: $query, focused: $searchFocused, prompt: "Search this week — steak, sushi…", id: "menuSearch") {
                        searchOpen = false
                    }
                    .padding(.vertical, Space.m)
                    .listRowInsets(EdgeInsets(top: 0, leading: Space.page, bottom: 0, trailing: Space.page))
                } else {
                    header
                        .padding(.top, Space.s)
                        .listRowInsets(EdgeInsets(top: 0, leading: Space.page, bottom: 0, trailing: Space.page))
                    VStack(alignment: .leading, spacing: Space.s) {
                        MealTabs(selection: $meal)
                        if prefs.hasFilters { filterLine }
                    }
                    .padding(.bottom, Space.s)
                    .listRowInsets(EdgeInsets(top: 0, leading: Space.page, bottom: 0, trailing: Space.page))
                }
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if searching {
                SearchResults(query: query)
            } else if !searchOpen {
                content
            }
        }
        .listStyle(.insetGrouped)
        .onPage()
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await store.load(date: date, meal: meal, force: true) }
        .task(id: "\(date)\(meal)") { await store.load(date: date, meal: meal) }
        .task(id: searching) { if searching { await store.loadUpcoming() } }
        .sensoryFeedback(.selection, trigger: meal)
        .sensoryFeedback(.selection, trigger: date)
        .animation(Motion.quick, value: searchOpen)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { leftAt = .now }
            // Back after a while: show what's on now, not the meal you were looking at this morning.
            if phase == .active, let leftAt, Date.now.timeIntervalSince(leftAt) > 30 * 60 {
                date = FoCoCalendar.startOfDay(.now)
                meal = .current
            }
        }
    }

    /// The meal's name and day, with search and the bell beside them.
    private var header: some View {
        HStack(alignment: .top, spacing: Space.m) {
            title
            Spacer(minLength: 0)
            headerButtons.padding(.top, 4)
        }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meal.title)
                .font(.display)
                .foregroundStyle(Color.ink)
                .accessibilityAddTraits(.isHeader)
            DayPicker(selection: $date, meal: meal)
        }
    }

    private var headerButtons: some View {
        HStack(spacing: Space.s) {
            Button {
                searchOpen = true
                searchFocused = true
            } label: {
                Image(systemName: "magnifyingglass")
            }
            .buttonStyle(.iconAction)
            .accessibilityLabel("Search this week")
            Button { showAlerts = true } label: {
                Image(systemName: prefs.watches.isEmpty ? "bell" : "bell.badge")
            }
            .buttonStyle(.iconAction)
            .accessibilityLabel("Food alerts")
            .accessibilityValue(prefs.watches.isEmpty ? "" : "Following \(prefs.watches.count)")
        }
    }

    /// The diet filter as one quiet line under the meal tabs, lined up with them: what it hides, and a tap to show
    /// everything (tap again to filter). Not a button shape: a floating chip here looked out of place.
    private var filterLine: some View {
        Button { withAnimation(Motion.quick) { prefs.filtersPaused.toggle() } } label: {
            HStack(spacing: 4) {
                Text(prefs.filtersPaused ? "Showing everything" : prefs.filterSummary.prefix(1).uppercased() + prefs.filterSummary.dropFirst())
                    .foregroundStyle(Color.inkSoft)
                    .lineLimit(1)
                Text(prefs.filtersPaused ? "· Use my diet" : "· Show all").foregroundStyle(Color.dartmouthGreen).fontWeight(.semibold)
            }
            .font(.subheadline)
            .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(prefs.filtersPaused ? "Showing everything" : "Filtered for your diet: \(prefs.filterSummary)")
        .accessibilityHint(prefs.filtersPaused ? "Filters the menu for your diet again" : "Shows every dish")
    }

    @ViewBuilder private var content: some View {
        if let all = allItems, !all.isEmpty {
            if !desserts.isEmpty {
                Section {
                    DessertStrip(items: desserts, date: date, meal: meal)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } header: {
                    SectionTitle("Desserts \(FoCoCalendar.phrase(date))")
                }
                .listRowBackground(Color.surface)
            }

            let withMains = stations.filter { !$0.mains.isEmpty }
            if withMains.isEmpty && !visible.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No main dishes fit your diet this meal.")
                        if prefs.filtering { Button("Show everything") { prefs.filtersPaused = true } }
                    }
                    .foregroundStyle(Color.inkSoft)
                }
                .listRowBackground(Color.surface)
            }

            // Every station slides sideways, like the desserts: its main dishes first, then See all for the rest.
            ForEach(withMains) { station in
                Section {
                    DishStrip(items: station.mains, date: date, meal: meal,
                              seeAll: station.more.isEmpty ? nil : StationRoute(name: station.name, mains: station.mains, more: station.more, date: date, meal: meal))
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } header: {
                    SectionTitle(station.name)
                }
                .listRowBackground(Color.surface)
            }

            // Stations with only sides and everyday items (bakery, deli…): the first few, then See all.
            ForEach(stations.filter { $0.mains.isEmpty && !$0.more.isEmpty }) { station in
                Section {
                    DishStrip(items: Array(station.more.prefix(Self.stripLimit)), date: date, meal: meal,
                              seeAll: station.more.count > Self.stripLimit ? StationRoute(name: station.name, mains: [], more: station.more, date: date, meal: meal) : nil)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } header: {
                    SectionTitle(station.name)
                }
                .listRowBackground(Color.surface)
            }

            if !saladBar.isEmpty {
                Section {
                    DishStrip(items: Array(saladBar.prefix(Self.stripLimit)), date: date, meal: meal,
                              seeAll: saladBar.count > Self.stripLimit ? StationRoute(name: "Salad Bar", mains: [], more: saladBar, date: date, meal: meal) : nil)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } header: {
                    SectionTitle("Salad Bar")
                } footer: {
                    Text("Open all day")
                }
                .listRowBackground(Color.surface)
            }
        } else if store.isLoading(date, meal) {
            Section {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Loading \(meal.title.lowercased())…").foregroundStyle(Color.inkSoft)
                }
            }
            .listRowBackground(Color.surface)
        } else if let error = store.error(date, meal) {
            Section {
                ContentUnavailableView {
                    Label("Can't load the menu", systemImage: "wifi.exclamationmark")
                } description: {
                    Text(error)
                } actions: {
                    Button("Try again") { Task { await store.load(date: date, meal: meal, force: true) } }
                        .buttonStyle(.primaryCompact)
                        .controlSize(.large)
                }
            }
            .listRowBackground(Color.surface)
        } else {
            Section {
                ContentUnavailableView(
                    "No \(meal.title.lowercased()) posted",
                    systemImage: meal.symbol,
                    description: Text("Dining hasn't posted a \(meal.title.lowercased()) menu \(FoCoCalendar.phrase(date)). Try another meal or day.")
                )
            }
            .listRowBackground(Color.surface)
        }
    }

    /// How many cards a station without main dishes shows before See all.
    private static let stripLimit = 8
}

/// What a search finds this week, as sections of the menu's list (under its search field).
struct SearchResults: View {
    @Environment(MenuStore.self) private var store
    @Environment(Preferences.self) private var prefs
    let query: String

    private var groups: [(title: String, hits: [SearchHit])] {
        var order: [String] = []
        var map: [String: [SearchHit]] = [:]
        for hit in store.search(query) where prefs.allows(hit.item) {
            let title = "\(FoCoCalendar.relativeName(hit.date)) · \(hit.meal.title)"
            if map[title] == nil { order.append(title) }
            map[title, default: []].append(hit)
        }
        return order.map { ($0, map[$0]!) }
    }

    var body: some View {
        if groups.isEmpty {
            Section { ContentUnavailableView.search(text: query) }
        }
        ForEach(groups, id: \.title) { group in
            Section(group.title) {
                ForEach(group.hits) { hit in
                    NavigationLink(value: FoodRoute(item: hit.item, date: hit.date, meal: hit.meal)) {
                        FoodRow(item: hit.item)
                    }
                    .watchSwipe(hit.item.name)
                }
            }
            .listRowBackground(Color.surface)
        }
        Section {
            let q = query.trimmingCharacters(in: .whitespaces)
            Button {
                prefs.toggleWatch(q)
                Task {
                    await AlertScheduler.requestPermission()
                    await AlertScheduler.reschedule()
                }
            } label: {
                Label(prefs.isWatching(q) ? "You'll be alerted for “\(q)”" : "Alert me whenever “\(q)” is served",
                      systemImage: prefs.isWatching(q) ? "bell.fill" : "bell.badge")
            }
        } footer: {
            Text("Searches the posted menus for the next 7 days.")
        }
        .listRowBackground(Color.surface)
    }
}

/// The day under the meal's name, "Today · 4:00–8:30 PM": tap it for the rest of the week.
struct DayPicker: View {
    @Binding var selection: Date
    let meal: Meal
    private let days = (0..<7).map { FoCoCalendar.adding(days: $0, to: FoCoCalendar.startOfDay(.now)) }

    var body: some View {
        Menu {
            Picker("Day", selection: Binding(get: { days.first { FoCoCalendar.cal.isDate($0, inSameDayAs: selection) } ?? days[0] },
                                             set: { day in withAnimation(Motion.quick) { selection = day } })) {
                ForEach(days, id: \.self) { Text(name($0)).tag($0) }
            }
        } label: {
            // One piece of text, arrow included, so at big sizes it wraps like a sentence.
            (Text("\(name(selection)) · \(meal.hours) ") + Text(Image(systemName: "chevron.down")).font(.caption.weight(.bold)))
                .multilineTextAlignment(.leading)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
                .frame(minHeight: 32)
                .contentShape(.rect)
        }
        .accessibilityLabel("Day")
        .accessibilityValue(FoCoCalendar.relativeName(selection) + ", " + selection.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).month(.wide).day()))
    }

    /// "Today", "Tomorrow", then "Sat, Dec 26".
    private func name(_ day: Date) -> String {
        let relative = FoCoCalendar.relativeName(day)
        if relative == "Today" || relative == "Tomorrow" { return relative }
        return day.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).weekday(.abbreviated).month(.abbreviated).day())
    }
}

/// Breakfast · Lunch · Dinner · Late Night as text tabs, the picked one in ink with a Dartmouth Green line under it.
/// On a narrow screen they sit closer together, and if the text is too big even then, they slide sideways.
struct MealTabs: View {
    @Binding var selection: Meal
    @Namespace private var underline

    var body: some View {
        ViewThatFits(in: .horizontal) {
            tabs(spacing: 22)
            tabs(spacing: 14)
            ScrollView(.horizontal, showsIndicators: false) { tabs(spacing: 22) }
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                .noTabBarMargin()
        }
        .overlay(alignment: .bottom) { Rectangle().fill(Color.hairline).frame(height: 1).accessibilityHidden(true) }
    }

    private func tabs(spacing: CGFloat) -> some View {
        HStack(spacing: spacing) {
            ForEach(Meal.allCases) { meal in
                let on = meal == selection
                Button { withAnimation(Motion.quick) { selection = meal } } label: {
                    Text(meal.title)
                        .font(.body.weight(on ? .bold : .semibold))
                        .foregroundStyle(on ? Color.ink : Color.inkSoft)
                        .fixedSize()
                        .frame(minHeight: 44)
                        .overlay(alignment: .bottom) {
                            if on {
                                Capsule().fill(Color.dartmouthGreen).frame(height: 3)
                                    .matchedGeometryEffect(id: "underline", in: underline)
                            }
                        }
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Desserts as warm sand tiles you scroll sideways through, at the top of the menu: the one treat on it.
private struct DessertStrip: View {
    let items: [FoodItem]
    let date: Date
    let meal: Meal
    /// Wider with bigger text, so names wrap at words instead of breaking mid-word.
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 148

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(items) { item in
                    NavigationLink(value: FoodRoute(item: item, date: date, meal: meal)) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            if let cal = item.calories {
                                Text("\(Int(cal)) cal").font(.caption).foregroundStyle(Color.inkSoft)
                            }
                        }
                        .padding(Space.m)
                        // Every tile as tall as the tallest, so long names wrap instead of being cut off.
                        .frame(width: width, alignment: .topLeading)
                        .frame(minHeight: 80, maxHeight: .infinity, alignment: .topLeading)
                        .background(Color.sand, in: .rect(cornerRadius: Radius.control, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.accessibilitySummary)
                    .watchSwipe(item.name)
                }
            }
            .padding(.horizontal, Space.page)
            .fixedSize(horizontal: false, vertical: true)
        }
        .noTabBarMargin()
    }
}

/// A station's dishes for the See all page: its main dishes, then everything else.
struct StationRoute: Hashable {
    let name: String
    let mains: [FoodItem]
    let more: [FoodItem]
    let date: Date
    let meal: Meal
    var count: Int { mains.count + more.count }
}

/// A station's dishes as tiles you slide through sideways, like the desserts, ending in See all when there's more.
/// Press and hold a card to get an alert when that dish is served (a sideways swipe moves the cards).
private struct DishStrip: View {
    let items: [FoodItem]
    let date: Date
    let meal: Meal
    var seeAll: StationRoute? = nil

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(items) { item in
                    NavigationLink(value: FoodRoute(item: item, date: date, meal: meal)) {
                        DishCard(item: item)
                    }
                    .buttonStyle(.plain)
                    .watchSwipe(item.name)
                }
                if let seeAll {
                    NavigationLink(value: seeAll) {
                        SeeAllCard(count: seeAll.count)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("See all of \(seeAll.name)")
                    .accessibilityValue("\(seeAll.count) dishes")
                }
            }
            .padding(.horizontal, Space.page)
            // Every card as tall as the tallest, so long names wrap instead of being cut off.
            .fixedSize(horizontal: false, vertical: true)
        }
        .noTabBarMargin()
    }
}

/// A dish in a station's row: a compact solid tile with its name, calories and protein, and its diet codes.
private struct DishCard: View {
    @Environment(Preferences.self) private var prefs
    let item: FoodItem
    /// Wider with bigger text, so names wrap at words instead of breaking mid-word.
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 164

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Space.xs) {
                Text(item.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if prefs.isWatching(item.name) {
                    Image(systemName: "bell.fill").font(.caption).foregroundStyle(Color.dartmouthGreen)
                }
            }
            Spacer(minLength: 0)
            if let macros = item.macroLine {
                Text(macros).font(.caption).foregroundStyle(Color.inkSoft)
            }
            HStack(spacing: Space.s) {
                DietBadges(item: item)
                if prefs.filtering && !item.hasAllergenInfo {
                    Text("Not labeled").font(.caption.weight(.semibold)).foregroundStyle(Color.ink)
                }
            }
        }
        .padding(Space.m)
        .frame(width: width, alignment: .topLeading)
        .frame(minHeight: 96, maxHeight: .infinity, alignment: .topLeading)
        .solid(in: .rect(cornerRadius: Radius.control, style: .continuous))
        .contentShape(.rect(cornerRadius: Radius.control))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilitySummary)
        .accessibilityValue(prefs.isWatching(item.name) ? "Alert on" : "")
        .accessibilityHint("Shows nutrition and allergens")
    }
}

/// The last tile in a station's row: opens every dish it has today.
private struct SeeAllCard: View {
    let count: Int
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 112

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer(minLength: 0)
            HStack(spacing: 4) {
                Text("See all")
                Image(systemName: "arrow.right")
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.dartmouthGreen)
            Text("\(count) dishes").font(.caption).foregroundStyle(Color.inkSoft)
        }
        .padding(Space.m)
        .frame(width: width, alignment: .leading)
        .frame(minHeight: 96, maxHeight: .infinity, alignment: .bottomLeading)
        .solid(in: .rect(cornerRadius: Radius.control, style: .continuous))
        .contentShape(.rect(cornerRadius: Radius.control))
    }
}

/// Everything a station has this meal, as a list: its main dishes, then its sides and everyday items.
/// Swipe right on a dish here (or press and hold it) to get an alert when it's served.
struct StationDishesView: View {
    let route: StationRoute

    var body: some View {
        List {
            if !route.mains.isEmpty {
                Section {
                    ForEach(route.mains) { row($0, prominent: true) }
                } header: {
                    SectionTitle("Main dishes")
                }
                .listRowBackground(Color.surface)
            }
            if !route.more.isEmpty {
                Section {
                    ForEach(route.more) { row($0, prominent: false) }
                } header: {
                    if !route.mains.isEmpty { SectionTitle("More from \(route.name)") }
                } footer: {
                    Text("Swipe right on any dish to get an alert when it’s served.")
                }
                .listRowBackground(Color.surface)
            }
        }
        .onPage()
        .navigationTitle(route.name)
        .navigationBarTitleDisplayMode(.large)
    }

    private func row(_ item: FoodItem, prominent: Bool) -> some View {
        NavigationLink(value: FoodRoute(item: item, date: route.date, meal: route.meal)) {
            FoodRow(item: item, prominent: prominent, showStation: false)
        }
        .watchSwipe(item.name)
    }
}
