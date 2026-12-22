import CoreText
import SwiftUI
import TrackHitCore

/// Same split as the app: Violet Sans for figures and titles, Public Sans for UI text.
enum WidgetFonts {
    static func register() {
        let files = [
            "VioletSans-Regular",
            "PublicSans-Regular",
            "PublicSans-Medium",
            "PublicSans-SemiBold",
            "PublicSans-Bold",
        ]
        for file in files {
            guard let url = Bundle.main.url(forResource: file, withExtension: "ttf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    static func display(size: CGFloat) -> Font {
        .custom(ThemeTokens.fontName, size: size)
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
