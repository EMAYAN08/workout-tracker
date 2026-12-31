import CoreText
import SwiftUI
import TrackHitCore

/// Unified Violet Sans typography across widget and Live Activity views.
enum WidgetFonts {
    static func register() {
        let files = [
            "VioletSans-Regular",
            "VioletSans-Medium",
            "VioletSans-SemiBold",
            "VioletSans-Bold",
        ]
        for file in files {
            guard let url = Bundle.main.url(forResource: file, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func display(size: CGFloat) -> Font {
        .custom(ThemeTokens.uiFontBold, size: size)
    }

    static func ui(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name: String
        switch weight {
        case .black, .heavy, .bold:
            name = ThemeTokens.uiFontBold
        case .semibold:
            name = ThemeTokens.uiFontSemibold
        case .medium:
            name = ThemeTokens.uiFontMedium
        default:
            name = ThemeTokens.uiFontRegular
        }
        return .custom(name, size: size)
    }
}
