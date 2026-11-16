import SwiftUI
import UIKit

/// The bottom bar on iOS 26: the system's own tab bar, standing alone over the pages. Its Liquid Glass, and the lens
/// that lifts out under your finger as you slide along it (the same one as Breakfast · Lunch · Dinner), are the
/// system's; there's no way to get that lens in a bar of our own. Icons only, and bigger, with Together as a Dartmouth
/// Green button; VoiceOver still reads each tab's name. (Before iOS 26, `FoCoTabBar`.)
@available(iOS 26.0, *)
struct SystemTabBar: UIViewRepresentable {
    @Binding var selection: Int
    let togetherBadge: Int

    func makeCoordinator() -> Coordinator { Coordinator(selection: $selection) }

    func makeUIView(context: Context) -> UITabBar {
        let bar = UITabBar()
        bar.items = [
            item("Menu", "fork.knife", "fork.knife", tab: .menu),
            togetherItem(),
            item("Me", "person.crop.circle", "person.crop.circle.fill", tab: .me),
        ]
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

    /// How big the icons are, with no names under them.
    private static let iconSize: CGFloat = 24

    /// Together keeps its Dartmouth Green button: a green capsule with the icon in white, drawn as the tab's image.
    private func togetherItem() -> UITabBarItem {
        let size = CGSize(width: 74, height: 42)
        let symbol = UIImage(systemName: "person.2.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 21, weight: .semibold))!
            .withTintColor(.white, renderingMode: .alwaysOriginal)
        let image = UIGraphicsImageRenderer(size: size).image { _ in
            UIColor(red: 0, green: 0x69 / 255, blue: 0x3e / 255, alpha: 1).setFill()
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2).fill()
            symbol.draw(at: CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2))
        }.withRenderingMode(.alwaysOriginal)
        let item = UITabBarItem(title: nil, image: image, selectedImage: image)
        item.tag = AppTab.together.rawValue
        item.accessibilityLabel = "Together"
        item.accessibilityIdentifier = "tab.Together"
        return item
    }

    private func item(_ title: String, _ icon: String, _ selectedIcon: String, tab: AppTab) -> UITabBarItem {
        let config = UIImage.SymbolConfiguration(pointSize: Self.iconSize, weight: .medium)
        let item = UITabBarItem(title: nil, image: UIImage(systemName: icon, withConfiguration: config),
                                selectedImage: UIImage(systemName: selectedIcon, withConfiguration: config))
        item.tag = tab.rawValue
        item.accessibilityLabel = title
        item.accessibilityIdentifier = "tab.\(title)"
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
