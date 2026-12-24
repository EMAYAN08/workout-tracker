import Foundation

public struct ColorSwatch: Sendable, Identifiable, Equatable, Hashable {
    public let id: String
    public let label: String
    public let dark: String
    public let light: String

    public init(id: String, label: String, dark: String, light: String) {
        self.id = id
        self.label = label
        self.dark = dark
        self.light = light
    }
}

public struct RGBColor: Sendable, Equatable {
    public let r: Int
    public let g: Int
    public let b: Int

    public init(r: Int, g: Int, b: Int) {
        self.r = r
        self.g = g
        self.b = b
    }
}

public struct HSVColor: Sendable, Equatable {
    public let h: Double
    public let s: Double
    public let v: Double

    public init(h: Double, s: Double, v: Double) {
        self.h = h
        self.s = s
        self.v = v
    }
}

public struct ResolvedPalette: Sendable, Equatable {
    public let background: String
    public let surface: String
    public let surface2: String
    public let surface3: String
    public let surfaceLight: String
    public let text: String
    public let textMuted: String
    public let textSubtle: String
    public let border: String
    public let borderStrong: String
    public let accent: String
    public let accentBorder: String
    public let accentFg: String
    public let accentSoftFill: String
    public let primary: String
    public let primaryLight: String
    public let danger: String
    public let overlay: String
    public let glass: String
    public let nav: String
    public let heatmapEmpty: String
    public let heatmapRest: String
    public let heatmapWork: String
    public let heatmapFuture: String
    public let chartGrid: String
    public let chartEmpty: String
    public let chartAxis: String
    public let chartDotStroke: String
    public let chartAccent: String
    public let chartFg: String
    public let chartRings: [String]
    public let amber: String
    public let orange: String
    public let yellow: String
    public let blue: String
    public let indigo: String
    public let emerald: String
    public let red: String
    public let success: String
}

public struct MuscleTagStyle: Sendable, Equatable {
    public let background: String
    public let foreground: String

    public init(background: String, foreground: String) {
        self.background = background
        self.foreground = foreground
    }
}

public enum ThemeTokens {
    public static let defaultAccentId = "steel"
    public static let defaultChartId = "olive"
    public static let customColorId = "custom"
    public static let fontName = "VioletSans-Regular"
    public static let uiFontRegular = "PublicSans-Regular"
    public static let uiFontMedium = "PublicSans-Medium"
    public static let uiFontSemibold = "PublicSans-SemiBold"
    public static let uiFontBold = "PublicSans-Bold"
    public static let minHitTarget: Double = 44

    public enum Spacing {
        public static let xs: Double = 4
        public static let sm: Double = 8
        public static let md: Double = 12
        public static let lg: Double = 16
        public static let xl: Double = 24
        public static let xxl: Double = 32
    }

    public enum Radius {
        public static let xs: Double = 2
        public static let sm: Double = 4
        public static let md: Double = 6
        public static let lg: Double = 8
        public static let xl: Double = 8
        public static let xxl: Double = 8
        public static let full: Double = 999
    }

    public static let accentSwatches: [ColorSwatch] = [
        ColorSwatch(id: "steel", label: "Steel", dark: "#4A7C9B", light: "#2F5C7A"),
        ColorSwatch(id: "navy", label: "Navy", dark: "#3E5F8A", light: "#2A466C"),
        ColorSwatch(id: "cobalt", label: "Cobalt", dark: "#3A6EA8", light: "#24548A"),
        ColorSwatch(id: "azure", label: "Azure", dark: "#4A90C8", light: "#2A6A9A"),
        ColorSwatch(id: "ice", label: "Ice", dark: "#7EB6D4", light: "#3A7A98"),
        ColorSwatch(id: "electric", label: "Electric", dark: "#5B8CFF", light: "#2F5FD6"),
        ColorSwatch(id: "indigo", label: "Indigo", dark: "#5B6AA8", light: "#3C4A86"),
        ColorSwatch(id: "violet", label: "Violet", dark: "#7A6AA8", light: "#564A86"),
        ColorSwatch(id: "magenta", label: "Magenta", dark: "#C45A9A", light: "#8A3A6C"),
        ColorSwatch(id: "blossom", label: "Blossom", dark: "#E08AAA", light: "#A85070"),
        ColorSwatch(id: "crimson", label: "Crimson", dark: "#C45C6A", light: "#8A3040"),
        ColorSwatch(id: "burgundy", label: "Burgundy", dark: "#8A3A4A", light: "#622838"),
        ColorSwatch(id: "wine", label: "Wine", dark: "#8A4A5A", light: "#623038"),
        ColorSwatch(id: "coral", label: "Coral", dark: "#E07A5A", light: "#B04E38"),
        ColorSwatch(id: "brick", label: "Brick", dark: "#A05A4A", light: "#784034"),
        ColorSwatch(id: "rust", label: "Rust", dark: "#C46A3A", light: "#8A4824"),
        ColorSwatch(id: "tangerine", label: "Tangerine", dark: "#E08A3A", light: "#B05E1C"),
        ColorSwatch(id: "gold", label: "Gold", dark: "#C4A04A", light: "#8A6E28"),
        ColorSwatch(id: "honey", label: "Honey", dark: "#D4B06A", light: "#9A7A38"),
        ColorSwatch(id: "teal", label: "Teal", dark: "#3E8A86", light: "#2A6460"),
        ColorSwatch(id: "cyan", label: "Cyan", dark: "#3AA8B8", light: "#247888"),
        ColorSwatch(id: "seafoam", label: "Seafoam", dark: "#6AB8A0", light: "#3A7A68"),
        ColorSwatch(id: "pine", label: "Pine", dark: "#4A7A62", light: "#2E5846"),
        ColorSwatch(id: "forest", label: "Forest", dark: "#5A8A4A", light: "#3A6230"),
        ColorSwatch(id: "slate", label: "Slate", dark: "#6A7B8C", light: "#4A5B6C"),
        ColorSwatch(id: "ink", label: "Ink", dark: "#5A6E8A", light: "#3A4E6A"),
        ColorSwatch(id: "glacier", label: "Glacier", dark: "#6A8A9A", light: "#4A6A7A"),
        ColorSwatch(id: "midnight", label: "Midnight", dark: "#3A4A6A", light: "#243048"),
        ColorSwatch(id: "charcoal", label: "Charcoal", dark: "#6A6A66", light: "#3A3A38"),
        ColorSwatch(id: "pearl", label: "Pearl", dark: "#C8C4BC", light: "#7A766E"),
    ]

    public static let chartSwatches: [ColorSwatch] = [
        ColorSwatch(id: "olive", label: "Olive", dark: "#9AAA78", light: "#6E7C4E"),
        ColorSwatch(id: "sage", label: "Sage", dark: "#86A48C", light: "#5C7A62"),
        ColorSwatch(id: "moss", label: "Moss", dark: "#7A946C", light: "#54704A"),
        ColorSwatch(id: "fern", label: "Fern", dark: "#6AAA78", light: "#3E7A4E"),
        ColorSwatch(id: "lime", label: "Lime", dark: "#A8C46A", light: "#6E8A38"),
        ColorSwatch(id: "jade", label: "Jade", dark: "#5AAA8A", light: "#34785C"),
        ColorSwatch(id: "mint", label: "Mint", dark: "#7ABAAA", light: "#4A7A70"),
        ColorSwatch(id: "celadon", label: "Celadon", dark: "#8AB8A4", light: "#548070"),
        ColorSwatch(id: "ocean", label: "Ocean", dark: "#5A9AB4", light: "#3A6A80"),
        ColorSwatch(id: "sky", label: "Sky", dark: "#7AA8C4", light: "#4A708C"),
        ColorSwatch(id: "frost", label: "Frost", dark: "#A8C4C8", light: "#6A8288"),
        ColorSwatch(id: "mist", label: "Mist", dark: "#8A9A9A", light: "#5A6A6A"),
        ColorSwatch(id: "pewter", label: "Pewter", dark: "#8A9090", light: "#585E5E"),
        ColorSwatch(id: "graphite", label: "Graphite", dark: "#8A8A86", light: "#5A5A56"),
        ColorSwatch(id: "taupe", label: "Taupe", dark: "#A89A88", light: "#6E6256"),
        ColorSwatch(id: "khaki", label: "Khaki", dark: "#C4B888", light: "#8A7E54"),
        ColorSwatch(id: "sand", label: "Sand", dark: "#C4A878", light: "#8A7048"),
        ColorSwatch(id: "clay", label: "Clay", dark: "#B08A78", light: "#7A5C4E"),
        ColorSwatch(id: "terracotta", label: "Terra", dark: "#C48468", light: "#8A5840"),
        ColorSwatch(id: "cocoa", label: "Cocoa", dark: "#8A6A58", light: "#5C4438"),
        ColorSwatch(id: "ember", label: "Ember", dark: "#D48A58", light: "#9A5A30"),
        ColorSwatch(id: "copper", label: "Copper", dark: "#C48A58", light: "#8A5A30"),
        ColorSwatch(id: "amber", label: "Amber", dark: "#D4B060", light: "#8A7028"),
        ColorSwatch(id: "lemon", label: "Lemon", dark: "#D4C46A", light: "#8A7E38"),
        ColorSwatch(id: "rose", label: "Rose", dark: "#C490A0", light: "#8A5C6A"),
        ColorSwatch(id: "blush", label: "Blush", dark: "#D4A8B0", light: "#8A6870"),
        ColorSwatch(id: "lilac", label: "Lilac", dark: "#A090B8", light: "#6E6088"),
        ColorSwatch(id: "orchid", label: "Orchid", dark: "#B888B8", light: "#7A587A"),
        ColorSwatch(id: "plum", label: "Plum", dark: "#8A6A8A", light: "#5A445A"),
        ColorSwatch(id: "ivory", label: "Ivory", dark: "#C8C4B0", light: "#7A7664"),
    ]

    public static func hexToRgb(_ hex: String) -> RGBColor {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count >= 6 else { return RGBColor(r: 0, g: 0, b: 0) }
        let idx2 = h.index(h.startIndex, offsetBy: 2)
        let idx4 = h.index(h.startIndex, offsetBy: 4)
        let idx6 = h.index(h.startIndex, offsetBy: 6)
        let r = Int(h[..<idx2], radix: 16) ?? 0
        let g = Int(h[idx2..<idx4], radix: 16) ?? 0
        let b = Int(h[idx4..<idx6], radix: 16) ?? 0
        return RGBColor(r: r, g: g, b: b)
    }

    public static func rgbToHex(r: Double, g: Double, b: Double) -> String {
        func clampByte(_ n: Double) -> Int {
            max(0, min(255, Int(floor(n + 0.5))))
        }
        return String(format: "#%02x%02x%02x", clampByte(r), clampByte(g), clampByte(b))
    }

    public static func normalizeHex(_ input: String) -> String? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        let isHexDigit: (Character) -> Bool = { c in
            c.isASCII && c.isHexDigit
        }
        guard s.allSatisfy(isHexDigit) else { return nil }
        if s.count == 3 {
            s = s.map { "\($0)\($0)" }.joined()
        }
        guard s.count == 6 else { return nil }
        return "#\(s.uppercased())"
    }

    public static func hexLuminance(_ hex: String) -> Double {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count >= 6 else { return 0 }
        let rgb = hexToRgb(hex)
        return 0.2126 * (Double(rgb.r) / 255.0)
            + 0.7152 * (Double(rgb.g) / 255.0)
            + 0.0722 * (Double(rgb.b) / 255.0)
    }

    public static func hexToHsv(_ hex: String) -> HSVColor {
        let rgb = hexToRgb(normalizeHex(hex) ?? "#000000")
        let r = Double(rgb.r) / 255.0
        let g = Double(rgb.g) / 255.0
        let b = Double(rgb.b) / 255.0
        let maxVal = max(r, g, b)
        let minVal = min(r, g, b)
        let d = maxVal - minVal
        var h: Double = 0
        if d != 0 {
            if maxVal == r {
                h = ((g - b) / d + (g < b ? 6.0 : 0.0)) / 6.0
            } else if maxVal == g {
                h = ((b - r) / d + 2.0) / 6.0
            } else {
                h = ((r - g) / d + 4.0) / 6.0
            }
        }
        let s = maxVal == 0 ? 0 : d / maxVal
        return HSVColor(h: h * 360.0, s: s, v: maxVal)
    }

    public static func hsvToHex(h: Double, s: Double, v: Double) -> String {
        let mod = h.truncatingRemainder(dividingBy: 360.0)
        let hh = (mod + 360.0).truncatingRemainder(dividingBy: 360.0)
        let ss = max(0, min(1, s))
        let vv = max(0, min(1, v))
        let c = vv * ss
        let x = c * (1.0 - abs((hh / 60.0).truncatingRemainder(dividingBy: 2.0) - 1.0))
        let m = vv - c
        let r: Double
        let g: Double
        let b: Double
        if hh < 60 {
            (r, g, b) = (c, x, 0)
        } else if hh < 120 {
            (r, g, b) = (x, c, 0)
        } else if hh < 180 {
            (r, g, b) = (0, c, x)
        } else if hh < 240 {
            (r, g, b) = (0, x, c)
        } else if hh < 300 {
            (r, g, b) = (x, 0, c)
        } else {
            (r, g, b) = (c, 0, x)
        }
        return rgbToHex(r: (r + m) * 255.0, g: (g + m) * 255.0, b: (b + m) * 255.0)
    }

    public static func mixHex(_ a: String, _ b: String, t: Double) -> String {
        let colA = hexToRgb(a)
        let colB = hexToRgb(b)
        return rgbToHex(
            r: Double(colA.r) + Double(colB.r - colA.r) * t,
            g: Double(colA.g) + Double(colB.g - colA.g) * t,
            b: Double(colA.b) + Double(colB.b - colA.b) * t
        )
    }

    private static func pickSwatchHex(
        id: String,
        swatches: [ColorSwatch],
        fallbackSwatches: [ColorSwatch] = [],
        scheme: AppColorScheme,
        customHex: String?
    ) -> String {
        let normalizedCustom = customHex.flatMap { normalizeHex($0) }
        if id == customColorId, let custom = normalizedCustom {
            return custom
        }
        if let swatch = swatches.first(where: { $0.id == id }) {
            return scheme == .light ? swatch.light : swatch.dark
        }
        if let fallback = fallbackSwatches.first(where: { $0.id == id }) {
            return scheme == .light ? fallback.light : fallback.dark
        }
        return normalizedCustom ?? (scheme == .light ? swatches[0].light : swatches[0].dark)
    }

    public static func resolvePalette(
        scheme: AppColorScheme = .dark,
        accentId: String = defaultAccentId,
        chartId: String = defaultChartId,
        customAccentHex: String? = nil,
        customChartHex: String? = nil,
        highContrast: Bool = false
    ) -> ResolvedPalette {
        let baseAccent = pickSwatchHex(
            id: accentId,
            swatches: accentSwatches,
            fallbackSwatches: chartSwatches,
            scheme: scheme,
            customHex: customAccentHex
        )
        let baseChartAccent = pickSwatchHex(
            id: chartId,
            swatches: chartSwatches,
            fallbackSwatches: accentSwatches,
            scheme: scheme,
            customHex: customChartHex
        )
        let accent: String = {
            guard highContrast else { return baseAccent }
            return scheme == .light
                ? mixHex(baseAccent, "#000000", t: 0.16)
                : mixHex(baseAccent, "#FFFFFF", t: 0.14)
        }()
        let chartAccent: String = {
            guard highContrast else { return baseChartAccent }
            return scheme == .light
                ? mixHex(baseChartAccent, "#000000", t: 0.16)
                : mixHex(baseChartAccent, "#FFFFFF", t: 0.14)
        }()
        let accentFg = hexLuminance(accent) > 0.62 ? "#141414" : (highContrast ? "#FFFFFF" : "#F4F4F2")
        let chartFg = hexLuminance(chartAccent) > 0.62 ? "#141414" : (highContrast ? "#FFFFFF" : "#F4F4F2")

        if scheme == .light {
            if highContrast {
                let bg = "#E3E3E5"
                let surface = "#FFFFFF"
                let restMix = 0.38
                return ResolvedPalette(
                    background: bg,
                    surface: surface,
                    surface2: "#D6D6D9",
                    surface3: "#C8C8CC",
                    surfaceLight: "#D6D6D9",
                    text: "#000000",
                    textMuted: "#262628",
                    textSubtle: "#424245",
                    border: "#A0A0A4",
                    borderStrong: "#737378",
                    accent: accent,
                    accentBorder: accent,
                    accentFg: accentFg,
                    accentSoftFill: mixHex(accent, surface, t: 0.60),
                    primary: accent,
                    primaryLight: accent,
                    danger: "#9E1A16",
                    overlay: "rgba(0,0,0,0.56)",
                    glass: "#FFFFFF",
                    nav: "#E0E0E2",
                    heatmapEmpty: "#CBCBCE",
                    heatmapRest: mixHex(chartAccent, bg, t: restMix),
                    heatmapWork: chartAccent,
                    heatmapFuture: "#E7E7E9",
                    chartGrid: "#AEAEB2",
                    chartEmpty: "#DCDCDF",
                    chartAxis: "#3E3E42",
                    chartDotStroke: "#FFFFFF",
                    chartAccent: chartAccent,
                    chartFg: chartFg,
                    chartRings: [
                        mixHex(chartAccent, bg, t: 0.68),
                        mixHex(chartAccent, bg, t: 0.50),
                        mixHex(chartAccent, bg, t: 0.34),
                        mixHex(chartAccent, bg, t: 0.18),
                        chartAccent,
                    ],
                    amber: "#262628",
                    orange: "#262628",
                    yellow: "#262628",
                    blue: accent,
                    indigo: accent,
                    emerald: "#262628",
                    red: "#9E1A16",
                    success: "#000000"
                )
            }

            let bg = "#EFEFEF"
            let surface = "#FFFFFF"
            let restMix = 0.46
            return ResolvedPalette(
                background: bg,
                surface: surface,
                surface2: "#E6E6E6",
                surface3: "#DCDCDC",
                surfaceLight: "#E6E6E6",
                text: "#111111",
                textMuted: "#4B4B4D",
                textSubtle: "#68686B",
                border: "#D0D0D2",
                borderStrong: "#ADADB0",
                accent: accent,
                accentBorder: accent,
                accentFg: accentFg,
                accentSoftFill: mixHex(accent, surface, t: 0.68),
                primary: accent,
                primaryLight: accent,
                danger: "#C0302B",
                overlay: "rgba(17,17,17,0.46)",
                glass: "#FFFFFF",
                nav: "#EDEDED",
                heatmapEmpty: "#DFDFE1",
                heatmapRest: mixHex(chartAccent, bg, t: restMix),
                heatmapWork: chartAccent,
                heatmapFuture: "#EFEFF0",
                chartGrid: "#D2D2D4",
                chartEmpty: "#E8E8EA",
                chartAxis: "#666669",
                chartDotStroke: "#FFFFFF",
                chartAccent: chartAccent,
                chartFg: chartFg,
                chartRings: [
                    mixHex(chartAccent, bg, t: 0.74),
                    mixHex(chartAccent, bg, t: 0.56),
                    mixHex(chartAccent, bg, t: 0.38),
                    mixHex(chartAccent, bg, t: 0.20),
                    chartAccent,
                ],
                amber: "#4B4B4D",
                orange: "#4B4B4D",
                yellow: "#4B4B4D",
                blue: accent,
                indigo: accent,
                emerald: "#4B4B4D",
                red: "#C0302B",
                success: "#111111"
            )
        }

        if highContrast {
            let bg = "#000000"
            let surface = "#141414"
            let restMix = 0.48
            return ResolvedPalette(
                background: bg,
                surface: surface,
                surface2: "#222222",
                surface3: "#2E2E2E",
                surfaceLight: "#222222",
                text: "#FFFFFF",
                textMuted: "#C6C6C1",
                textSubtle: "#9E9E98",
                border: "#4A4A48",
                borderStrong: "#6B6B68",
                accent: accent,
                accentBorder: accent,
                accentFg: accentFg,
                accentSoftFill: mixHex(accent, surface, t: 0.68),
                primary: accent,
                primaryLight: accent,
                danger: "#F06A63",
                overlay: "rgba(0,0,0,0.80)",
                glass: "#141414",
                nav: "#0A0A0A",
                heatmapEmpty: "#292929",
                heatmapRest: mixHex(chartAccent, bg, t: restMix),
                heatmapWork: chartAccent,
                heatmapFuture: "#0D0D0D",
                chartGrid: "#454543",
                chartEmpty: "#242424",
                chartAxis: "#9E9E98",
                chartDotStroke: "#000000",
                chartAccent: chartAccent,
                chartFg: chartFg,
                chartRings: [
                    mixHex(chartAccent, bg, t: 0.70),
                    mixHex(chartAccent, bg, t: 0.52),
                    mixHex(chartAccent, bg, t: 0.36),
                    mixHex(chartAccent, bg, t: 0.20),
                    chartAccent,
                ],
                amber: "#C6C6C1",
                orange: "#C6C6C1",
                yellow: "#C6C6C1",
                blue: accent,
                indigo: accent,
                emerald: "#C6C6C1",
                red: "#F06A63",
                success: "#FFFFFF"
            )
        }

        let bg = "#070707"
        let surface = "#111111"
        let restMix = 0.58
        return ResolvedPalette(
            background: bg,
            surface: surface,
            surface2: "#181818",
            surface3: "#222222",
            surfaceLight: "#181818",
            text: "#F4F4F2",
            textMuted: "#9A9A96",
            textSubtle: "#6A6A66",
            border: "#2A2A2A",
            borderStrong: "#3D3D3D",
            accent: accent,
            accentBorder: accent,
            accentFg: accentFg,
            accentSoftFill: mixHex(accent, surface, t: 0.78),
            primary: accent,
            primaryLight: accent,
            danger: "#C45C55",
            overlay: "rgba(0,0,0,0.72)",
            glass: "#111111",
            nav: "#0C0C0C",
            heatmapEmpty: "#1C1C1C",
            heatmapRest: mixHex(chartAccent, bg, t: restMix),
            heatmapWork: chartAccent,
            heatmapFuture: "#070707",
            chartGrid: "#2A2A2A",
            chartEmpty: "#181818",
            chartAxis: "#6A6A66",
            chartDotStroke: "#070707",
            chartAccent: chartAccent,
            chartFg: chartFg,
            chartRings: [
                mixHex(chartAccent, bg, t: 0.78),
                mixHex(chartAccent, bg, t: 0.6),
                mixHex(chartAccent, bg, t: 0.42),
                mixHex(chartAccent, bg, t: 0.24),
                chartAccent,
            ],
            amber: "#9A9A96",
            orange: "#9A9A96",
            yellow: "#9A9A96",
            blue: accent,
            indigo: accent,
            emerald: "#9A9A96",
            red: "#C45C55",
            success: "#F4F4F2"
        )
    }
}

public enum MuscleTagPalette {
    public static func titleCase(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "_-"))
        return trimmed
            .components(separatedBy: separators)
            .filter { !$0.isEmpty }
            .map { word in
                let lower = word.lowercased()
                return lower.prefix(1).uppercased() + lower.dropFirst()
            }
            .joined(separator: " ")
    }

    private static let darkStyles: [String: MuscleTagStyle] = [
        "chest": MuscleTagStyle(background: "#3D5A80", foreground: "#E8F1FF"),
        "back": MuscleTagStyle(background: "#3D6B54", foreground: "#E3F6EA"),
        "legs": MuscleTagStyle(background: "#5A4A78", foreground: "#EDE4FF"),
        "shoulders": MuscleTagStyle(background: "#6A5340", foreground: "#F6E6D8"),
        "arms": MuscleTagStyle(background: "#6A4048", foreground: "#F8DEE2"),
        "core": MuscleTagStyle(background: "#4A5A3A", foreground: "#E8F2D8"),
        "cardio": MuscleTagStyle(background: "#3A5C6A", foreground: "#D8F0F6"),
        "other": MuscleTagStyle(background: "#4A4A4A", foreground: "#E8E8E8"),
    ]

    private static let darkHighContrastStyles: [String: MuscleTagStyle] = [
        "chest": MuscleTagStyle(background: "#2B568C", foreground: "#FFFFFF"),
        "back": MuscleTagStyle(background: "#266847", foreground: "#FFFFFF"),
        "legs": MuscleTagStyle(background: "#533A85", foreground: "#FFFFFF"),
        "shoulders": MuscleTagStyle(background: "#734D2E", foreground: "#FFFFFF"),
        "arms": MuscleTagStyle(background: "#783240", foreground: "#FFFFFF"),
        "core": MuscleTagStyle(background: "#466326", foreground: "#FFFFFF"),
        "cardio": MuscleTagStyle(background: "#235E73", foreground: "#FFFFFF"),
        "other": MuscleTagStyle(background: "#555555", foreground: "#FFFFFF"),
    ]

    private static let lightStyles: [String: MuscleTagStyle] = [
        "chest": MuscleTagStyle(background: "#CEE0F4", foreground: "#152E4D"),
        "back": MuscleTagStyle(background: "#CAE9D4", foreground: "#153B26"),
        "legs": MuscleTagStyle(background: "#E0D4F4", foreground: "#2E1E4A"),
        "shoulders": MuscleTagStyle(background: "#F2DDD0", foreground: "#4A2B18"),
        "arms": MuscleTagStyle(background: "#F2CDD4", foreground: "#4C161E"),
        "core": MuscleTagStyle(background: "#D8E8BE", foreground: "#233010"),
        "cardio": MuscleTagStyle(background: "#C6E3EE", foreground: "#13303B"),
        "other": MuscleTagStyle(background: "#E2E2E4", foreground: "#1D1D1F"),
    ]

    private static let lightHighContrastStyles: [String: MuscleTagStyle] = [
        "chest": MuscleTagStyle(background: "#B8D3F2", foreground: "#0A1D36"),
        "back": MuscleTagStyle(background: "#B4E1C4", foreground: "#0A2918"),
        "legs": MuscleTagStyle(background: "#D2C2EE", foreground: "#1E1038"),
        "shoulders": MuscleTagStyle(background: "#EACAB6", foreground: "#2B1607"),
        "arms": MuscleTagStyle(background: "#EBBAC4", foreground: "#360A11"),
        "core": MuscleTagStyle(background: "#C7DE9F", foreground: "#152006"),
        "cardio": MuscleTagStyle(background: "#B0D9E8", foreground: "#082029"),
        "other": MuscleTagStyle(background: "#D0D0D4", foreground: "#0A0A0A"),
    ]

    public static func colors(for group: String, isDark: Bool = true, highContrast: Bool = false) -> MuscleTagStyle {
        let key = group.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let table: [String: MuscleTagStyle]
        if isDark {
            table = highContrast ? darkHighContrastStyles : darkStyles
        } else {
            table = highContrast ? lightHighContrastStyles : lightStyles
        }
        return table[key] ?? table["other"]!
    }
}
