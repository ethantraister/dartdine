import Foundation
import UserNotifications

/// Tapping a notification opens what it's about; food alerts and friends' notifications show as banners while the app is open.
///
/// These take iOS's completion handlers and call them on the main thread. The `async` versions of these methods
/// finish on a background thread, and iOS then updates the app's snapshot from there, which UIKit refuses: every tap
/// on a notification while the app was running crashed it (SIGABRT in -[UIApplication _updateSnapshotAndStateRestorationWithAction:]).
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    /// Local notifications, by identifier.
    static func tab(for identifier: String) -> AppTab? {
        if identifier == "autoCheckin" { return .together }
        if identifier.hasPrefix("watch|") { return .menu }
        return nil
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let request = response.notification.request
        let identifier = request.identifier
        let fromFriend = request.content.userInfo["route"] != nil

        Task { @MainActor in
            // Friends' notifications all land on Together (an older version's plan or group invite too: there's
            // nothing else to open for it).
            if fromFriend {
                UserDefaults.standard.set(AppTab.together.rawValue, forKey: "tab")
            } else if let tab = Self.tab(for: identifier) {
                UserDefaults.standard.set(tab.rawValue, forKey: "tab")
            }
            completionHandler()   // on the main thread
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let fromFriend = notification.request.content.userInfo["route"] != nil
        Task { @MainActor in
            // A friend's news: Together catches up while the banner shows.
            if fromFriend { Task { await SocialStore.shared.refreshTogether() } }
            completionHandler([.banner, .list, .sound])   // on the main thread
        }
    }
}
