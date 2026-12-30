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
    /// The menu's width, for the day strip to line up with the top bar.
    @State private var menuWidth: CGFloat = 0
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

    /// One section of the menu: desserts, a station, or the salad bar.
    private enum Row: Identifiable {
        case desserts([FoodItem])
        case station(Station)
        case saladBar([FoodItem])

        /// By kind as well as name, so a station Dining might one day call "Desserts" or "Salad Bar" can't share an id.
        var id: String {
            switch self {
            case .desserts: "desserts"
            case .station(let station): "station|\(station.name)"
            case .saladBar: "saladBar"
            }
        }
        var title: String {
            switch self {
            case .desserts: "Desserts"
            case .station(let station): station.name
            case .saladBar: "Salad Bar"
            }
        }
        var rankKey: String {
            switch self {
            case .desserts: "Desserts"
            case .station(let station): StationOrder.key(for: station.name)
            case .saladBar: "Salad Bar"
            }
        }

        /// Its dishes as a row of cards. A station's main dishes come first, then See all for the rest; a station
        /// with only sides and everyday things (and the salad bar) shows the first few.
        @ViewBuilder func strip(date: Date, meal: Meal, zoom: Namespace.ID) -> some View {
            switch self {
            case .desserts(let items):
                DishStrip(items: items, date: date, meal: meal, zoom: zoom)
            case .station(let station) where !station.mains.isEmpty:
                DishStrip(items: station.mains, date: date, meal: meal, zoom: zoom,
                          seeAll: station.more.isEmpty ? nil : StationRoute(name: station.name, mains: station.mains, more: station.more, date: date, meal: meal))
            case .station(let station):
                DishStrip(items: Array(station.more.prefix(MenuView.stripLimit)), date: date, meal: meal, zoom: zoom,
                          seeAll: station.more.count > MenuView.stripLimit ? StationRoute(name: station.name, mains: [], more: station.more, date: date, meal: meal) : nil)
            case .saladBar(let items):
                DishStrip(items: Array(items.prefix(MenuView.stripLimit)), date: date, meal: meal, zoom: zoom,
                          seeAll: items.count > MenuView.stripLimit ? StationRoute(name: "Salad Bar", mains: [], more: items, date: date, meal: meal) : nil)
            }
        }
    }

    /// Dine's own order (desserts, stations with main dishes, the rest, the salad bar), then sorted into yours.
    private var rows: [Row] {
        var out: [Row] = []
        if !desserts.isEmpty { out.append(.desserts(desserts)) }
        out += stations.filter { !$0.mains.isEmpty }.map(Row.station)
        out += stations.filter { $0.mains.isEmpty && !$0.more.isEmpty }.map(Row.station)
        if !saladBar.isEmpty { out.append(.saladBar(saladBar)) }
        return StationOrder.sorted(out, by: prefs.stationOrder, key: \.rankKey)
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
                SearchField(text: $query, focused: $searchFocused, prompt: "Search this week — steak, sushi…", id: "menuSearch",
                            onCancel: { searchOpen = false })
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
        // Cleared with the keyboard already down (scrolling puts it away): close too, as if the field had lost focus.
        .onChange(of: query) { _, q in
            if q.isEmpty && !searchFocused { searchOpen = false }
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
                        DayStrip(selection: $date, inset: Space.page, width: menuWidth)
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
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { menuWidth = $0 }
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
            // One tile above the stations (Ethan: a line under the picker and a tile was too much): your diet, with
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
            if stations.allSatisfy({ $0.mains.isEmpty }) && !visible.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No main dishes fit your diet this meal.")
                        if prefs.filtering { Button("Show everything") { prefs.filtersPaused = true } }
                    }
                    .foregroundStyle(Color.inkSoft)
                }
                .listRowBackground(Color.surface)
            }

            // Desserts, every station, and the salad bar, in your order (Me → Stations), all as the same cards.
            ForEach(rows) { row in
                Section {
                    row.strip(date: date, meal: meal, zoom: dishes)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                } header: {
                    SectionTitle(row.title)
                } footer: {
                    if case .saladBar = row { Text("Open all day") }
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
                    description: Text("Not posted yet.")
                )
            }
            .listRowBackground(Color.surface)
        }
    }

    /// How many cards a station without main dishes shows before See all.
    static let stripLimit = 8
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

/// The next seven days as tiles you slide through, the picked one in ink. Five show at a time, wide enough to line up
/// with the top bar: from the left edge of your photo to the right edge of the friends button (Ethan).
struct DayStrip: View {
    @Binding var selection: Date
    /// Space before the first day (and after the last): the top bar's own margin.
    var inset: CGFloat = Space.page
    @ScaledMetric(relativeTo: .title3) private var size: CGFloat = 54
    /// The menu's width (the screen's): the strip spans it, out past the list's own margins, so its edges are the top
    /// bar's. 0 until the menu has been laid out.
    var width: CGFloat = 0
    private static let spacing: CGFloat = 8
    private static let shown: CGFloat = 5
    /// A week from the menu's opening day (after midnight in Late Night, the evening before).
    private let days = (0..<7).map { FoCoCalendar.adding(days: $0, to: Meal.menuToOpen().day) }

    /// Five across the top bar's width; never narrower than the text needs (larger text sizes show fewer).
    private var tileWidth: CGFloat {
        guard width > 0 else { return size }
        return max(size, (width - 2 * inset - (Self.shown - 1) * Self.spacing) / Self.shown)
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Self.spacing) { ForEach(days, id: \.self) { tile($0).frame(width: tileWidth) } }
                .padding(.horizontal, inset)
                .padding(.vertical, 8)
        }
        .noTabBarMargin()
        // The whole screen's width, centered on its row, so it reaches past the list's margins equally on both sides.
        .frame(width: width > 0 ? width : nil)
        .frame(maxWidth: .infinity)
    }

    private func tile(_ day: Date) -> some View {
        let selected = FoCoCalendar.cal.isDate(day, inSameDayAs: selection)
        return Button { withAnimation(Motion.quick) { selection = day } } label: {
            VStack(spacing: 1) {
                Text(label(day)).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
                Text(day.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).day()))
                    .font(.title3.weight(.bold).monospacedDigit())
            }
            .frame(maxWidth: .infinity, minHeight: size)
            .padding(.horizontal, 4)
            .foregroundStyle(selected ? Color.page : Color.ink)
            .solid(in: .rect(cornerRadius: Radius.card, style: .continuous), tint: selected ? Color.ink : nil)
            .contentShape(.rect(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(FoCoCalendar.relativeName(day) + ", " + day.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).month(.wide).day()))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func label(_ d: Date) -> String {
        FoCoCalendar.cal.isDateInToday(d) ? "Today" : d.formatted(Date.FormatStyle(timeZone: FoCoCalendar.tz).weekday(.abbreviated))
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
/// Press and hold a dish here to get an alert when it's served.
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
