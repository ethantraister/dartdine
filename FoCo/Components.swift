import SwiftUI

struct FoodRoute: Hashable {
    let item: FoodItem
    let date: Date
    let meal: Meal
    /// The card it opened from (a dish or dessert card), which the page grows out of; nil for a list row.
    var card: String? = nil
}

extension View {
    /// A dish page grows out of the card it was opened from, and shrinks back into it.
    @ViewBuilder func zoomsIn(from route: FoodRoute, in namespace: Namespace.ID) -> some View {
        if let card = route.card {
            navigationTransition(.zoom(sourceID: card, in: namespace))
        } else {
            self
        }
    }

    /// A card a dish page can grow out of.
    func zoomSource(_ id: String, in namespace: Namespace.ID) -> some View {
        matchedTransitionSource(id: id, in: namespace) { $0.clipShape(.rect(cornerRadius: Radius.card, style: .continuous)) }
    }
}

extension FoodItem {
    var accessibilitySummary: String {
        var parts = [name, "\(station) station"]
        if let calories { parts.append("\(Int(calories)) calories") }
        if let protein { parts.append("\(Int(protein)) grams of protein") }
        if !diets.isEmpty { parts.append(diets.map(\.title).joined(separator: ", ")) }
        return parts.joined(separator: ", ")
    }
}

struct FoodRow: View {
    @Environment(Preferences.self) private var prefs
    @Environment(\.dynamicTypeSize) private var typeSize
    let item: FoodItem
    var prominent = false
    var showStation = true

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            let title = HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(item.name)
                    .font(prominent ? .headline : .body)
                    .fixedSize(horizontal: false, vertical: true)
                if prefs.isWatching(item.name) {
                    Image(systemName: "bell.fill").font(.caption).foregroundStyle(.tint)
                }
            }
            if typeSize.isAccessibilitySize {
                title
                DietBadges(item: item)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    title
                    Spacer(minLength: 8)
                    DietBadges(item: item)
                }
            }
            detailLine
                .font(.subheadline)
                .foregroundStyle(Color.inkSoft)
        }
        .padding(.vertical, prominent ? 4 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilitySummary)
        .accessibilityValue(prefs.accessibilityNotes(item))
        .accessibilityHint("Shows nutrition and allergens")
    }

    private var detailLine: Text {
        var parts: [String] = []
        if showStation { parts.append(item.station) }
        if let macros = item.macroLine { parts.append(macros) }
        let line = parts.joined(separator: " · ")
        guard prefs.notLabeled(item) else { return Text(line) }
        let note = Text(" · not labeled").fontWeight(.semibold).foregroundStyle(Color.ink)
        return Text("\(line)\(note)")
    }
}

/// A dish's diet labels as one quiet line of short codes: "VG · GF".
struct DietBadges: View {
    let item: FoodItem
    var body: some View {
        let codes = item.diets.filter { !($0 == .vegetarian && item.tags.contains("vegan")) }.map(\.short)
        if !codes.isEmpty {
            Text(codes.joined(separator: " · "))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.inkSoft)
                .lineLimit(1)
                .fixedSize()
                .accessibilityHidden(true)
        }
    }
}

struct WatchSwipe: ViewModifier {
    @Environment(Preferences.self) private var prefs
    let name: String

    func body(content: Content) -> some View {
        let on = prefs.isWatching(name)
        content
            .swipeActions(edge: .leading) {
                Button { Self.toggle(name, prefs) } label: {
                    Label(on ? "Stop alerts" : "Alert me", systemImage: on ? "bell.slash" : "bell")
                }
                .tint(on ? .gray : .dartmouthGreen)
            }
            .contextMenu {
                Button { Self.toggle(name, prefs) } label: {
                    Label(on ? "Stop alerts for \(name)" : "Alert me when \(name) is served", systemImage: on ? "bell.slash" : "bell")
                }
            }
            .accessibilityAction(named: on ? "Stop alerts" : "Alert me when served") { Self.toggle(name, prefs) }
    }

    static func toggle(_ name: String, _ prefs: Preferences) {
        prefs.toggleWatch(name)
        Task {
            await AlertScheduler.requestPermission()
            await AlertScheduler.reschedule()
        }
    }
}

/// The same alert on a card in a row of cards, holding up that card alone: inside a List, iOS otherwise lifts the
/// whole row (every card in the station).
struct CardWatchMenu<Preview: View>: ViewModifier {
    @Environment(Preferences.self) private var prefs
    let name: String
    let preview: Preview

    func body(content: Content) -> some View {
        let on = prefs.isWatching(name)
        content
            .swipeActions(edge: .leading) {
                Button { WatchSwipe.toggle(name, prefs) } label: {
                    Label(on ? "Stop alerts" : "Alert me", systemImage: on ? "bell.slash" : "bell")
                }
                .tint(on ? .gray : .dartmouthGreen)
            }
            .contextMenu {
                Button { WatchSwipe.toggle(name, prefs) } label: {
                    Label(on ? "Stop alerts for \(name)" : "Alert me when \(name) is served", systemImage: on ? "bell.slash" : "bell")
                }
            } preview: {
                preview.environment(prefs)
            }
            .accessibilityAction(named: on ? "Stop alerts" : "Alert me when served") { WatchSwipe.toggle(name, prefs) }
    }
}

extension View {
    func watchSwipe(_ name: String) -> some View { modifier(WatchSwipe(name: name)) }
    func watchMenu(_ name: String, preview: some View) -> some View { modifier(CardWatchMenu(name: name, preview: preview)) }
}

/// Wraps chips onto new lines like text.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let height = rows.last.map { $0.y + $0.height } ?? 0
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: bounds.minY + row.y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
        }
    }

    private struct Row { var indices: [Int] = []; var y: CGFloat = 0; var width: CGFloat = 0; var height: CGFloat = 0 }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = [Row()]
        var y: CGFloat = 0
        for (i, sub) in subviews.enumerated() {
            let size = sub.sizeThatFits(.unspecified)
            if !rows[rows.count - 1].indices.isEmpty && rows[rows.count - 1].width + spacing + size.width > width {
                y += rows[rows.count - 1].height + spacing
                rows.append(Row(y: y))
            }
            var row = rows[rows.count - 1]
            row.width += (row.indices.isEmpty ? 0 : spacing) + min(size.width, width)
            row.height = max(row.height, size.height)
            row.indices.append(i)
            rows[rows.count - 1] = row
        }
        return rows
    }
}

struct Chip: View {
    let title: String
    let selected: Bool
    var systemImage: String? = nil
    /// For "hide food that contains": selected means excluded, so it shows an ✕ and a strikethrough.
    var excludes = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if selected { Image(systemName: excludes ? "xmark" : systemImage ?? "checkmark").font(.caption.weight(.bold)) }
                else if let systemImage { Image(systemName: systemImage).font(.caption) }
                Text(title).strikethrough(excludes && selected)
            }
            .font(.callout.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .frame(minHeight: 44)
            // Picked chips are ink, not green: green is kept for the actions.
            .foregroundStyle(selected ? Color.page : Color.ink)
            .solid(in: Capsule(), tint: selected ? Color.ink : nil)
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(excludes && selected ? "Hidden" : "")
        .sensoryFeedback(.selection, trigger: selected)
    }
}

/// One of a few choices as equal buttons in a row (Dark side · Light side · Upstairs), the picked one in ink.
/// At the largest text sizes they stack.
struct ChoiceRow: View {
    let options: [String]
    let selected: String?
    let pick: (String) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: Space.s)) : AnyLayout(HStackLayout(spacing: Space.s))
        layout {
            ForEach(options, id: \.self) { option in
                let on = option == selected
                Button { pick(option) } label: {
                    Text(option)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, Space.s)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(on ? Color.page : Color.ink)
                        .solid(in: Capsule(), tint: on ? Color.ink : nil)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

enum Suggestions {
    static let foods = ["Steak", "Sushi", "Chicken Tenders", "Pad Thai", "Salmon", "Mac & Cheese", "Pancakes", "Burrito", "Stir Fry", "Quesadilla", "Meatballs", "Waffles"]
}

/// A choice in a settings list with its current value on the right, on the same line as its name. (A form's own
/// menu picker moves the value under a name that's too long to share the line.)
struct InlinePicker<Value: Hashable, RowLabel: View>: View {
    @Binding var selection: Value
    let options: [Value]
    let title: (Value) -> String
    /// What the row is, for VoiceOver ("Friends going soon").
    let name: String
    @ViewBuilder var label: () -> RowLabel

    var body: some View {
        HStack(spacing: 12) {
            label()
            Spacer(minLength: 8)
            Menu {
                Picker(name, selection: $selection) {
                    ForEach(options, id: \.self) { Text(title($0)).tag($0) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(title(selection))
                    Image(systemName: "chevron.up.chevron.down").font(.footnote.weight(.semibold))
                }
                .foregroundStyle(.tint)
                .fixedSize()
            }
            .accessibilityLabel(name)
            .accessibilityValue(title(selection))
        }
    }
}

/// A search field that's part of the page (solid, with Cancel while it's in use), rather than the bar's search, which
/// slid in and out under the title and overlapped it.
struct SearchField: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding
    let prompt: String
    /// For finding it in tests.
    let id: String

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Color.inkSoft)
                    .accessibilityHidden(true)
                TextField(prompt, text: $text)
                    .focused(focused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier(id)
                if !text.isEmpty {
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Color.inkSoft)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .solid(in: Capsule())
            .contentShape(.capsule)
            .onTapGesture { focused.wrappedValue = true }

            if focused.wrappedValue || !text.isEmpty {
                Button("Cancel") {
                    text = ""
                    focused.wrappedValue = false
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(Motion.quick, value: focused.wrappedValue || !text.isEmpty)
    }
}

/// The app's segmented picker (the menu's meals, how long you're staying): Apple's Liquid Glass control, the picked
/// label in the page color on an ink thumb. While a finger is on it, iOS 26 turns the thumb into a clear lens with no
/// ink behind the label, so for that moment the picked label is ink too. It goes back 50 ms after the finger lifts,
/// once the lens has started darkening back into the thumb (measured frame by frame: switching at once left a
/// moment of white on clear glass; at 250 ms, dark on the ink thumb).
struct Segments<Value: Hashable>: UIViewRepresentable {
    @Binding var selection: Value
    let options: [(value: Value, title: String)]
    let label: String

    func makeUIView(context: Context) -> UISegmentedControl {
        let control = UISegmentedControl(items: options.map(\.title))
        control.accessibilityLabel = label
        control.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .valueChanged)
        let press = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pressed(_:)))
        press.minimumPressDuration = 0
        press.cancelsTouchesInView = false
        press.delaysTouchesEnded = false
        press.delegate = context.coordinator
        control.addGestureRecognizer(press)
        return control
    }

    func updateUIView(_ control: UISegmentedControl, context: Context) {
        context.coordinator.parent = self
        if let index = options.firstIndex(where: { $0.value == selection }), control.selectedSegmentIndex != index {
            control.selectedSegmentIndex = index
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UISegmentedControl, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? uiView.intrinsicContentSize.width, height: uiView.intrinsicContentSize.height)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: Segments
        private var settling: DispatchWorkItem?

        init(_ parent: Segments) { self.parent = parent }

        @objc func changed(_ control: UISegmentedControl) {
            parent.selection = parent.options[control.selectedSegmentIndex].value
        }

        @objc func pressed(_ press: UILongPressGestureRecognizer) {
            guard let control = press.view as? UISegmentedControl else { return }
            switch press.state {
            case .began:
                settling?.cancel()
                control.setTitleTextAttributes([.foregroundColor: UIColor(Color.ink)], for: .selected)
            case .ended, .cancelled, .failed:
                let back = DispatchWorkItem { control.setTitleTextAttributes([.foregroundColor: UIColor(Color.page)], for: .selected) }
                settling = back
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: back)
            default: break
            }
        }

        func gestureRecognizer(_ gesture: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}
