import Foundation

/// The class years a profile can pick: the four classes on campus.
enum ClassYear {
    static let choices = 2027...2030
    /// A saved year outside the choices (an older profile) shows as the nearest one.
    static func picked(_ year: Int?) -> Int { min(max(year ?? choices.upperBound, choices.lowerBound), choices.upperBound) }
}

struct Person: Codable, Identifiable, Hashable {
    let id: UUID
    var name: String
    /// Left over from before profile photos; the app no longer shows it.
    var emoji: String
    /// Profile photo in storage; when nil the app shows initials.
    var photoPath: String? = nil
    var classYear: Int?
    var relation: String?
    /// You marked them as a close friend (only in your own friends list).
    var close: Bool? = nil

    var classLabel: String? { classYear.map { "’" + String(String($0).suffix(2)) } }
    var displayName: String { [name, classLabel].compactMap { $0 }.joined(separator: " ") }
    var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
    var isClose: Bool { close == true }
}

/// Who sees your going soon or check-in.
enum ShareWith: String, Codable, CaseIterable, Identifiable {
    case friends, close
    var id: String { rawValue }
    var title: String { self == .friends ? "All friends" : "Close friends" }
}

struct Checkin: Codable, Identifiable, Hashable {
    let user: Person
    let spot: String?
    let eta: Date?
    let startedAt: Date
    let expiresAt: Date
    var audience: ShareWith? = nil
    /// The friend they tapped I'm coming on.
    var joining: UUID? = nil
    var id: UUID { user.id }

    /// Not there yet: said "I'll be at Foco in 30 min".
    var isHeading: Bool { eta != nil }
}

struct Together: Codable {
    var checkins: [Checkin] = []
}

// MARK: Notifications

/// Who you hear about: everyone, close friends only, or nobody.
enum NotifyScope: String, Codable, CaseIterable, Identifiable {
    case all, close, off
    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: "All friends"
        case .close: "Close friends"
        case .off: "Off"
        }
    }
}

struct NotifySettings: Codable, Hashable {
    var going: NotifyScope = .all
    var arrivals: NotifyScope = .close
    var joins = true
    /// Plans and groups are gone from the app; these stay for the server and are switched off (see SocialStore).
    var plans = true
    var groups = true
    var messages = true
}
