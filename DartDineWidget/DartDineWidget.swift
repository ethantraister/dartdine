import SwiftUI
import WidgetKit

/// The Dart Dine widget: who's at Foco, as their photos (2x2 and 2x4). It reads what the app last wrote into the
/// App Group container; tapping it opens the app on Dart (Foco).
@main
struct DartDineWidgetBundle: WidgetBundle {
    var body: some Widget { FocoFriendsWidget() }
}

struct FocoEntry: TimelineEntry {
    let date: Date
    let snapshot: FocoWidgetSnapshot
}

struct FocoProvider: TimelineProvider {
    func placeholder(in context: Context) -> FocoEntry { FocoEntry(date: .now, snapshot: .preview) }

    func getSnapshot(in context: Context, completion: @escaping (FocoEntry) -> Void) {
        completion(FocoEntry(date: .now, snapshot: context.isPreview ? .preview : Self.load()))
    }

    /// The snapshot now, and again as each check-in runs out (so people leave the widget on time). The app reloads
    /// it whenever Foco refreshes; otherwise iOS asks again in half an hour.
    func getTimeline(in context: Context, completion: @escaping (Timeline<FocoEntry>) -> Void) {
        let snapshot = Self.load()
        let now = Date.now
        let expiries = Set(snapshot.friends.map(\.expiresAt).filter { $0 > now }).sorted().prefix(12)
        let entries = [FocoEntry(date: now, snapshot: snapshot)] + expiries.map { FocoEntry(date: $0, snapshot: snapshot) }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }

    private static func load() -> FocoWidgetSnapshot { FocoWidgetStore.shared?.read() ?? .empty }
}

struct FocoFriendsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "FocoFriends", provider: FocoProvider()) { entry in
            FocoEntryView(entry: entry)
        }
        .configurationDisplayName("At Foco")
        .description("Your friends at Foco right now.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct FocoEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: FocoEntry

    var body: some View {
        FocoWidgetView(friends: entry.snapshot.here(at: entry.date), signedIn: entry.snapshot.signedIn,
                       size: family == .systemMedium ? .medium : .small, store: FocoWidgetStore.shared)
            .containerBackground(FocoWidgetPalette.page, for: .widget)
            .widgetURL(URL(string: "dartdine://foco"))
    }
}
