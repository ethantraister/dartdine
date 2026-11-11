import Observation
import SwiftUI

/// Whether the bottom bar shows: it steps aside for the keyboard. Also tracks which tabs
/// have a screen pushed on top, since swiping sideways there should go back, not to the next tab.
@MainActor @Observable
final class TabBarState {
    static let shared = TabBarState()
    static let height: CGFloat = 62

    var keyboardUp = false
    var visible: Bool { !keyboardUp }

    /// While the pages are being swiped: where they are (0 = Menu … 4 = Me, in between mid-swipe). Only the bar
    /// reads it, so swiping redraws the bar and not the pages.
    var swipe: CGFloat?

    /// How many of each tab's first screens are showing (0 while something is pushed on top).
    private var roots: [Int: Int] = [:]
    func canSwipe(from tab: Int) -> Bool { roots[tab, default: 1] > 0 }
    func rootAppeared(_ tab: Int) { roots[tab, default: 0] += 1 }
    func rootDisappeared(_ tab: Int) { roots[tab, default: 1] -= 1 }
}

/// The bottom bar before iOS 26 (from iOS 26 it's the system's own, `SystemTabBar`, for its Liquid Glass lens):
/// one floating capsule with the three tabs. Together sits in the middle as a
/// Dartmouth Green button (like Venmo's Pay/Request). The soft highlight behind the selected tab follows your
/// finger while you swipe between pages, and you can slide a finger along the bar itself, like the system's bar:
/// a lens lifts out of the bar and follows your finger, bending and magnifying the tabs under it like a drop of water
/// (LiquidLens.metal), and letting go opens the tab under it. The bar's glass responds to the touch, like the system's.
struct FoCoTabBar: View {
    @Binding var selection: Int
    let togetherBadge: Int
    @State private var bar = TabBarState.shared
    /// Where a finger sliding along the bar is, across the tabs (nil when nobody's sliding).
    @State private var fingerX: CGFloat?
    /// The tab under that finger, for a tick each time it crosses into another one.
    @State private var hovered: Int?
    /// The lens: where it is along the bar, and whether it's up. It stays where the finger lifted while it shrinks away.
    @State private var lensX: CGFloat = 0
    @State private var lensUp = false
    @State private var width: CGFloat = 0
    /// When the last slide moved. A button that a slide started on would count the lift as its own tap if the finger
    /// ends just past its edge, and jump straight back; taps right after a slide are ignored.
    @State private var slidAt = Date.distantPast

    var body: some View {
        HStack(spacing: 0) {
            item(.menu, "Menu", "fork.knife", "fork.knife")
            together
            item(.me, "Me", "person.crop.circle", "person.crop.circle.fill")
        }
        .background { highlight }
        // What's under the lens bends and magnifies; its rim is drawn over the bar (`lensRim`).
        .modifier(LensRefraction(x: lensX, strength: lensUp ? 1 : 0))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // A tap still goes to the button under it; a slide (a few points or more) moves the highlight instead.
        .simultaneousGesture(slide)
        // A tick each time the finger crosses into another tab (not when it lands or lifts).
        .sensoryFeedback(.selection, trigger: hovered) { old, new in old != nil && new != nil }
        .padding(.horizontal, 6)
        .frame(height: TabBarState.height)
        // Three tabs hug the middle, like the system's bar, instead of stretching edge to edge.
        .frame(maxWidth: 300)
        .glass(in: Capsule(), interactive: true)
        // Over the bar, not inside it: the bar's glass would cut it off at its own edges.
        .overlay { lensRim.padding(.horizontal, 6) }
        .padding(.horizontal, 14)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tab bar")
        .accessibilityIdentifier("tabBar")
    }

    /// The soft pill behind the selected tab, like the system bar's. It fades on its way into Together, whose green
    /// button stands out on its own, and steps back while the lens is up.
    private var highlight: some View {
        GeometryReader { geo in
            let slot = geo.size.width / CGFloat(AppTab.allCases.count)
            let at = bar.swipe ?? CGFloat(selection)
            let sliding = fingerX != nil
            let x = fingerX.map { min(max($0 - slot / 2, 0), geo.size.width - slot) } ?? at * slot
            Capsule()
                .fill(Color.primary.opacity(0.07))
                .frame(width: slot)
                .offset(x: x)
                .opacity(sliding ? 0 : min(1, abs(at - CGFloat(AppTab.together.rawValue))))
                .animation(sliding ? .interactiveSpring(response: 0.22, dampingFraction: 0.82) : bar.swipe == nil ? .snappy(duration: 0.28) : nil,
                           value: x)
                .animation(.snappy(duration: 0.2), value: sliding)
        }
        .accessibilityHidden(true)
    }

    /// The lens's rim, a little taller than the bar: light catching its edge and a soft shadow, the same size and place
    /// as the bending under it. (Real glass here didn't work: over the tabs it blurred them, and inside the bar it was
    /// cut off at the bar's edges.)
    private var lensRim: some View {
        GeometryReader { geo in
            let size = LensRefraction.size(across: geo.size.width)
            LensDrop()
                .frame(width: size.width, height: size.height)
                .scaleEffect(lensUp ? 1 : 0.75)
                .opacity(lensUp ? 1 : 0)
                .position(x: LensRefraction.center(lensX, across: geo.size.width), y: geo.size.height / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Sliding a finger along the bar: the highlight follows it, and letting go opens the tab under it.
    private var slide: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { drag in
                slidAt = .now
                fingerX = drag.location.x
                lensX = drag.location.x
                hovered = tab(at: drag.location.x)
                if !lensUp { withAnimation(.snappy(duration: 0.22)) { lensUp = true } }
            }
            .onEnded { drag in
                slidAt = .now
                let tab = tab(at: drag.location.x)
                withAnimation(.snappy(duration: 0.3)) { lensUp = false }
                fingerX = nil
                hovered = nil
                if selection != tab { selection = tab }
            }
    }

    /// A tap on a tab's button, unless it's the lift at the end of a slide.
    private func tapped(_ tab: AppTab) {
        guard Date.now.timeIntervalSince(slidAt) > 0.35 else { return }
        selection = tab.rawValue
    }

    /// Which tab is under a point along the bar.
    private func tab(at x: CGFloat) -> Int {
        let count = AppTab.allCases.count
        guard width > 0 else { return selection }
        return min(max(Int(x / (width / CGFloat(count))), 0), count - 1)
    }

    /// The tab under the lens while a finger slides along the bar: it turns green, like the system's.
    private func lensed(_ tab: AppTab) -> Bool { fingerX != nil && hovered == tab.rawValue }

    private func item(_ tab: AppTab, _ title: String, _ icon: String, _ selectedIcon: String, badge: Int = 0) -> some View {
        let selected = selection == tab.rawValue
        let lensed = lensed(tab)
        return Button { tapped(tab) } label: {
            VStack(spacing: 2) {
                Image(systemName: selected ? selectedIcon : icon)
                    .font(.system(size: 19, weight: selected ? .semibold : .regular))
                    .frame(height: 24)
                    .overlay(alignment: .topTrailing) { CountBadge(count: badge).offset(x: 12, y: -6) }
                Text(title).font(.system(size: 10.5, weight: selected ? .semibold : .medium)).lineLimit(1).fixedSize()
            }
            // Dartmouth Green from the asset itself: `Color.accentColor` showed iOS blue here.
            .foregroundStyle(selected || lensed ? Color.dartmouthGreen : Color.primary.opacity(0.88))
            .animation(.snappy(duration: 0.2), value: lensed)
            .frame(maxWidth: .infinity)
            .frame(height: TabBarState.height - 12)
            .contentShape(.capsule)
        }
        .buttonStyle(TabButtonStyle())
        .accessibilityLabel(title)
        .accessibilityIdentifier("tab.\(title)")
        .accessibilityValue(badge > 0 ? "\(badge) new" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var together: some View {
        let selected = selection == AppTab.together.rawValue
        return Button { tapped(.together) } label: {
            VStack(spacing: 2) {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 19, weight: .semibold))
                    .frame(height: 24)
                Text("Together").font(.system(size: 10.5, weight: .bold)).lineLimit(1).fixedSize()
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: TabBarState.height - 12)
            .background {
                // Solid, not a second layer of glass: glass on glass turns muddy. The gradient and the fine edge give
                // it the same sheen as the bar around it.
                Capsule()
                    .fill(Color.dartmouthDeep.gradient)
                    .overlay(Capsule().strokeBorder(.white.opacity(0.22), lineWidth: 0.5))
                    .shadow(color: Color.dartmouthDeep.opacity(0.35), radius: 6, y: 2)
                    .padding(.horizontal, 1)
            }
            .overlay(alignment: .topTrailing) { CountBadge(count: togetherBadge).offset(x: 2, y: -5) }
            .contentShape(.capsule)
        }
        .buttonStyle(TabButtonStyle())
        .accessibilityLabel("Together")
        .accessibilityIdentifier("tab.Together")
        .accessibilityValue(togetherBadge > 0 ? "\(togetherBadge) new" : "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// The bending under the lens (LiquidLens.metal), in the tabs' own layer. Animatable, so the lens grows in and out.
private struct LensRefraction: ViewModifier, Animatable {
    var x: CGFloat
    var strength: CGFloat
    var animatableData: CGFloat {
        get { strength }
        set { strength = newValue }
    }

    // Like the settings of a glass effect: how much the middle is magnified, how far the rim bends (a share of the
    // lens's radius), how far colors split at the rim, and how thin the band of bending is (higher = thinner).
    static let depth: Float = 0.22
    static let refraction: Float = 0.45
    static let dispersion: Float = 0.035
    static let splay: Float = 2.2

    /// A little wider than a tab, and a little taller than the bar, so it lifts out of it.
    static func size(across width: CGFloat) -> CGSize {
        CGSize(width: width / CGFloat(AppTab.allCases.count) * 1.1, height: TabBarState.height + 8)
    }

    /// Under the finger, but never past the ends of the bar.
    static func center(_ x: CGFloat, across width: CGFloat) -> CGFloat {
        let slot = width / CGFloat(AppTab.allCases.count)
        return min(max(x, slot * 0.5), width - slot * 0.5)
    }

    func body(content: Content) -> some View {
        content.visualEffect { [x, strength] content, proxy in
            let size = Self.size(across: proxy.size.width)
            return content.layerEffect(
                ShaderLibrary.liquidLens(
                    .float2(Self.center(x, across: proxy.size.width), proxy.size.height / 2),
                    .float2(size.width, size.height),
                    .float(strength),
                    .float(Self.depth), .float(Self.refraction), .float(Self.dispersion), .float(Self.splay)),
                maxSampleOffset: CGSize(width: 40, height: 40),
                isEnabled: strength > 0)
        }
    }
}

/// The lens's rim: nearly clear, with light catching its edge (brightest at the top) and a soft shadow under it.
private struct LensDrop: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        Capsule()
            .fill(Color.white.opacity(dark ? 0.04 : 0.1))
            .overlay {
                Capsule().strokeBorder(
                    LinearGradient(colors: [.white.opacity(dark ? 0.55 : 0.95), .white.opacity(dark ? 0.12 : 0.35), .white.opacity(dark ? 0.4 : 0.85)],
                                   startPoint: .top, endPoint: .bottom),
                    lineWidth: 1.2)
            }
            .overlay { Capsule().strokeBorder(Color.black.opacity(dark ? 0.3 : 0.08), lineWidth: 0.5).padding(-0.5) }
            .shadow(color: .black.opacity(dark ? 0.35 : 0.14), radius: 10, y: 4)
    }
}

/// Tab buttons don't dim while pressed: a slide along the bar starts with a press, and the tab it started on stayed dim.
private struct TabButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label }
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
                .background(Color(red: 0.84, green: 0.13, blue: 0.12), in: .capsule)   // a deeper red, so white numbers stay readable on glass
                .accessibilityHidden(true)
        }
    }
}

extension View {
    /// A count on a bar button (friend requests): the system's own badge on iOS 26, which stays crisp on the button's
    /// glass, where a red dot drawn inside the button was blurred and cut off. Before iOS 26, our red one.
    @ViewBuilder
    func barButtonBadge(_ count: Int) -> some View {
        if #available(iOS 26.0, *) {
            badge(count)
        } else {
            overlay(alignment: .topTrailing) { CountBadge(count: count).offset(x: 12, y: -10) }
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
            .contentMargins(.bottom, bar.visible ? TabBarState.height + 20 : 0, for: .automatic)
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
