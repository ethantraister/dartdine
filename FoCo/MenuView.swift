import SwiftUI

struct MenuView: View {
    @Environment(MenuStore.self) private var store
    @Environment(Preferences.self) private var prefs
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tabIsActive) private var active
    @State private var leftAt: Date?
    @State private var date = Self.opening.day
    @State private var meal = Self.opening.meal
    @State private var query = ""
    @FocusState private var searchFocused: Bool
    @State private var showAlerts = false
    /// Me is open on top of the menu: set to the menu's stack it was opened on, so tapping the Dine tab again (which
    /// starts the stack over) closes it instead of opening it again.
    @State private var meOpenedOn: Int?
    @State private var showFriends = false
    @State private var signingIn = false
    /// The search field, opened from the magnifying glass at the top.
    @State private var searchOpen = false
    /// Dish and dessert cards grow into their page (and shrink back) through this.
    @Namespace private var dishes
    @State private var bar = TabBarState.shared
    private var searching: Bool { query.trimmingCharacters(in: .whitespaces).count >= 2 }

    /// What the menu opens on: what's being served now (or next). A meal set with `-meal` (the UI tests) is today's.
    private static var opening: (meal: Meal, day: Date) {
        if let saved = UserDefaults.standard.string(forKey: "meal").flatMap(Meal.init) { return (saved, FoCoCalendar.startOfDay(.now)) }
        return Meal.menuToOpen()
    }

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
                // Outside the page's name tag, which would otherwise hide the bar's buttons from VoiceOver.
                .safeAreaInset(edge: .top, spacing: 0) { topBar }
                .navigationDestination(isPresented: $showAlerts) { FoodAlertsView() }
                .navigationDestination(isPresented: Binding(get: { meOpenedOn == bar.stackID(.menu) },
                                                            set: { if !$0 { meOpenedOn = nil } })) { MeView() }
                .sheet(isPresented: $showFriends) { FriendsView() }
                .sheet(isPresented: $signingIn) { SignInSheet() }
                .navigationDestination(for: FoodRoute.self) { FoodDetailView(route: $0).zoomsIn(from: $0, in: dishes) }
                .navigationDestination(for: StationRoute.self) { StationDishesView(route: $0) }
                .tabRoot()
                .task(id: active) { if active { socialStore.noteUse(.menu) } }
        }
        .id(bar.stackID(.menu))
        .onChange(of: bar.stackID(.menu)) { showAlerts = false; meOpenedOn = nil }
    }

    /// Dine's top: the same bar as Dart's (your photo, the name, friends) with search and the food-alerts bell
    /// beside them. Search opens its field in the bar's place.
    @ViewBuilder private var topBar: some View {
        Group {
            if searchOpen || !query.isEmpty {
                SearchField(text: $query, focused: $searchFocused, prompt: "Search this week — steak, sushi…", id: "menuSearch")
                    .padding(.horizontal, Space.page)
                    .frame(height: TopBarSize.button + Space.m * 2)
                    .frame(maxWidth: .infinity)
                    .background(Color.page)
                    .transition(.opacity)
            } else {
                TopBar(title: "Dine", requests: socialStore.incoming.count,
                       openMe: { meOpenedOn = bar.stackID(.menu) },
                       openFriends: { if socialStore.phase == .ready { showFriends = true } else { signingIn = true } }) {
                    Button { openSearch() } label: { Image(systemName: "magnifyingglass") }
                        .buttonStyle(.iconAction)
                        .accessibilityLabel("Search this week")
                        .accessibilityIdentifier("openSearch")
                } trailing: {
                    Button { showAlerts = true } label: {
                        Image(systemName: prefs.watches.isEmpty ? "bell" : "bell.badge")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.iconAction)
                    .accessibilityLabel("Food alerts")
                    .accessibilityValue(prefs.watches.isEmpty ? "" : "Following \(prefs.watches.count)")
                }
                .transition(.opacity)
            }
        }
        .animation(Motion.quick, value: searchOpen || !query.isEmpty)
        .onChange(of: searchFocused) { _, focused in
            if !focused && query.isEmpty { searchOpen = false }
        }
    }

    private func openSearch() {
        searchOpen = true
        Task {
            try? await Task.sleep(for: .milliseconds(80))
            searchFocused = true
        }
    }

    private var menuList: some View {
        List {
            // Day and meal at the top, on the page rather than in a card.
            Section {
                if !searching {
                    VStack(spacing: 6) {
                        DayStrip(selection: $date, inset: Space.page)
                        mealPicker.padding(.horizontal, Space.page)
                    }
                    .padding(.bottom, 8)
                    .listRowInsets(EdgeInsets())
                }
            }
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)

            if searching {
                SearchResults(query: query)
            } else {
                content
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 4, for: .scrollContent)
        .onPage()
        .scrollDismissesKeyboard(.immediately)
        .refreshable { await store.load(date: date, meal: meal, force: true) }
        .task(id: "\(date)\(meal)") { await store.load(date: date, meal: meal) }
        .task(id: searching) { if searching { await store.loadUpcoming() } }
        .sensoryFeedback(.selection, trigger: meal)
        .sensoryFeedback(.selection, trigger: date)
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { leftAt = .now }
            // Back after a while: show what's on now, not the meal you were looking at this morning.
            if phase == .active, let leftAt, Date.now.timeIntervalSince(leftAt) > 30 * 60 {
                (meal, date) = Meal.menuToOpen()
            }
        }
    }

    @ViewBuilder private var mealPicker: some View {
        if typeSize.isAccessibilitySize {
            Picker("Meal", selection: $meal) {
                ForEach(Meal.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
            }
            .pickerStyle(.menu)
        } else {
            Segments(selection: $meal, options: Meal.allCases.map { ($0, $0.title) }, label: "Meal")
        }
    }

    /// Your diet in the menu's tile (Ethan: not a switch). One tap sets it aside or puts it back; the pill on the
    /// right says what it's doing: how many of this meal's dishes it hides, or "Use my diet" while everything shows.
    private var dietRow: some View {
        let on = !prefs.filtersPaused
        let hidden = (allItems ?? []).filter { !prefs.fitsDiet($0) }.count
        return Button {
            withAnimation(Motion.quick) { prefs.filtersPaused.toggle() }
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: "carrot").foregroundStyle(on ? Color.ink : Color.inkSoft).frame(width: 24)
                    .accessibilityHidden(true)
                Text(on ? prefs.filterSummary.prefix(1).uppercased() + prefs.filterSummary.dropFirst() : "Showing everything")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(on ? Color.ink : Color.inkSoft)
                    .lineLimit(2)
                    .contentTransition(.opacity)
                Spacer(minLength: Space.s)
                Group {
                    if on {
                        Text(hidden == 1 ? "1 hidden" : "\(hidden) hidden")
                            .foregroundStyle(Color.inkSoft)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .overlay(Capsule().strokeBorder(Color.hairline, lineWidth: 1.5))
                    } else {
                        Text("Use my diet")
                            .foregroundStyle(Color.page)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(Color.ink, in: .capsule)
                    }
                }
                .font(.caption.weight(.semibold))
                .fixedSize()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: prefs.filtersPaused)
        .accessibilityLabel(on ? "Filtered for your diet: \(prefs.filterSummary), \(hidden) hidden" : "Showing everything")
        .accessibilityHint(on ? "Shows every dish" : "Filters the menu for your diet again")
        .accessibilityIdentifier("dietRow")
    }

    @ViewBuilder private var content: some View {
        if let all = allItems, !all.isEmpty {
            // The menu saved on this phone, shown because it couldn't be refreshed. Only worth saying once it's a
            // couple of hours old: Dining rarely changes a menu after posting it.
            if store.isOutOfDate(date, meal) {
                Section {
                    Label("Couldn't update the menu. Pull down to try again.", systemImage: "wifi.slash")
                        .font(.subheadline)
                        .foregroundStyle(Color.inkSoft)
                }
                .listRowBackground(Color.surface)
            }
            // One tile above the desserts (Ethan: a line under the picker and a tile was too much): your diet, with
            // a switch to show everything, and a food you follow that's on this meal.
            let foodsLine = Preferences.yourFoodsLine(prefs.followedFoods(in: visible))
            if prefs.hasFilters || foodsLine != nil {
                Section {
                    if prefs.hasFilters { dietRow }
                    if let foodsLine {
                        HStack(spacing: Space.m) {
                            Image(systemName: "bell.fill").foregroundStyle(Color.ink).frame(width: 24).accessibilityHidden(true)
                            Text(foodsLine).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ink)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("yourFoods")
                    }
                }
                .listRowBackground(Color.surface)
            }
            if !desserts.isEmpty {
                Section {
                    DessertStrip(items: desserts, date: date, meal: meal, zoom: dishes)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } header: {
                    Text("Desserts")
                        .font(.displaySmall)
                        .foregroundStyle(Color.ink)
                        .textCase(nil)
                        .accessibilityAddTraits(.isHeader)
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
                    DishStrip(items: station.mains, date: date, meal: meal, zoom: dishes,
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
                    DishStrip(items: Array(station.more.prefix(Self.stripLimit)), date: date, meal: meal, zoom: dishes,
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
                    DishStrip(items: Array(saladBar.prefix(Self.stripLimit)), date: date, meal: meal, zoom: dishes,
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

/// The next seven days as tiles you slide through, the picked one in ink.
struct DayStrip: View {
    @Binding var selection: Date
    /// Space before the first day (and after the last).
    var inset: CGFloat = Space.page
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 54
    /// A week from the menu's opening day (after midnight in Late Night, the evening before).
    private let days = (0..<7).map { FoCoCalendar.adding(days: $0, to: Meal.menuToOpen().day) }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(days, id: \.self) { day in
                    let selected = FoCoCalendar.cal.isDate(day, inSameDayAs: selection)
                    Button { withAnimation(Motion.quick) { selection = day } } label: {
                        VStack(spacing: 1) {
                            Text(label(day)).font(.caption.weight(.semibold))
                            Text(day.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).day()))
                                .font(.title3.weight(.bold).monospacedDigit())
                        }
                        .frame(minWidth: size, minHeight: size)
                        .padding(.horizontal, 4)
                        .foregroundStyle(selected ? Color.page : Color.ink)
                        .solid(in: .rect(cornerRadius: Radius.card, style: .continuous), tint: selected ? Color.ink : nil)
                        .contentShape(.rect(cornerRadius: Radius.card))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(FoCoCalendar.relativeName(day) + ", " + day.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).month(.wide).day()))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, inset)
            .padding(.vertical, 8)
        }
        .noTabBarMargin()
    }

    private func label(_ d: Date) -> String {
        FoCoCalendar.cal.isDateInToday(d) ? "Today" : d.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).weekday(.abbreviated))
    }
}

/// Desserts as big sand-colored tiles that you scroll sideways through, at the top of the menu.
private struct DessertStrip: View {
    @Environment(Preferences.self) private var prefs
    let items: [FoodItem]
    let date: Date
    let meal: Meal
    let zoom: Namespace.ID

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(items) { item in
                    NavigationLink(value: FoodRoute(item: item, date: date, meal: meal, card: "dessert-\(item.id)")) {
                        DessertTile(item: item)
                            // Every tile as tall as the tallest, so long names wrap instead of being cut off.
                            .frame(maxHeight: .infinity, alignment: .bottomLeading)
                            .background(Color.dessertTile, in: .rect(cornerRadius: Radius.card, style: .continuous))
                            .zoomSource("dessert-\(item.id)", in: zoom)
                    }
                    .buttonStyle(.cardPress)
                    .accessibilityLabel(item.accessibilitySummary)
                    .accessibilityValue(prefs.accessibilityNotes(item))
                    .watchMenu(item.name, preview: DessertTile(item: item)
                        .background(Color.dessertTile, in: .rect(cornerRadius: Radius.card, style: .continuous)))
                }
            }
            .padding(.horizontal, Space.page)
            .fixedSize(horizontal: false, vertical: true)
        }
        .noTabBarMargin()
    }
}

/// A dessert's tile: its name and calories, bottom left.
private struct DessertTile: View {
    @Environment(Preferences.self) private var prefs
    let item: FoodItem
    /// Wider with bigger text, so names wrap at words instead of breaking mid-word.
    @ScaledMetric(relativeTo: .headline) private var width: CGFloat = 156

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer(minLength: 0)
            Text(item.name)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let cal = item.calories {
                Text("\(Int(cal)) cal").font(.caption.weight(.medium)).foregroundStyle(Color.inkSoft)
            }
            if prefs.notLabeled(item) {
                Text("Not labeled").font(.caption.weight(.bold)).foregroundStyle(Color.ink)
            }
        }
        .padding(14)
        .frame(width: width, alignment: .bottomLeading)
        .frame(minHeight: 128, alignment: .bottomLeading)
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

/// A station's dishes as cards you slide through sideways, like the desserts, ending in See all when there's more.
/// Press and hold a card to get an alert when that dish is served (a sideways swipe moves the cards).
private struct DishStrip: View {
    let items: [FoodItem]
    let date: Date
    let meal: Meal
    let zoom: Namespace.ID
    var seeAll: StationRoute? = nil

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 10) {
                ForEach(items) { item in
                    NavigationLink(value: FoodRoute(item: item, date: date, meal: meal, card: "dish-\(item.id)")) {
                        DishCard(item: item).zoomSource("dish-\(item.id)", in: zoom)
                    }
                    .buttonStyle(.cardPress)
                    .watchMenu(item.name, preview: DishCard(item: item))
                }
                if let seeAll {
                    NavigationLink(value: seeAll) {
                        SeeAllCard(count: seeAll.count)
                    }
                    .buttonStyle(.cardPress)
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

/// A dish in a station's row: its diet codes (and the bell, if you follow it) at the top, its name and calories below.
private struct DishCard: View {
    @Environment(Preferences.self) private var prefs
    let item: FoodItem
    /// Wider with bigger text, so names wrap at words instead of breaking mid-word.
    @ScaledMetric(relativeTo: .headline) private var width: CGFloat = 168

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 4) {
                DietBadges(item: item)
                Spacer(minLength: 0)
                if prefs.isWatching(item.name) {
                    Image(systemName: "bell.fill").font(.caption).foregroundStyle(Color.dartmouthGreen)
                }
            }
            Spacer(minLength: 0)
            Text(item.name)
                .font(.headline)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.leading)
                .lineLimit(4)
                .fixedSize(horizontal: false, vertical: true)
            if let macros = item.macroLine {
                Text(macros).font(.caption).foregroundStyle(Color.inkSoft)
            }
            if prefs.notLabeled(item) {
                Text("Not labeled").font(.caption.weight(.semibold)).foregroundStyle(Color.ink)
            }
        }
        .padding(14)
        .frame(width: width, alignment: .topLeading)
        .frame(minHeight: 132, maxHeight: .infinity, alignment: .topLeading)
        .solid(in: .rect(cornerRadius: Radius.card, style: .continuous))
        .contentShape(.rect(cornerRadius: Radius.card))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilitySummary)
        .accessibilityValue(prefs.accessibilityNotes(item))
        .accessibilityHint("Shows nutrition and allergens")
    }
}

/// The last card in a station's row: opens every dish it has today.
private struct SeeAllCard: View {
    let count: Int
    @ScaledMetric(relativeTo: .headline) private var width: CGFloat = 120

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "arrow.right.circle.fill").font(.title2)
            Text("See all").font(.headline)
            Text("\(count) dishes").font(.caption).foregroundStyle(Color.inkSoft)
        }
        .foregroundStyle(Color.dartmouthGreen)
        .frame(width: width)
        .frame(minHeight: 132, maxHeight: .infinity)
        .solid(in: .rect(cornerRadius: Radius.card, style: .continuous))
        .contentShape(.rect(cornerRadius: Radius.card))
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
