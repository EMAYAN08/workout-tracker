import SwiftUI

/// Native Apple SF Pro + SF Pro Expanded typography across widgets and Live Activities.
enum WidgetFonts {
    static func register() {
        // Native SF Pro / SF Pro Expanded require no bundled font registration.
    }

    static func display(size: CGFloat) -> Font {
        .system(size: size, weight: .bold).width(.expanded)
    }

    static func ui(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight)
    }
}
