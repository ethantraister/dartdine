import UIKit
import WidgetKit

/// Keeps the widget's copy of who's at Foco current: after every refresh of Foco, the friends there (with their photos
/// downscaled into the App Group container, since the widget can't fetch them), then the widget redraws.
@MainActor
enum FocoWidgetSync {
    /// Photos at three times the widget's size.
    private static let pixels: CGFloat = 180

    static func update(_ social: SocialStore) async {
        guard let store = FocoWidgetStore.shared else { return }
        let here = social.friendsHere.filter { $0.expiresAt > .now }
        var friends: [FocoWidgetSnapshot.Friend] = []
        for checkin in here {
            var file: String?
            if let path = checkin.user.photoPath {
                let name = photoName(path)
                if store.hasPhoto(name) {
                    file = name
                } else if let data = await thumbnail(social.photoURL(path: path)) {
                    try? store.savePhoto(data, as: name)
                    file = name
                }
            }
            friends.append(.init(id: checkin.user.id, name: checkin.user.name, photoFile: file, expiresAt: checkin.expiresAt))
        }
        let snapshot = FocoWidgetSnapshot(signedIn: true, friends: friends)
        guard snapshot != store.read() else { return }
        try? store.write(snapshot)
        store.prune(keeping: Set(friends.compactMap(\.photoFile)))
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Signing out: the widget forgets everyone.
    static func clear() {
        guard let store = FocoWidgetStore.shared else { return }
        store.clear()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// One file per uploaded photo: every upload has its own path, so a new photo is a new file.
    static func photoName(_ path: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in path.utf8 { hash = (hash ^ UInt64(byte)) &* 0x100000001b3 }
        return String(hash, radix: 16) + ".jpg"
    }

    /// Their photo, cropped square and small.
    static func thumbnail(_ url: URL) async -> Data? {
        guard let (data, _) = try? await URLSession.shared.data(from: url), let image = UIImage(data: data) else { return nil }
        return square(image, side: pixels).jpegData(compressionQuality: 0.8)
    }

    static func square(_ image: UIImage, side: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            let scale = max(side / image.size.width, side / image.size.height)
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            image.draw(in: CGRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
        }
    }
}
