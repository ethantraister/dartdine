import SwiftUI
import UIKit

/// Dartmouth colors: Dartmouth Green (PMS 349, #00693e) is the app's accent color in Assets,
/// Forest Green (PMS 627, #12312b) is for headers, and white is Snow White (#ffffff).
extension Color {
    /// Read straight from the asset: on a real iPhone the global accent color wasn't being applied, and the app showed iOS blue.
    static let dartmouthGreen = Color("AccentColor")
    static let snow = Color.white
}

enum Theme {
    /// One font across the app, the system's (SF), like WhatsApp: page titles keep iOS's own, in the text color.
    static func apply() {
        // UIKit pieces (alerts, menus) take the window's tint.
        UIWindow.appearance().tintColor = UIColor(named: "AccentColor")
        // Times are picked in five-minute steps (going soon, planning a meal): no one says "6:37".
        UIDatePicker.appearance().minuteInterval = 5
    }
}

/// Forest Green banner for the welcome and sign-in screens, with Dartmouth Dining's logo (pending their approval:
/// internal builds only until they say yes).
struct BrandHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Group {
                if UIImage(named: "DiningLogo") != nil {
                    Image("DiningLogo").resizable().scaledToFit()   // Dartmouth Dining's logo, shown unaltered
                } else {
                    Image(systemName: "fork.knife").resizable().scaledToFit().padding(6)
                }
            }
            .frame(width: 52, height: 52)
            .accessibilityHidden(true)
            Text(title).font(.title.weight(.bold)).fixedSize(horizontal: false, vertical: true)
            if let subtitle { Text(subtitle).opacity(0.85) }
        }
        .foregroundStyle(Color.snow)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color.forestGreen, in: .rect(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }
}
