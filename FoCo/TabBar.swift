import Observation
import SwiftUI

/// Whether the bottom bar shows: it steps aside for the keyboard. Also tracks which tabs
/// have a screen pushed on top, since swiping sideways there should go back, not to the next tab.
@MainActor @Observable
final class TabBarState {
    static let shared = TabBarState()
    nonisolated static let height: CGFloat = 62
    /// How much of the page the bar covers above the safe area, measured on this phone. At least `height`; more on
    /// an iPhone without a home indicator (an SE), where the system's bar can't sit in that area and stood over the
    /// bottom of the page (the heading-over button's edge was under it).
    var clearance: CGFloat = TabBarState.height

    var keyboardUp = false
    var visible: Bool { !keyboardUp }

    /// How many of each tab's first screens are showing (0 while something is pushed on top).
    private var roots: [Int: Int] = [:]
    /// Each tab's navigation stack, by a number that changes to start it over at its first screen.
    private(set) var stacks: [Int: Int] = [:]

    func stackID(_ tab: AppTab) -> Int { stacks[tab.rawValue, default: 0] }

    /// The tab you're already on, tapped again: back to its first screen, like the system's tab bar.
    func reselected(_ tab: Int) {
        if !canSwipe(from: tab) { stacks[tab, default: 0] += 1 }
    }
    func canSwipe(from tab: Int) -> Bool { roots[tab, default: 1] > 0 }
    func rootAppeared(_ tab: Int) { roots[tab, default: 0] += 1 }
    func rootDisappeared(_ tab: Int) { roots[tab, default: 1] -= 1 }
}

/// A count in a red capsule, like the system's badges.
struct CountBadge: View {
    let count: Int
    var body: some View {
        if count > 0 {
            Text(count > 99 ? "99+" : "\(count)")
                .font(.caption2.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)
                .padding(.horizontal, 5)
                .frame(minWidth: 18, minHeight: 18)
                .background(Color(red: 0.84, green: 0.13, blue: 0.12), in: .capsule)   // a deeper red, so white numbers stay readable
                .accessibilityHidden(true)
        }
    }
}

extension EnvironmentValues {
    /// Whether this tab's page is the one on screen. All the pages stay loaded so you can swipe between them,
    /// so anything that refreshes on a timer should only run while this is true.
    @Entry var tabIsActive = true
    /// Which tab's page a view is on.
    @Entry var pagerTab: AppTab? = nil
}

/// Each tab's page: every list in it (pushed screens too) can scroll its last rows clear of our bar. A safe-area
/// inset here doesn't reach lists inside the navigation stack, but content margins do.
private struct TabContent: ViewModifier {
    @State private var bar = TabBarState.shared
    func body(content: Content) -> some View {
        content
            .contentMargins(.bottom, bar.visible ? bar.clearance + 20 : 0, for: .automatic)
    }
}

/// On a tab's first screen: notes when a screen is pushed on top of it.
private struct TabRoot: ViewModifier {
    @Environment(\.pagerTab) private var tab
    func body(content: Content) -> some View {
        content
            .background { NavigationMargins().frame(width: 0, height: 0).accessibilityHidden(true) }
            .onAppear { if let tab { TabBarState.shared.rootAppeared(tab.rawValue) } }
            .onDisappear { if let tab { TabBarState.shared.rootDisappeared(tab.rawValue) } }
    }
}

/// In the pager, a tab's navigation stack isn't inside a system tab bar, and UIKit then gives it no side margins:
/// large titles sat against the screen's edge. This gives the stack the screen's usual margins.
private struct NavigationMargins: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller { Controller() }
    func updateUIViewController(_ controller: Controller, context: Context) {}

    final class Controller: UIViewController {
        override func viewIsAppearing(_ animated: Bool) {
            super.viewIsAppearing(animated)
            var next: UIResponder? = view
            while let responder = next, !(responder is UINavigationController) { next = responder.next }
            guard let nav = next as? UINavigationController,
                  let screen = view.window?.rootViewController?.systemMinimumLayoutMargins else { return }
            nav.viewRespectsSystemMinimumLayoutMargins = false
            nav.view.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 0, leading: screen.leading, bottom: 0, trailing: screen.trailing)
        }
    }
}

extension View {
    /// For sideways scrolling rows inside a tab: no room for the bottom bar (they'd grow taller).
    func noTabBarMargin() -> some View { contentMargins(.bottom, 0, for: .automatic) }
}

extension View {
    func tabContent() -> some View { modifier(TabContent()) }

    /// Marks a tab's first screen (inside its navigation stack), so swiping sideways only changes tabs from there.
    func tabRoot() -> some View { modifier(TabRoot()) }
}
