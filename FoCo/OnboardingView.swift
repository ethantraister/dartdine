import SwiftUI

struct OnboardingView: View {
    @Environment(Preferences.self) private var prefs
    @Environment(\.dismiss) private var dismiss
    @AppStorage("onboarded") private var onboarded = false
    @State private var step = 0
    private let steps = 4
    /// Ranking stations drags rows, which a list does and a scroll view around it doesn't.
    private let stationsStep = 2

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if step > 0 {
                    Button("Back") { withAnimation(Motion.quick) { step -= 1 } }
                }
                Spacer()
                if step < steps - 1 {
                    Button("Skip") { finish() }
                }
            }
            .padding(.horizontal)
            .frame(height: 44)

            if step == stationsStep {
                VStack(alignment: .leading, spacing: 0) {
                    title("Your stations", "Drag the ones you go to first to the top. Dine shows them in this order.")
                        .padding(.horizontal, Space.page)
                        .padding(.top, Space.m)
                    StationRanking()
                }
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            } else {
                ScrollView {
                    Group {
                        switch step {
                        case 0: welcome
                        case 1: restrictions
                        default: favorites
                        }
                    }
                    .padding(.horizontal, Space.page)
                    .padding(.top, Space.m)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                }
            }

            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    ForEach(0..<steps, id: \.self) { i in
                        Capsule()
                            .fill(i == step ? Color.dartmouthDeep : Color.hairline)
                            .frame(width: i == step ? 22 : 8, height: 8)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Step \(step + 1) of \(steps)")

                Button {
                    if step < steps - 1 { withAnimation(Motion.quick) { step += 1 } } else { finish() }
                } label: {
                    Text(step == steps - 1 ? "Start eating" : "Continue")
                }
                .buttonStyle(.primaryAction)
            }
            .padding(Space.page)
        }
        .background { Color.page.ignoresSafeArea() }
        .interactiveDismissDisabled()
    }

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 20) {
            BrandHeader(title: "Dart Dine", subtitle: "What's on at '53 Commons, and who you're eating with.", dropsIn: true)
            Text("Your diet, your favorite foods.")
                .foregroundStyle(Color.inkSoft)
        }
    }

    private var restrictions: some View {
        VStack(alignment: .leading, spacing: 20) {
            title("Anything you avoid?", "We'll hide dishes that don't fit.")
            Text("I eat").font(.headline)
            FlowLayout {
                ForEach(Diet.allCases) { diet in
                    Chip(title: diet.title, selected: prefs.require.contains(diet.rawValue)) {
                        prefs.require.formSymmetricDifference([diet.rawValue])
                    }
                }
            }
            Text("Hide food with").font(.headline)
            FlowLayout {
                ForEach(Allergen.allCases) { allergen in
                    Chip(title: allergen.title, selected: prefs.avoid.contains(allergen.rawValue), excludes: true) {
                        prefs.avoid.formSymmetricDifference([allergen.rawValue])
                    }
                }
            }
            Text("Dining doesn't label tree nuts. With a serious allergy, always confirm at the station.")
                .font(.footnote).foregroundStyle(Color.inkSoft)
        }
    }

    private var favorites: some View {
        VStack(alignment: .leading, spacing: 20) {
            title("What do you love?", "Pick a few and we'll notify you when they're on the menu.")
            FlowLayout {
                ForEach(Suggestions.foods, id: \.self) { food in
                    Chip(title: food, selected: prefs.isWatching(food)) { prefs.toggleWatch(food) }
                }
            }
            Text("You can add more later.")
                .font(.footnote).foregroundStyle(Color.inkSoft)
        }
    }

    private func title(_ t: String, _ subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t).font(.display).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
            Text(subtitle).foregroundStyle(Color.inkSoft)
        }
    }

    private func finish() {
        onboarded = true
        if !prefs.watches.isEmpty {
            Task {
                await AlertScheduler.requestPermission()
                await AlertScheduler.reschedule()
            }
        }
        dismiss()
    }
}
