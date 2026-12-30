import SwiftUI

/// Foco's stations in the order you like them, dragged into place. Dine shows its stations, desserts and the salad bar
/// in this order. In Me → Stations, and as a step of setup.
struct StationRanking: View {
    @Environment(Preferences.self) private var prefs
    @Environment(MenuStore.self) private var store
    /// Me's page has its big name on top and a way back to Dine's own order; setup has its own title.
    var onPage = false
    /// Stations in the saved menus, looked up once when the list opens (it reads every saved dish, which a drag
    /// shouldn't wait on).
    @State private var seen: [String] = []

    private var order: [String] { StationOrder.list(saved: prefs.stationOrder, seen: seen) }

    var body: some View {
        List {
            if onPage { PageHeading("Stations") }
            Section {
                ForEach(Array(order.enumerated()), id: \.element) { index, name in
                    HStack(spacing: Space.m) {
                        Text("\(index + 1)")
                            .font(.headline.monospacedDigit())
                            .foregroundStyle(Color.inkSoft)
                            .frame(minWidth: 24, alignment: .trailing)
                        Text(name).foregroundStyle(Color.ink)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(name)
                    .accessibilityValue("Number \(index + 1)")
                    .accessibilityAction(named: "Move up") { move(name, by: -1) }
                    .accessibilityAction(named: "Move down") { move(name, by: 1) }
                }
                .onMove { from, to in
                    var moved = order
                    moved.move(fromOffsets: from, toOffset: to)
                    prefs.stationOrder = moved
                }
            } footer: {
                if onPage {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text("Dine shows them in this order.")
                        if prefs.stationOrder != nil {
                            Button("Use Dining's order") { withAnimation(Motion.quick) { prefs.stationOrder = nil } }
                                .font(.footnote.weight(.semibold))
                        }
                    }
                }
            }
            .listRowBackground(Color.surface)
        }
        .environment(\.editMode, .constant(.active))
        .onAppear { seen = store.stationKeys }
        .onPage()
        .sensoryFeedback(.selection, trigger: prefs.stationOrder)
        .accessibilityIdentifier("stationRanking")
    }

    private func move(_ name: String, by step: Int) {
        var moved = order
        guard let from = moved.firstIndex(of: name), moved.indices.contains(from + step) else { return }
        moved.swapAt(from, from + step)
        prefs.stationOrder = moved
    }
}

/// Me → Stations.
struct StationsView: View {
    var body: some View {
        StationRanking(onPage: true).titledPage("Stations")
    }
}
