import SwiftUI
import TrackHitCore

extension Color {
    init(hex: String, opacity: Double = 1.0) {
        var sanitized = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if sanitized.hasPrefix("#") {
            sanitized.removeFirst()
        }
        if sanitized.count == 3 {
            sanitized = sanitized.map { "\($0)\($0)" }.joined()
        }
        var value: UInt64 = 0
        Scanner(string: sanitized).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}

extension ResolvedPalette {
    var backgroundColor: Color { Color(hex: background) }
    var surfaceColor: Color { Color(hex: surface) }
    var surface2Color: Color { Color(hex: surface2) }
    var surface3Color: Color { Color(hex: surface3) }
    var textColor: Color { Color(hex: text) }
    var textMutedColor: Color { Color(hex: textMuted) }
    var textSubtleColor: Color { Color(hex: textSubtle) }
    var borderColor: Color { Color(hex: border) }
    var borderStrongColor: Color { Color(hex: borderStrong) }
    var accentColor: Color { Color(hex: accent) }
    var accentFgColor: Color { Color(hex: accentFg) }
    var accentSoftFillColor: Color { Color(hex: accentSoftFill) }
    var chartAccentColor: Color { Color(hex: chartAccent) }
    var chartFgColor: Color { Color(hex: chartFg) }
    var chartGridColor: Color { Color(hex: chartGrid) }
    var chartEmptyColor: Color { Color(hex: chartEmpty) }
    var chartAxisColor: Color { Color(hex: chartAxis) }
    var heatmapEmptyColor: Color { Color(hex: heatmapEmpty) }
    var heatmapRestColor: Color { Color(hex: heatmapRest) }
    var heatmapWorkColor: Color { Color(hex: heatmapWork) }
    var heatmapFutureColor: Color { Color(hex: heatmapFuture) }
    var dangerColor: Color { Color(hex: danger) }
    var chartRingColors: [Color] { chartRings.map { Color(hex: $0) } }
}
