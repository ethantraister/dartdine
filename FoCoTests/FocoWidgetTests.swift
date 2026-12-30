import SwiftUI
import XCTest
@testable import FoCo

/// The widget's copy of who's at Foco: written by the app, read by the widget, and drawn as photos.
@MainActor
final class FocoWidgetTests: XCTestCase {
    private var dir: URL!
    private var store: FocoWidgetStore { FocoWidgetStore(directory: dir) }

    override func setUp() {
        dir = FileManager.default.temporaryDirectory.appendingPathComponent("widget-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: dir) }

    private func friend(_ name: String, _ id: Int, photo: String? = nil, expires: Date = .now.addingTimeInterval(3600)) -> FocoWidgetSnapshot.Friend {
        .init(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", id))!, name: name, photoFile: photo, expiresAt: expires)
    }

    func testWritesAndReadsTheSnapshot() throws {
        XCTAssertEqual(store.read(), .empty, "nothing written: signed out, no one")
        let snapshot = FocoWidgetSnapshot(signedIn: true, friends: [friend("Sam O.", 1), friend("Jordan K.", 2, photo: "ab.jpg")])
        try store.write(snapshot)
        XCTAssertEqual(store.read(), snapshot)
    }

    func testDropsCheckInsThatRanOut() {
        let now = Date.now
        let snapshot = FocoWidgetSnapshot(signedIn: true, friends: [friend("Sam O.", 1, expires: now.addingTimeInterval(-60)),
                                                                   friend("Jordan K.", 2, expires: now.addingTimeInterval(600))])
        XCTAssertEqual(snapshot.here(at: now).map(\.name), ["Jordan K."])
        XCTAssertEqual(snapshot.here(at: now.addingTimeInterval(601)), [], "and Jordan once theirs runs out")
    }

    func testPhotosArePrunedAndClearedOnSignOut() throws {
        try store.savePhoto(Data([1, 2, 3]), as: "keep.jpg")
        try store.savePhoto(Data([4, 5, 6]), as: "old.jpg")
        store.prune(keeping: ["keep.jpg"])
        XCTAssertTrue(store.hasPhoto("keep.jpg"))
        XCTAssertFalse(store.hasPhoto("old.jpg"), "a photo nobody at Foco uses any more")
        try store.write(FocoWidgetSnapshot(signedIn: true, friends: [friend("Sam O.", 1)]))
        store.clear()
        XCTAssertEqual(store.read(), .empty, "signing out leaves nothing")
        XCTAssertFalse(store.hasPhoto("keep.jpg"))
    }

    func testPhotoNamesAndThumbnails() {
        XCTAssertEqual(FocoWidgetSync.photoName("a/1.jpg"), FocoWidgetSync.photoName("a/1.jpg"), "the same photo, the same file")
        XCTAssertNotEqual(FocoWidgetSync.photoName("a/1.jpg"), FocoWidgetSync.photoName("a/2.jpg"), "a new upload, a new file")
        let wide = UIGraphicsImageRenderer(size: CGSize(width: 400, height: 200)).image { c in
            UIColor.red.setFill(); c.fill(CGRect(x: 0, y: 0, width: 400, height: 200))
        }
        XCTAssertEqual(FocoWidgetSync.square(wide, side: 180).size, CGSize(width: 180, height: 180), "cropped square")
        XCTAssertEqual(FocoWidgetAvatar.initials("Ethan Traister"), Avatar.initials("Ethan Traister"), "the same initials as in the app")
    }

    /// Draws both sizes, light and dark, with a few friends, more than fit, nobody, and signed out, as PNGs to look at
    /// (in $SHOTS, or the temporary folder).
    func testRendersTheWidget() throws {
        let photo = UIGraphicsImageRenderer(size: CGSize(width: 180, height: 180)).image { c in
            UIColor(red: 0.85, green: 0.62, blue: 0.45, alpha: 1).setFill(); c.fill(CGRect(x: 0, y: 0, width: 180, height: 180))
            UIColor(red: 0.30, green: 0.22, blue: 0.18, alpha: 1).setFill(); c.cgContext.fillEllipse(in: CGRect(x: 55, y: 30, width: 70, height: 70))
            c.cgContext.fillEllipse(in: CGRect(x: 25, y: 110, width: 130, height: 110))
        }
        try store.savePhoto(photo.jpegData(compressionQuality: 0.9)!, as: "p.jpg")
        let names = ["Sam O.", "Jordan K.", "Priya S.", "Alex T.", "Maya R.", "Leo M.", "Nina P.", "Omar H.", "Zoe L.", "Ben C."]
        let few = [friend("Sam O.", 1, photo: "p.jpg"), friend("Jordan K.", 2), friend("Priya S.", 3)]
        let many = names.enumerated().map { friend($1, $0 + 1, photo: $0 == 0 ? "p.jpg" : nil) }
        let out = URL(fileURLWithPath: ProcessInfo.processInfo.environment["SHOTS"] ?? NSTemporaryDirectory())
        for scheme in [ColorScheme.light, .dark] {
            for (size, width) in [(FocoWidgetSize.small, 170.0), (.medium, 364.0)] {
                for (label, friends, signedIn) in [("few", few, true), ("many", many, true), ("empty", [], true), ("signedout", [], false)] {
                    let view = FocoWidgetView(friends: friends, signedIn: signedIn, size: size, store: store)
                        .padding(16)
                        .frame(width: width, height: 170)
                        .background(FocoWidgetPalette.page)
                        .clipShape(.rect(cornerRadius: 22, style: .continuous))
                        .environment(\.colorScheme, scheme)
                    let renderer = ImageRenderer(content: view)
                    renderer.scale = 3
                    let image = try XCTUnwrap(renderer.uiImage, "rendered")
                    let name = "widget-\(size == .small ? "small" : "medium")-\(label)-\(scheme == .dark ? "dark" : "light").png"
                    try image.pngData()!.write(to: out.appendingPathComponent(name))
                }
            }
        }
        print("WIDGET-PNGS \(out.path)")
    }
}
