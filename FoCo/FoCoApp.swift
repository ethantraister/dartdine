import SwiftUI
import UserNotifications

@main
struct FoCoApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = MenuStore.shared
    @State private var prefs = Preferences.shared
    @State private var social = SocialStore.shared
    @Environment(\.scenePhase) private var phase

    init() {
        // Created at launch so iOS can wake the app when you arrive at or leave Foco.
        _ = PresenceMonitor.shared
        // Knows Wi-Fi from cellular before the menus are fetched ahead of time.
        Connection.start()
        // Set before launch finishes, so a notification that opens the app still lands on the right tab.
        UNUserNotificationCenter.current().delegate = NotificationRouter.shared
        // Photos stay on disk between launches. Every upload has its own file name, so they never go stale.
        URLCache.shared = URLCache(memoryCapacity: 16 << 20, diskCapacity: 200 << 20)
        // Signed in, you land on Together. Before that, on the menu: it's useful right away, and signing in waits
        // until you want the friends side. (A notification that opened the app moves to its own screen after this.)
        let home: AppTab = SocialStore.shared.phase == .signedOut ? .menu : .together
        UserDefaults.standard.set(home.rawValue, forKey: "tab")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .tint(.dartmouthGreen)
                .environment(store)
                .environment(prefs)
                .environment(social)
                .task { await social.bootstrap() }
                // The week's menus, in the background, so the Menu is ready before it's opened.
                .task { await store.prefetch() }
                // The message is the title: "That code didn't work…" reads better than "Something went wrong" above it.
                .alert(social.errorMessage ?? "", isPresented: Binding(get: { social.errorMessage != nil }, set: { if !$0 { social.errorMessage = nil } })) {
                    Button("OK", role: .cancel) {}
                }
        }
        .onChange(of: phase) { _, newPhase in
            switch newPhase {
            case .active: Task {
                Task { await store.prefetch() }
                await social.resume()
                PresenceMonitor.shared.refresh()
                await AlertScheduler.reschedule()
                if social.phase == .ready { await Push.registerIfAllowed(ask: false) }
            }
            case .background: AlertScheduler.scheduleBackgroundRefresh()
            default: break
            }
        }
        .backgroundTask(.appRefresh(AlertScheduler.refreshTaskID)) {
            await AlertScheduler.scheduleBackgroundRefresh()
            await MenuStore.shared.prefetch()
            await AlertScheduler.reschedule()
            await SocialStore.shared.refreshTogether()
        }
    }
}

struct ContentView: View {
    // Applied here, not in FoCoApp.init: touching UIKit appearance that early drops the global accent color (the app turns iOS blue).
    init() { Theme.apply() }

    /// Whether the bottom bar is Liquid Glass (iOS 26), rather than frosted.
    private static var glassBar: Bool {
        if #available(iOS 26.0, *) { true } else { false }
    }

    @AppStorage("tab") private var tab = AppTab.together.rawValue
    @AppStorage("onboarded") private var onboarded = false
    @Environment(SocialStore.self) private var social
    @State private var bar = TabBarState.shared

    var body: some View {
        ZStack {
            // The tabs side by side, swiped between like Instagram's. With a screen pushed on top of a tab,
            // a sideways swipe goes back (the system's gesture) instead. The pages make room for the keyboard here,
            // all together: inside the pager, iOS 26 doesn't move them up on its own.
            TabPager(selection: $tab, swipeEnabled: bar.canSwipe(from: tab))
                .ignoresSafeArea(.container)
        }
        .overlay(alignment: .top) {
            // The tabs' first screens have no top bar, so nothing softened what scrolls up under the clock and battery:
            // the page color there, fading out just below them.
            GeometryReader { geo in
                LinearGradient(stops: [.init(color: Color.page, location: 0), .init(color: Color.page, location: 0.55),
                                       .init(color: Color.page.opacity(0), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: geo.safeAreaInsets.top + 14)
                    .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .overlay(alignment: .bottom) {
            GeometryReader { geo in
                let bottom = geo.safeAreaInsets.bottom
                ZStack(alignment: .bottom) {
                    // Like the system's scroll edge effect: what scrolls under the bar fades, so the bar stays readable.
                    // On iOS 26 only a light wash: the bar's glass needs what's behind it to show through and bend.
                    if bar.visible {
                        let wash: (middle: Double, bottom: Double) = Self.glassBar ? (0.3, 0.55) : (0.7, 0.9)
                        // Only as tall as the bar's own space, so rows above the bar aren't washed out.
                        LinearGradient(stops: [.init(color: Color.page.opacity(0), location: 0),
                                               .init(color: Color.page.opacity(wash.middle), location: 0.5),
                                               .init(color: Color.page.opacity(wash.bottom), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .frame(height: TabBarState.height + bottom + 8)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                    }
                    VStack(spacing: 8) {
                        // "Blocked Maya…" and other short notes, just above the bottom bar on every tab.
                        if let toast = social.toast { ToastBar(toast: toast).padding(.bottom, bar.visible ? 0 : 64) }
                        if bar.visible {
                            // iOS 26: the system's own bar, with its Liquid Glass lens. Before, ours.
                            if #available(iOS 26.0, *) {
                                SystemTabBar(selection: $tab, togetherBadge: social.togetherBadge)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            } else {
                                FoCoTabBar(selection: $tab, togetherBadge: social.togetherBadge)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                    }
                    // Ours floats a little into the home-indicator area, like the system's (which places itself).
                    .padding(.bottom, Self.glassBar ? 0 : bottom > 0 ? max(bottom - 14, 6) : 8)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .animation(Motion.quick, value: bar.visible)
        .animation(Motion.quick, value: social.toast?.id)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in bar.keyboardUp = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in bar.keyboardUp = false }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
            OnboardingView()
        }
    }
}
