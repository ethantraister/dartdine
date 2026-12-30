import SwiftUI
import UIKit

// Dart Dine's design system, all in one place: colors, type, spacing, shapes, motion, and the few controls every
// screen is built from. The look is "The Room": calm warm white and ink, Dartmouth Green as the one bold color,
// marigold only for what's live right now, and SF Pro Rounded for a screen's one big line. Screens use these names,
// never their own colors or sizes.

// MARK: - Color

extension Color {
    /// Dartmouth Green for text, icons and tint: the AccentColor asset, lighter in dark mode so it reads there.
    /// (Read straight from the asset: on a real iPhone the global accent color wasn't applied, and the app showed iOS blue.)
    static let dartmouthGreen = Color("AccentColor")
    /// Dartmouth Green itself (#00693E) in both appearances: filled buttons and anything with white on it.
    static let dartmouthDeep = Color(hex: 0x00693E)
    /// The darker edge under the home's big button, which it sinks into when pressed.
    static let dartmouthEdge = Color(hex: 0x00472A)
    static let snow = Color.white

    /// The page behind everything: warm white, forest black in dark mode.
    static let page = Color(light: 0xF7F5F0, dark: 0x0F1714)
    /// Rows, cards and bars on the page.
    static let surface = Color(light: 0xFFFFFF, dark: 0x19241F)
    /// Text and icons.
    static let ink = Color(light: 0x16201C, dark: 0xECF1EE)
    /// Second lines and quiet labels (4.5:1 or better on the page and on surfaces).
    static let inkSoft = Color(light: 0x5B625E, dark: 0xA0AAA5)
    /// Lines between rows, and the edge of outlined controls.
    static let hairline = Color(light: 0xE2DFD8, dark: 0x2C3833)
    /// Marigold, the rare accent: only for what's live right now (a meal being served).
    static let live = Color(hex: 0xE8A317)
    /// Dessert tiles: a warm sand a shade off the page, with the page's own text (Ethan: no colors, the app's theme).
    static let dessertTile = Color(light: 0xF2ECE1, dark: 0x1E2522)

    /// The room on the home screen (Foco, with everyone there as a pin), and its edge.
    static let room = Color(light: 0xE6ECE8, dark: 0x18231E)
    static let roomEdge = Color(light: 0x16201C, dark: 0x3D4C45)
}

private extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

private extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

// MARK: - Type

extension Font {
    /// A screen's one big line ("2 friends at Foco", "Dinner"): SF Pro Rounded, heavy. Grows with Dynamic Type.
    static let display = Font.system(.largeTitle, design: .rounded, weight: .heavy)
    /// Section names in the same face, smaller.
    static let displaySmall = Font.system(.title3, design: .rounded, weight: .heavy)
}

extension View {
    /// Small capitals over a group: "UPSTAIRS", "MA THAYER'S".
    func smallCaps() -> some View {
        font(.caption.weight(.bold)).tracking(0.6).textCase(.uppercase)
    }
}

// MARK: - Space, shape, motion

/// Spacing steps. Pages keep `Space.page` from the screen's edges.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 20
    static let xl: CGFloat = 32
    static let page: CGFloat = 20
}

enum Radius {
    /// Buttons, fields and small tiles.
    static let control: CGFloat = 14
    /// The few cards (your own status on home).
    static let card: CGFloat = 16
    /// The room on the home screen.
    static let room: CGFloat = 18
}

/// Motion: quick and quiet everywhere, with a bigger spring kept for the app's few moments (a pin dropping into its
/// room). With Reduce Motion on, the moments become a plain fade.
enum Motion {
    static let quick = Animation.snappy(duration: 0.2)
    static let moment = Animation.spring(response: 0.5, dampingFraction: 0.58)
    static func moment(reduced: Bool) -> Animation { reduced ? .easeOut(duration: 0.2) : moment }
}

// MARK: - Controls

/// The screen's one main action: a full-width Dartmouth Green button, low on the screen where a thumb reaches it.
/// `compact` hugs its title instead (for "Try again" and the like).
struct PrimaryActionStyle: ButtonStyle {
    var compact = false
    /// In ink instead of green, on a page where nothing else is green (Food alerts' Add).
    var ink = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(ink ? Color.page : Color.white)
            .padding(.horizontal, Space.l)
            .frame(maxWidth: compact ? nil : .infinity, minHeight: compact ? 48 : 56)
            .background((ink ? Color.ink : Color.dartmouthDeep).opacity(enabled ? 1 : 0.4), in: .rect(cornerRadius: Radius.control, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).fill(.black.opacity(configuration.isPressed ? 0.14 : 0)))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
            .contentShape(.rect(cornerRadius: Radius.control))
    }
}

/// The home's one big action ("I'm heading over"): a chunky green capsule standing on a darker edge. Pressing sinks it
/// into the edge with a springy bounce and a tap you feel, so heading over feels like something.
struct ChunkyActionStyle: ButtonStyle {
    static let depth: CGFloat = 5
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.headline)
            .foregroundStyle(Color.white)
            .padding(.horizontal, 32)
            .frame(minHeight: 54)
            .background(Capsule().fill(Color.dartmouthDeep))
            .offset(y: pressed ? Self.depth : 0)
            .background(Capsule().fill(Color.dartmouthEdge).offset(y: Self.depth))
            .padding(.bottom, Self.depth)
            .scaleEffect(pressed && !reduceMotion ? 0.97 : 1)
            .animation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.5), value: pressed)
            .sensoryFeedback(.impact(weight: .medium), trigger: pressed) { _, new in new }
            .contentShape(Capsule())
    }
}

/// A card you tap (a dish, a dessert): it gives a little the instant a finger lands and springs back, so the tap is
/// felt before the page opens. With Reduce Motion it dims instead.
struct CardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .scaleEffect(pressed && !reduceMotion ? 0.96 : 1)
            .opacity(pressed && reduceMotion ? 0.7 : 1)
            .animation(.spring(response: 0.24, dampingFraction: 0.62), value: pressed)
    }
}

/// A smaller action beside something ("I'm coming", "Leave"): Dartmouth Green text in an outlined capsule.
struct SecondaryActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(.semibold))
            .lineLimit(1)
            .foregroundStyle(Color.dartmouthGreen)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .background(Color.surface, in: .capsule)
            .overlay(Capsule().strokeBorder(Color.dartmouthGreen, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(Motion.quick, value: configuration.isPressed)
            .contentShape(.capsule)
            .fixedSize()
    }
}

/// A text button, for the second choice under a main action ("I'm already here").
struct QuietActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Color.dartmouthGreen)
            .frame(minHeight: 44)
            .opacity(configuration.isPressed ? 0.5 : 1)
            .contentShape(.rect)
    }
}

/// A round icon button on the page (search, the bell): ink on the surface, with a hairline edge.
struct IconActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 21, weight: .medium))
            .foregroundStyle(Color.ink)
            .frame(width: TopBarSize.button, height: TopBarSize.button)
            .background(Color.surface, in: .circle)
            .overlay(Circle().strokeBorder(Color.hairline, lineWidth: 1.5))
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.circle)
    }
}

extension ButtonStyle where Self == PrimaryActionStyle {
    static var primaryAction: PrimaryActionStyle { PrimaryActionStyle() }
    static var primaryCompact: PrimaryActionStyle { PrimaryActionStyle(compact: true) }
    static var inkCompact: PrimaryActionStyle { PrimaryActionStyle(compact: true, ink: true) }
}

extension ButtonStyle where Self == CardPressStyle {
    static var cardPress: CardPressStyle { CardPressStyle() }
}

extension ButtonStyle where Self == ChunkyActionStyle {
    static var chunkyAction: ChunkyActionStyle { ChunkyActionStyle() }
}

extension ButtonStyle where Self == SecondaryActionStyle {
    static var secondaryAction: SecondaryActionStyle { SecondaryActionStyle() }
}

extension ButtonStyle where Self == QuietActionStyle {
    static var quietAction: QuietActionStyle { QuietActionStyle() }
}

extension ButtonStyle where Self == IconActionStyle {
    static var iconAction: IconActionStyle { IconActionStyle() }
}

extension View {
    /// A control's own background: filled with a tint, or the surface with a hairline edge. Solid, never glass.
    func solid<S: InsettableShape>(in shape: S, tint: Color? = nil) -> some View {
        background { shape.fill(tint ?? Color.surface) }
            .overlay { if tint == nil { shape.strokeBorder(Color.hairline, lineWidth: 1) } }
    }

    /// A list or scroll view on the page color. (Its sections put their rows on `Color.surface` themselves: a row
    /// background set on the whole list doesn't reach the rows.)
    func onPage() -> some View {
        scrollContentBackground(.hidden)
            .background { Color.page.ignoresSafeArea() }
    }
}

// MARK: - Page pieces

/// A section's name, in the display face, the same on every page.
struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.displaySmall)
            .foregroundStyle(Color.ink)
            .textCase(nil)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A pushed page's name, big and bold at the top of the page itself, the way the Menu and Foco pages show theirs
/// (Ethan: one look across the app). The first thing in its list; pair it with `.titledPage(_:)`.
struct PageHeading: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Section {} header: {
            Text(text)
                .font(.display)
                .foregroundStyle(Color.ink)
                .textCase(nil)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/// With `PageHeading`: the bar keeps just the back button. (A bar title didn't draw on pages pushed under Me on
/// iOS 26.5, large or small.) The name stays for VoiceOver and the next page's back button.
private struct TitledPage: ViewModifier {
    let title: String
    func body(content: Content) -> some View {
        content
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) } }
    }
}

extension View {
    func titledPage(_ title: String) -> some View { modifier(TitledPage(title: title)) }
}

/// A tab's first screen has no top bar: the tab bar already says where you are, its buttons (the bell, friends) sit in
/// the page itself, and the space goes to the page. The name stays for VoiceOver and for back buttons on screens
/// pushed on top; "page.<name>" finds the page in tests.
/// The name is a small title, never a large one: on iOS 26.6 a hidden bar still drew a large title over the page when
/// you pulled it down or scrolled back up. Screens pushed on top that want a large title ask for one.
private struct UntitledPage: ViewModifier {
    let title: String

    func body(content: Content) -> some View {
        content
            .accessibilityIdentifier("page.\(title)")
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(.hidden, for: .navigationBar)
    }
}

extension View {
    /// On a tab's first screen: named, with no top bar.
    func untitledPage(_ title: String) -> some View { modifier(UntitledPage(title: title)) }
}

/// Plain row icons, the way WhatsApp's settings look: an outline symbol in the text's own color, no colored tile.
struct RowLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        Label {
            configuration.title.foregroundStyle(Color.ink)
        } icon: {
            configuration.icon
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(Color.ink)
                .frame(width: 30)
        }
    }
}

extension LabelStyle where Self == RowLabelStyle {
    static var row: RowLabelStyle { RowLabelStyle() }
}

/// The Dart Dine mark: the white pin on a plate from the app icon, on its Dartmouth Green tile.
struct LogoTile: View {
    var size: CGFloat = 56

    var body: some View {
        Image("LogoMark").resizable().scaledToFit()
            .padding(size * 0.14)
            .frame(width: size, height: size)
            .background(Color.dartmouthDeep, in: .rect(cornerRadius: size * 0.24, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The top of the welcome and sign-in screens: the mark, then the screen's one big line, on the page itself.
struct BrandHeader: View {
    let title: String
    var subtitle: String? = nil
    /// The app's first screen: the logo drops into place like a pin on Foco, and the words follow it in. Seen once.
    var dropsIn = false
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let hidden = dropsIn && !landed
        VStack(alignment: .leading, spacing: Space.m) {
            LogoTile()
                .offset(y: hidden && !reduceMotion ? -28 : 0)
                .opacity(hidden ? 0 : 1)
            VStack(alignment: .leading, spacing: Space.m) {
                Text(title).font(.display).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                if let subtitle { Text(subtitle).foregroundStyle(Color.inkSoft) }
            }
            .opacity(hidden ? 0 : 1)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .easeOut(duration: 0.35).delay(0.15), value: landed)
        }
        .animation(Motion.moment(reduced: reduceMotion), value: landed)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        // After the welcome screen has slid into place, so the drop isn't lost in that bigger motion.
        .task {
            guard dropsIn else { return }
            try? await Task.sleep(for: .milliseconds(450))
            landed = true
        }
    }
}

enum Theme {
    static func apply() {
        // UIKit pieces (alerts, menus) take the window's tint.
        UIWindow.appearance().tintColor = UIColor(named: "AccentColor")
        // Times are picked in five-minute steps (going soon): no one says "6:37".
        UIDatePicker.appearance().minuteInterval = 5
        // Large titles on pushed screens in the display face; the bars themselves sit on the page color.
        let bar = UINavigationBarAppearance()
        bar.configureWithTransparentBackground()
        bar.backgroundColor = UIColor(Color.page)
        bar.largeTitleTextAttributes = [.font: roundedHeavy(.largeTitle), .foregroundColor: UIColor(Color.ink)]
        bar.titleTextAttributes = [.foregroundColor: UIColor(Color.ink)]
        let scrolled = UINavigationBarAppearance()
        scrolled.configureWithDefaultBackground()
        scrolled.largeTitleTextAttributes = bar.largeTitleTextAttributes
        scrolled.titleTextAttributes = bar.titleTextAttributes
        UINavigationBar.appearance().standardAppearance = scrolled
        UINavigationBar.appearance().scrollEdgeAppearance = bar
        UINavigationBar.appearance().compactAppearance = scrolled
        // Segmented pickers (the menu's meals): the picked one in ink, like picked chips. `Segments` keeps the label
        // readable while a finger is on it.
        let segments = UISegmentedControl.appearance()
        segments.selectedSegmentTintColor = UIColor(Color.ink)
        segments.setTitleTextAttributes([.foregroundColor: UIColor(Color.page)], for: .selected)
        segments.setTitleTextAttributes([.foregroundColor: UIColor(Color.ink)], for: .normal)
    }

    /// SF Pro Rounded Heavy at a text style's size, so it still grows with Dynamic Type.
    private static func roundedHeavy(_ style: UIFont.TextStyle) -> UIFont {
        // The size at the default text size: scaledFont then grows it with the reader's setting (once).
        let base = UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
        let heavy = base.fontDescriptor.addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: UIFont.Weight.heavy]])
        let rounded = heavy.withDesign(.rounded) ?? heavy
        return UIFontMetrics(forTextStyle: style).scaledFont(for: UIFont(descriptor: rounded, size: base.pointSize))
    }
}
