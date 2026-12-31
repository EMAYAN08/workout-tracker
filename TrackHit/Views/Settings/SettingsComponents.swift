import SwiftUI
import TrackHitCore

/// Unified alignment constants: 14pt card inset + 30pt icon badge + 12pt gap = 56pt vertical text spine
enum SettingsLayoutMetrics {
    static let rowHorizontalPadding: CGFloat = 14
    static let iconBadgeSize: CGFloat = 30
    static let iconTextGap: CGFloat = 12
    static let dividerLeadingInset: CGFloat = rowHorizontalPadding + iconBadgeSize + iconTextGap
}

struct SettingsGroup<Content: View>: View {
    let title: String
    let palette: ResolvedPalette
    let isDark: Bool
    let content: Content

    init(
        title: String,
        palette: ResolvedPalette,
        isDark: Bool,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.palette = palette
        self.isDark = isDark
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(TrackHitTypography.label())
                .kerning(1.2)
                .foregroundStyle(palette.textSubtleColor)
                .padding(.leading, 14)
                .accessibilityAddTraits(.isHeader)

            content
                .trackHitCard(palette: palette, isDark: isDark, cornerRadius: 20)
        }
    }
}

struct SettingsIconBadge: View {
    let systemName: String
    let foreground: Color
    let background: Color
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                .fill(background)
                .overlay {
                    RoundedRectangle(cornerRadius: 8.5, style: .continuous)
                        .strokeBorder(
                            palette.borderColor.opacity(isDark ? 0.55 : 0.78),
                            lineWidth: 0.6
                        )
                }
            Image(systemName: systemName)
                .font(.callout.weight(.medium))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(foreground)
                .imageScale(.medium)
        }
        .frame(width: SettingsLayoutMetrics.iconBadgeSize, height: SettingsLayoutMetrics.iconBadgeSize)
        .accessibilityHidden(true)
    }
}

struct SettingsInsetDivider: View {
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        Rectangle()
            .fill(palette.borderColor.opacity(isDark ? 0.65 : 0.78))
            .frame(height: 0.6)
            .padding(.leading, SettingsLayoutMetrics.dividerLeadingInset)
            .padding(.trailing, SettingsLayoutMetrics.rowHorizontalPadding)
    }
}

struct SettingsTrailingAccessoryIcon: View {
    let systemName: String
    let color: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .frame(width: 16, alignment: .trailing)
            .accessibilityHidden(true)
    }
}

struct SettingsRow<Trailing: View>: View {
    let icon: String
    let iconColor: Color
    let iconBackground: Color
    let title: String
    let subtitle: String?
    let palette: ResolvedPalette
    let isDark: Bool
    let trailing: Trailing

    init(
        icon: String,
        iconColor: Color,
        iconBackground: Color,
        title: String,
        subtitle: String? = nil,
        palette: ResolvedPalette,
        isDark: Bool,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.iconBackground = iconBackground
        self.title = title
        self.subtitle = subtitle
        self.palette = palette
        self.isDark = isDark
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: SettingsLayoutMetrics.iconTextGap) {
            SettingsIconBadge(
                systemName: icon,
                foreground: iconColor,
                background: iconBackground,
                palette: palette,
                isDark: isDark
            )

            VStack(alignment: .leading, spacing: 1.5) {
                Text(title)
                    .font(TrackHitTypography.ui(size: 15.5, weight: .semibold))
                    .foregroundStyle(palette.textColor)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(TrackHitTypography.ui(size: 12))
                        .foregroundStyle(palette.textMutedColor)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 8)
            trailing
        }
        .padding(.horizontal, SettingsLayoutMetrics.rowHorizontalPadding)
        .padding(.vertical, 11)
        .frame(minHeight: 54)
    }
}

struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let iconBackground: Color
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    let accessibilityId: String
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        SettingsRow(
            icon: icon,
            iconColor: iconColor,
            iconBackground: iconBackground,
            title: title,
            subtitle: subtitle,
            palette: palette,
            isDark: isDark
        ) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(isDark ? Color(hex: "#636366") : Color(hex: "#1C1C1E"))
                .accessibilityIdentifier(accessibilityId)
        }
    }
}

struct SettingsActionRow: View {
    let icon: String
    let iconColor: Color
    let iconBackground: Color
    let title: String
    let subtitle: String?
    let trailingIcon: String
    let accessibilityId: String
    let palette: ResolvedPalette
    let isDark: Bool
    let action: () -> Void

    init(
        icon: String,
        iconColor: Color,
        iconBackground: Color,
        title: String,
        subtitle: String? = nil,
        trailingIcon: String,
        accessibilityId: String,
        palette: ResolvedPalette,
        isDark: Bool,
        action: @escaping () -> Void
    ) {
        self.icon = icon
        self.iconColor = iconColor
        self.iconBackground = iconBackground
        self.title = title
        self.subtitle = subtitle
        self.trailingIcon = trailingIcon
        self.accessibilityId = accessibilityId
        self.palette = palette
        self.isDark = isDark
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            SettingsRow(
                icon: icon,
                iconColor: iconColor,
                iconBackground: iconBackground,
                title: title,
                subtitle: subtitle,
                palette: palette,
                isDark: isDark
            ) {
                SettingsTrailingAccessoryIcon(systemName: trailingIcon, color: palette.textSubtleColor)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityId)
    }
}

struct SettingsDropdownPillLabel: View {
    let value: String
    let palette: ResolvedPalette
    let isDark: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(value)
                .font(TrackHitTypography.ui(size: 13, weight: .bold))
                .monospacedDigit()
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(palette.textSubtleColor)
                .accessibilityHidden(true)
        }
        .foregroundStyle(palette.textColor)
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(palette.surface2Color, in: .capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.8), lineWidth: 0.75)
        }
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(.rect)
    }
}

struct SettingsColorSwatchSection: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    let icon: String
    let title: String
    let currentLabel: String
    let selectedId: String
    let currentColor: Color
    let swatches: [ColorSwatch]
    let isDark: Bool
    let palette: ResolvedPalette
    let onSelectSwatch: (String) -> Void
    let onOpenPicker: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: SettingsLayoutMetrics.iconTextGap) {
                SettingsIconBadge(
                    systemName: icon,
                    foreground: palette.textColor,
                    background: palette.surface2Color,
                    palette: palette,
                    isDark: isDark
                )

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(title)
                        .font(TrackHitTypography.ui(size: 15.5, weight: .semibold))
                        .foregroundStyle(palette.textColor)
                    Text(currentLabel)
                        .font(TrackHitTypography.ui(size: 12, weight: .medium))
                        .foregroundStyle(palette.textMutedColor)
                }

                Spacer(minLength: 8)

                Button(action: onOpenPicker) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(currentColor)
                            .frame(width: 12, height: 12)
                            .overlay {
                                Circle()
                                    .strokeBorder(palette.textColor.opacity(0.18), lineWidth: 0.6)
                            }
                            .accessibilityHidden(true)
                        Text("Custom")
                            .font(TrackHitTypography.ui(size: 12, weight: .bold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(palette.textSubtleColor)
                            .accessibilityHidden(true)
                    }
                    .foregroundStyle(palette.textColor)
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(palette.surface2Color, in: .capsule(style: .continuous))
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(palette.borderColor.opacity(isDark ? 0.55 : 0.8), lineWidth: 0.75)
                    }
                    .frame(minHeight: 44)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, SettingsLayoutMetrics.rowHorizontalPadding)
            .padding(.top, 11)

            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(swatches) { swatch in
                        let hex = isDark ? swatch.dark : swatch.light
                        let selected = selectedId == swatch.id
                        Button {
                            onSelectSwatch(swatch.id)
                        } label: {
                            Circle()
                                .fill(Color(hex: hex))
                                .frame(width: 28, height: 28)
                                .overlay {
                                    if differentiateWithoutColor && selected {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(ThemeTokens.hexLuminance(hex) > 0.62 ? Color(hex: "#141414") : .white)
                                    }
                                }
                                .overlay {
                                    Circle()
                                        .strokeBorder(
                                            selected ? palette.textColor : palette.textColor.opacity(isDark ? 0.14 : 0.12),
                                            lineWidth: selected ? 2.25 : 0.6
                                        )
                                        .padding(selected ? -4 : 0)
                                }
                                .frame(width: 44, height: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(title) \(swatch.label)")
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            .contentMargins(.horizontal, SettingsLayoutMetrics.rowHorizontalPadding, for: .scrollContent)
            .scrollIndicators(.hidden)
            .padding(.bottom, 10)
        }
    }
}
