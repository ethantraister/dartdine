import SwiftUI
import UIKit

/// The bottom bar on iOS 26: the system's own tab bar, standing alone over the pages, with its Liquid Glass and the
/// lens that lifts out under your finger as you slide along it (there's no way to get that lens in a bar of our own).
/// Foco · Menu · Me as icons only; VoiceOver still reads each name.
struct SystemTabBar: UIViewRepresentable {
    @Binding var selection: Int
    let togetherBadge: Int

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeUIView(context: Context) -> UITabBar {
        let bar = UITabBar()
        bar.items = AppTab.allCases.map(item)
        bar.tintColor = UIColor(named: "AccentColor")
        bar.delegate = context.coordinator
        bar.accessibilityIdentifier = "tabBar"
        bar.selectedItem = bar.items?[selection]
        return bar
    }

    /// As tall as the system makes it, home-indicator area included, so it sits where the system's bar does.
    func sizeThatFits(_ proposal: ProposedViewSize, uiView bar: UITabBar, context: Context) -> CGSize? {
        let width = proposal.width ?? bar.window?.bounds.width ?? 400
        return CGSize(width: width, height: bar.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height)
    }

    func updateUIView(_ bar: UITabBar, context: Context) {
        context.coordinator.selection = $selection
        if bar.selectedItem?.tag != selection { bar.selectedItem = bar.items?[selection] }
        bar.items?[AppTab.together.rawValue].badgeValue = togetherBadge > 0 ? "\(min(togetherBadge, 99))" : nil
    }

    private func item(_ tab: AppTab) -> UITabBarItem {
        // A bit bigger than the system's own size (Ethan); no names under them.
        let size = UIImage.SymbolConfiguration(pointSize: 24, weight: .regular)
        let item = UITabBarItem(title: nil, image: UIImage(systemName: tab.icon, withConfiguration: size),
                                selectedImage: UIImage(systemName: tab.selectedIcon, withConfiguration: size))
        item.tag = tab.rawValue
        item.accessibilityLabel = tab.barName
        item.accessibilityIdentifier = "tab.\(tab.title)"
        return item
    }

    final class Coordinator: NSObject, UITabBarDelegate {
        var selection: Binding<Int>
        init(selection: Binding<Int>) { self.selection = selection }

        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
            // The tab you're on, tapped again: back to its first screen.
            if item.tag == selection.wrappedValue { TabBarState.shared.reselected(item.tag) } else { selection.wrappedValue = item.tag }
        }
    }
}
