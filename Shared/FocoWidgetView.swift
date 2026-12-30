import SwiftUI
import UIKit

/// The widget's two sizes: 2x2 (small) and 2x4 (medium).
enum FocoWidgetSize {
    case small, medium

    /// How many photos fit in a row, and how many rows.
    var columns: Int { self == .small ? 2 : 4 }
    var rows: Int { 2 }
    var photo: CGFloat { self == .small ? 58 : 56 }
}

/// Just the photos of friends at Foco, like the room on the Dart page: their photo, or their initials on their color
/// (the app's Avatar), and "+3" when there are more than fit. Nobody there: a quiet "No one at Foco".
struct FocoWidgetView: View {
    let friends: [FocoWidgetSnapshot.Friend]
    let signedIn: Bool
    let size: FocoWidgetSize
    /// Where the photos are.
    let store: FocoWidgetStore?

    var body: some View {
        Group {
            if !signedIn {
                note("Sign in to Dart Dine")
            } else if friends.isEmpty {
                note("No one at Foco")
            } else {
                photos
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(FocoWidgetPalette.inkSoft)
            .multilineTextAlignment(.center)
    }

    /// Rows of photos, centered; the last spot says "+N" when not everyone fits.
    private var photos: some View {
        let slots = size.columns * size.rows
        let overflow = friends.count > slots
        let shown = Array(friends.prefix(overflow ? slots - 1 : slots))
        var items: [Item] = shown.map { .friend($0) }
        if overflow { items.append(.more(friends.count - shown.count)) }
        let rows = stride(from: 0, to: items.count, by: size.columns).map { Array(items[$0..<min($0 + size.columns, items.count)]) }
        return VStack(spacing: 12) {
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 12) {
                    ForEach(rows[r]) { item in
                        switch item {
                        case .friend(let friend): FocoWidgetAvatar(friend: friend, size: size.photo, store: store)
                        case .more(let count): more(count)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(friends.count == 1 ? "1 friend at Foco" : "\(friends.count) friends at Foco")
    }

    private func more(_ count: Int) -> some View {
        Text("+\(count)")
            .font(.system(size: size.photo * 0.32, weight: .semibold))
            .foregroundStyle(FocoWidgetPalette.ink)
            .frame(width: size.photo, height: size.photo)
            .background(FocoWidgetPalette.surface, in: .circle)
            .overlay(Circle().strokeBorder(FocoWidgetPalette.hairline, lineWidth: 1.5))
    }

    private enum Item: Identifiable {
        case friend(FocoWidgetSnapshot.Friend)
        case more(Int)
        var id: String {
            switch self {
            case .friend(let f): f.id.uuidString
            case .more: "more"
            }
        }
    }
}

/// A friend's photo, or their initials on the same color the app gives them (Avatar).
struct FocoWidgetAvatar: View {
    let friend: FocoWidgetSnapshot.Friend
    let size: CGFloat
    let store: FocoWidgetStore?

    var body: some View {
        Group {
            if let name = friend.photoFile, let store, let image = UIImage(contentsOfFile: store.photoURL(name).path) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                ZStack {
                    Circle().fill(Self.tint(for: friend.id).gradient)
                    if let letters = Self.initials(friend.name) {
                        Text(letters)
                            .font(.system(size: size * 0.4, weight: .semibold))
                            .foregroundStyle(.white)
                            .minimumScaleFactor(0.5)
                    } else {
                        Image(systemName: "person.fill").font(.system(size: size * 0.45)).foregroundStyle(.white)
                    }
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(.circle)
    }

    /// The same colors, picked the same way, as the app's Avatar (SignInView.swift), so someone looks the same here.
    static func tint(for id: UUID) -> Color { tints[Int(id.uuid.15) % tints.count] }

    private static let tints: [Color] = [
        Color(red: 0.00, green: 0.41, blue: 0.24), Color(red: 0.16, green: 0.42, blue: 0.55),
        Color(red: 0.33, green: 0.31, blue: 0.62), Color(red: 0.55, green: 0.27, blue: 0.48),
        Color(red: 0.70, green: 0.33, blue: 0.20), Color(red: 0.42, green: 0.40, blue: 0.16),
    ]

    /// "Ethan Traister" → "ET", "Ethan" → "E" (as in Avatar).
    static func initials(_ name: String) -> String? {
        let words = name.split(separator: " ").filter { $0.first?.isLetter == true }
        guard let first = words.first?.first else { return nil }
        let last = words.count > 1 ? words.last?.first.map(String.init) ?? "" : ""
        return (String(first) + last).uppercased()
    }
}

/// The app's colors (Theme.swift), for the widget, which doesn't have the app's code.
enum FocoWidgetPalette {
    static let page = dynamic(light: 0xF7F5F0, dark: 0x0F1714)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x19241F)
    static let ink = dynamic(light: 0x16201C, dark: 0xECF1EE)
    static let inkSoft = dynamic(light: 0x5B625E, dark: 0xA0AAA5)
    static let hairline = dynamic(light: 0xE2DFD8, dark: 0x2C3833)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? rgb(dark) : rgb(light) })
    }
    private static func rgb(_ hex: UInt32) -> UIColor {
        UIColor(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
