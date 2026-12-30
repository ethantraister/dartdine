import SwiftUI

struct FoodDetailView: View {
    @Environment(Preferences.self) private var prefs
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let route: FoodRoute

    private var item: FoodItem { route.item }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.name).font(.display).foregroundStyle(Color.ink).fixedSize(horizontal: false, vertical: true)
                    Label("\(item.station) · \(route.meal.title) \(FoCoCalendar.phrase(route.date))", systemImage: route.meal.symbol)
                        .foregroundStyle(Color.inkSoft)
                    if !item.diets.isEmpty {
                        Text(item.diets.map(\.title).joined(separator: " · "))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.ink)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
                // On the page itself, lined up with the back button, like a title.
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: Space.s, trailing: 0))
                .listRowBackground(Color.clear)
            }
            .listRowBackground(Color.surface)

            Section {
                Toggle(isOn: Binding(get: { prefs.isWatching(item.name) }, set: { on in
                    guard on != prefs.isWatching(item.name) else { return }
                    prefs.toggleWatch(item.name)
                    Task {
                        await AlertScheduler.requestPermission()
                        await AlertScheduler.reschedule()
                    }
                })) {
                    Label {
                        Text("Alert me when it's served")
                    } icon: {
                        // The bell answers when you follow a food: it fills and gives a little ring.
                        Image(systemName: prefs.isWatching(item.name) ? "bell.fill" : "bell")
                            .foregroundStyle(prefs.isWatching(item.name) ? Color.dartmouthGreen : Color.ink)
                            .symbolEffect(.bounce, value: prefs.isWatching(item.name))
                            .symbolEffectsRemoved(reduceMotion)
                    }
                }
                .sensoryFeedback(.success, trigger: prefs.isWatching(item.name))
            }
            .listRowBackground(Color.surface)

            Section("Nutrition") {
                if item.calories == nil {
                    Text("Dining hasn't posted nutrition for this item.").foregroundStyle(Color.inkSoft)
                } else {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 12) {
                        GridRow { stat("Calories", item.calories, ""); stat("Protein", item.protein, "g") }
                        GridRow { stat("Carbs", item.carbs, "g"); stat("Fat", item.fat, "g") }
                        GridRow { stat("Fiber", item.fiber, "g"); stat("Sugar", item.sugar, "g") }
                        GridRow { stat("Sodium", item.sodium, "mg"); stat("Protein per 100 cal", item.proteinPer100Cal, "g", decimals: 1) }
                    }
                    .padding(.vertical, 4)
                    if item.nutritionLooksWrong {
                        Label("These numbers can't all be right: the protein alone adds up to more calories than the total. Dining's data has an error.", systemImage: "exclamationmark.triangle")
                            .font(.footnote.weight(.semibold)).foregroundStyle(Color.ink)
                    }
                    if let serving = item.serving {
                        Text("Per \(serving) serving").font(.footnote).foregroundStyle(Color.inkSoft)
                    }
                }
            }
            .listRowBackground(Color.surface)

            Section {
                if !item.hasAllergenInfo {
                    Label("Dining didn't label this item", systemImage: "questionmark.circle").font(.body.weight(.semibold)).foregroundStyle(Color.ink)
                } else if item.allergens.isEmpty {
                    Text("None of the \(Allergen.allCases.count) tracked allergens")
                } else {
                    Text("Contains " + ListFormatter.localizedString(byJoining: item.allergens.map { $0.title.lowercased() }))
                        .font(.body.weight(.medium))
                }
            } header: {
                Text("Allergens")
            } footer: {
                Text("Labels come from Dartmouth Dining. Tree nuts aren't labeled. With a serious allergy, confirm at the station.")
            }
            .listRowBackground(Color.surface)

            if let ingredients = item.ingredients {
                Section("Ingredients") {
                    Text(ingredients).font(.footnote).foregroundStyle(Color.inkSoft).textSelection(.enabled)
                }
                .listRowBackground(Color.surface)
            }
        }
        .onPage()
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stat(_ label: String, _ value: Double?, _ unit: String, decimals: Int = 0) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(Color.inkSoft)
            Text(value.map { String(format: "%.\(decimals)f", $0) + unit } ?? "—").font(.title3.weight(.semibold))
        }
        .accessibilityElement(children: .combine)
    }
}
