import SwiftUI
import UIKit
import UserNotifications

/// The tabs, in the order they sit along the bottom.
/// The three tabs, in the bar's order. Home is `together` (who's at Foco), named Foco in the bar.
enum AppTab: Int, CaseIterable {
    case together = 0, menu, me

    var title: String {
        switch self {
        case .together: "Foco"
        case .menu: "Menu"
        case .me: "Me"
        }
    }

    var icon: String {
        switch self {
        case .together: "mappin.and.ellipse"
        case .menu: "fork.knife"
        case .me: "person.crop.circle"
        }
    }

    var selectedIcon: String { self == .me ? "person.crop.circle.fill" : icon }
}

/// Push notifications from friends: asks once, then hands this phone's token to the server on every launch.
enum Push {
    static func registerIfAllowed(ask: Bool) async {
        let center = UNUserNotificationCenter.current()
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined && ask {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            status = await center.notificationSettings().authorizationStatus
        }
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }
        await MainActor.run { UIApplication.shared.registerForRemoteNotifications() }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        let hex = deviceToken.map { String(format: "%02x", $0) }.joined()
        Task { @MainActor in await SocialStore.shared.setDeviceToken(hex) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {}
}
