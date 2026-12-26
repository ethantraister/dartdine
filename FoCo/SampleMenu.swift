#if DEBUG
import Foundation

/// A made-up week of Foco menus for screenshots when Dining's menu can't be reached (launch with -sampleMenu).
/// Dinner is the dishes and numbers from a real Foco dinner (Dec 22, 2026), plus one unlabeled dessert; the other meals
/// are typical ones.
/// Debug builds only: the app itself never shows it.
enum SampleMenu {
    private struct Dish {
        let name: String
        let station: String
        var cal: Double? = nil
        var protein: Double? = nil
        var carbs: Double? = nil
        var fat: Double? = nil
        var fiber: Double? = nil
        var sugar: Double? = nil
        var sodium: Double? = nil
        var serving: String? = nil
        var tags: [String] = []
    }

    static var isOn: Bool { ProcessInfo.processInfo.arguments.contains("-sampleMenu") }

    /// Every day in the week containing `date`, keyed by "yyyy-MM-dd", the same dishes each day. UI tests launch with
    /// `-samplePostsNothing lunch` for a week where Dining posted no lunch.
    static func week(source: String, date: Date) -> [String: [FoodItem]] {
        let start = FoCoCalendar.weekStart(date)
        let postsNothing = UserDefaults.standard.string(forKey: "samplePostsNothing") == source
        var result: [String: [FoodItem]] = [:]
        for offset in 0..<7 {
            let day = FoCoCalendar.dayString(FoCoCalendar.adding(days: offset, to: start))
            result[day] = (postsNothing ? [] : dishes(for: source)).enumerated().map { index, dish in
                FoodItem(id: "\(day)-\(source)-sample-\(index)", name: dish.name, station: dish.station,
                         calories: dish.cal, protein: dish.protein, carbs: dish.carbs, fat: dish.fat,
                         fiber: dish.fiber, sugar: dish.sugar, sodium: dish.sodium, serving: dish.serving,
                         ingredients: nil, tags: Set(dish.tags),
                         isMain: FoodClassifier.isMain(name: dish.name, station: dish.station, calories: dish.cal, protein: dish.protein))
            }
        }
        return result
    }

    private static func dishes(for source: String) -> [Dish] {
        switch source {
        case Meal.breakfast.rawValue: breakfast
        case Meal.lunch.rawValue: lunch
        case Meal.lateNight.rawValue: lateNight
        case MenuSource.saladBar: saladBar
        default: dinner
        }
    }

    private static let dinner: [Dish] = [
        Dish(name: "Vegan Oatmeal Craisin Cookie", station: "Bakery", cal: 172, protein: 2, tags: ["vegan", "wheat"]),
        Dish(name: "Chocolate Chip Cookies (K)", station: "Bakery", cal: 263, protein: 3, tags: ["kosher", "vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Key Lime Cheesecake", station: "Bakery", cal: 364, protein: 5, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        // Dining didn't label it (no icons): it has to say "Not labeled" whenever a diet filter is on.
        Dish(name: "Apple Crisp", station: "Bakery", cal: 280, protein: 2),
        Dish(name: "Chicken Parmesan", station: "Ma Thayer's", cal: 387, protein: 21, carbs: 30, fat: 19, fiber: 2, sugar: 6, sodium: 820, serving: "8 oz", tags: ["dairy", "egg", "wheat"]),
        Dish(name: "Cacio e Pepe Pasta", station: "Ma Thayer's", cal: 192, protein: 8, carbs: 28, fat: 6, fiber: 1, sugar: 1, sodium: 310, serving: "6 oz", tags: ["vegetarian", "halal", "dairy", "wheat"]),
        Dish(name: "General Tso's Chicken", station: "Ma Thayer's", cal: 727, protein: 24, carbs: 80, fat: 34, fiber: 2, sugar: 38, sodium: 1310, serving: "10 oz", tags: ["soy", "wheat", "egg"]),
        Dish(name: "Steamed Jasmine Rice", station: "Ma Thayer's", cal: 205, protein: 4, tags: ["vegan", "gluten-free"]),
        Dish(name: "Garlic Bread", station: "Ma Thayer's", cal: 180, protein: 5, tags: ["vegetarian", "dairy", "wheat"]),
        Dish(name: "Crumbled Feta Cheese", station: "Herbivore", cal: 162, protein: 12, tags: ["vegetarian", "gluten-free", "halal", "dairy"]),
        Dish(name: "Mushroom Risotto", station: "Herbivore", cal: 269, protein: 9, carbs: 38, fat: 9, fiber: 2, sugar: 2, sodium: 480, serving: "8 oz", tags: ["vegetarian", "dairy"]),
        Dish(name: "Tofu Mango Curry", station: "Herbivore", cal: 98, protein: 2, carbs: 12, fat: 4, fiber: 2, sugar: 6, sodium: 260, serving: "6 oz", tags: ["vegan", "gluten-free", "soy", "coconut"]),
        Dish(name: "Roasted Cauliflower", station: "Herbivore", cal: 90, protein: 3, tags: ["vegan", "gluten-free"]),
        Dish(name: "Chicken For Stir Fry", station: "Sauté Fresh", cal: 112, protein: 51, tags: ["gluten-free", "halal"]),
        Dish(name: "Shrimp For Stir Fry", station: "Sauté Fresh", cal: 120, protein: 29, tags: ["gluten-free", "shellfish"]),
        Dish(name: "Tofu For Stir Fry", station: "Sauté Fresh", cal: 149, protein: 14, tags: ["vegan", "gluten-free", "halal", "soy"]),
        Dish(name: "Stir Fry Vegetables", station: "Sauté Fresh", cal: 60, protein: 2, tags: ["vegan", "gluten-free"]),
        Dish(name: "Baked Marinated Chicken (K)", station: "Pavilion", cal: 633, protein: 44, carbs: 8, fat: 46, fiber: 1, sugar: 4, sodium: 760, serving: "9 oz", tags: ["gluten-free", "kosher"]),
        Dish(name: "Cajun Brisket (K)", station: "Pavilion", cal: 465, protein: 29, carbs: 6, fat: 35, fiber: 1, sugar: 3, sodium: 233, serving: "8.52 oz", tags: ["gluten-free", "kosher"]),
        Dish(name: "Roasted Red Potatoes", station: "Pavilion", cal: 160, protein: 3, tags: ["vegan", "gluten-free", "kosher"]),
        Dish(name: "Green Beans", station: "Pavilion", cal: 45, protein: 2, tags: ["vegan", "gluten-free", "kosher"]),
        Dish(name: "Chicken Nuggets", station: "Grill", cal: 619, protein: 27, carbs: 25, fat: 46, fiber: 0, sugar: 0, sodium: 1182, serving: "8.4 oz", tags: ["soy", "wheat"]),
        Dish(name: "Beef Hot Dog", station: "Grill", cal: 200, protein: 7, tags: ["gluten-free"]),
        Dish(name: "Cheeseburger", station: "Grill", cal: 540, protein: 30, tags: ["dairy", "wheat", "sesame"]),
        Dish(name: "French Fries", station: "Grill", cal: 320, protein: 4, tags: ["vegan"]),
        Dish(name: "Tuscan Chicken", station: "A9", cal: 381, protein: 43, carbs: 18, fat: 15, fiber: 4, sugar: 5, sodium: 541, serving: "11 oz", tags: ["gluten-free"]),
        Dish(name: "Honey Lime Chili Glazed Salmon", station: "A9", cal: 302, protein: 21, carbs: 14, fat: 17, fiber: 0, sugar: 12, sodium: 390, serving: "6 oz", tags: ["gluten-free", "halal", "kosher", "fish"]),
        Dish(name: "Basmati Rice", station: "A9", cal: 190, protein: 4, tags: ["vegan", "gluten-free"]),
        Dish(name: "Farro Salad", station: "Farmstand", cal: 210, protein: 6, tags: ["vegan", "wheat"]),
        Dish(name: "Roasted Root Vegetables", station: "Farmstand", cal: 110, protein: 2, tags: ["vegan", "gluten-free"]),
    ]

    private static let lunch: [Dish] = [
        Dish(name: "Fudge Brownie", station: "Bakery", cal: 310, protein: 4, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Snickerdoodle Cookies", station: "Bakery", cal: 220, protein: 2, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Penne alla Vodka", station: "Ma Thayer's", cal: 420, protein: 13, tags: ["vegetarian", "dairy", "wheat"]),
        Dish(name: "Meatball Sub", station: "Ma Thayer's", cal: 610, protein: 31, tags: ["dairy", "egg", "wheat"]),
        Dish(name: "Falafel Wrap", station: "Herbivore", cal: 480, protein: 15, tags: ["vegan", "wheat", "sesame"]),
        Dish(name: "Pad Thai", station: "Sauté Fresh", cal: 520, protein: 18, tags: ["egg", "soy", "fish"]),
        Dish(name: "Grilled Chicken Sandwich", station: "Grill", cal: 450, protein: 35, tags: ["wheat"]),
        Dish(name: "Cheeseburger", station: "Grill", cal: 540, protein: 30, tags: ["dairy", "wheat", "sesame"]),
        Dish(name: "French Fries", station: "Grill", cal: 320, protein: 4, tags: ["vegan"]),
        Dish(name: "Chicken Tikka Masala", station: "A9", cal: 410, protein: 32, tags: ["gluten-free", "halal", "dairy"]),
        Dish(name: "Basmati Rice", station: "A9", cal: 190, protein: 4, tags: ["vegan", "gluten-free"]),
    ]

    private static let breakfast: [Dish] = [
        Dish(name: "Cinnamon Coffee Cake", station: "Bakery", cal: 290, protein: 4, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Blueberry Muffin", station: "Bakery", cal: 340, protein: 5, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Scrambled Eggs", station: "Grill", cal: 180, protein: 12, tags: ["vegetarian", "gluten-free", "egg"]),
        Dish(name: "Buttermilk Pancakes", station: "Grill", cal: 330, protein: 8, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "French Toast", station: "Grill", cal: 290, protein: 9, tags: ["vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Applewood Bacon", station: "Grill", cal: 140, protein: 9, tags: ["gluten-free", "pork"]),
        Dish(name: "Home Fries", station: "Grill", cal: 170, protein: 3, tags: ["vegan", "gluten-free"]),
        Dish(name: "Breakfast Burrito", station: "Pavilion", cal: 520, protein: 24, tags: ["dairy", "egg", "wheat"]),
        Dish(name: "Steel Cut Oatmeal", station: "Farmstand", cal: 150, protein: 5, tags: ["vegan"]),
        Dish(name: "Greek Yogurt", station: "Farmstand", cal: 130, protein: 15, tags: ["vegetarian", "gluten-free", "dairy"]),
    ]

    private static let lateNight: [Dish] = [
        Dish(name: "Chocolate Chip Cookies (K)", station: "Bakery", cal: 263, protein: 3, tags: ["kosher", "vegetarian", "dairy", "egg", "wheat"]),
        Dish(name: "Chicken Tenders", station: "Grill", cal: 520, protein: 32, tags: ["wheat", "egg"]),
        Dish(name: "Mozzarella Sticks", station: "Grill", cal: 430, protein: 18, tags: ["vegetarian", "dairy", "wheat"]),
        Dish(name: "Curly Fries", station: "Grill", cal: 360, protein: 4, tags: ["vegan"]),
        Dish(name: "Cheese Quesadilla", station: "A9", cal: 480, protein: 20, tags: ["vegetarian", "dairy", "wheat"]),
        Dish(name: "Cheese Pizza", station: "Ma Thayer's", cal: 290, protein: 12, tags: ["vegetarian", "dairy", "wheat"]),
        Dish(name: "Pepperoni Pizza", station: "Ma Thayer's", cal: 320, protein: 14, tags: ["dairy", "wheat", "pork"]),
    ]

    private static let saladBar: [Dish] = [
        Dish(name: "Mixed Greens", station: "Salad Bar", cal: 10, protein: 1, tags: ["vegan", "gluten-free"]),
        Dish(name: "Cherry Tomatoes", station: "Salad Bar", cal: 15, protein: 1, tags: ["vegan", "gluten-free"]),
        Dish(name: "Chickpeas", station: "Salad Bar", cal: 70, protein: 4, tags: ["vegan", "gluten-free"]),
        Dish(name: "Hard Boiled Egg", station: "Salad Bar", cal: 70, protein: 6, tags: ["vegetarian", "gluten-free", "egg"]),
        Dish(name: "Shredded Cheddar", station: "Salad Bar", cal: 110, protein: 7, tags: ["vegetarian", "gluten-free", "dairy"]),
        Dish(name: "Balsamic Vinaigrette", station: "Salad Bar", cal: 80, protein: 0, tags: ["vegan", "gluten-free"]),
    ]
}
#endif
