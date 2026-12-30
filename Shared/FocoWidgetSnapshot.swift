import Foundation

/// What the Dart Dine widget shows: the friends at Foco right now. The app writes it into the App Group container
/// whenever Foco refreshes; the widget only reads it (it has no network or sign-in of its own).
struct FocoWidgetSnapshot: Codable, Equatable {
    struct Friend: Codable, Equatable, Identifiable {
        let id: UUID
        let name: String
        /// Their photo, downscaled, in the snapshot's folder; nil shows their initials.
        var photoFile: String?
        /// When their check-in runs out: the widget drops them then, even before the app refreshes it.
        let expiresAt: Date
    }

    var signedIn: Bool
    var friends: [Friend]

    static let empty = FocoWidgetSnapshot(signedIn: false, friends: [])

    /// Who's still checked in at `now`.
    func here(at now: Date) -> [Friend] { friends.filter { $0.expiresAt > now } }

    /// For the widget gallery: made-up friends, no photos.
    static let preview = FocoWidgetSnapshot(signedIn: true, friends: [
        Friend(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "Sam O.", expiresAt: .distantFuture),
        Friend(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, name: "Jordan K.", expiresAt: .distantFuture),
        Friend(id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, name: "Priya S.", expiresAt: .distantFuture),
    ])
}

/// The snapshot's folder, shared by the app and the widget: "Widget" in the App Group container.
struct FocoWidgetStore {
    static let appGroup = "group.com.ethantraister.FoCoSocial"
    let directory: URL

    /// nil when the App Group isn't there (a build without entitlements, like the simulator test builds).
    static var shared: FocoWidgetStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            .map { FocoWidgetStore(directory: $0.appendingPathComponent("Widget", isDirectory: true)) }
    }

    private var file: URL { directory.appendingPathComponent("foco.json") }

    func read() -> FocoWidgetSnapshot {
        guard let data = try? Data(contentsOf: file),
              let snapshot = try? JSONDecoder().decode(FocoWidgetSnapshot.self, from: data) else { return .empty }
        return snapshot
    }

    func write(_ snapshot: FocoWidgetSnapshot) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
    }

    func photoURL(_ name: String) -> URL { directory.appendingPathComponent(name) }
    func hasPhoto(_ name: String) -> Bool { FileManager.default.fileExists(atPath: photoURL(name).path) }

    func savePhoto(_ data: Data, as name: String) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: photoURL(name), options: .atomic)
    }

    /// Deletes the photos no one in the snapshot uses any more.
    func prune(keeping names: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        for name in files where name.hasSuffix(".jpg") && !names.contains(name) {
            try? FileManager.default.removeItem(at: photoURL(name))
        }
    }

    /// Signed out: nothing about anyone stays on the phone for the widget.
    func clear() { try? FileManager.default.removeItem(at: directory) }
}
